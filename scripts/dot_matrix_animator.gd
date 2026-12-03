class_name DotMatrixAnimator
extends RefCounted

## 4-Layer Dot Matrix Animation Engine for P-47CH.
## Layer 1: Base Face Expressions + Per-Expression Idles + Voice-Reactive Mouth Hook
## Layer 2: Passive Ambient Layer (Binary 1/0 Rain, Twinkle Stars, Concentration Pulse)
## Layer 3: Active Spell FX (6 Earthbound/PSI Patterns) + Damage/Heal Matrix Pulses
## Layer 4: Matrix Glitch Pass

const OUTRUN_PALETTE: Array[Color] = [
	Color(1.0, 0.05, 0.55, 1.0), # Hot Pink / Magenta (#FF007F)
	Color(0.62, 0.12, 1.0, 1.0), # Electric Violet (#9D00FF)
	Color(0.0, 0.94, 1.0, 1.0),  # Bright Neon Cyan (#00F0FF)
	Color(1.0, 0.88, 0.1, 1.0)   # Laser Yellow (#FFE600)
]

const MATRIX_FX_MODES: Array[StringName] = [
	&"starstorm",
	&"diamond_burst",
	&"eye_ripple",
	&"plasma_ribbons",
	&"kaleidoscope",
	&"scan_cascade"
]

const CAST_ANIM_DURATION: float = 1.65
const EVENT_PULSE_DURATION: float = 0.65
const GRID_SPIKE_SUCCESS_DURATION: float = 2.8
const GRID_SPIKE_FAIL_DURATION: float = 3.2

var patterns: Dictionary = {}
var font_3x5: Dictionary = {}

# Expression & Idle State
var current_expression: StringName = &"neutral"
var is_blinking: bool = false
var blink_timer: float = 3.0
var glitch_intensity: float = 0.0

var face_offset: Vector2i = Vector2i.ZERO
var glance_offset: Vector2i = Vector2i.ZERO
var glance_timer: float = 4.0

var idle_clock: float = 0.0
var is_winking: bool = false
var wink_timer: float = 5.5
var wink_side: int = 0
var skeptical_flipped: bool = false
var skeptical_timer: float = 4.5

# Offline Z Particles
var z_particles: Array[Dictionary] = []
var z_spawn_timer: float = 0.0

# Dead & Boot State
var dead_timer: float = 0.0
var is_booting: bool = false
var boot_timer: float = 0.0

# Passive Ambient Layer (Phase 3)
var ambient_enabled: bool = true
var is_concentrating: bool = false
var _ambient_time: float = 0.0
var _binary_drops: Array[Dictionary] = []
var _twinkles: Array[Dictionary] = []
var _ambient_initialized: bool = false

# Voice / Mic Mouth Hook (Phase 4)
var voice_level: float = 0.0

# Active Spell & Event FX (Layer 3)
var cast_fx_intensity: float = 0.0
var cast_anim_timer: float = 99.0
var _cast_fx_mode: StringName = &"starstorm"
var _cast_fx_secondary: StringName = &""
var _cast_fx_scale: float = 1.0
var _test_fx_cycle_idx: int = 0
var matrix_stars: Array[Dictionary] = []

var damage_pulse_intensity: float = 0.0
var damage_pulse_timer: float = 99.0
var heal_pulse_intensity: float = 0.0
var heal_pulse_timer: float = 99.0

# Grid Spiking (Hacking) State
var is_grid_spiking: bool = false
var grid_spike_timer: float = 0.0
var grid_spike_result: int = 0 # 0 = none, 1 = success, -1 = fail
var grid_spike_result_timer: float = 0.0
var _tear_particles: Array[Dictionary] = []
var _tear_spawn_timer: float = 0.0

func _init() -> void:
	_init_font()
	_init_expression_patterns()

func set_voice_level(level: float) -> void:
	voice_level = clampf(level, 0.0, 1.0)

