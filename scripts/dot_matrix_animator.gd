class_name DotMatrixAnimator
extends RefCounted

## 4-Layer Dot Matrix Animation Engine for P-47CH.
## Layer 1: Declarative Base Face Expressions + Modular Idle Behaviors + Voice Mouth
## Layer 2: Passive Ambient Layer (Binary 1/0 Rain, Twinkle Stars, Concentration Pulse)
## Layer 3: Composable Active MatrixEffect Stack (Spell FX, Pulses, Grid Spike)
## Layer 4: Matrix Glitch Pass

const MATRIX_FX_MODES: Array[StringName] = [
	&"starstorm",
	&"diamond_burst",
	&"eye_ripple",
	&"plasma_ribbons",
	&"kaleidoscope",
	&"scan_cascade"
]

const FONT_IBM_CONV: Font = preload("res://fonts/Ac437_IBM_Conv.ttf")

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

# Passive Ambient Layer
var ambient_enabled: bool = true
var is_concentrating: bool = false
var _ambient_time: float = 0.0
var _binary_drops: Array[Dictionary] = []
var _twinkles: Array[Dictionary] = []
var _ambient_initialized: bool = false

# Voice / Mic Mouth Hook
var voice_level: float = 0.0

# Composable Active FX Stack (Layer 3)
var active_effects: Array[MatrixEffect] = []
var cast_fx_intensity: float = 0.0
var _test_fx_cycle_idx: int = 0

func set_voice_level(level: float) -> void:
	voice_level = clampf(level, 0.0, 1.0)

func add_effect(effect: MatrixEffect, replace_same_id: bool = true) -> void:
	if replace_same_id and effect.id != &"":
		remove_effects_by_id(effect.id)
	active_effects.append(effect)
	if effect.shader_glitch > 0.0:
		glitch_intensity = maxf(glitch_intensity, effect.shader_glitch)
	cast_fx_intensity = maxf(cast_fx_intensity, effect.shader_cast_fx)

func remove_effects_by_id(effect_id: StringName) -> void:
	var i: int = active_effects.size() - 1
	while i >= 0:
		if active_effects[i].id == effect_id:
			active_effects.remove_at(i)
		i -= 1

