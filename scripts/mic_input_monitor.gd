class_name MicInputMonitor
extends Node

## Captures live microphone input on a silent dedicated audio bus and publishes
## smoothed voice amplitude (0.0 - 1.0) to StateManager for the CRT mouth equalizer.

const MIC_BUS_NAME: String = "MicInput"
const SMOOTHING_ATTACK: float = 24.0
const SMOOTHING_RELEASE: float = 14.0
const TEST_PULSE_DURATION: float = 1.4

var mic_enabled: bool = false
var mic_gain: float = 2.5
var noise_gate: float = 0.03

var _mic_player: AudioStreamPlayer = null
var _capture_effect: AudioEffectCapture = null
var _smoothed_level: float = 0.0
var _test_pulse_timer: float = 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_setup_audio_bus()
	_setup_mic_player()
	StateManager.mic_settings_changed.connect(_on_mic_settings_changed)
	StateManager.voice_test_requested.connect(_on_voice_test_requested)
	StateManager.state_reloaded.connect(_sync_from_state)
	_sync_from_state()

func _setup_audio_bus() -> void:
	var bus_idx: int = AudioServer.get_bus_index(MIC_BUS_NAME)
	if bus_idx == -1:
		AudioServer.add_bus()
		bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_idx, MIC_BUS_NAME)
	# Silence output so microphone never echoes to speakers, while capture still receives frames.
	AudioServer.set_bus_volume_db(bus_idx, -80.0)
	AudioServer.set_bus_mute(bus_idx, false)

	_capture_effect = null
	for i in range(AudioServer.get_bus_effect_count(bus_idx)):
		var eff: AudioEffect = AudioServer.get_bus_effect(bus_idx, i)
		if eff is AudioEffectCapture:
			_capture_effect = eff as AudioEffectCapture
			break
	if _capture_effect == null:
		_capture_effect = AudioEffectCapture.new()
		_capture_effect.buffer_length = 0.1
		AudioServer.add_bus_effect(bus_idx, _capture_effect, 0)

func _setup_mic_player() -> void:
	_mic_player = AudioStreamPlayer.new()
	_mic_player.name = "MicStreamPlayer"
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = StringName(MIC_BUS_NAME)
	add_child(_mic_player)

func _sync_from_state() -> void:
	var cfg: Dictionary = StateManager.get_mic_settings()
	_apply_settings(
		bool(cfg.get("mic_enabled", false)),
		float(cfg.get("mic_gain", 2.5)),
		float(cfg.get("mic_gate", 0.03))
	)

func _on_mic_settings_changed(enabled: bool, gain: float, gate: float) -> void:
	_apply_settings(enabled, gain, gate)

func _apply_settings(enabled: bool, gain: float, gate: float) -> void:
	mic_enabled = enabled
	mic_gain = gain
	noise_gate = gate
	if not _mic_player:
		return
	if mic_enabled and not _mic_player.playing:
		if _capture_effect:
			_capture_effect.clear_buffer()
		_mic_player.play()
	elif not mic_enabled and _mic_player.playing:
		_mic_player.stop()

func _on_voice_test_requested() -> void:
	_test_pulse_timer = TEST_PULSE_DURATION

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var target_level: float = 0.0
	if _test_pulse_timer > 0.0:
		_test_pulse_timer = maxf(0.0, _test_pulse_timer - delta)
		var progress: float = 1.0 - (_test_pulse_timer / TEST_PULSE_DURATION)
		var env: float = sin(progress * PI)
		var mod: float = 0.6 + 0.4 * absf(sin(progress * PI * 5.0))
		target_level = clampf(env * mod * 0.9, 0.0, 1.0)
	elif mic_enabled and _capture_effect != null:
		target_level = _sample_mic_level()

	var rate: float = SMOOTHING_ATTACK if target_level > _smoothed_level else SMOOTHING_RELEASE
	_smoothed_level = lerpf(_smoothed_level, target_level, clampf(delta * rate, 0.0, 1.0))
	if _smoothed_level < 0.005 and target_level == 0.0:
		_smoothed_level = 0.0

	StateManager.set_voice_level(_smoothed_level)

func _sample_mic_level() -> float:
	var avail: int = _capture_effect.get_frames_available()
	if avail <= 0:
		return _smoothed_level
	var frames: PackedVector2Array = _capture_effect.get_buffer(avail)
	if frames.is_empty():
		return 0.0
	var sum_sq: float = 0.0
	for frame: Vector2 in frames:
		var mono: float = (frame.x + frame.y) * 0.5
		sum_sq += mono * mono
	var rms: float = sqrt(sum_sq / float(frames.size()))
	if rms <= noise_gate:
		return 0.0
	return clampf((rms - noise_gate) * mic_gain, 0.0, 1.0)
