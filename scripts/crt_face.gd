class_name CrtFace
extends Control

## Visual Settings
@export var dot_radius: float = 5.4
@export var dot_spacing: float = 21.0
@export var primary_color: Color = Color(0.0, 0.95, 1.0, 1.0) # Cyber Cyan
@export var unlit_color: Color = Color(0.04, 0.08, 0.11, 0.35)
@export var combat_color: Color = Color(1.0, 0.25, 0.15, 1.0) # Alert Red/Amber
@export var glitch_color: Color = Color(1.0, 0.85, 0.2, 1.0)
@export var offline_color: Color = Color(0.3, 0.35, 0.4, 0.4)

# Eye dimensions: 10 columns x 10 rows per eye
const EYE_COLS: int = 10
const EYE_ROWS: int = 10
const MOUTH_COLS: int = 20
const MOUTH_ROWS: int = 5

var current_expression: StringName = &"neutral"
var is_blinking: bool = false
var blink_timer: float = 3.0
var glitch_intensity: float = 0.0

# Positional freedom & dynamic look offsets
var face_offset: Vector2i = Vector2i.ZERO
var glance_offset: Vector2i = Vector2i.ZERO
var glance_timer: float = 4.0

# Offline Z particle animation
var z_particles: Array[Dictionary] = []
var z_spawn_timer: float = 0.0

# Unified Dot Matrix Buffer
var grid_cols: int = 0
var grid_rows: int = 0
var matrix_buffer: PackedByteArray = PackedByteArray()

@onready var terminal_container: ScrollContainer = $TerminalContainer
@onready var terminal_text: RichTextLabel = $TerminalContainer/TerminalText
@onready var face_canvas: Control = $FaceCanvas
@onready var screen_hud_overlay: Control = $ScreenHudOverlay
@onready var crt_shader_overlay: ColorRect = $CrtShaderOverlay
@onready var spell_datastore: Control = %SpellDatastore
@onready var retro_radar_window: RetroWindowFrame = %RetroRadarWindow
@onready var radar_dock_button: Button = %RadarDockButton
@onready var retro_target_window: RetroTargetWindow = %RetroTargetWindow
@onready var target_dock_button: Button = %TargetDockButton

# Concentration State Beacon
@onready var concentration_beacon: Control = %ConcentrationBeacon
@onready var conc_led: ColorRect = %ConcLed
@onready var conc_label: Label = %ConcLabel

var is_concentrating: bool = false
var conc_spell_name: String = ""
var _conc_pulse_time: float = 0.0

# Dead State & Boot Sequence
var dead_timer: float = 0.0
var is_booting: bool = false
var boot_timer: float = 0.0
const BOOT_DURATION: float = 4.8
var _boot_lines_added: int = 0

const BOOT_LOGS: Array[String] = [
	"HARDWARE RESET: VECTOR 0xFFFF_0000",
	"ANITRON CMOS RAM CHECK: 640 KB BASE [OK]",
	"DMA CONTROLLER CH-04: INITIALIZED",
	"GRIDRUNNER NEURAL BUS: IRQ 07 SYNC",
	"PHOSPHOR CRT DEFLECTION COILS: CALIBRATED",
	"LOADING P-47CH KERNEL v4.7.1... [OK]",
	"OPTICAL MATRIX CALIBRATION: SENSORS ONLINE",
	"CHECKING HOTFIX DECRYPT REGISTERS: 0x7FFE_04A2",
	"QUANTUM BUFFER SYNCHRONIZED: NOMINAL",
	"ALL SUBSYSTEMS VERIFIED. READY FOR RUNTIME."
]

# Psychedelic Outrun Spell-Casting FX
var cast_fx_intensity: float = 0.0
var cast_anim_timer: float = 99.0
const CAST_ANIM_DURATION: float = 1.5
var starfall_particles: Array[Dictionary] = []

## FX mode flags — set per-cast before triggering animation
## "combined"  = Starfall (A) + Mandalas/Wave (C) together — maximum drama
## "starfall"  = Option A only (diagonal neon streaks)
## "mandalas"  = Option C only (eye rings + prismatic wave)
var _cast_fx_mode: StringName = &"combined"
## 0.0 → 1.0 scale applied to cast_fx_intensity on trigger (cantrip = 0.6)
var _cast_fx_scale: float = 1.0

const OUTRUN_PALETTE: Array[Color] = [
	Color(1.0, 0.05, 0.55, 1.0), # Hot Pink / Magenta (#FF007F)
	Color(0.62, 0.12, 1.0, 1.0), # Electric Violet (#9D00FF)
	Color(0.0, 0.94, 1.0, 1.0),  # Bright Neon Cyan (#00F0FF)
	Color(1.0, 0.88, 0.1, 1.0)   # Laser Yellow (#FFE600)
]

# NOTE: HP / badge display is owned by VitalsPanel (stream_view.tscn).
# CrtFace only manages its own face-canvas visibility and CRT effects.

# Embedded Screen HUD Overlay Nodes (face screen only — hidden on terminal/hyperpad)
@onready var hp_label: Label = %HpLabel
@onready var hp_bar: ProgressBar = %HpBar
@onready var temp_hp_label: Label = %TempHpLabel

@onready var badge_mage_armor: Label = %BadgeMageArmor
@onready var badge_concentration: Label = %BadgeConcentration
@onready var badge_overclocked: Label = %BadgeOverclocked
@onready var badge_glitched: Label = %BadgeGlitched
@onready var badge_stunned: Label = %BadgeStunned
@onready var bottom_left_attuned: HBoxContainer = %BottomLeftAttuned

# Expression Matrix Patterns (10x10 bitmask arrays where 1 = lit, 0 = off)
var patterns: Dictionary = {}
var font_3x5: Dictionary = {}