func step(delta: float, grid_cols: int, grid_rows: int) -> bool:
	var needs_redraw: bool = false
	idle_clock += delta
	_ambient_time += delta

	if glitch_intensity > 0.0:
		glitch_intensity = maxf(0.0, glitch_intensity - delta * 1.5)
		needs_redraw = true

	# Step active MatrixEffect stack
	cast_fx_intensity = 0.0
	var fx_idx: int = active_effects.size() - 1
	while fx_idx >= 0:
		var eff: MatrixEffect = active_effects[fx_idx]
		var alive: bool = eff.step(delta, grid_cols, grid_rows)
		cast_fx_intensity = maxf(cast_fx_intensity, eff.shader_cast_fx)
		if eff.shader_glitch > 0.0:
			glitch_intensity = maxf(glitch_intensity, eff.shader_glitch)
		needs_redraw = true
		if not alive:
			active_effects.remove_at(fx_idx)
		fx_idx -= 1

	var expr_def: Dictionary = DotMatrixPatterns.get_expression_def(current_expression)
	var behaviors: Array = expr_def.get("idle_behaviors", [])

	if behaviors.has(&"dead_skull") and not is_booting:
		var old_p: int = int(dead_timer / 0.85) % 2
		dead_timer += delta
		var new_p: int = int(dead_timer / 0.85) % 2
		if old_p != new_p:
			glitch_intensity = maxf(glitch_intensity, 0.4)
		return true

	if is_booting:
		return true

	# Natural blinking (when enabled for current expression)
	if bool(expr_def.get("allow_blink", true)):
		blink_timer -= delta
		if blink_timer <= 0.0:
			if not is_blinking:
				is_blinking = true
				blink_timer = 0.14
			else:
				is_blinking = false
				blink_timer = randf_range(2.8, 5.8)
			needs_redraw = true
	else:
		is_blinking = false

	# Modular idle behaviors
	if behaviors.has(&"glance"):
		glance_timer -= delta
		if glance_timer <= 0.0:
			if glance_offset == Vector2i.ZERO:
				glance_offset = Vector2i(-2 if randf() < 0.5 else 2, 0)
				glance_timer = 1.2
			else:
				glance_offset = Vector2i.ZERO
				glance_timer = randf_range(3.5, 7.5)
			needs_redraw = true
	elif glance_offset != Vector2i.ZERO:
		glance_offset = Vector2i.ZERO
		needs_redraw = true

	if behaviors.has(&"bounce"):
		var bounce_y: int = -1 if int(idle_clock * 2.4) % 4 == 0 else 0
		if face_offset.y != bounce_y:
			face_offset.y = bounce_y
			needs_redraw = true
	elif face_offset.y != 0:
		face_offset.y = 0
		needs_redraw = true

	if behaviors.has(&"wink"):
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
		is_winking = false

	if behaviors.has(&"brow_flip"):
		skeptical_timer -= delta
		if skeptical_timer <= 0.0:
			skeptical_flipped = not skeptical_flipped
			skeptical_timer = randf_range(3.5, 6.5)
			needs_redraw = true

	if behaviors.has(&"combat_chevrons"):
		needs_redraw = true

	if behaviors.has(&"sleep_zs"):
		_step_sleep_zs(delta, grid_cols, grid_rows)
		needs_redraw = true
	elif not z_particles.is_empty():
		z_particles.clear()
		needs_redraw = true

	if ambient_enabled and current_expression != &"dead":
		_step_ambient(delta, grid_cols, grid_rows)
		needs_redraw = true

	if voice_level > 0.05:
		needs_redraw = true

	return needs_redraw