func step(delta: float, grid_cols: int, grid_rows: int) -> bool:
	var needs_redraw: bool = false
	idle_clock += delta
	_ambient_time += delta
	
	if glitch_intensity > 0.0:
		glitch_intensity = maxf(0.0, glitch_intensity - delta * 1.5)
		needs_redraw = true
		
	if cast_anim_timer < CAST_ANIM_DURATION:
		cast_anim_timer = minf(cast_anim_timer + delta, CAST_ANIM_DURATION)
		var remaining: float = maxf(0.0, 1.0 - (cast_anim_timer / CAST_ANIM_DURATION))
		cast_fx_intensity = _cast_fx_scale * pow(remaining, 1.6)
		var cols_bound: float = float(maxi(grid_cols, 40))
		var rows_bound: float = float(maxi(grid_rows, 28))
		for s: Dictionary in matrix_stars:
			s["c"] = float(s["c"]) + float(s["vc"]) * delta
			s["r"] = float(s["r"]) + float(s["vr"]) * delta
			if float(s["c"]) > cols_bound + 4.0 or float(s["r"]) > rows_bound + 4.0:
				s["c"] = randf_range(-6.0, cols_bound * 0.7)
				s["r"] = randf_range(-6.0, 2.0)
		needs_redraw = true
	else:
		cast_fx_intensity = 0.0
		
	if damage_pulse_timer < EVENT_PULSE_DURATION:
		damage_pulse_timer += delta
		damage_pulse_intensity = maxf(0.0, 1.0 - (damage_pulse_timer / EVENT_PULSE_DURATION))
		needs_redraw = true
	else:
		damage_pulse_intensity = 0.0
		
	if heal_pulse_timer < EVENT_PULSE_DURATION:
		heal_pulse_timer += delta
		heal_pulse_intensity = maxf(0.0, 1.0 - (heal_pulse_timer / EVENT_PULSE_DURATION))
		needs_redraw = true
	else:
		heal_pulse_intensity = 0.0

	if is_grid_spiking:
		grid_spike_timer += delta
		needs_redraw = true
	elif grid_spike_result != 0:
		grid_spike_result_timer += delta
		var dur: float = GRID_SPIKE_SUCCESS_DURATION if grid_spike_result == 1 else GRID_SPIKE_FAIL_DURATION
		if grid_spike_result == -1:
			_step_tear_particles(delta, grid_cols, grid_rows)
		if grid_spike_result_timer >= dur:
			grid_spike_result = 0
			grid_spike_result_timer = 0.0
			_tear_particles.clear()
		needs_redraw = true
		
	if current_expression == &"dead" and not is_booting:
		var old_p: int = int(dead_timer / 0.85) % 2
		dead_timer += delta
		var new_p: int = int(dead_timer / 0.85) % 2
		if old_p != new_p:
			glitch_intensity = maxf(glitch_intensity, 0.4)
		return true
		
	if is_booting:
		return true
		
	# Natural blinking
	blink_timer -= delta
	if blink_timer <= 0.0:
		if not is_blinking:
			is_blinking = true
			blink_timer = 0.14
		else:
			is_blinking = false
			blink_timer = randf_range(2.8, 5.8)
		needs_redraw = true
		
	# Per-expression idle behaviors
	if current_expression == &"neutral" or current_expression == &"skeptical":
		glance_timer -= delta
		if glance_timer <= 0.0:
			if glance_offset == Vector2i.ZERO:
				var dir: int = -2 if randf() < 0.5 else 2
				glance_offset = Vector2i(dir, 0)
				glance_timer = 1.2
			else:
				glance_offset = Vector2i.ZERO
				glance_timer = randf_range(3.5, 7.5)
			needs_redraw = true
	else:
		if glance_offset != Vector2i.ZERO:
			glance_offset = Vector2i.ZERO
			needs_redraw = true
			
	if current_expression == &"happy":
		# Gentle cheerful bounce + occasional wink
		var bounce_y: int = -1 if int(idle_clock * 2.4) % 4 == 0 else 0
		if face_offset.y != bounce_y:
			face_offset.y = bounce_y
			needs_redraw = true
		wink_timer -= delta
		if wink_timer <= 0.0:
			if not is_winking:
				is_winking = true
				wink_side = randi() % 2
				wink_timer = 0.35
			else:
				is_winking = false
				wink_timer = randf_range(4.0, 8.0)
			needs_redraw = true
	else:
		if face_offset.y != 0:
			face_offset.y = 0
			needs_redraw = true
		is_winking = false
		
	if current_expression == &"skeptical":
		skeptical_timer -= delta
		if skeptical_timer <= 0.0:
			skeptical_flipped = not skeptical_flipped
			skeptical_timer = randf_range(3.5, 6.5)
			needs_redraw = true
	elif current_expression == &"combat":
		# Keep redrawing smoothly for pulsing targeting chevrons
		needs_redraw = true
		
	if current_expression == &"offline":
		z_spawn_timer -= delta
		if z_spawn_timer <= 0.0:
			z_spawn_timer = randf_range(1.0, 1.8)
			var center_c: int = grid_cols / 2
			var center_r: int = grid_rows / 2
			z_particles.append({
				"col": float(center_c + 12),
				"row": float(center_r - 6),
				"char": "Z" if randf() < 0.6 else "z",
				"life": 0.0,
				"max_life": 2.8
			})
		var i: int = z_particles.size() - 1
		while i >= 0:
			var p: Dictionary = z_particles[i]
			p["col"] = float(p["col"]) + 1.8 * delta
			p["row"] = float(p["row"]) - 3.2 * delta
			p["life"] = float(p["life"]) + delta
			if float(p["life"]) >= float(p["max_life"]):
				z_particles.remove_at(i)
			i -= 1
		needs_redraw = true
	elif not z_particles.is_empty():
		z_particles.clear()
		needs_redraw = true
		
	# Step Passive Ambient Layer (falling 1/0 bits & twinkle stars)
	if ambient_enabled and current_expression != &"dead":
		_step_ambient(delta, grid_cols, grid_rows)
		needs_redraw = true
		
	if voice_level > 0.05:
		needs_redraw = true
		
	return needs_redraw

func _step_ambient(delta: float, grid_cols: int, grid_rows: int) -> void:
	if grid_cols < 12 or grid_rows < 12:
		return
	if not _ambient_initialized:
		_ambient_initialized = true
		_binary_drops.clear()
		for i in range(6):
			_binary_drops.append({
				"c": _pick_peripheral_col(grid_cols),
				"r": randf_range(0.0, float(grid_rows)),
				"speed": randf_range(4.5, 8.0),
				"bit": "1" if (i % 2 == 0) else "0"
			})
		_twinkles.clear()
		for i in range(10):
			_twinkles.append({
				"c": randi_range(1, maxi(2, grid_cols - 2)),
				"r": randi_range(1, maxi(2, grid_rows - 2)),
				"phase": randf_range(0.0, TAU),
				"speed": randf_range(1.2, 2.5)
			})
			
	for d: Dictionary in _binary_drops:
		d["r"] = float(d["r"]) + float(d["speed"]) * delta
		if float(d["r"]) > float(grid_rows + 2):
			d["r"] = randf_range(-8.0, -2.0)
			d["c"] = _pick_peripheral_col(grid_cols)
			d["bit"] = "1" if randf() < 0.5 else "0"

func _pick_peripheral_col(grid_cols: int) -> int:
	if grid_cols <= 36:
		return 1 if randf() < 0.5 else maxi(1, grid_cols - 4)
	var center_c: int = grid_cols / 2
	if randf() < 0.5:
		return randi_range(1, maxi(2, center_c - 19))
	return randi_range(mini(grid_cols - 4, center_c + 16), maxi(2, grid_cols - 4))

