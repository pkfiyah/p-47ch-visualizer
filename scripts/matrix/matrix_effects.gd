class_name MatrixEffects
extends RefCounted

## Concrete MatrixEffect implementations for spell casting, combat pulses, and grid spiking.

const OUTRUN_PALETTE: Array[Color] = [
	Color(1.0, 0.05, 0.55, 1.0), # Hot Pink / Magenta (#FF007F)
	Color(0.62, 0.12, 1.0, 1.0), # Electric Violet (#9D00FF)
	Color(0.0, 0.94, 1.0, 1.0),  # Bright Neon Cyan (#00F0FF)
	Color(1.0, 0.88, 0.1, 1.0)   # Laser Yellow (#FFE600)
]

class SpellCastEffect extends MatrixEffect:
	const CAST_DURATION: float = 1.65
	var mode: StringName = &"starstorm"
	var secondary_mode: StringName = &""
	var fx_scale: float = 1.0
	var palette: Array[Color] = OUTRUN_PALETTE
	var matrix_stars: Array[Dictionary] = []

	func _init(p_mode: StringName, p_secondary: StringName, p_scale: float, grid_cols: int, grid_rows: int, p_palette: Array[Color] = []) -> void:
		id = &"spell_cast"
		duration = CAST_DURATION
		mode = p_mode
		secondary_mode = p_secondary
		fx_scale = p_scale
		intensity = p_scale
		shader_cast_fx = p_scale
		shader_glitch = 0.45 * p_scale
		if not p_palette.is_empty():
			palette = p_palette
		if mode == &"starstorm" or secondary_mode == &"starstorm":
			_spawn_starstorm(grid_cols, grid_rows)

	func _spawn_starstorm(grid_cols: int, grid_rows: int) -> void:
		matrix_stars.clear()
		var cols_bound: float = float(maxi(grid_cols, 40))
		var rows_bound: float = float(maxi(grid_rows, 28))
		for i in range(18):
			var p_color: Color = palette[i % palette.size()]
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

	func step(delta: float, grid_cols: int, grid_rows: int) -> bool:
		if not super.step(delta, grid_cols, grid_rows):
			intensity = 0.0
			shader_cast_fx = 0.0
			return false
		var remaining: float = maxf(0.0, 1.0 - (elapsed / duration))
		intensity = fx_scale * pow(remaining, 1.6)
		shader_cast_fx = intensity
		shader_glitch = 0.0
		var cols_bound: float = float(maxi(grid_cols, 40))
		var rows_bound: float = float(maxi(grid_rows, 28))
		for s: Dictionary in matrix_stars:
			s["c"] = float(s["c"]) + float(s["vc"]) * delta
			s["r"] = float(s["r"]) + float(s["vr"]) * delta
			if float(s["c"]) > cols_bound + 4.0 or float(s["r"]) > rows_bound + 4.0:
				s["c"] = randf_range(-6.0, cols_bound * 0.7)
				s["r"] = randf_range(-6.0, 2.0)
		return true

	func stamp(buf: DotMatrixBuffer, ctx: Dictionary) -> void:
		if intensity <= 0.001:
			return
		buf.apply_rainbow_face_ripple(elapsed, intensity)
		_stamp_mode(buf, mode, ctx)
		if secondary_mode != &"":
			_stamp_mode(buf, secondary_mode, ctx)

	func _stamp_mode(buf: DotMatrixBuffer, fx_mode: StringName, ctx: Dictionary) -> void:
		var le_c: int = int(ctx.get("left_eye_c", 0))
		var le_r: int = int(ctx.get("left_eye_r", 0))
		var re_c: int = int(ctx.get("right_eye_c", 0))
		var re_r: int = int(ctx.get("right_eye_r", 0))
		var cx: int = int(ctx.get("center_c", buf.cols / 2))
		var cy: int = int(ctx.get("center_r", buf.rows / 2))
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
			buf.blend_pixel(head_c, head_r, Color(1.0, 1.0, 1.0, 1.0), intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			if int(elapsed * 14.0) % 3 == 0:
				buf.blend_pixel(head_c - 1, head_r, base_col, 0.55 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(head_c + 1, head_r, base_col, 0.55 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(head_c, head_r - 1, base_col, 0.55 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(head_c, head_r + 1, base_col, 0.55 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			for t in range(1, trail_len + 1):
				var tc: int = int(round(hc - dir.x * float(t)))
				var tr: int = int(round(hr - dir.y * float(t)))
				var fade: float = 1.0 - (float(t) / float(trail_len + 1))
				buf.blend_pixel(tc, tr, base_col, fade * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

	func _fx_diamond_burst(buf: DotMatrixBuffer, cx: int, cy: int) -> void:
		var max_dist: float = float(cx + cy)
		var wave_speed: float = 34.0
		var band_spacing: float = 7.0
		for r in range(buf.rows):
			var dy: int = absi(r - cy)
			for c in range(buf.cols):
				var manhattan: float = float(absi(c - cx) + dy)
				var phase: float = fmod(manhattan - elapsed * wave_speed + 100.0, band_spacing)
				if phase < 2.2:
					var band_idx: int = int((manhattan - elapsed * wave_speed + 100.0) / band_spacing)
					var col: Color = palette[absi(band_idx) % palette.size()]
					var edge_fade: float = 1.0 - (manhattan / maxf(1.0, max_dist)) * 0.35
					buf.blend_pixel(c, r, col, edge_fade * 0.9 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

	func _fx_eye_ripple(buf: DotMatrixBuffer, lc: int, lr: int, rc: int, rr: int) -> void:
		var speed: float = 22.0
		var spacing: float = 6.5
		for r in range(buf.rows):
			for c in range(buf.cols):
				var dl: float = Vector2(float(c - lc), float(r - lr)).length()
				var dr: float = Vector2(float(c - rc), float(r - rr)).length()
				var d_min: float = minf(dl, dr)
				var phase: float = fmod(d_min - elapsed * speed + 100.0, spacing)
				if phase < 1.65 and d_min > 3.5:
					var ring_idx: int = int((d_min - elapsed * speed + 100.0) / spacing)
					var col: Color = palette[absi(ring_idx) % palette.size()]
					var falloff: float = clampf(1.0 - (d_min / 34.0), 0.15, 1.0)
					buf.blend_pixel(c, r, col, falloff * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

	func _fx_plasma_ribbons(buf: DotMatrixBuffer) -> void:
		for band in range(3):
			var col: Color = palette[band % palette.size()]
			var freq: float = 0.22 + float(band) * 0.08
			var speed: float = 6.5 + float(band) * 1.8
			var y_base: float = float(buf.rows) * (0.25 + float(band) * 0.25)
			var amp: float = float(buf.rows) * 0.18
			for c in range(buf.cols):
				var wave_r: int = int(round(y_base + sin(float(c) * freq + elapsed * speed + float(band) * 2.1) * amp))
				buf.blend_pixel(c, wave_r, col, 0.95 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(c, wave_r - 1, col, 0.5 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(c, wave_r + 1, col, 0.5 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

	func _fx_kaleidoscope(buf: DotMatrixBuffer, cx: int, cy: int) -> void:
		var spin: float = elapsed * 4.5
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
				var box_phase: float = fmod(pulse_box - elapsed * 18.0 + 100.0, 8.0)
				if spoke_val > 0.92 or box_phase < 1.3:
					var pal_idx: int = int(dist * 0.2 + elapsed * 4.0) % palette.size()
					buf.blend_pixel(c, r, palette[pal_idx], 0.85 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)

	func _fx_scan_cascade(buf: DotMatrixBuffer) -> void:
		var bar_r1: int = int(fmod(elapsed * 42.0, float(buf.rows)))
		var bar_r2: int = (buf.rows - 1) - bar_r1
		for c in range(buf.cols):
			buf.blend_pixel(c, bar_r1, palette[2 % palette.size()], 0.9 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(c, bar_r2, palette[0], 0.85 * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)
		for col_step in range(0, buf.cols, 4):
			var drop_r: int = int(fmod(elapsed * (24.0 + float((col_step * 7) % 15)) + float(col_step * 3), float(buf.rows + 6)))
			var pal_col: Color = palette[(col_step / 4) % palette.size()]
			for t in range(4):
				buf.blend_pixel(col_step, drop_r - t, pal_col, (1.0 - float(t) * 0.25) * intensity, DotMatrixBuffer.LAYER_ACTIVE_FX)


class DamagePulseEffect extends MatrixEffect:
	const PULSE_DURATION: float = 0.65

	func _init(is_critical: bool) -> void:
		id = &"damage_pulse"
		duration = PULSE_DURATION
		intensity = 1.0
		shader_glitch = 0.85 if is_critical else 0.5

	func step(delta: float, grid_cols: int, grid_rows: int) -> bool:
		if not super.step(delta, grid_cols, grid_rows):
			intensity = 0.0
			return false
		intensity = maxf(0.0, 1.0 - (elapsed / duration))
		shader_glitch = 0.0
		return true

	func stamp(buf: DotMatrixBuffer, ctx: Dictionary) -> void:
		if intensity <= 0.01:
			return
		var center_r: int = int(ctx.get("center_r", buf.rows / 2))
		var wave_r: int = int(round(float(center_r) + (elapsed / duration) * float(buf.rows) * 0.55))
		var wave_r2: int = int(round(float(center_r) - (elapsed / duration) * float(buf.rows) * 0.55))
		var dmg_col: Color = Color(1.0, 0.18, 0.12, intensity)
		for c in range(buf.cols):
			buf.blend_pixel(c, wave_r, dmg_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(c, wave_r2, dmg_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)


class HealPulseEffect extends MatrixEffect:
	const PULSE_DURATION: float = 0.65

	func _init() -> void:
		id = &"heal_pulse"
		duration = PULSE_DURATION
		intensity = 1.0

	func step(delta: float, grid_cols: int, grid_rows: int) -> bool:
		if not super.step(delta, grid_cols, grid_rows):
			intensity = 0.0
			return false
		intensity = maxf(0.0, 1.0 - (elapsed / duration))
		return true

	func stamp(buf: DotMatrixBuffer, _ctx: Dictionary) -> void:
		if intensity <= 0.01:
			return
		var sweep_r: int = int(round(float(buf.rows - 1) * (1.0 - (elapsed / duration))))
		var heal_col: Color = Color(0.15, 1.0, 0.65, intensity)
		for c in range(buf.cols):
			buf.blend_pixel(c, sweep_r, heal_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(c, sweep_r + 1, heal_col, 0.5, DotMatrixBuffer.LAYER_ACTIVE_FX)


class GridSpikeEffect extends MatrixEffect:
	const SUCCESS_DURATION: float = 2.8
	const FAIL_DURATION: float = 3.2

	var phase: int = 0 # 0 = defrag active, 1 = success, -1 = fail
	var _tear_particles: Array[Dictionary] = []
	var _tear_spawn_timer: float = 0.0

	func _init() -> void:
		id = &"grid_spike"
		duration = -1.0
		blocks_face = true

	func resolve(success: bool) -> void:
		phase = 1 if success else -1
		elapsed = 0.0
		duration = SUCCESS_DURATION if success else FAIL_DURATION
		_tear_particles.clear()
		_tear_spawn_timer = 0.0
		if not success:
			shader_glitch = 0.55

	func step(delta: float, grid_cols: int, grid_rows: int) -> bool:
		if not super.step(delta, grid_cols, grid_rows):
			_tear_particles.clear()
			return false
		shader_glitch = 0.0
		if phase == -1:
			_step_tear_particles(delta, grid_cols, grid_rows)
		return true

	func _step_tear_particles(delta: float, grid_cols: int, grid_rows: int) -> void:
		var center_c: int = grid_cols / 2
		var center_r: int = grid_rows / 2
		_tear_spawn_timer -= delta
		if _tear_spawn_timer <= 0.0:
			_tear_spawn_timer = 0.22
			var start_r: float = float(center_r - 2)
			_tear_particles.append({"c": float(center_c - 10), "r": start_r, "vr": randf_range(9.0, 12.0)})
			_tear_particles.append({"c": float(center_c + 8), "r": start_r, "vr": randf_range(9.0, 12.0)})
		var i: int = _tear_particles.size() - 1
		while i >= 0:
			var t: Dictionary = _tear_particles[i]
			t["r"] = float(t["r"]) + float(t["vr"]) * delta
			if float(t["r"]) >= float(grid_rows - 1):
				_tear_particles.remove_at(i)
			i -= 1

	func stamp(buf: DotMatrixBuffer, ctx: Dictionary) -> void:
		var cx: int = int(ctx.get("center_c", buf.cols / 2))
		var cy: int = int(ctx.get("center_r", buf.rows / 2))
		var font_3x5: Dictionary = ctx.get("font_3x5", DotMatrixPatterns.FONT_3X5)
		var patterns: Dictionary = ctx.get("patterns", DotMatrixPatterns.PATTERNS)
		if phase == 0:
			_stamp_defrag(buf, font_3x5)
		elif phase == 1:
			_stamp_success(buf, cx, cy, font_3x5)
		else:
			_stamp_fail(buf, cx, cy, font_3x5, patterns)

	func _stamp_defrag(buf: DotMatrixBuffer, font_3x5: Dictionary) -> void:
		var cyan: Color = Color(0.0, 0.95, 1.0, 1.0)
		var amber: Color = Color(1.0, 0.78, 0.15, 1.0)
		var magenta: Color = Color(1.0, 0.08, 0.55, 1.0)
		var green: Color = Color(0.15, 1.0, 0.55, 1.0)
		var dim_cyan: Color = Color(0.0, 0.45, 0.55, 0.45)

		buf.stamp_text(font_3x5, "SPIKE", 2, 1, cyan, 1, DotMatrixBuffer.LAYER_ACTIVE_FX)
		if buf.cols >= 44:
			buf.stamp_text(font_3x5, "DEFRAG", buf.cols - 26, 1, amber, 1, DotMatrixBuffer.LAYER_ACTIVE_FX)
		var spin_phase: int = int(elapsed * 10.0) % 4
		var pulse_col: Color = green if (spin_phase % 2 == 0) else amber
		buf.set_pixel(buf.cols - 2, 3, pulse_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
		buf.set_pixel(buf.cols - 3, 3, pulse_col, DotMatrixBuffer.LAYER_ACTIVE_FX)

		for c in range(1, buf.cols - 1):
			buf.set_pixel(c, 7, dim_cyan, DotMatrixBuffer.LAYER_AMBIENT)

		var grid_top: int = 9
		var grid_bottom: int = buf.rows - 7
		var block_cols: int = maxi(1, (buf.cols - 4) / 3)
		var block_rows: int = maxi(1, (grid_bottom - grid_top) / 3)
		var total_blocks: int = block_cols * block_rows

		var pass_dur: float = 4.2
		var pass_idx: int = int(elapsed / pass_dur)
		var pass_prog: float = fmod(elapsed, pass_dur) / pass_dur
		var head_idx: int = int(pass_prog * float(total_blocks))

		for br in range(block_rows):
			for bc in range(block_cols):
				var idx: int = br * block_cols + bc
				var px: int = 2 + bc * 3
				var py: int = grid_top + br * 3
				var seed_val: int = (idx * 37 + pass_idx * 17) % 11
				var block_col: Color = dim_cyan
				if idx == head_idx or idx == head_idx - 1:
					block_col = Color(1.0, 1.0, 1.0, 1.0)
				elif idx < head_idx:
					block_col = green if (seed_val % 4 == 0) else cyan
				else:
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

	func _stamp_success(buf: DotMatrixBuffer, cx: int, cy: int, font_3x5: Dictionary) -> void:
		var green: Color = Color(0.1, 1.0, 0.55, 1.0)
		var cyan: Color = Color(0.0, 0.95, 1.0, 1.0)
		var fade: float = clampf(1.0 - maxf(0.0, (elapsed - (SUCCESS_DURATION - 0.5)) / 0.5), 0.0, 1.0)
		var wave_r: float = elapsed * 30.0
		for r in range(buf.rows):
			for c in range(buf.cols):
				var d: float = float(absi(c - cx) + absi(r - cy))
				if absf(d - wave_r) < 1.8:
					buf.blend_pixel(c, r, cyan, 0.85 * fade, DotMatrixBuffer.LAYER_ACTIVE_FX)
				elif d < wave_r and int(d) % 6 == 0:
					buf.blend_pixel(c, r, green, 0.25 * fade, DotMatrixBuffer.LAYER_AMBIENT)

		var blink: bool = int(elapsed * 7.0) % 2 == 0
		var text_col: Color = Color(green.r, green.g, green.b, fade)
		var accent_col: Color = Color(cyan.r, cyan.g, cyan.b, fade) if blink else text_col
		buf.stamp_text(font_3x5, "ACCESS", cx - 12, cy - 5, text_col, 1, DotMatrixBuffer.LAYER_BASE_FACE)
		buf.stamp_text(font_3x5, "OK", cx - 4, cy + 2, accent_col, 1, DotMatrixBuffer.LAYER_BASE_FACE)

		for i in range(5):
			buf.set_pixel(2 + i, 2, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(2, 2 + i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(buf.cols - 3 - i, 2, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(buf.cols - 3, 2 + i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(2 + i, buf.rows - 3, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(2, buf.rows - 3 - i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(buf.cols - 3 - i, buf.rows - 3, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.set_pixel(buf.cols - 3, buf.rows - 3 - i, accent_col, DotMatrixBuffer.LAYER_ACTIVE_FX)

	func _stamp_fail(buf: DotMatrixBuffer, cx: int, cy: int, font_3x5: Dictionary, patterns: Dictionary) -> void:
		var face_col: Color = Color(1.0, 0.55, 0.2, 1.0)
		var tear_col: Color = Color(0.25, 0.85, 1.0, 1.0)
		var err_col: Color = Color(1.0, 0.2, 0.2, 1.0)
		var jitter_y: int = 1 if int(elapsed * 8.0) % 2 == 0 else 0
		buf.stamp_pattern(patterns[&"crying_eye"], cx - 14, cy - 8 + jitter_y, face_col)
		buf.stamp_pattern(patterns[&"crying_eye"], cx + 4, cy - 8 + jitter_y, face_col)
		buf.stamp_pattern(patterns[&"crying_mouth"], cx - 10, cy + 6, face_col)
		for p: Dictionary in _tear_particles:
			var tc: int = int(round(float(p["c"])))
			var tr: int = int(round(float(p["r"])))
			buf.blend_pixel(tc, tr, tear_col, 1.0, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.blend_pixel(tc, tr - 1, tear_col, 0.55, DotMatrixBuffer.LAYER_ACTIVE_FX)
		if int(elapsed * 6.0) % 2 == 0:
			buf.stamp_char(font_3x5, "!", 2, 2, err_col, DotMatrixBuffer.LAYER_ACTIVE_FX)
			buf.stamp_char(font_3x5, "!", buf.cols - 4, 2, err_col, DotMatrixBuffer.LAYER_ACTIVE_FX)


class CombatTransitionEffect extends MatrixEffect:
	const TRANSITION_DURATION: float = 0.75
	var entering: bool = true

	func _init(p_entering: bool) -> void:
		id = &"combat_transition"
		duration = TRANSITION_DURATION
		entering = p_entering
		intensity = 1.0
		shader_glitch = 0.35 if p_entering else 0.15

	func step(delta: float, grid_cols: int, grid_rows: int) -> bool:
		if not super.step(delta, grid_cols, grid_rows):
			intensity = 0.0
			shader_glitch = 0.0
			return false
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		intensity = 1.0 - pow(t, 1.8)
		shader_glitch = 0.0
		return true

	func stamp(buf: DotMatrixBuffer, ctx: Dictionary) -> void:
		if intensity <= 0.01:
			return
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		var base_col: Color = Color(1.0, 0.58, 0.12, intensity) if entering else Color(0.0, 0.95, 1.0, intensity)
		var cy: int = int(ctx.get("center_r", buf.rows / 2))

		if entering:
			# Dual tactical scan bars converging toward center
			var half_h: float = float(buf.rows) * 0.5
			var sweep_offset: int = int(round(half_h * (1.0 - t)))
			var top_r: int = cy - sweep_offset
			var bot_r: int = cy + sweep_offset
			for c in range(buf.cols):
				buf.blend_pixel(c, top_r, base_col, 0.85, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(c, bot_r, base_col, 0.85, DotMatrixBuffer.LAYER_ACTIVE_FX)
			# Crisp corner brackets pulsing during lock-in
			var bracket_len: int = maxi(3, int(round(6.0 * (1.0 - t * 0.5))))
			for i in range(bracket_len):
				buf.blend_pixel(1 + i, 1, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(1, 1 + i, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(buf.cols - 2 - i, 1, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(buf.cols - 2, 1 + i, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(1 + i, buf.rows - 2, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(1, buf.rows - 2 - i, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(buf.cols - 2 - i, buf.rows - 2, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(buf.cols - 2, buf.rows - 2 - i, base_col, 0.9, DotMatrixBuffer.LAYER_ACTIVE_FX)
		else:
			# Calm top-to-bottom stand-down scanline sweep
			var sweep_r: int = int(round(float(buf.rows - 1) * t))
			for c in range(buf.cols):
				buf.blend_pixel(c, sweep_r, base_col, 0.75, DotMatrixBuffer.LAYER_ACTIVE_FX)
				buf.blend_pixel(c, sweep_r - 1, base_col, 0.35, DotMatrixBuffer.LAYER_ACTIVE_FX)