func _ready() -> void:
	_init_expression_patterns()
	_init_font()
	
	if face_canvas:
		face_canvas.draw.connect(func() -> void: draw_unified_matrix(face_canvas))
	
	if not Engine.is_editor_hint():
		StateManager.expression_changed.connect(_on_expression_changed)
		StateManager.boot_sequence_started.connect(_on_boot_sequence_started)
		StateManager.terminal_mode_changed.connect(_on_terminal_mode_changed)
		StateManager.terminal_log_added.connect(_on_terminal_log_added)
		StateManager.terminal_cleared.connect(_on_terminal_cleared)
		StateManager.screen_mode_changed.connect(_on_screen_mode_changed)
		StateManager.concentration_changed.connect(_on_concentration_changed)
		StateManager.damage_taken.connect(_on_damage_taken)
		StateManager.hp_changed.connect(_on_hp_changed)
		StateManager.condition_toggled.connect(_on_condition_toggled)
		StateManager.spell_cast_executed.connect(_on_spell_cast_executed)
		StateManager.cast_fx_requested.connect(_on_cast_fx_test_requested)
		StateManager.attuned_items_changed.connect(_refresh_attuned_badges)
		StateManager.state_reloaded.connect(_refresh_hud_state)
		_refresh_attuned_badges()
		
		if retro_radar_window:
			retro_radar_window.window_minimized.connect(_on_radar_window_minimized)
			retro_radar_window.window_restored.connect(_on_radar_window_restored)
		if radar_dock_button:
			radar_dock_button.pressed.connect(_on_radar_dock_pressed)
		if retro_target_window:
			retro_target_window.window_minimized.connect(_on_target_window_minimized)
			retro_target_window.window_restored.connect(_on_target_window_restored)
		if target_dock_button:
			target_dock_button.pressed.connect(_on_target_dock_pressed)
		
		# Set initial state
		var display_info: Dictionary = StateManager.state.get("display", {})
		current_expression = StringName(display_info.get("expression", "neutral"))
		_on_screen_mode_changed(StateManager.current_screen_mode)
		
		var conds: Dictionary = StateManager.state.get("conditions", {})
		_on_concentration_changed(bool(conds.get("concentrating", false)), StateManager.active_concentration_spell)
		
		_init_terminal_history()
		_refresh_hud_state()

func _process(delta: float) -> void:
	if is_concentrating and concentration_beacon and concentration_beacon.visible:
		_conc_pulse_time += delta * 4.5
		var pulse_val := (sin(_conc_pulse_time) + 1.0) * 0.5
		if conc_led:
			conc_led.color = Color(1.0, 0.2 + pulse_val * 0.6, 0.4 + pulse_val * 0.5, 1.0)
		if conc_label:
			conc_label.modulate.a = 0.8 + pulse_val * 0.2
	var active_glitch := glitch_intensity
	if current_expression == &"glitch":
		active_glitch = maxf(active_glitch, 0.45)
		
	if crt_shader_overlay and crt_shader_overlay.material is ShaderMaterial:
		var sm := crt_shader_overlay.material as ShaderMaterial
		sm.set_shader_parameter("glitch_intensity", active_glitch)
		# Shader rainbow wash: full for combined/mandalas, muted for starfall-only
		# (starfall mode carries all colour in the neon streaks — no screen wash needed)
		var shader_cast_intensity: float = cast_fx_intensity
		if _cast_fx_mode == &"starfall":
			shader_cast_intensity *= 0.25
		sm.set_shader_parameter("cast_fx_intensity", shader_cast_intensity)
		
	if glitch_intensity > 0.0:
		glitch_intensity = maxf(0.0, glitch_intensity - delta * 1.5)
		face_canvas.queue_redraw()
		
	if cast_anim_timer < CAST_ANIM_DURATION:
		cast_anim_timer += delta
		var bounds := size if size.x > 100.0 else Vector2(800.0, 600.0)
		for p: Dictionary in starfall_particles:
			p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
			if p["pos"].y > bounds.y + 60.0 or p["pos"].x > bounds.x + 60.0:
				p["pos"] = Vector2(randf_range(-80.0, bounds.x * 0.7), randf_range(-70.0, 0.0))
		face_canvas.queue_redraw()
		
	if is_booting:
		_process_boot_sequence(delta)
	elif current_expression == &"dead":
		var old_p := int(dead_timer / 0.85) % 2
		dead_timer += delta
		var new_p := int(dead_timer / 0.85) % 2
		if old_p != new_p:
			glitch_intensity = maxf(glitch_intensity, 0.4)
		face_canvas.queue_redraw()
	elif not terminal_container.visible:
		_process_face_animations(delta)

func _on_boot_sequence_started() -> void:
	is_booting = true
	boot_timer = 0.0
	_boot_lines_added = 0
	glitch_intensity = 0.65
	if terminal_container: terminal_container.visible = false
	face_canvas.visible = true
	face_canvas.queue_redraw()

func _process_boot_sequence(delta: float) -> void:
	boot_timer += delta
	
	# Stage 1: Creator Company Logo (0.0s - 1.6s)
	if boot_timer < 1.6:
		if terminal_container: terminal_container.visible = false
		if screen_hud_overlay: screen_hud_overlay.visible = false
		face_canvas.visible = true
		face_canvas.queue_redraw()
		return
		
	# Stage 2: Rapid cuts between Terminal & Waking Eyes (1.6s - 4.2s)
	if boot_timer < 4.2:
		var cut_time := boot_timer - 1.6
		var cut_phase := int(cut_time / 0.35)
		var show_terminal := (cut_phase % 2 == 1)
		
		# Inject boot log lines progressively into terminal
		var target_lines := mini(BOOT_LOGS.size(), int(cut_time / 0.25) + 1)
		while _boot_lines_added < target_lines:
			StateManager.add_terminal_log(">> " + BOOT_LOGS[_boot_lines_added])
			_boot_lines_added += 1
			_scroll_terminal_to_bottom()
			
		if terminal_container: terminal_container.visible = show_terminal
		if screen_hud_overlay: screen_hud_overlay.visible = not show_terminal
		face_canvas.visible = not show_terminal
		face_canvas.queue_redraw()
		return
		
	# Stage 3: Stabilization & Neutral Hand-Off (4.2s - 4.8s)
	if boot_timer < BOOT_DURATION:
		if terminal_container: terminal_container.visible = false
		if screen_hud_overlay: screen_hud_overlay.visible = true
		face_canvas.visible = true
		face_canvas.queue_redraw()
		return
		
	# Boot Sequence Complete -> Transition cleanly to Neutral
	is_booting = false
	current_expression = &"neutral"
	if terminal_container: terminal_container.visible = false
	if screen_hud_overlay: screen_hud_overlay.visible = true
	face_canvas.visible = true
	StateManager.add_terminal_log(">> SYSTEM INITIALIZATION COMPLETE. ONLINE.")
	face_canvas.queue_redraw()