func trigger_cast_fx_from_event(cast_event: Dictionary, grid_cols: int, grid_rows: int) -> String:
	var archetype: String = str(cast_event.get("archetype", "utility_diagnostic")).strip_edges()
	var cast_level: int = int(cast_event.get("cast_level", cast_event.get("level", 0)))
	var base_level: int = int(cast_event.get("base_level", cast_level))
	var is_upcast: bool = cast_level > base_level and cast_level > 0

	var pool: Array[StringName] = []
	match archetype:
		"area_damage":
			pool = [&"starstorm", &"diamond_burst", &"plasma_ribbons"]
			_cast_fx_scale = 1.0
		"direct_damage":
			pool = [&"eye_ripple", &"kaleidoscope", &"starstorm"]
			_cast_fx_scale = 1.0
		"control_debuff":
			pool = [&"eye_ripple", &"kaleidoscope", &"diamond_burst"]
			_cast_fx_scale = 0.9
		"reaction_defense":
			pool = [&"diamond_burst", &"scan_cascade", &"starstorm"]
			_cast_fx_scale = 0.85
		"passive_buff":
			pool = [&"eye_ripple", &"plasma_ribbons"]
			_cast_fx_scale = 0.75
		"utility_diagnostic", _:
			pool = [&"scan_cascade", &"eye_ripple", &"starstorm"]
			_cast_fx_scale = 0.65

	_cast_fx_mode = pool[randi() % pool.size()]
	_cast_fx_secondary = &""

	if is_upcast:
		_cast_fx_scale = 1.0
		var sec_pool: Array[StringName] = []
		for m in MATRIX_FX_MODES:
			if m != _cast_fx_mode:
				sec_pool.append(m)
		_cast_fx_secondary = sec_pool[randi() % sec_pool.size()]
	elif cast_level == 0:
		_cast_fx_scale = minf(_cast_fx_scale, 0.6)

	_start_cast_fx(grid_cols, grid_rows)

	var mode_label: String = str(_cast_fx_mode).to_upper()
	if _cast_fx_secondary != &"":
		mode_label += " + " + str(_cast_fx_secondary).to_upper()
	var cantrip_tag: String = " [CANTRIP]" if cast_level == 0 else ""
	var upcast_tag: String = " [UPCAST LVL %d]" % cast_level if is_upcast else ""
	return "VFX_ENGINE // MATRIX_FX [%s]%s%s // INTENSITY %.0f%%" % [
		mode_label, cantrip_tag, upcast_tag, _cast_fx_scale * 100.0
	]

func trigger_test_cast_fx(grid_cols: int, grid_rows: int) -> String:
	_cast_fx_mode = MATRIX_FX_MODES[_test_fx_cycle_idx % MATRIX_FX_MODES.size()]
	_test_fx_cycle_idx = (_test_fx_cycle_idx + 1) % MATRIX_FX_MODES.size()
	_cast_fx_secondary = &""
	_cast_fx_scale = 1.0
	_start_cast_fx(grid_cols, grid_rows)
	return "VFX_ENGINE // PREVIEW MATRIX_FX [%s]" % str(_cast_fx_mode).to_upper()

func _start_cast_fx(grid_cols: int, grid_rows: int) -> void:
	cast_fx_intensity = _cast_fx_scale
	cast_anim_timer = 0.0
	glitch_intensity = maxf(glitch_intensity, 0.45 * _cast_fx_scale)
	if _cast_fx_mode == &"starstorm" or _cast_fx_secondary == &"starstorm":
		_spawn_matrix_starstorm(grid_cols, grid_rows)

func trigger_damage_pulse(is_critical: bool) -> void:
	damage_pulse_timer = 0.0
	damage_pulse_intensity = 1.0
	glitch_intensity = maxf(glitch_intensity, 0.85 if is_critical else 0.5)

func trigger_heal_pulse() -> void:
	heal_pulse_timer = 0.0
	heal_pulse_intensity = 1.0

func start_grid_spike() -> void:
	is_grid_spiking = true
	grid_spike_timer = 0.0
	grid_spike_result = 0
	grid_spike_result_timer = 0.0
	_tear_particles.clear()

func resolve_grid_spike(success: bool) -> void:
	is_grid_spiking = false
	grid_spike_result = 1 if success else -1
	grid_spike_result_timer = 0.0
	_tear_particles.clear()
	_tear_spawn_timer = 0.0
	if not success:
		glitch_intensity = maxf(glitch_intensity, 0.55)

func cancel_grid_spike() -> void:
	is_grid_spiking = false
	grid_spike_result = 0
	grid_spike_result_timer = 0.0
	_tear_particles.clear()

func _step_tear_particles(delta: float, grid_cols: int, grid_rows: int) -> void:
	var center_c: int = grid_cols / 2
	var center_r: int = grid_rows / 2
	_tear_spawn_timer -= delta
	if _tear_spawn_timer <= 0.0:
		_tear_spawn_timer = 0.22
		var left_stem_c: float = float(center_c - 10)
		var right_stem_c: float = float(center_c + 8)
		var start_r: float = float(center_r - 2)
		_tear_particles.append({"c": left_stem_c, "r": start_r, "vr": randf_range(9.0, 12.0)})
		_tear_particles.append({"c": right_stem_c, "r": start_r, "vr": randf_range(9.0, 12.0)})
	var i: int = _tear_particles.size() - 1
	while i >= 0:
		var t: Dictionary = _tear_particles[i]
		t["r"] = float(t["r"]) + float(t["vr"]) * delta
		if float(t["r"]) >= float(grid_rows - 1):
			_tear_particles.remove_at(i)
		i -= 1

func _spawn_matrix_starstorm(grid_cols: int, grid_rows: int) -> void:
	matrix_stars.clear()
	var cols_bound: float = float(maxi(grid_cols, 40))
	var rows_bound: float = float(maxi(grid_rows, 28))
	for i in range(18):
		var p_color: Color = OUTRUN_PALETTE[i % OUTRUN_PALETTE.size()]
		var speed_scale: float = randf_range(26.0, 44.0)
		var angle_rad: float = deg_to_rad(randf_range(28.0, 52.0))
		matrix_stars.append({
			"c": randf_range(-4.0, cols_bound),
			"r": randf_range(-6.0, rows_bound * 0.55),
			"vc": cos(angle_rad) * speed_scale,
			"vr": sin(angle_rad) * speed_scale,
			"trail": randi_range(4, 6),
			"color": p_color
		})

