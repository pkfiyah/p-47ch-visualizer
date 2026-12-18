class_name CrtFace
extends Control

## Visual Settings
@export var dot_radius: float = 5.4
@export var dot_spacing: float = 21.0
@export var primary_color: Color = Color(0.0, 0.95, 1.0, 1.0) # Cyber Cyan
@export var unlit_color: Color = Color(0.04, 0.08, 0.11, 0.35)
@export var combat_color: Color = Color(1.0, 0.58, 0.12, 1.0) # Battle-ready Orange-Amber
@export var glitch_color: Color = Color(1.0, 0.85, 0.2, 1.0)
@export var offline_color: Color = Color(0.3, 0.35, 0.4, 0.4)

# Unified Dot Matrix Engine
var grid_cols: int = 0
var grid_rows: int = 0
var dot_buffer: DotMatrixBuffer = DotMatrixBuffer.new()
var animator: DotMatrixAnimator = DotMatrixAnimator.new()

@onready var terminal_container: ScrollContainer = $TerminalContainer
@onready var terminal_text: RichTextLabel = $TerminalContainer/TerminalText
@onready var dark_recess: ColorRect = $DarkRecess
@onready var face_canvas: Control = $FaceCanvas
@onready var screen_hud_overlay: VitalsPanel = $ScreenHudOverlay
@onready var crt_shader_overlay: ColorRect = $CrtShaderOverlay
@onready var spell_datastore: Control = %SpellDatastore
@onready var retro_radar_window: RetroWindowFrame = %RetroRadarWindow
@onready var radar_dock_button: Button = %RadarDockButton
@onready var retro_target_window: RetroWindowFrame = %RetroTargetWindow
@onready var target_dock_button: Button = %TargetDockButton

const IDLE_RECESS_COLOR: Color = Color(0.03, 0.04, 0.05, 1.0)
const COMBAT_RECESS_COLOR: Color = Color(0.06, 0.035, 0.015, 1.0)

var _recess_tween: Tween = null

# Boot Sequence Timing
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

func _ready() -> void:
	if face_canvas:
		face_canvas.draw.connect(func() -> void: draw_unified_matrix(face_canvas))
	
	if not Engine.is_editor_hint():
		StateManager.expression_changed.connect(_on_expression_changed)
		StateManager.boot_sequence_started.connect(_on_boot_sequence_started)
		StateManager.terminal_log_added.connect(_on_terminal_log_added)
		StateManager.terminal_cleared.connect(_on_terminal_cleared)
		StateManager.screen_mode_changed.connect(_on_screen_mode_changed)
		StateManager.concentration_changed.connect(_on_concentration_changed)
		StateManager.damage_taken.connect(_on_damage_taken)
		StateManager.healed.connect(_on_healed)
		StateManager.spell_cast_executed.connect(_on_spell_cast_executed)
		StateManager.cast_fx_requested.connect(_on_cast_fx_test_requested)
		StateManager.voice_level_changed.connect(set_voice_level)
		StateManager.grid_spike_started.connect(_on_grid_spike_started)
		StateManager.grid_spike_resolved.connect(_on_grid_spike_resolved)
		StateManager.grid_spike_cancelled.connect(_on_grid_spike_cancelled)
		StateManager.combat_mode_changed.connect(_on_combat_mode_changed)
		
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
		
		var display_info: Dictionary = StateManager.state.get("display", {})
		_on_expression_changed(StringName(display_info.get("expression", "neutral")))
		_on_screen_mode_changed(StateManager.current_screen_mode)
		
		var conds: Dictionary = StateManager.state.get("conditions", {})
		_on_concentration_changed(bool(conds.get("concentrating", false)), StateManager.active_concentration_spell)
		_apply_combat_recess_color(StateManager.in_combat, false)
		
		_init_terminal_history()

func set_voice_level(level: float) -> void:
	var prev: float = animator.voice_level
	animator.set_voice_level(level)
	if face_canvas and ((prev > 0.05 and level <= 0.05) or (prev <= 0.05 and level > 0.05)):
		face_canvas.queue_redraw()

func set_ambient_enabled(enabled: bool) -> void:
	animator.ambient_enabled = enabled
	if face_canvas:
		face_canvas.queue_redraw()