func trigger_cast_psychedelic_fx() -> void:
	cast_fx_intensity = _cast_fx_scale
	cast_anim_timer = 0.0
	glitch_intensity = maxf(glitch_intensity, 0.45 * _cast_fx_scale)
	if _cast_fx_mode == &"combined" or _cast_fx_mode == &"starfall":
		_spawn_starfall_burst()
	
	var tw := create_tween()
	tw.tween_property(self, "cast_fx_intensity", 0.0, CAST_ANIM_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	face_canvas.queue_redraw()

## Classify and store the FX mode from a cast_event before triggering.
## Called by _on_spell_cast_executed so animation matches the spell type.
func _apply_cast_fx_from_event(cast_event: Dictionary) -> void:
	var archetype: String = str(cast_event.get("archetype", "utility_diagnostic")).strip_edges()
	var cast_level: int = int(cast_event.get("cast_level", cast_event.get("level", 0)))
	var base_level: int = int(cast_event.get("base_level", cast_level))
	var is_upcast: bool = cast_level > base_level and cast_level > 0

	# Upcast: always full combined — maximum power surge
	if is_upcast:
		_cast_fx_mode = &"combined"
		_cast_fx_scale = 1.0
	else:
		match archetype:
			"area_damage":
				# AoE blast → Starfall rain sweeping across screen
				_cast_fx_mode = &"starfall"
				_cast_fx_scale = 1.0
			"direct_damage":
				# Focused beam → Eye mandala radial burst
				_cast_fx_mode = &"mandalas"
				_cast_fx_scale = 1.0
			"control_debuff":
				# Locking down / trapping → concentric trap rings
				_cast_fx_mode = &"mandalas"
				_cast_fx_scale = 0.9
			"reaction_defense":
				# Reactive intercept → fast diagonal streaks
				_cast_fx_mode = &"starfall"
				_cast_fx_scale = 0.85
			"passive_buff":
				# Internal system boost → soft mandala glow, no streaks
				_cast_fx_mode = &"mandalas"
				_cast_fx_scale = 0.7
			"utility_diagnostic", _:
				# Cantrip-tier / utility → brief scanner starfall
				_cast_fx_mode = &"starfall"
				_cast_fx_scale = 0.6

	# Cantrip override: always subtle regardless of archetype
	if cast_level == 0:
		_cast_fx_scale = minf(_cast_fx_scale, 0.6)

	# Terminal feedback so you can see which mode was selected
	var mode_label: String = str(_cast_fx_mode).to_upper()
	var cantrip_tag: String = " [CANTRIP]" if cast_level == 0 else ""
	var upcast_tag: String = " [UPCAST LVL %d]" % cast_level if is_upcast else ""
	StateManager.add_terminal_log(
		"VFX_ENGINE // CAST-FX MAPPED TO [%s]%s%s // INTENSITY %.0f%%" % [
			mode_label, cantrip_tag, upcast_tag, _cast_fx_scale * 100.0
		]
	)
	trigger_cast_psychedelic_fx()

## Called by the "★ Test Cast FX" Control Panel button via cast_fx_requested signal.
## Always fires the full combined effect so the test button is always maximally impressive.
func _on_cast_fx_test_requested() -> void:
	_cast_fx_mode = &"combined"
	_cast_fx_scale = 1.0
	trigger_cast_psychedelic_fx()

func _spawn_starfall_burst() -> void:
	starfall_particles.clear()
	var bounds := size if size.x > 100.0 else Vector2(800.0, 600.0)
	var count := 32
	for i in range(count):
		var p_color := OUTRUN_PALETTE[i % OUTRUN_PALETTE.size()]
		var angle_rad := deg_to_rad(randf_range(30.0, 55.0))
		var speed := randf_range(550.0, 950.0)
		var vel := Vector2(cos(angle_rad), sin(angle_rad)) * speed
		starfall_particles.append({
			"pos": Vector2(randf_range(-100.0, bounds.x), randf_range(-150.0, bounds.y * 0.5)),
			"vel": vel,
			"len": randf_range(40.0, 90.0),
			"width": randf_range(1.5, 2.5),
			"color": p_color,
			"alpha": randf_range(0.75, 1.0)
		})

func _process_face_animations(delta: float) -> void:
	var needs_redraw := false
	
	# Natural Blinking
	blink_timer -= delta
	if blink_timer <= 0.0:
		if not is_blinking:
			is_blinking = true
			blink_timer = 0.15
		else:
			is_blinking = false
			blink_timer = randf_range(3.0, 6.0)
		needs_redraw = true
		
	# Idle eye glances (looking slightly left or right)
	if current_expression == &"neutral":
		glance_timer -= delta
		if glance_timer <= 0.0:
			if glance_offset == Vector2i.ZERO:
				var dir := -2 if randf() < 0.5 else 2
				glance_offset = Vector2i(dir, 0)
				glance_timer = 1.2
			else:
				glance_offset = Vector2i.ZERO
				glance_timer = randf_range(4.0, 8.0)
			needs_redraw = true
	else:
		if glance_offset != Vector2i.ZERO:
			glance_offset = Vector2i.ZERO
			needs_redraw = true

	# Offline floating Z's animation
	if current_expression == &"offline":
		z_spawn_timer -= delta
		if z_spawn_timer <= 0.0:
			z_spawn_timer = randf_range(1.0, 1.8)
			# Spawn new Z particle above right eye
			var center_c := grid_cols / 2
			var center_r := grid_rows / 2
			z_particles.append({
				"col": float(center_c + 12),
				"row": float(center_r - 6),
				"char": "Z" if randf() < 0.6 else "z",
				"life": 0.0,
				"max_life": 2.8
			})
			
		var i := z_particles.size() - 1
		while i >= 0:
			var p: Dictionary = z_particles[i]
			p["col"] += 1.8 * delta
			p["row"] -= 3.2 * delta
			p["life"] += delta
			if float(p["life"]) >= float(p["max_life"]):
				z_particles.remove_at(i)
			i -= 1
		needs_redraw = true
	else:
		if not z_particles.is_empty():
			z_particles.clear()
			needs_redraw = true
			
	if needs_redraw:
		face_canvas.queue_redraw()

func _init_font() -> void:
	font_3x5["Z"] = [
		"111",
		"001",
		"010",
		"100",
		"111"
	]
	font_3x5["z"] = [
		"000",
		"000",
		"111",
		"010",
		"111"
	]
	font_3x5["!"] = [
		"1",
		"1",
		"1",
		"0",
		"1"
	]
	font_3x5["?"] = [
		"111",
		"001",
		"011",
		"000",
		"010"
	]
	font_3x5["<"] = [
		"001",
		"010",
		"100",
		"010",
		"001"
	]
	font_3x5[">"] = [
		"100",
		"010",
		"001",
		"010",
		"100"
	]

func _init_expression_patterns() -> void:
	patterns[&"neutral_eye"] = [
		"0000000000",
		"0011111100",
		"0111111110",
		"0111111110",
		"0111111110",
		"0111111110",
		"0111111110",
		"0111111110",
		"0011111100",
		"0000000000"
	]
	
	patterns[&"blink_eye"] = [
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0111111110",
		"0111111110",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000"
	]
	
	patterns[&"happy_eye"] = [
		"0000000000",
		"0001111000",
		"0011001100",
		"0110000110",
		"1100000011",
		"1100000011",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000"
	]
	
	patterns[&"combat_left"] = [
		"1111000000",
		"0111110000",
		"0011111100",
		"0001111110",
		"0000111111",
		"0001111110",
		"0011111100",
		"0111110000",
		"1111000000",
		"0000000000"
	]
	
	patterns[&"combat_right"] = [
		"0000001111",
		"0000111110",
		"0011111100",
		"0111111000",
		"1111110000",
		"0111111000",
		"0011111100",
		"0000111110",
		"0000001111",
		"0000000000"
	]
	
	patterns[&"skeptical_left"] = patterns[&"neutral_eye"]
	patterns[&"skeptical_right"] = patterns[&"blink_eye"]
	
	patterns[&"offline_eye"] = [
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0001111000",
		"0001111000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000"
	]
	
	# Mouth Patterns (20 cols x 5 rows)
	patterns[&"neutral_mouth"] = [
		"00000000000000000000",
		"00000000000000000000",
		"00001111111111110000",
		"00001111111111110000",
		"00000000000000000000"
	]
	
	patterns[&"happy_mouth"] = [
		"00000000000000000000",
		"00100000000000000100",
		"00011000000000011000",
		"00000111111111100000",
		"00000000000000000000"
	]
	
	patterns[&"combat_mouth"] = [
		"00000000000000000000",
		"00000111111111100000",
		"00011000000000011000",
		"00100000000000000100",
		"00000000000000000000"
	]
	
	patterns[&"offline_mouth"] = [
		"00000000000000000000",
		"00000000000000000000",
		"00000000111100000000",
		"00000000000000000000",
		"00000000000000000000"
	]
	
	# Dead State Warning Patterns (24 cols x 20 rows)
	patterns[&"dead_triangle"] = [
		"000000000001100000000000",
		"000000000011110000000000",
		"000000000110011000000000",
		"000000001101101100000000",
		"000000011001100110000000",
		"000000110001100011000000",
		"000001100001100001100000",
		"000011000001100000110000",
		"000110000001100000011000",
		"001100000001100000001100",
		"011000000001100000000110",
		"110000000001100000000011",
		"110000000000000000000011",
		"110000000001100000000011",
		"110000000001100000000011",
		"110000000000000000000011",
		"110000000000000000000011",
		"111111111111111111111111",
		"011111111111111111111110",
		"001111111111111111111100"
	]
	
	patterns[&"dead_skull"] = [
		"000000111111111100000000",
		"000011111111111111000000",
		"000111111111111111100000",
		"001111111111111111110000",
		"011111111111111111111000",
		"011110011111111001111000",
		"111100001111110000111100",
		"111100001111110000111100",
		"111100001111110000111100",
		"111110011100111001111100",
		"011111111000011111111000",
		"001111111100111111110000",
		"000011111111111111000000",
		"000001111111111110000000",
		"000001111111111110000000",
		"000001010101010110000000",
		"000001010101010110000000",
		"000001111111111110000000",
		"000000111111111100000000",
		"000000000000000000000000"
	]
	
	# Waking Slit & Half Open Patterns (10x10)
	patterns[&"wake_slit"] = [
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0111111110",
		"0111111110",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000"
	]
	
	patterns[&"wake_half"] = [
		"0000000000",
		"0000000000",
		"0011111100",
		"0111111110",
		"0111111110",
		"0111111110",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000"
	]
	
	# Boot Sequence Spinning Eye Reticles (10x10)
	patterns[&"spinner_0"] = [
		"0000110000",
		"0000110000",
		"0000110000",
		"0001111000",
		"0011001100",
		"0011001100",
		"0001111000",
		"0000110000",
		"0000110000",
		"0000110000"
	]
	
	patterns[&"spinner_1"] = [
		"0000000011",
		"0000000110",
		"0000001100",
		"0001111000",
		"0011001100",
		"0011001100",
		"0001111000",
		"0011000000",
		"0110000000",
		"1100000000"
	]
	
	patterns[&"spinner_2"] = [
		"0000000000",
		"0000000000",
		"0000000000",
		"0001111000",
		"1111001111",
		"1111001111",
		"0001111000",
		"0000000000",
		"0000000000",
		"0000000000"
	]
	
	patterns[&"spinner_3"] = [
		"1100000000",
		"0110000000",
		"0011000000",
		"0001111000",
		"0011001100",
		"0011001100",
		"0001111000",
		"0000001100",
		"0000000110",
		"0000000011"
	]

func _on_expression_changed(expr: StringName) -> void:
	if expr == &"sleeping":
		current_expression = &"offline"
	else:
		current_expression = expr
	if current_expression == &"dead":
		dead_timer = 0.0
	face_canvas.queue_redraw()

func _on_damage_taken(_amount: int, is_critical: bool) -> void:
	glitch_intensity = 1.0 if is_critical else 0.6
	face_canvas.queue_redraw()

func _on_screen_mode_changed(mode: StringName) -> void:
	var is_face := (mode == &"face")
	var is_terminal := (mode == &"terminal")
	var is_hyperpad := (mode == &"hyperpad")
	var is_tactical := (mode == &"tactical" or mode == &"wireframe")
	
	face_canvas.visible = is_face
	# HUD overlay (HP bar, condition badges, concentration beacon) is
	# only relevant on the face screen — hide it on terminal & hyperpad.
	if screen_hud_overlay:
		screen_hud_overlay.visible = is_face
	terminal_container.visible = is_terminal
	if spell_datastore:
		spell_datastore.visible = is_hyperpad
		
	if retro_radar_window:
		if is_tactical:
			var win_w: float = 320.0
			var win_h: float = 240.0
			var corner_pos := Vector2(maxf(20.0, size.x - win_w - 20.0), 20.0)
			var dock_pos := Vector2(maxf(20.0, size.x - 210.0 - 20.0), size.y - 36.0)
			retro_radar_window.open_rect = Rect2(corner_pos, Vector2(win_w, win_h))
			retro_radar_window.dock_rect = Rect2(dock_pos, Vector2(210, 26))
			retro_radar_window.popup_window(0.0, corner_pos)
			if radar_dock_button: radar_dock_button.visible = false
		elif is_hyperpad:
			retro_radar_window.visible = false
			if radar_dock_button: radar_dock_button.visible = false
			
	if retro_target_window:
		if is_hyperpad:
			retro_target_window.visible = false
			if target_dock_button: target_dock_button.visible = false
			
	if is_terminal:
		_scroll_terminal_to_bottom()

func _on_spell_cast_executed(cast_event: Dictionary) -> void:
	# Smart-mapped FX: classify archetype/level then trigger the right animation
	_apply_cast_fx_from_event(cast_event)
	var area_info: Variant = cast_event.get("area")
	var target_str := str(cast_event.get("target", "")).strip_edges()
	var range_str := str(cast_event.get("range", "30ft")).strip_edges()
	
	var has_aoe: bool = (area_info is Dictionary and retro_radar_window != null)
	var has_target: bool = (target_str != "" and retro_target_window != null)
	
	var win_w: float = 320.0
	var win_h: float = 240.0
	
	# Top-Right quadrant for AoE Radar
	var radar_pos := Vector2(maxf(20.0, size.x - win_w - 20.0), 20.0)
	var radar_dock := Vector2(maxf(20.0, size.x - 210.0 - 20.0), size.y - 36.0)
	
	# Bottom-Right quadrant for Target Lock Radar (or Top-Right if no AoE)
	var target_pos := Vector2(maxf(20.0, size.x - win_w - 20.0), maxf(20.0, size.y - win_h - 44.0)) if has_aoe else radar_pos
	var target_dock := Vector2(maxf(20.0, size.x - 430.0 - 20.0), size.y - 36.0)
	
	if has_aoe:
		var shape_str: String = str((area_info as Dictionary).get("shape", "cube"))
		var size_val: int = int((area_info as Dictionary).get("size_ft", 20))
		var orig_str: String = str((area_info as Dictionary).get("origin", "point"))
		retro_radar_window.set_shape(shape_str, size_val, orig_str)
		
		if radar_dock_button:
			radar_dock_button.text = "[#] RADAR: %s %dFT" % [shape_str.to_upper(), size_val]
			radar_dock_button.visible = false
			
		retro_radar_window.open_rect = Rect2(radar_pos, Vector2(win_w, win_h))
		retro_radar_window.dock_rect = Rect2(radar_dock, Vector2(210, 26))
		retro_radar_window.popup_window(4.5, radar_pos)
		
	if has_target:
		retro_target_window.set_target_data(target_str, range_str)
		
		if target_dock_button:
			target_dock_button.text = "[+] ACQUIRE: %s" % range_str.to_upper()
			target_dock_button.visible = false
			
		retro_target_window.open_rect = Rect2(target_pos, Vector2(win_w, win_h))
		retro_target_window.dock_rect = Rect2(target_dock, Vector2(210, 26))
		
		if has_aoe:
			# Stagger the target window slightly for cinematic movie-hacker popup flow
			var tw_stag := create_tween()
			tw_stag.tween_interval(0.18)
			tw_stag.tween_callback(func() -> void:
				if retro_target_window:
					retro_target_window.popup_window(4.5, target_pos)
			)
		else:
			retro_target_window.popup_window(4.5, target_pos)
	
	# Brief matrix eye glitch/flare on casting
	glitch_intensity = maxf(glitch_intensity, 0.45)
	var tw := create_tween()
	tw.tween_property(self, "glitch_intensity", 0.0, 0.6)

func _on_radar_window_minimized() -> void:
	if radar_dock_button:
		radar_dock_button.visible = (StateManager.current_screen_mode == &"face" or StateManager.current_screen_mode == &"terminal")

func _on_radar_window_restored() -> void:
	if radar_dock_button:
		radar_dock_button.visible = false

func _on_radar_dock_pressed() -> void:
	if retro_radar_window:
		retro_radar_window.restore_window()

func _on_target_window_minimized() -> void:
	if target_dock_button:
		target_dock_button.visible = (StateManager.current_screen_mode == &"face" or StateManager.current_screen_mode == &"terminal")

func _on_target_window_restored() -> void:
	if target_dock_button:
		target_dock_button.visible = false

func _on_target_dock_pressed() -> void:
	if retro_target_window:
		retro_target_window.restore_window()

func _on_terminal_mode_changed(enabled: bool) -> void:
	# Defer to screen_mode_changed as the authoritative source.
	# When set_screen_mode("hyperpad") fires, it emits terminal_mode_changed(false)
	# which must NOT snap us back to face — only toggle between face <-> terminal
	# when the StateManager agrees we are in one of those two modes.
	var current_mode: StringName = StateManager.current_screen_mode
	if current_mode == &"hyperpad" or current_mode == &"tactical":
		return
	_on_screen_mode_changed(&"terminal" if enabled else &"face")

func _on_concentration_changed(active: bool, spell_name: String) -> void:
	is_concentrating = active
	conc_spell_name = spell_name
	if not concentration_beacon or not conc_label:
		return
		
	if active:
		concentration_beacon.visible = true
		var name_str := spell_name if spell_name != "" else "ACTIVE"
		conc_label.text = "(( • )) LINK LOCKED // [CONC: %s]" % name_str.to_upper()
		conc_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2, 1.0))
		if conc_led:
			conc_led.color = Color(1.0, 0.35, 0.65, 1.0)
	else:
		if concentration_beacon.visible:
			# Glitch / link severed alert flash
			conc_label.text = "(( X )) SIGNAL LOST // CONCENTRATION SEVERED"
			conc_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.2, 1.0))
			if conc_led:
				conc_led.color = Color(1.0, 0.1, 0.1, 1.0)
			var tw := create_tween()
			tw.tween_interval(1.4)
			tw.tween_callback(func() -> void:
				if not is_concentrating and concentration_beacon:
					concentration_beacon.visible = false
			)
		else:
			concentration_beacon.visible = false