func compose(buf: DotMatrixBuffer, primary_col: Color, combat_col: Color, glitch_col: Color, offline_col: Color) -> void:
	var is_dead: bool = (current_expression == &"dead")
	var active_color: Color = primary_col
	if is_dead:
		active_color = Color(1.0, 0.15, 0.15, 1.0)
	elif current_expression == &"combat":
		active_color = combat_col
	elif current_expression == &"offline":
		active_color = offline_col
	elif glitch_intensity > 0.0 or current_expression == &"glitch":
		active_color = glitch_col

	var left_pat: Array = patterns.get(&"neutral_eye", [])
	var right_pat: Array = patterns.get(&"neutral_eye", [])
	var mouth_pat: Array = patterns.get(&"neutral_mouth", [])

	if is_booting:
		if boot_timer < 4.2:
			var spin_phase: int = int(boot_timer * 12.0) % 4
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
				left_pat = patterns[&"blink_eye"] if (is_winking and wink_side == 0) else patterns[&"happy_eye"]
				right_pat = patterns[&"blink_eye"] if (is_winking and wink_side == 1) else patterns[&"happy_eye"]
				mouth_pat = patterns[&"happy_mouth"]
			&"skeptical":
				left_pat = patterns[&"skeptical_right"] if skeptical_flipped else patterns[&"skeptical_left"]
				right_pat = patterns[&"skeptical_left"] if skeptical_flipped else patterns[&"skeptical_right"]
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

	var center_c: int = (buf.cols / 2) + face_offset.x
	var center_r: int = (buf.rows / 2) + face_offset.y
	var left_eye_c: int = center_c - 14 + glance_offset.x
	var left_eye_r: int = center_r - 8 + glance_offset.y
	var right_eye_c: int = center_c + 4 + glance_offset.x
	var right_eye_r: int = center_r - 8 + glance_offset.y
	var mouth_c: int = center_c - 10
	var mouth_r: int = center_r + 6

	if not is_booting and not is_dead:
		if is_grid_spiking:
			_stamp_grid_spike_defrag(buf)
			return
		elif grid_spike_result == 1:
			_stamp_grid_spike_success(buf, center_c, center_r)
			return
		elif grid_spike_result == -1:
			_stamp_grid_spike_fail(buf, center_c, center_r)
			if glitch_intensity > 0.0:
				buf.apply_bit_flip_glitch(0.04 + (glitch_intensity * 0.10), Color(1.0, 0.25, 0.2, 1.0))
			return

	# --- LAYER 1: Base Face ---
	if is_dead:
		var dead_phase: int = int(dead_timer / 0.85) % 2
		if dead_phase == 0:
			buf.stamp_pattern(patterns[&"dead_triangle"], center_c - 12, center_r - 10, active_color)
		else:
			buf.stamp_pattern(patterns[&"dead_skull"], center_c - 12, center_r - 10, active_color)
	else:
		buf.stamp_pattern(left_pat, left_eye_c, left_eye_r, active_color)
		buf.stamp_pattern(right_pat, right_eye_c, right_eye_r, active_color)
		if voice_level > 0.05 and not is_booting:
			_stamp_voice_mouth(buf, mouth_c, mouth_r, active_color)
		else:
			buf.stamp_pattern(mouth_pat, mouth_c, mouth_r, active_color)

	if current_expression == &"offline" and not is_booting:
		for p: Dictionary in z_particles:
			buf.stamp_char(font_3x5, String(p["char"]), int(p["col"]), int(p["row"]), active_color, DotMatrixBuffer.LAYER_AMBIENT)
	elif current_expression == &"combat" and not is_booting:
		var chevron_pulse: float = 0.6 + 0.4 * sin(idle_clock * 7.0)
		var chev_col: Color = Color(active_color.r, active_color.g, active_color.b, chevron_pulse)
		buf.stamp_text(font_3x5, "<<<", 4, center_r - 2, chev_col)
		buf.stamp_text(font_3x5, ">>>", buf.cols - 10, center_r - 2, chev_col)

	# --- LAYER 2: Passive Ambient Layer ---
	if ambient_enabled and not is_dead and not is_booting:
		_stamp_ambient_layer(buf, active_color, center_c, center_r)

	# --- LAYER 3: Active Spell & Event FX ---
	if not is_booting and not is_dead:
		if cast_fx_intensity > 0.001:
			buf.apply_rainbow_face_ripple(cast_anim_timer, cast_fx_intensity)
			_stamp_matrix_fx(buf, _cast_fx_mode, left_eye_c, left_eye_r, right_eye_c, right_eye_r, center_c, center_r)
			if _cast_fx_secondary != &"":
				_stamp_matrix_fx(buf, _cast_fx_secondary, left_eye_c, left_eye_r, right_eye_c, right_eye_r, center_c, center_r)
		if damage_pulse_intensity > 0.01:
			_stamp_damage_pulse(buf, center_r)
		if heal_pulse_intensity > 0.01:
			_stamp_heal_pulse(buf)

	# --- LAYER 4: Matrix Glitch Pass ---
	var is_glitching: bool = (glitch_intensity > 0.0) or (current_expression == &"glitch")
	if is_glitching:
		var glitch_chance: float = 0.04 + (glitch_intensity * 0.12)
		buf.apply_bit_flip_glitch(glitch_chance, active_color)

func _stamp_voice_mouth(buf: DotMatrixBuffer, mouth_c: int, mouth_r: int, col: Color) -> void:
	# 20x5 dynamic audio equalizer mouth driven by voice_level (0.0 - 1.0)
	var mid_r: int = 2
	for c in range(20):
		var edge_atten: float = 1.0 - absf(float(c) - 9.5) / 11.0
		var wave: float = 0.5 + 0.5 * sin(float(c) * 0.85 + idle_clock * 22.0)
		var bar_half_h: int = int(round(voice_level * edge_atten * (1.2 + wave * 1.3)))
		for dr in range(-bar_half_h, bar_half_h + 1):
			var rr: int = clampi(mid_r + dr, 0, 4)
			buf.set_pixel(mouth_c + c, mouth_r + rr, col, DotMatrixBuffer.LAYER_BASE_FACE)

func _stamp_ambient_layer(buf: DotMatrixBuffer, base_col: Color, center_c: int, center_r: int) -> void:
	# 1. Twinkle background stars (respecting face quiet zone)
	for t: Dictionary in _twinkles:
		var tc: int = int(t["c"])
		var tr: int = int(t["r"])
		if absi(tc - center_c) < 16 and absi(tr - center_r) < 12:
			continue
		if buf.get_cell_layer(tc, tr) != DotMatrixBuffer.LAYER_EMPTY:
			continue
		var s: float = maxf(0.0, sin(_ambient_time * float(t["speed"]) + float(t["phase"])))
		if s > 0.65:
			var a: float = (s - 0.65) * 1.15
			buf.blend_pixel(tc, tr, Color(base_col.r, base_col.g, base_col.b, a), 1.0, DotMatrixBuffer.LAYER_AMBIENT, 0.0)

	# 2. Falling 1s and 0s in peripheral columns
	var bin_col: Color = Color(base_col.r, base_col.g, base_col.b, 0.28)
	for d: Dictionary in _binary_drops:
		var dc: int = int(d["c"])
		var dr: int = int(round(float(d["r"])))
		if absi(dc - center_c) < 16 and absi(dr - center_r) < 12:
			continue
		buf.stamp_char(font_3x5, String(d["bit"]), dc, dr, bin_col, DotMatrixBuffer.LAYER_AMBIENT)

	# 3. Concentration corner heartbeat LEDs
	if is_concentrating:
		var pulse: float = 0.35 + 0.55 * (0.5 + 0.5 * sin(_ambient_time * 5.0))
		var conc_col: Color = Color(1.0, 0.35, 0.65, pulse)
		for corner in [Vector2i(1, 1), Vector2i(buf.cols - 2, 1), Vector2i(1, buf.rows - 2), Vector2i(buf.cols - 2, buf.rows - 2)]:
			buf.blend_pixel(corner.x, corner.y, conc_col, 1.0, DotMatrixBuffer.LAYER_AMBIENT, 0.0)