func _process(delta: float) -> void:
	var active_glitch: float = animator.glitch_intensity
	if animator.current_expression == &"glitch":
		active_glitch = maxf(active_glitch, 0.45)
		
	if crt_shader_overlay and crt_shader_overlay.material is ShaderMaterial:
		var sm := crt_shader_overlay.material as ShaderMaterial
		sm.set_shader_parameter("glitch_intensity", active_glitch)
		sm.set_shader_parameter("cast_fx_intensity", animator.cast_fx_intensity)
		
	if animator.is_booting:
		_process_boot_sequence(delta)
		animator.step(delta, grid_cols, grid_rows)
	elif not terminal_container.visible or animator.cast_fx_intensity > 0.0:
		if animator.step(delta, grid_cols, grid_rows):
			face_canvas.queue_redraw()

func _on_boot_sequence_started() -> void:
	animator.is_booting = true
	animator.boot_timer = 0.0
	animator.glitch_intensity = 0.65
	_boot_lines_added = 0
	if terminal_container: terminal_container.visible = false
	face_canvas.visible = true
	face_canvas.queue_redraw()

func _process_boot_sequence(delta: float) -> void:
	animator.boot_timer += delta
	var bt: float = animator.boot_timer
	
	if bt < 1.6:
		if terminal_container: terminal_container.visible = false
		if screen_hud_overlay: screen_hud_overlay.visible = false
		face_canvas.visible = true
		face_canvas.queue_redraw()
		return
		
	if bt < 4.2:
		var cut_time: float = bt - 1.6
		var cut_phase: int = int(cut_time / 0.35)
		var show_terminal: bool = (cut_phase % 2 == 1)
		
		var target_lines: int = mini(BOOT_LOGS.size(), int((cut_time / 2.6) * float(BOOT_LOGS.size())) + 1)
		while _boot_lines_added < target_lines:
			StateManager.add_terminal_log(BOOT_LOGS[_boot_lines_added])
			_boot_lines_added += 1
			
		if terminal_container: terminal_container.visible = show_terminal
		face_canvas.visible = not show_terminal
		if not show_terminal:
			face_canvas.queue_redraw()
		return
		
	if bt < BOOT_DURATION:
		if terminal_container: terminal_container.visible = false
		face_canvas.visible = true
		face_canvas.queue_redraw()
		return
		
	animator.is_booting = false
	animator.current_expression = &"neutral"
	if terminal_container: terminal_container.visible = false
	if screen_hud_overlay: screen_hud_overlay.visible = true
	face_canvas.visible = true
	StateManager.add_terminal_log(">> SYSTEM INITIALIZATION COMPLETE. ONLINE.")
	face_canvas.queue_redraw()

func _on_expression_changed(expr: StringName) -> void:
	animator.current_expression = &"offline" if expr == &"sleeping" else expr
	if animator.current_expression == &"dead":
		animator.dead_timer = 0.0
	face_canvas.queue_redraw()

func _on_damage_taken(_amount: int, is_critical: bool) -> void:
	animator.trigger_damage_pulse(is_critical)
	face_canvas.queue_redraw()

func _on_healed(_amount: int) -> void:
	animator.trigger_heal_pulse()
	face_canvas.queue_redraw()

func _on_cast_fx_test_requested() -> void:
	var msg: String = animator.trigger_test_cast_fx(grid_cols, grid_rows)
	StateManager.add_terminal_log(msg)
	face_canvas.queue_redraw()

func _on_grid_spike_started() -> void:
	animator.start_grid_spike()
	face_canvas.queue_redraw()

func _on_grid_spike_resolved(success: bool) -> void:
	animator.resolve_grid_spike(success)
	face_canvas.queue_redraw()

func _on_grid_spike_cancelled() -> void:
	animator.cancel_grid_spike()
	face_canvas.queue_redraw()

func _on_combat_mode_changed(active: bool) -> void:
	animator.trigger_combat_transition(active)
	_apply_combat_recess_color(active, true)
	if face_canvas:
		face_canvas.queue_redraw()