func _init_terminal_history() -> void:
	if not terminal_text:
		return
	var history: Array = StateManager.state.get("display", {}).get("terminal_history", [])
	terminal_text.clear()
	for line in history:
		terminal_text.append_text("[color=#00ff66]> " + str(line) + "[/color]\n")
	_scroll_terminal_to_bottom()

func _on_terminal_log_added(message: String) -> void:
	if terminal_text:
		terminal_text.append_text("[color=#00ff66]> " + message + "[/color]\n")
		_scroll_terminal_to_bottom()

func _on_terminal_cleared() -> void:
	if terminal_text:
		terminal_text.clear()

func _scroll_terminal_to_bottom() -> void:
	await get_tree().process_frame
	if terminal_container:
		terminal_container.scroll_vertical = int(terminal_container.get_v_scroll_bar().max_value)

# --- Screen HUD Overlay (Top-Left HP & Bottom-Right Flags) ---
# These are lightweight label/bar nodes overlaid on the face screen only.
# Logic kept consistent with VitalsPanel: same color thresholds and formatting.

func _refresh_hud_state() -> void:
	var vitals: Dictionary = StateManager.state.get("vitals", {})
	_on_hp_changed(
		int(vitals.get("current_hp", 32)),
		int(vitals.get("max_hp", 32)),
		int(vitals.get("temp_hp", 0))
	)
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	for cond: String in conditions.keys():
		_on_condition_toggled(StringName(cond), type_convert(conditions[cond], TYPE_BOOL))
	_refresh_attuned_badges()