func _step_sleep_zs(delta: float, grid_cols: int, grid_rows: int) -> void:
	z_spawn_timer -= delta
	if z_spawn_timer <= 0.0:
		z_spawn_timer = randf_range(1.0, 1.8)
		z_particles.append({
			"col": float(grid_cols / 2 + 12),
			"row": float(grid_rows / 2 - 6),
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

	var fx_scale: float = 1.0
	var pool: Array[StringName] = []
	match archetype:
		"area_damage":
			pool = [&"starstorm", &"diamond_burst", &"plasma_ribbons"]
			fx_scale = 1.0
		"direct_damage":
			pool = [&"eye_ripple", &"kaleidoscope", &"starstorm"]
			fx_scale = 1.0
		"control_debuff":
			pool = [&"eye_ripple", &"kaleidoscope", &"diamond_burst"]
			fx_scale = 0.9
		"reaction_defense":
			pool = [&"diamond_burst", &"scan_cascade", &"starstorm"]
			fx_scale = 0.85
		"passive_buff":
			pool = [&"eye_ripple", &"plasma_ribbons"]
			fx_scale = 0.75
		"utility_diagnostic", _:
			pool = [&"scan_cascade", &"eye_ripple", &"starstorm"]
			fx_scale = 0.65

	var fx_profile: Variant = cast_event.get("fx_profile", {})
	var profile_dict: Dictionary = fx_profile as Dictionary if fx_profile is Dictionary else {}
	var custom_mode: String = str(profile_dict.get("mode", "")).strip_edges()

	var primary_mode: StringName = StringName(custom_mode) if custom_mode != "" else pool[randi() % pool.size()]
	var custom_secondary: String = str(profile_dict.get("secondary_mode", "")).strip_edges()
	var secondary_mode: StringName = StringName(custom_secondary) if custom_secondary != "" else &""
	if profile_dict.has("scale"):
		fx_scale = clampf(float(profile_dict.get("scale", fx_scale)), 0.2, 1.5)
	if secondary_mode == &"" and is_upcast:
		fx_scale = 1.0
		var sec_pool: Array[StringName] = []
		for m in MATRIX_FX_MODES:
			if m != primary_mode:
				sec_pool.append(m)
		secondary_mode = sec_pool[randi() % sec_pool.size()]
	elif cast_level == 0 and not profile_dict.has("scale"):
		fx_scale = minf(fx_scale, 0.6)

	var custom_palette: Array[Color] = []
	var pal_raw: Variant = profile_dict.get("palette", [])
	if pal_raw is Array:
		for hex_item in pal_raw as Array:
			if hex_item is Color:
				custom_palette.append(hex_item as Color)
			elif hex_item is String:
				custom_palette.append(Color.from_string(hex_item as String, Color.CYAN))

	add_effect(MatrixEffects.SpellCastEffect.new(primary_mode, secondary_mode, fx_scale, grid_cols, grid_rows, custom_palette))

	var mode_label: String = str(primary_mode).to_upper()
	if secondary_mode != &"":
		mode_label += " + " + str(secondary_mode).to_upper()
	var cantrip_tag: String = " [CANTRIP]" if cast_level == 0 else ""
	var upcast_tag: String = " [UPCAST LVL %d]" % cast_level if is_upcast else ""
	return "VFX_ENGINE // MATRIX_FX [%s]%s%s // INTENSITY %.0f%%" % [
		mode_label, cantrip_tag, upcast_tag, fx_scale * 100.0
	]

func trigger_test_cast_fx(grid_cols: int, grid_rows: int) -> String:
	var mode: StringName = MATRIX_FX_MODES[_test_fx_cycle_idx % MATRIX_FX_MODES.size()]
	_test_fx_cycle_idx = (_test_fx_cycle_idx + 1) % MATRIX_FX_MODES.size()
	add_effect(MatrixEffects.SpellCastEffect.new(mode, &"", 1.0, grid_cols, grid_rows))
	return "VFX_ENGINE // PREVIEW MATRIX_FX [%s]" % str(mode).to_upper()

func trigger_damage_pulse(is_critical: bool) -> void:
	add_effect(MatrixEffects.DamagePulseEffect.new(is_critical))

func trigger_heal_pulse() -> void:
	add_effect(MatrixEffects.HealPulseEffect.new())

func trigger_combat_transition(entering: bool) -> void:
	add_effect(MatrixEffects.CombatTransitionEffect.new(entering))

func start_grid_spike() -> void:
	add_effect(MatrixEffects.GridSpikeEffect.new())

func resolve_grid_spike(success: bool) -> void:
	for eff: MatrixEffect in active_effects:
		if eff is MatrixEffects.GridSpikeEffect:
			(eff as MatrixEffects.GridSpikeEffect).resolve(success)
			if not success:
				glitch_intensity = maxf(glitch_intensity, 0.55)
			return
	var spike := MatrixEffects.GridSpikeEffect.new()
	spike.resolve(success)
	add_effect(spike)

func cancel_grid_spike() -> void:
	remove_effects_by_id(&"grid_spike")

func compose(buf: DotMatrixBuffer, primary_col: Color, combat_col: Color, glitch_col: Color, offline_col: Color) -> void:
	var expr_def: Dictionary = DotMatrixPatterns.get_expression_def(current_expression)
	var is_dead: bool = (current_expression == &"dead")
	var active_color: Color = _resolve_expression_color(expr_def, primary_col, combat_col, glitch_col, offline_col)

	var center_c: int = (buf.cols / 2) + face_offset.x
	var center_r: int = (buf.rows / 2) + face_offset.y
	var left_eye_c: int = center_c - 14 + glance_offset.x
	var left_eye_r: int = center_r - 8 + glance_offset.y
	var right_eye_c: int = center_c + 4 + glance_offset.x
	var right_eye_r: int = center_r - 8 + glance_offset.y
	var mouth_c: int = center_c - 10
	var mouth_r: int = center_r + 6

	var ctx: Dictionary = {
		"center_c": center_c,
		"center_r": center_r,
		"left_eye_c": left_eye_c,
		"left_eye_r": left_eye_r,
		"right_eye_c": right_eye_c,
		"right_eye_r": right_eye_r,
		"font_3x5": DotMatrixPatterns.FONT_3X5,
		"patterns": DotMatrixPatterns.PATTERNS
	}

	# Check for full-screen blocking effects (e.g., Grid Spike)
	if not is_booting and not is_dead:
		for eff: MatrixEffect in active_effects:
			if eff.blocks_face:
				eff.stamp(buf, ctx)
				if glitch_intensity > 0.0:
					buf.apply_bit_flip_glitch(0.04 + (glitch_intensity * 0.10), Color(1.0, 0.25, 0.2, 1.0))
				return

	# --- LAYER 1: Base Face ---
	var pats: Dictionary = DotMatrixPatterns.PATTERNS
	var behaviors: Array = expr_def.get("idle_behaviors", [])
	if is_dead and not is_booting:
		var dead_key: StringName = &"dead_triangle" if (int(dead_timer / 0.85) % 2 == 0) else &"dead_skull"
		buf.stamp_pattern(pats[dead_key], center_c - 12, center_r - 10, active_color)
	else:
		var left_pat: Array = pats[expr_def.get("left_eye", &"neutral_eye")]
		var right_pat: Array = pats[expr_def.get("right_eye", &"neutral_eye")]
		var mouth_pat: Array = pats[expr_def.get("mouth", &"neutral_mouth")]

		if is_booting:
			if boot_timer < 4.2:
				var spin_phase: int = int(boot_timer * 12.0) % 4
				left_pat = pats["spinner_%d" % spin_phase]
				right_pat = pats["spinner_%d" % spin_phase]
				mouth_pat = pats[&"wake_slit"]
			elif boot_timer < 4.45:
				left_pat = pats[&"blink_eye"]
				right_pat = pats[&"blink_eye"]
				mouth_pat = pats[&"neutral_mouth"]
		elif is_blinking:
			left_pat = pats[&"blink_eye"]
			right_pat = pats[&"blink_eye"]
		else:
			if behaviors.has(&"wink") and is_winking:
				if wink_side == 0:
					left_pat = pats[&"blink_eye"]
				else:
					right_pat = pats[&"blink_eye"]
			if behaviors.has(&"brow_flip") and skeptical_flipped:
				var tmp: Array = left_pat
				left_pat = right_pat
				right_pat = tmp

		buf.stamp_pattern(left_pat, left_eye_c, left_eye_r, active_color)
		buf.stamp_pattern(right_pat, right_eye_c, right_eye_r, active_color)
		if voice_level > 0.05 and not is_booting:
			_stamp_voice_mouth(buf, mouth_c, mouth_r, active_color)
		else:
			buf.stamp_pattern(mouth_pat, mouth_c, mouth_r, active_color)

	if not is_booting:
		if behaviors.has(&"sleep_zs"):
			for p: Dictionary in z_particles:
				buf.stamp_char(DotMatrixPatterns.FONT_3X5, String(p["char"]), int(p["col"]), int(p["row"]), active_color, DotMatrixBuffer.LAYER_AMBIENT)
		if behaviors.has(&"combat_chevrons"):
			var chevron_pulse: float = 0.6 + 0.4 * sin(idle_clock * 7.0)
			var chev_col: Color = Color(active_color.r, active_color.g, active_color.b, chevron_pulse)
			buf.stamp_text(DotMatrixPatterns.FONT_3X5, "<<<", 4, center_r - 2, chev_col)
			buf.stamp_text(DotMatrixPatterns.FONT_3X5, ">>>", buf.cols - 10, center_r - 2, chev_col)

	# --- LAYER 2: Passive Ambient Layer ---
	if ambient_enabled and not is_dead and not is_booting:
		_stamp_ambient_layer(buf, active_color, center_c, center_r)

	# --- LAYER 3: Active Composable MatrixEffects ---
	if not is_booting and not is_dead:
		for eff: MatrixEffect in active_effects:
			eff.stamp(buf, ctx)

	# --- LAYER 4: Matrix Glitch Pass ---
	var glitch_floor: float = float(expr_def.get("glitch_floor", 0.0))
	if glitch_intensity > 0.0 or glitch_floor > 0.0:
		var effective_glitch: float = maxf(glitch_intensity, glitch_floor)
		buf.apply_bit_flip_glitch(0.04 + (effective_glitch * 0.12), active_color)

func _resolve_expression_color(expr_def: Dictionary, primary_col: Color, combat_col: Color, glitch_col: Color, offline_col: Color) -> Color:
	var key: StringName = expr_def.get("color_key", &"primary")
	match key:
		&"dead":
			return Color(1.0, 0.15, 0.15, 1.0)
		&"combat":
			return combat_col
		&"offline":
			return offline_col
		&"glitch":
			return glitch_col
	if glitch_intensity > 0.0:
		return glitch_col
	return primary_col

func _stamp_voice_mouth(buf: DotMatrixBuffer, mouth_c: int, mouth_r: int, col: Color) -> void:
	var mid_r: int = 2
	for c in range(20):
		var edge_atten: float = 1.0 - absf(float(c) - 9.5) / 11.0
		var wave: float = 0.5 + 0.5 * sin(float(c) * 0.85 + idle_clock * 22.0)
		var bar_half_h: int = int(round(voice_level * edge_atten * (1.2 + wave * 1.3)))
		for dr in range(-bar_half_h, bar_half_h + 1):
			var rr: int = clampi(mid_r + dr, 0, 4)
			buf.set_pixel(mouth_c + c, mouth_r + rr, col, DotMatrixBuffer.LAYER_BASE_FACE)

func _stamp_ambient_layer(buf: DotMatrixBuffer, base_col: Color, center_c: int, center_r: int) -> void:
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

	var bin_col: Color = Color(base_col.r, base_col.g, base_col.b, 0.28)
	for d: Dictionary in _binary_drops:
		var dc: int = int(d["c"])
		var dr: int = int(round(float(d["r"])))
		if absi(dc - center_c) < 16 and absi(dr - center_r) < 12:
			continue
		buf.stamp_char(DotMatrixPatterns.FONT_3X5, String(d["bit"]), dc, dr, bin_col, DotMatrixBuffer.LAYER_AMBIENT)

	if is_concentrating:
		var pulse: float = 0.35 + 0.55 * (0.5 + 0.5 * sin(_ambient_time * 5.0))
		var conc_col: Color = Color(1.0, 0.35, 0.65, pulse)
		for corner in [Vector2i(1, 1), Vector2i(buf.cols - 2, 1), Vector2i(1, buf.rows - 2), Vector2i(buf.cols - 2, buf.rows - 2)]:
			buf.blend_pixel(corner.x, corner.y, conc_col, 1.0, DotMatrixBuffer.LAYER_AMBIENT, 0.0)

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
	if FONT_IBM_CONV:
		canvas.draw_string(FONT_IBM_CONV, logo_center + Vector2(0, 114), "ANITRON DYNAMICS", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, logo_col)
		canvas.draw_string(FONT_IBM_CONV, logo_center + Vector2(0, 132), "GRIDRUNNER NEURAL BIOS v4.7.1", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(logo_col.r, logo_col.g, logo_col.b, 0.75))
		canvas.draw_string(FONT_IBM_CONV, logo_center + Vector2(0, 148), "COPYRIGHT (C) 1984 ANITRON ALL RIGHTS RESERVED", HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(logo_col.r, logo_col.g, logo_col.b, 0.45))