func _apply_combat_recess_color(active: bool, animate: bool) -> void:
	if not dark_recess:
		return
	var target_col: Color = COMBAT_RECESS_COLOR if active else IDLE_RECESS_COLOR
	if _recess_tween and _recess_tween.is_valid():
		_recess_tween.kill()
	if not animate:
		dark_recess.color = target_col
		return
	_recess_tween = create_tween()
	_recess_tween.tween_property(dark_recess, "color", target_col, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_screen_mode_changed(mode: StringName) -> void:
	var is_face := (mode == &"face")
	var is_terminal := (mode == &"terminal")
	var is_hyperpad := (mode == &"hyperpad")
	var is_tactical := (mode == &"tactical" or mode == &"wireframe")
	
	face_canvas.visible = is_face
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
			
	if retro_target_window and is_hyperpad:
		retro_target_window.visible = false
		if target_dock_button: target_dock_button.visible = false
			
	if is_terminal:
		_scroll_terminal_to_bottom()

func _on_spell_cast_executed(cast_event: Dictionary) -> void:
	if not bool(cast_event.get("is_test_fx", false)):
		var msg: String = animator.trigger_cast_fx_from_event(cast_event, grid_cols, grid_rows)
		StateManager.add_terminal_log(msg)
		face_canvas.queue_redraw()

	var area_info: Variant = cast_event.get("area")
	var target_str := str(cast_event.get("target", "")).strip_edges()
	var range_str := str(cast_event.get("range", "30ft")).strip_edges()
	
	var has_aoe: bool = (area_info is Dictionary and retro_radar_window != null)
	var has_target: bool = (target_str != "" and retro_target_window != null)
	
	var win_w: float = 320.0
	var win_h: float = 240.0
	var radar_pos := Vector2(maxf(20.0, size.x - win_w - 20.0), 20.0)
	var radar_dock := Vector2(maxf(20.0, size.x - 210.0 - 20.0), size.y - 36.0)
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
			var tw_stag := create_tween()
			tw_stag.tween_interval(0.18)
			tw_stag.tween_callback(func() -> void:
				if retro_target_window:
					retro_target_window.popup_window(4.5, target_pos)
			)
		else:
			retro_target_window.popup_window(4.5, target_pos)

func _on_radar_window_minimized() -> void:
	if radar_dock_button:
		radar_dock_button.visible = (StateManager.current_screen_mode == &"face" or StateManager.current_screen_mode == &"terminal")

func _on_radar_window_restored() -> void:
	if radar_dock_button: radar_dock_button.visible = false

func _on_radar_dock_pressed() -> void:
	if retro_radar_window: retro_radar_window.restore_window()

func _on_target_window_minimized() -> void:
	if target_dock_button:
		target_dock_button.visible = (StateManager.current_screen_mode == &"face" or StateManager.current_screen_mode == &"terminal")

func _on_target_window_restored() -> void:
	if target_dock_button: target_dock_button.visible = false

func _on_target_dock_pressed() -> void:
	if retro_target_window: retro_target_window.restore_window()

func _on_concentration_changed(active: bool, _spell_name: String) -> void:
	animator.is_concentrating = active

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

func draw_unified_matrix(canvas: Control) -> void:
	var canvas_size: Vector2 = canvas.size
	if canvas_size.x < 100.0 or canvas_size.y < 100.0:
		return
	if animator.is_booting and animator.boot_timer < 1.6:
		animator.draw_company_logo(canvas, canvas_size)
		return
		
	grid_cols = maxi(10, int((canvas_size.x - 24.0) / dot_spacing))
	grid_rows = maxi(10, int((canvas_size.y - 24.0) / dot_spacing))
	var start_x: float = (canvas_size.x - float(grid_cols - 1) * dot_spacing) * 0.5
	var start_y: float = (canvas_size.y - float(grid_rows - 1) * dot_spacing) * 0.5
	
	dot_buffer.resize_and_clear(grid_cols, grid_rows)
	animator.compose(dot_buffer, primary_color, combat_color, glitch_color, offline_color)
	dot_buffer.render_to_canvas(
		canvas,
		start_x,
		start_y,
		dot_radius,
		dot_spacing,
		unlit_color,
		(animator.current_expression == &"dead") or animator.is_booting
	)