func _on_hp_changed(current: int, max_hp: int, temp_hp: int) -> void:
	if hp_label:
		hp_label.text = "CORE: %d / %d HP" % [current, max_hp]
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = current
		var ratio := float(current) / float(maxi(1, max_hp))
		var bar_color := Color(0.0, 0.95, 0.6, 1.0) # Healthy cyan-green
		if ratio <= 0.0:
			bar_color = Color(0.4, 0.1, 0.1, 1.0)  # Offline
		elif ratio <= 0.25:
			bar_color = Color(1.0, 0.2, 0.2, 1.0)  # Danger red
		elif ratio <= 0.5:
			bar_color = Color(1.0, 0.75, 0.1, 1.0) # Warning amber
		hp_bar.modulate = bar_color
	if temp_hp_label:
		if temp_hp > 0:
			temp_hp_label.text = "[+%d SHIELD]" % temp_hp
			temp_hp_label.visible = true
		else:
			temp_hp_label.visible = false

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	var badge: Label = null
	match cond_name:
		&"mage_armor":    badge = badge_mage_armor
		&"concentrating": badge = badge_concentration
		&"overclocked":   badge = badge_overclocked
		&"glitched":      badge = badge_glitched
		&"stunned":       badge = badge_stunned
	if badge:
		if active:
			badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2, 1.0))
			badge.modulate.a = 1.0
		else:
			badge.add_theme_color_override("font_color", Color(0.3, 0.35, 0.4, 0.4))
			badge.modulate.a = 0.35