func _stamp_damage_pulse(buf: DotMatrixBuffer, center_r: int) -> void:
	var wave_r: int = int(round(float(center_r) + (damage_pulse_timer / EVENT_PULSE_DURATION) * float(buf.rows) * 0.55))
	var wave_r2: int = int(round(float(center_r) - (damage_pulse_timer / EVENT_PULSE_DURATION) * float(buf.rows) * 0.55))
	var dmg_col: Color = Color(1.0, 0.18, 0.12, damage_pulse_intensity)
	for c in range(buf.cols):
		buf.blend_pixel(c, wave_r, dmg_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.blend_pixel(c, wave_r2, dmg_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _stamp_heal_pulse(buf: DotMatrixBuffer) -> void:
	var sweep_r: int = int(round(float(buf.rows - 1) * (1.0 - (heal_pulse_timer / EVENT_PULSE_DURATION))))
	var heal_col: Color = Color(0.15, 1.0, 0.65, heal_pulse_intensity)
	for c in range(buf.cols):
		buf.blend_pixel(c, sweep_r, heal_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.blend_pixel(c, sweep_r + 1, heal_col, 0.5, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _stamp_matrix_fx(buf: DotMatrixBuffer, fx_mode: StringName, le_c: int, le_r: int, re_c: int, re_r: int, cx: int, cy: int) -> void:
	match fx_mode:
		&"starstorm":
			_fx_starstorm(buf)
		&"diamond_burst":
			_fx_diamond_burst(buf, cx, cy)
		&"eye_ripple":
			_fx_eye_ripple(buf, le_c + 5, le_r + 5, re_c + 5, re_r + 5)
		&"plasma_ribbons":
			_fx_plasma_ribbons(buf)
		&"kaleidoscope":
			_fx_kaleidoscope(buf, cx, cy)
		&"scan_cascade":
			_fx_scan_cascade(buf)

func _fx_starstorm(buf: DotMatrixBuffer) -> void:
	for s: Dictionary in matrix_stars:
		var hc: float = float(s["c"])
		var hr: float = float(s["r"])
		var dir: Vector2 = Vector2(float(s["vc"]), float(s["vr"])).normalized()
		var trail_len: int = int(s["trail"])
		var base_col: Color = s["color"]
		
		var head_c: int = int(round(hc))
		var head_r: int = int(round(hr))
		buf.blend_pixel(head_c, head_r, Color(1.0, 1.0, 1.0, 1.0), cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
		if int(cast_anim_timer * 14.0) % 3 == 0:
			buf.blend_pixel(head_c - 1, head_r, base_col, 0.55 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(head_c + 1, head_r, base_col, 0.55 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(head_c, head_r - 1, base_col, 0.55 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(head_c, head_r + 1, base_col, 0.55 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			
		for t in range(1, trail_len + 1):
			var tc: int = int(round(hc - dir.x * float(t)))
			var tr: int = int(round(hr - dir.y * float(t)))
			var fade: float = 1.0 - (float(t) / float(trail_len + 1))
			buf.blend_pixel(tc, tr, base_col, fade * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _fx_diamond_burst(buf: DotMatrixBuffer, cx: int, cy: int) -> void:
	var max_dist: float = float(cx + cy)
	var wave_speed: float = 34.0
	var band_spacing: float = 7.0
	for r in range(buf.rows):
		var dy: int = absi(r - cy)
		for c in range(buf.cols):
			var manhattan: float = float(absi(c - cx) + dy)
			var phase: float = fmod(manhattan - cast_anim_timer * wave_speed + 100.0, band_spacing)
			if phase < 2.2:
				var band_idx: int = int((manhattan - cast_anim_timer * wave_speed + 100.0) / band_spacing)
				var col: Color = OUTRUN_PALETTE[absi(band_idx) % OUTRUN_PALETTE.size()]
				var edge_fade: float = 1.0 - (manhattan / maxf(1.0, max_dist)) * 0.35
				buf.blend_pixel(c, r, col, edge_fade * 0.9 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _fx_eye_ripple(buf: DotMatrixBuffer, lc: int, lr: int, rc: int, rr: int) -> void:
	var speed: float = 22.0
	var spacing: float = 6.5
	for r in range(buf.rows):
		for c in range(buf.cols):
			var dl: float = Vector2(float(c - lc), float(r - lr)).length()
			var dr: float = Vector2(float(c - rc), float(r - rr)).length()
			var d_min: float = minf(dl, dr)
			var phase: float = fmod(d_min - cast_anim_timer * speed + 100.0, spacing)
			if phase < 1.65 and d_min > 3.5:
				var ring_idx: int = int((d_min - cast_anim_timer * speed + 100.0) / spacing)
				var col: Color = OUTRUN_PALETTE[absi(ring_idx) % OUTRUN_PALETTE.size()]
				var falloff: float = clampf(1.0 - (d_min / 34.0), 0.15, 1.0)
				buf.blend_pixel(c, r, col, falloff * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _fx_plasma_ribbons(buf: DotMatrixBuffer) -> void:
	for band in range(3):
		var col: Color = OUTRUN_PALETTE[band % OUTRUN_PALETTE.size()]
		var freq: float = 0.22 + float(band) * 0.08
		var speed: float = 6.5 + float(band) * 1.8
		var y_base: float = float(buf.rows) * (0.25 + float(band) * 0.25)
		var amp: float = float(buf.rows) * 0.18
		for c in range(buf.cols):
			var wave_r: int = int(round(y_base + sin(float(c) * freq + cast_anim_timer * speed + float(band) * 2.1) * amp))
			buf.blend_pixel(c, wave_r, col, 0.95 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(c, wave_r - 1, col, 0.5 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(c, wave_r + 1, col, 0.5 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _fx_kaleidoscope(buf: DotMatrixBuffer, cx: int, cy: int) -> void:
	var spin: float = cast_anim_timer * 4.5
	var spoke_count: float = 6.0
	for r in range(buf.rows):
		for c in range(buf.cols):
			var dx: float = float(c - cx)
			var dy: float = float(r - cy)
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist < 2.0:
				continue
			var ang: float = atan2(dy, dx) + spin
			var spoke_val: float = absf(sin(ang * spoke_count * 0.5))
			var pulse_box: float = maxf(absf(dx), absf(dy))
			var box_phase: float = fmod(pulse_box - cast_anim_timer * 18.0 + 100.0, 8.0)
			if spoke_val > 0.92 or box_phase < 1.3:
				var pal_idx: int = int(dist * 0.2 + cast_anim_timer * 4.0) % OUTRUN_PALETTE.size()
				buf.blend_pixel(c, r, OUTRUN_PALETTE[pal_idx], 0.85 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _fx_scan_cascade(buf: DotMatrixBuffer) -> void:
	var bar_r1: int = int(fmod(cast_anim_timer * 42.0, float(buf.rows)))
	var bar_r2: int = (buf.rows - 1) - bar_r1
	for c in range(buf.cols):
		buf.blend_pixel(c, bar_r1, OUTRUN_PALETTE[2], 0.9 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.blend_pixel(c, bar_r2, OUTRUN_PALETTE[0], 0.85 * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
	for col_step in range(0, buf.cols, 4):
		var drop_r: int = int(fmod(cast_anim_timer * (24.0 + float((col_step * 7) % 15)) + float(col_step * 3), float(buf.rows + 6)))
		var pal_col: Color = OUTRUN_PALETTE[(col_step / 4) % OUTRUN_PALETTE.size()]
		for t in range(4):
			buf.blend_pixel(col_step, drop_r - t, pal_col, (1.0 - float(t) * 0.25) * cast_fx_intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _stamp_grid_spike_defrag(buf: DotMatrixBuffer) -> void:
	var cyan: Color = Color(0.0, 0.95, 1.0, 1.0)
	var amber: Color = Color(1.0, 0.78, 0.15, 1.0)
	var magenta: Color = Color(1.0, 0.08, 0.55, 1.0)
	var green: Color = Color(0.15, 1.0, 0.55, 1.0)
	var dim_cyan: Color = Color(0.0, 0.45, 0.55, 0.45)

	# Header bar: "DEFRAG // SPIKE" + animated spinner
	buf.stamp_text(font_3x5, "SPIKE", 2, 1, cyan, 1, DotMatrixBuffer.LAYER_ACTIVE_FX)
	if buf.cols >= 44:
		buf.stamp_text(font_3x5, "DEFRAG", buf.cols - 26, 1, amber, 1, DotMatrixBuffer.LAYER_ACTIVE_FX)
	var spin_phase: int = int(grid_spike_timer * 10.0) % 4
	# Draw pulsing activity dot at top-right
	var pulse_col: Color = green if (spin_phase % 2 == 0) else amber
	buf.set_pixel(buf.cols - 2, 3, pulse_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
	buf.set_pixel(buf.cols - 3, 3, pulse_col, DotMatrixBuffer.LAYER_ACTIVE_FX)

	# Separator line
	for c in range(1, buf.cols - 1):
		buf.set_pixel(c, 7, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)

	# Main Defrag Sector Cluster Grid (2x2 blocks separated by 1-dot gaps)
	var grid_top: int = 9
	var grid_bottom: int = buf.rows - 7
	var block_cols: int = maxi(1, (buf.cols - 4) / 3)
	var block_rows: int = maxi(1, (grid_bottom - grid_top) / 3)
	var total_blocks: int = block_cols * block_rows

	# Continuous looping pass: sweeps through all blocks, then starts a fresh pass
	var pass_dur: float = 4.2
	var pass_idx: int = int(grid_spike_timer / pass_dur)
	var pass_prog: float = fmod(grid_spike_timer, pass_dur) / pass_dur
	var head_idx: int = int(pass_prog * float(total_blocks))

	for br in range(block_rows):
		for bc in range(block_cols):
			var idx: int = br * block_cols + bc
			var px: int = 2 + bc * 3
			var py: int = grid_top + br * 3
			var seed_val: int = (idx * 37 + pass_idx * 17) % 11
			var block_col: Color = dim_cyan

			if idx == head_idx or idx == head_idx - 1:
				block_col = Color(1.0, 1.0, 1.0, 1.0) # Active read/write head
			elif idx < head_idx:
				# Consolidated / verified sectors
				block_col = green if (seed_val % 4 == 0) else cyan
			else:
				# Remaining sectors: mix of fragmented magenta, amber, and unallocated
				if seed_val < 3:
					block_col = magenta
				elif seed_val < 6:
					block_col = amber
				elif seed_val < 8:
					block_col = dim_cyan
				else:
					continue

			buf.set_pixel(px, py, block_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(px + 1, py, block_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(px, py + 1, block_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(px + 1, py + 1, block_col, DotMatrixBuffer.LAYER_ACTIVE_FX)

	# Bottom Continuous Progress Bar
	var bar_y: int = buf.rows - 4
	var bar_left: int = 2
	var bar_right: int = buf.cols - 3
	var bar_w: int = maxi(4, bar_right - bar_left + 1)
	for c in range(bar_left, bar_right + 1):
		buf.set_pixel(c, bar_y - 1, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)
		buf.set_pixel(c, bar_y + 2, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)
	buf.set_pixel(bar_left - 1, bar_y, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)
	buf.set_pixel(bar_left - 1, bar_y + 1, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)
	buf.set_pixel(bar_right + 1, bar_y, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)
	buf.set_pixel(bar_right + 1, bar_y + 1, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)

	var fill_w: int = int(pass_prog * float(bar_w))
	for fc in range(fill_w):
		var f_col: Color = Color(1.0, 1.0, 1.0, 1.0) if fc >= fill_w - 2 else green
		buf.set_pixel(bar_left + fc, bar_y, f_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(bar_left + fc, bar_y + 1, f_col, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _stamp_grid_spike_success(buf: DotMatrixBuffer, cx: int, cy: int) -> void:
	var green: Color = Color(0.1, 1.0, 0.55, 1.0)
	var cyan: Color = Color(0.0, 0.95, 1.0, 1.0)
	var t: float = grid_spike_result_timer
	var fade: float = clampf(1.0 - maxf(0.0, (t - (GRID_SPIKE_SUCCESS_DURATION - 0.5)) / 0.5), 0.0, 1.0)

	# Expanding green/cyan diamond wave
	var wave_r: float = t * 30.0
	for r in range(buf.rows):
		for c in range(buf.cols):
			var d: float = float(absi(c - cx) + absi(r - cy))
			if absf(d - wave_r) < 1.8:
				buf.blend_pixel(c, r, cyan, 0.85 * fade, DotMatrixBuffer.LAYER_ACTIVE_FX)
			elif d < wave_r and int(d) % 6 == 0:
				buf.blend_pixel(c, r, green, 0.25 * fade, DotMatrixBuffer.LAYER_AMBIENT)

	# Centered "ACCESS" / "OK" banner with flashing brackets
	var blink: bool = int(t * 7.0) % 2 == 0
	var text_col: Color = Color(green.r, green.g, green.b, fade)
	var accent_col: Color = Color(cyan.r, cyan.g, cyan.b, fade) if blink else text_col
	buf.stamp_text(font_3x5, "ACCESS", cx - 12, cy - 5, text_col, 1, DotMatrixBuffer.LAYER_BASE_FACE)
	buf.stamp_text(font_3x5, "OK", cx - 4, cy + 2, accent_col, 1, DotMatrixBuffer.LAYER_BASE_FACE)

	# Corner frame brackets
	for i in range(5):
		buf.set_pixel(2 + i, 2, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(2, 2 + i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(buf.cols - 3 - i, 2, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(buf.cols - 3, 2 + i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(2 + i, buf.rows - 3, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(2, buf.rows - 3 - i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(buf.cols - 3 - i, buf.rows - 3, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(buf.cols - 3, buf.rows - 3 - i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)

func _stamp_grid_spike_fail(buf: DotMatrixBuffer, cx: int, cy: int) -> void:
	var face_col: Color = Color(1.0, 0.55, 0.2, 1.0)
	var tear_col: Color = Color(0.25, 0.85, 1.0, 1.0)
	var err_col: Color = Color(1.0, 0.2, 0.2, 1.0)

	# Subtle quiver on T_T eyes
	var jitter_y: int = 1 if int(grid_spike_result_timer * 8.0) % 2 == 0 else 0
	var le_c: int = cx - 14
	var re_c: int = cx + 4
	var eye_r: int = cy - 8 + jitter_y
	var mouth_c: int = cx - 10
	var mouth_r: int = cy + 6

	buf.stamp_pattern(patterns[&"crying_eye"], le_c, eye_r, face_col)
	buf.stamp_pattern(patterns[&"crying_eye"], re_c, eye_r, face_col)
	buf.stamp_pattern(patterns[&"crying_mouth"], mouth_c, mouth_r, face_col)

	# Animated falling tear droplets streaming from both T eyes
	for p: Dictionary in _tear_particles:
		var tc: int = int(round(float(p["c"])))
		var tr: int = int(round(float(p["r"])))
		buf.blend_pixel(tc, tr, tear_col, 1.0, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.blend_pixel(tc, tr - 1, tear_col, 0.55, DotMatrixBuffer.LAYER_ACTIVE_FX)

	# Blinking error indicator in top corners
	if int(grid_spike_result_timer * 6.0) % 2 == 0:
		buf.stamp_char(font_3x5, "!", 2, 2, err_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.stamp_char(font_3x5, "!", buf.cols - 4, 2, err_col, DotMatrixBuffer.LAYER_ACTIVE_FX)

func draw_company_logo(canvas: Control, canvas_size: Vector2) -> void:
	var center: Vector2 = canvas_size * 0.5
	var logo_col: Color = Color(0.2, 0.92, 1.0, 0.95)
	if boot_timer < 0.22:
		var beam_prog: float = boot_timer / 0.22
		var beam_h: float = maxf(2.0, beam_prog * canvas_size.y)
		canvas.draw_rect(Rect2(0, (canvas_size.y - beam_h) * 0.5, canvas_size.x, beam_h), Color(0.015, 0.035, 0.04, 1.0))
		canvas.draw_line(Vector2(0, center.y), Vector2(canvas_size.x, center.y), Color(1.0, 1.0, 1.0, 1.0 - beam_prog), 2.5)
		return
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas_size), Color(0.012, 0.032, 0.038, 1.0))
	var logo_center: Vector2 = center + Vector2(0, -28)
	canvas.draw_arc(logo_center, 86.0, 0.0, TAU, 64, logo_col, 2.5)
	canvas.draw_arc(logo_center, 94.0, 0.0, TAU, 64, Color(logo_col.r, logo_col.g, logo_col.b, 0.35), 1.0)
	var sub_r: float = 27.0
	var c_top: Vector2 = logo_center + Vector2(0, -38)
	var c_bl: Vector2 = logo_center + Vector2(-33, 20)
	var c_br: Vector2 = logo_center + Vector2(33, 20)
	canvas.draw_arc(c_top, sub_r, 0.0, TAU, 48, logo_col, 2.0)
	canvas.draw_arc(c_bl, sub_r, 0.0, TAU, 48, logo_col, 2.0)
	canvas.draw_arc(c_br, sub_r, 0.0, TAU, 48, logo_col, 2.0)
	canvas.draw_line(c_top, c_bl, Color(logo_col.r, logo_col.g, logo_col.b, 0.4), 1.0)
	canvas.draw_line(c_top, c_br, Color(logo_col.r, logo_col.g, logo_col.b, 0.4), 1.0)
	canvas.draw_line(c_bl, c_br, Color(logo_col.r, logo_col.g, logo_col.b, 0.4), 1.0)
	canvas.draw_circle(logo_center + Vector2(0, -2), 3.5, logo_col)
	var font := load("res://fonts/Ac437_IBM_Conv.ttf") as Font
	if font:
		canvas.draw_string(font, logo_center + Vector2(0, 114), "ANITRON DYNAMICS", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, logo_col)
		canvas.draw_string(font, logo_center + Vector2(0, 132), "GRIDRUNNER NEURAL BIOS v4.7.1", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(logo_col.r, logo_col.g, logo_col.b, 0.75))
		canvas.draw_string(font, logo_center + Vector2(0, 148), "COPYRIGHT (C) 1984 ANITRON ALL RIGHTS RESERVED", HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(logo_col.r, logo_col.g, logo_col.b, 0.45))

func _init_font() -> void:
	font_3x5["0"] = ["111", "101", "101", "101", "111"]
	font_3x5["1"] = ["010", "110", "010", "010", "111"]
	font_3x5["Z"] = ["111", "001", "010", "100", "111"]
	font_3x5["z"] = ["000", "000", "111", "010", "111"]
	font_3x5["!"] = ["1", "1", "1", "0", "1"]
	font_3x5["?"] = ["111", "001", "011", "000", "010"]
	font_3x5["<"] = ["001", "010", "100", "010", "001"]
	font_3x5[">"] = ["100", "010", "001", "010", "100"]
	font_3x5["A"] = ["010", "101", "111", "101", "101"]
	font_3x5["C"] = ["011", "100", "100", "100", "011"]
	font_3x5["D"] = ["110", "101", "101", "101", "110"]
	font_3x5["E"] = ["111", "100", "110", "100", "111"]
	font_3x5["F"] = ["111", "100", "110", "100", "100"]
	font_3x5["G"] = ["011", "100", "101", "101", "011"]
	font_3x5["I"] = ["111", "010", "010", "010", "111"]
	font_3x5["K"] = ["101", "101", "110", "101", "101"]
	font_3x5["O"] = ["010", "101", "101", "101", "010"]
	font_3x5["P"] = ["110", "101", "110", "100", "100"]
	font_3x5["R"] = ["110", "101", "110", "101", "101"]
	font_3x5["S"] = ["011", "100", "010", "001", "110"]

func _init_expression_patterns() -> void:
	patterns[&"neutral_eye"] = [
		"0000000000", "0011111100", "0111111110", "0111111110", "0111111110",
		"0111111110", "0111111110", "0111111110", "0011111100", "0000000000"
	]
	patterns[&"blink_eye"] = [
		"0000000000", "0000000000", "0000000000", "0000000000", "0111111110",
		"0111111110", "0000000000", "0000000000", "0000000000", "0000000000"
	]
	patterns[&"happy_eye"] = [
		"0000000000", "0001111000", "0011001100", "0110000110", "1100000011",
		"1100000011", "0000000000", "0000000000", "0000000000", "0000000000"
	]
	patterns[&"combat_left"] = [
		"1111000000", "0111110000", "0011111100", "0001111110", "0000111111",
		"0001111110", "0011111100", "0111110000", "1111000000", "0000000000"
	]
	patterns[&"combat_right"] = [
		"0000001111", "0000111110", "0011111100", "0111111000", "1111110000",
		"0111111000", "0011111100", "0000111110", "0000001111", "0000000000"
	]
	patterns[&"skeptical_left"] = patterns[&"neutral_eye"]
	patterns[&"skeptical_right"] = patterns[&"blink_eye"]
	patterns[&"offline_eye"] = [
		"0000000000", "0000000000", "0000000000", "0000000000", "0001111000",
		"0001111000", "0000000000", "0000000000", "0000000000", "0000000000"
	]
	patterns[&"neutral_mouth"] = [
		"00000000000000000000", "00000000000000000000", "00001111111111110000",
		"00001111111111110000", "00000000000000000000"
	]
	patterns[&"happy_mouth"] = [
		"00000000000000000000", "00100000000000000100", "00011000000000011000",
		"00000111111111100000", "00000000000000000000"
	]
	patterns[&"combat_mouth"] = [
		"00000000000000000000", "00000111111111100000", "00011000000000011000",
		"00100000000000000100", "00000000000000000000"
	]
	patterns[&"offline_mouth"] = [
		"00000000000000000000", "00000000000000000000", "00000000111100000000",
		"00000000000000000000", "00000000000000000000"
	]
	patterns[&"crying_eye"] = [
		"0000000000", "0111111110", "0111111110", "0000110000", "0000110000",
		"0000110000", "0000110000", "0000110000", "0000000000", "0000000000"
	]
	patterns[&"crying_mouth"] = [
		"00000000000000000000", "00000011111111000000", "00001100000000110000",
		"00110000000000001100", "00000000000000000000"
	]
	patterns[&"dead_triangle"] = [
		"000000000001100000000000", "000000000011110000000000", "000000000110011000000000",
		"000000001101101100000000", "000000011001100110000000", "000000110001100011000000",
		"000001100001100001100000", "000011000001100000110000", "000110000001100000011000",
		"001100000001100000001100", "011000000001100000000110", "110000000001100000000011",
		"110000000000000000000011", "110000000001100000000011", "110000000001100000000011",
		"110000000000000000000011", "110000000000000000000011", "111111111111111111111111",
		"011111111111111111111110", "001111111111111111111100"
	]
	patterns[&"dead_skull"] = [
		"000000111111111100000000", "000011111111111111000000", "000111111111111111100000",
		"001111111111111111110000", "011111111111111111111000", "011110011111111001111000",
		"111100001111110000111100", "111100001111110000111100", "111100001111110000111100",
		"111110011100111001111100", "011111111000011111111000", "001111111100111111110000",
		"000011111111111111000000", "000001111111111110000000", "000001111111111110000000",
		"000001010101010110000000", "000001010101010110000000", "000001111111111110000000",
		"000000111111111100000000", "000000000000000000000000"
	]
	patterns[&"wake_slit"] = [
		"0000000000", "0000000000", "0000000000", "0000000000", "0111111110",
		"0111111110", "0000000000", "0000000000", "0000000000", "0000000000"
	]
	patterns[&"wake_half"] = [
		"0000000000", "0000000000", "0011111100", "0111111110", "0111111110",
		"0111111110", "0000000000", "0000000000", "0000000000", "0000000000"
	]
	patterns[&"spinner_0"] = [
		"0000110000", "0000110000", "0000110000", "0001111000", "0011001100",
		"0011001100", "0001111000", "0000110000", "0000110000", "0000110000"
	]
	patterns[&"spinner_1"] = [
		"0000000011", "0000000110", "0000001100", "0001111000", "0011001100",
		"0011001100", "0001111000", "0011000000", "0110000000", "1100000000"
	]
	patterns[&"spinner_2"] = [
		"0000000000", "0000000000", "0000000000", "0001111000", "1111001111",
		"1111001111", "0001111000", "0000000000", "0000000000", "0000000000"
	]
	patterns[&"spinner_3"] = [
		"1100000000", "0110000000", "0011000000", "0001111000", "0011001100",
		"0011001100", "0001111000", "0000001100", "0000000110", "0000000011"
	]