func _refresh_attuned_badges() -> void:
	if not bottom_left_attuned:
		return
	for child in bottom_left_attuned.get_children():
		child.queue_free()
	for item_var in StateManager.get_attuned_items():
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var
		var is_attuned: bool = bool(item.get("attuned", false))
		var short_lbl: String = str(item.get("short_label", item.get("name", "[ITEM]")))
		var item_id: String = str(item.get("id", ""))
		var lbl := Label.new()
		lbl.text = short_lbl
		lbl.tooltip_text = "%s: %s" % [str(item.get("name", "Item")), str(item.get("summary", ""))]
		lbl.add_theme_font_size_override("font_size", 13)
		if is_attuned:
			var active_col := Color(0.0, 0.95, 1.0, 1.0) if item_id == "arcane_grimoire" else Color(1.0, 0.78, 0.2, 1.0)
			lbl.add_theme_color_override("font_color", active_col)
			lbl.modulate.a = 1.0
		else:
			lbl.add_theme_color_override("font_color", Color(0.3, 0.35, 0.4, 0.4))
			lbl.modulate.a = 0.35
		bottom_left_attuned.add_child(lbl)


# --- Unified Full-Screen Dot Matrix Buffer Methods ---

func set_pixel(c: int, r: int, lit: bool = true) -> void:
	if c >= 0 and c < grid_cols and r >= 0 and r < grid_rows:
		matrix_buffer[r * grid_cols + c] = 1 if lit else 0

func stamp_pattern(pattern: Array, start_c: int, start_r: int) -> void:
	for r: int in range(pattern.size()):
		var row_str: String = pattern[r]
		for c: int in range(row_str.length()):
			if row_str[c] == "1":
				set_pixel(start_c + c, start_r + r, true)

func stamp_char(char_key: String, start_c: int, start_r: int) -> void:
	if font_3x5.has(char_key):
		stamp_pattern(font_3x5[char_key], start_c, start_r)

func stamp_text(text: String, start_c: int, start_r: int, letter_spacing: int = 1) -> void:
	var cur_c := start_c
	for i in range(text.length()):
		var ch := text[i]
		if font_3x5.has(ch):
			var pat: Array = font_3x5[ch]
			var char_w := 3
			if not pat.is_empty():
				char_w = pat[0].length()
			stamp_pattern(pat, cur_c, start_r)
			cur_c += char_w + letter_spacing
		elif ch == " ":
			cur_c += 3

# --- Unified Matrix Drawing ---

func draw_unified_matrix(canvas: Control) -> void:
	var canvas_size: Vector2 = canvas.size
	if canvas_size.x < 100.0 or canvas_size.y < 100.0:
		return
		
	# Stage 1 of Boot Sequence: Draw Company Logo
	if is_booting and boot_timer < 1.6:
		_draw_company_logo(canvas, canvas_size)
		return
		
	# Calculate full-screen matrix dimensions
	grid_cols = maxi(10, int((canvas_size.x - 24.0) / dot_spacing))
	grid_rows = maxi(10, int((canvas_size.y - 24.0) / dot_spacing))
	var start_x: float = (canvas_size.x - float(grid_cols - 1) * dot_spacing) * 0.5
	var start_y: float = (canvas_size.y - float(grid_rows - 1) * dot_spacing) * 0.5
	
	# Prepare buffer
	var total_pixels := grid_cols * grid_rows
	if matrix_buffer.size() != total_pixels:
		matrix_buffer.resize(total_pixels)
	matrix_buffer.fill(0)
	
	# Determine palette
	var is_dead := (current_expression == &"dead")
	var active_color := primary_color
	if is_dead:
		active_color = Color(1.0, 0.15, 0.15, 1.0)
	elif current_expression == &"combat":
		active_color = combat_color
	elif current_expression == &"offline":
		active_color = offline_color
	elif glitch_intensity > 0.0 or current_expression == &"glitch":
		active_color = glitch_color
		
	# Choose expression patterns
	var left_pat: Array = patterns.get(&"neutral_eye", [])
	var right_pat: Array = patterns.get(&"neutral_eye", [])
	var mouth_pat: Array = patterns.get(&"neutral_mouth", [])
	
	if is_booting:
		if boot_timer < 4.2:
			var spin_phase := int(boot_timer * 12.0) % 4
			left_pat = patterns["spinner_%d" % spin_phase]
			right_pat = patterns["spinner_%d" % spin_phase]
			mouth_pat = patterns[&"wake_slit"]
		elif boot_timer < 4.45:
			left_pat = patterns[&"blink_eye"]
			right_pat = patterns[&"blink_eye"]
			mouth_pat = patterns[&"neutral_mouth"]
		else:
			left_pat = patterns[&"neutral_eye"]
			right_pat = patterns[&"neutral_eye"]
			mouth_pat = patterns[&"neutral_mouth"]
	elif is_blinking:
		left_pat = patterns[&"blink_eye"]
		right_pat = patterns[&"blink_eye"]
	else:
		match current_expression:
			&"happy":
				left_pat = patterns[&"happy_eye"]
				right_pat = patterns[&"happy_eye"]
				mouth_pat = patterns[&"happy_mouth"]
			&"skeptical":
				left_pat = patterns[&"skeptical_left"]
				right_pat = patterns[&"skeptical_right"]
				mouth_pat = patterns[&"neutral_mouth"]
			&"combat":
				left_pat = patterns[&"combat_left"]
				right_pat = patterns[&"combat_right"]
				mouth_pat = patterns[&"combat_mouth"]
			&"offline":
				left_pat = patterns[&"offline_eye"]
				right_pat = patterns[&"offline_eye"]
				mouth_pat = patterns[&"offline_mouth"]
			&"glitch":
				mouth_pat = patterns[&"combat_mouth"]

	# Position face on the unified grid
	var center_c := (grid_cols / 2) + face_offset.x
	var center_r := (grid_rows / 2) + face_offset.y
	
	var left_eye_c := center_c - 14 + glance_offset.x
	var left_eye_r := center_r - 8 + glance_offset.y
	var right_eye_c := center_c + 4 + glance_offset.x
	var right_eye_r := center_r - 8 + glance_offset.y
	var mouth_c := center_c - 10
	var mouth_r := center_r + 6
	
	# Stamp Dead State Warning Graphic OR Normal Face
	if is_dead:
		var dead_phase := int(dead_timer / 0.85) % 2
		if dead_phase == 0:
			stamp_pattern(patterns[&"dead_triangle"], center_c - 12, center_r - 10)
		else:
			stamp_pattern(patterns[&"dead_skull"], center_c - 12, center_r - 10)
	else:
		# Stamp Eyes & Mouth onto the unified matrix
		stamp_pattern(left_pat, left_eye_c, left_eye_r)
		stamp_pattern(right_pat, right_eye_c, right_eye_r)
		stamp_pattern(mouth_pat, mouth_c, mouth_r)
	
	# Stamp additional context features
	if current_expression == &"offline" and not is_booting:
		for p: Dictionary in z_particles:
			stamp_char(String(p["char"]), int(p["col"]), int(p["row"]))
	elif current_expression == &"combat":
		stamp_text("<<<", 4, center_r - 2)
		stamp_text(">>>", grid_cols - 10, center_r - 2)
		
	# Apply glitch bit-flips across whole matrix when active
	var is_glitching := (glitch_intensity > 0.0) or (current_expression == &"glitch")
	if is_glitching:
		var glitch_chance := 0.04 + (glitch_intensity * 0.12)
		for idx in range(total_pixels):
			if randf() < glitch_chance:
				matrix_buffer[idx] = 1 if matrix_buffer[idx] == 0 else 0
				
	# Single-pass render of the entire physical matrix
	for r: int in range(grid_rows):
		var row_offset := r * grid_cols
		var py := start_y + float(r) * dot_spacing
		for c: int in range(grid_cols):
			var px := start_x + float(c) * dot_spacing
			var pos := Vector2(px, py)
			
			if matrix_buffer[row_offset + c] == 1:
				var dot_col := active_color
				# Rainbow matrix ripple: only for combined or mandalas mode
				# (starfall-only keeps normal phosphor colour — the streaks carry the colour)
				if cast_fx_intensity > 0.001 and (_cast_fx_mode == &"combined" or _cast_fx_mode == &"mandalas"):
					var hue := fmod(float(c) * 0.035 + float(r) * 0.02 + cast_anim_timer * 2.8, 1.0)
					var rainbow_c := Color.from_hsv(hue, 0.9, 1.0)
					dot_col = active_color.lerp(rainbow_c, cast_fx_intensity)
					
				# Outer phosphor glow
				canvas.draw_circle(pos, dot_radius * 1.5, Color(dot_col.r, dot_col.g, dot_col.b, 0.25))
				# Core bright LED dot
				canvas.draw_circle(pos, dot_radius, dot_col)
			elif not is_dead and not is_booting:
				# Unlit dot (suppressed during dead state and boot for pure high-contrast black)
				canvas.draw_circle(pos, dot_radius * 0.6, unlit_color)
				
	# Eye Mandalas / Arcane Halos during spell cast (Option C)
	var _show_mandalas: bool = (_cast_fx_mode == &"combined" or _cast_fx_mode == &"mandalas")
	if cast_fx_intensity > 0.001 and not is_dead and not is_booting and _show_mandalas:
		var left_eye_center := Vector2(start_x + float(left_eye_c + 5) * dot_spacing, start_y + float(left_eye_r + 5) * dot_spacing)
		var right_eye_center := Vector2(start_x + float(right_eye_c + 5) * dot_spacing, start_y + float(right_eye_r + 5) * dot_spacing)
		
		for ring_idx in range(3):
			var ring_prog := fmod(cast_anim_timer * 2.2 + float(ring_idx) * 0.33, 1.0)
			var ring_r := 10.0 + ring_prog * 50.0
			var ring_alpha := (1.0 - ring_prog) * cast_fx_intensity * 0.85
			var ring_col := OUTRUN_PALETTE[ring_idx % OUTRUN_PALETTE.size()]
			ring_col.a = ring_alpha
			canvas.draw_arc(left_eye_center, ring_r, 0.0, TAU, 32, ring_col, 1.8)
			canvas.draw_arc(right_eye_center, ring_r, 0.0, TAU, 32, ring_col, 1.8)
			
	# Neon Starfall Streaks across full screen (Option A)
	var _show_starfall: bool = (_cast_fx_mode == &"combined" or _cast_fx_mode == &"starfall")
	if cast_fx_intensity > 0.001 and not is_booting and _show_starfall:
		var star_fade := clampf(cast_fx_intensity, 0.0, 1.0)
		for p: Dictionary in starfall_particles:
			var p_pos: Vector2 = p["pos"]
			var p_vel: Vector2 = p["vel"]
			var p_dir := p_vel.normalized()
			var p_len: float = p["len"]
			var p_col: Color = p["color"]
			p_col.a = float(p["alpha"]) * star_fade
			
			var tail_pos := p_pos - p_dir * p_len
			canvas.draw_line(p_pos, tail_pos, p_col, float(p["width"]))
			canvas.draw_circle(p_pos, 2.0, Color(1.0, 1.0, 1.0, star_fade))

func _draw_company_logo(canvas: Control, canvas_size: Vector2) -> void:
	var center := canvas_size * 0.5
	var logo_col := Color(0.2, 0.92, 1.0, 0.95) # Bright electric cyan phosphor
	
	# Horizontal power-on CRT beam expansion (0.0s to 0.22s)
	if boot_timer < 0.22:
		var beam_prog := boot_timer / 0.22
		var beam_h := maxf(2.0, beam_prog * canvas_size.y)
		canvas.draw_rect(Rect2(0, (canvas_size.y - beam_h) * 0.5, canvas_size.x, beam_h), Color(0.015, 0.035, 0.04, 1.0))
		canvas.draw_line(Vector2(0, center.y), Vector2(canvas_size.x, center.y), Color(1.0, 1.0, 1.0, 1.0 - beam_prog), 2.5)
		return
		
	# Dark scope background
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas_size), Color(0.012, 0.032, 0.038, 1.0))
	
	# 1. Outer Enclosing Circle
	var logo_center := center + Vector2(0, -28)
	canvas.draw_arc(logo_center, 86.0, 0.0, TAU, 64, logo_col, 2.5)
	canvas.draw_arc(logo_center, 94.0, 0.0, TAU, 64, Color(logo_col.r, logo_col.g, logo_col.b, 0.35), 1.0)
	
	# 2. Three Triforce-Arranged Inner Circles
	var sub_r: float = 27.0
	var c_top := logo_center + Vector2(0, -38)
	var c_bl := logo_center + Vector2(-33, 20)
	var c_br := logo_center + Vector2(33, 20)
	
	canvas.draw_arc(c_top, sub_r, 0.0, TAU, 48, logo_col, 2.0)
	canvas.draw_arc(c_bl, sub_r, 0.0, TAU, 48, logo_col, 2.0)
	canvas.draw_arc(c_br, sub_r, 0.0, TAU, 48, logo_col, 2.0)
	
	# Connectors & center diode
	canvas.draw_line(c_top, c_bl, Color(logo_col.r, logo_col.g, logo_col.b, 0.4), 1.0)
	canvas.draw_line(c_top, c_br, Color(logo_col.r, logo_col.g, logo_col.b, 0.4), 1.0)
	canvas.draw_line(c_bl, c_br, Color(logo_col.r, logo_col.g, logo_col.b, 0.4), 1.0)
	canvas.draw_circle(logo_center + Vector2(0, -2), 3.5, logo_col)
	
	# 3. Retro Corporate BIOS Typography
	var font := load("res://fonts/Ac437_IBM_Conv.ttf") as Font
	if font:
		canvas.draw_string(font, logo_center + Vector2(0, 114), "ANITRON DYNAMICS", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, logo_col)
		canvas.draw_string(font, logo_center + Vector2(0, 132), "GRIDRUNNER NEURAL BIOS v4.7.1", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(logo_col.r, logo_col.g, logo_col.b, 0.75))
		canvas.draw_string(font, logo_center + Vector2(0, 148), "COPYRIGHT (C) 1984 ANITRON ALL RIGHTS RESERVED", HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(logo_col.r, logo_col.g, logo_col.b, 0.45))
