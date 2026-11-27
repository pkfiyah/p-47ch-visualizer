class_name DotMatrixBuffer
extends RefCounted

## Unified physical LED dot-matrix buffer and single-pass renderer.
## Stores per-cell color/intensity and layer ownership so base expressions,
## passive ambient effects, active spell FX, and glitch passes compose cleanly.

const LAYER_EMPTY: int = 0
const LAYER_BASE_FACE: int = 1
const LAYER_AMBIENT: int = 2
const LAYER_ACTIVE_FX: int = 3

var cols: int = 0
var rows: int = 0
var total_pixels: int = 0
var cells: PackedColorArray = PackedColorArray()
var layer_mask: PackedByteArray = PackedByteArray()

func resize_and_clear(p_cols: int, p_rows: int) -> void:
	cols = maxi(1, p_cols)
	rows = maxi(1, p_rows)
	total_pixels = cols * rows
	if cells.size() != total_pixels:
		cells.resize(total_pixels)
	if layer_mask.size() != total_pixels:
		layer_mask.resize(total_pixels)
	cells.fill(Color(0.0, 0.0, 0.0, 0.0))
	layer_mask.fill(LAYER_EMPTY)

func get_cell_layer(c: int, r: int) -> int:
	if c < 0 or c >= cols or r < 0 or r >= rows:
		return LAYER_EMPTY
	return int(layer_mask[r * cols + c])

func set_pixel(c: int, r: int, col: Color, layer: int = LAYER_BASE_FACE) -> void:
	if c < 0 or c >= cols or r < 0 or r >= rows:
		return
	var idx: int = r * cols + c
	cells[idx] = col
	layer_mask[idx] = layer

func clear_pixel(c: int, r: int) -> void:
	if c < 0 or c >= cols or r < 0 or r >= rows:
		return
	var idx: int = r * cols + c
	cells[idx] = Color(0.0, 0.0, 0.0, 0.0)
	layer_mask[idx] = LAYER_EMPTY

func blend_pixel(c: int, r: int, col: Color, alpha_mul: float = 1.0, layer: int = LAYER_ACTIVE_FX, face_tint_strength: float = 0.65) -> void:
	if c < 0 or c >= cols or r < 0 or r >= rows:
		return
	var a: float = clampf(col.a * alpha_mul, 0.0, 1.0)
	if a <= 0.01:
		return
	var idx: int = r * cols + c
	var existing: Color = cells[idx]
	var cur_layer: int = int(layer_mask[idx])
	
	if cur_layer == LAYER_BASE_FACE:
		var tinted: Color = existing.lerp(Color(col.r, col.g, col.b, existing.a), clampf(a * face_tint_strength, 0.0, 1.0))
		cells[idx] = tinted
	elif a >= existing.a:
		cells[idx] = Color(col.r, col.g, col.b, a)
		layer_mask[idx] = layer

func stamp_pattern(pattern: Array, start_c: int, start_r: int, col: Color, layer: int = LAYER_BASE_FACE) -> void:
	for r: int in range(pattern.size()):
		var row_str: String = pattern[r]
		for c: int in range(row_str.length()):
			if row_str[c] == "1":
				set_pixel(start_c + c, start_r + r, col, layer)

func stamp_char(font_map: Dictionary, char_key: String, start_c: int, start_r: int, col: Color, layer: int = LAYER_BASE_FACE) -> void:
	if font_map.has(char_key):
		stamp_pattern(font_map[char_key], start_c, start_r, col, layer)

func stamp_text(font_map: Dictionary, text: String, start_c: int, start_r: int, col: Color, letter_spacing: int = 1, layer: int = LAYER_BASE_FACE) -> void:
	var cur_c: int = start_c
	for i in range(text.length()):
		var ch: String = text[i]
		if ch == " ":
			cur_c += 3
			continue
		if font_map.has(ch):
			var pat: Array = font_map[ch]
			stamp_pattern(pat, cur_c, start_r, col, layer)
			var w: int = String(pat[0]).length() if pat.size() > 0 else 3
			cur_c += w + letter_spacing

func apply_rainbow_face_ripple(timer: float, intensity: float) -> void:
	if intensity <= 0.001:
		return
	var blend_amt: float = clampf(intensity * 0.75, 0.0, 1.0)
	for r: int in range(rows):
		var row_off: int = r * cols
		for c: int in range(cols):
			var idx: int = row_off + c
			if layer_mask[idx] == LAYER_BASE_FACE and cells[idx].a > 0.01:
				var hue: float = fmod(float(c) * 0.035 + float(r) * 0.02 + timer * 2.8, 1.0)
				var rainbow_c: Color = Color.from_hsv(hue, 0.9, 1.0)
				var base_c: Color = cells[idx]
				cells[idx] = base_c.lerp(Color(rainbow_c.r, rainbow_c.g, rainbow_c.b, base_c.a), blend_amt)

func apply_bit_flip_glitch(chance: float, glitch_col: Color) -> void:
	if chance <= 0.0:
		return
	for idx in range(total_pixels):
		if randf() < chance:
			if layer_mask[idx] == LAYER_EMPTY:
				cells[idx] = glitch_col
				layer_mask[idx] = LAYER_BASE_FACE
			else:
				cells[idx] = Color(0.0, 0.0, 0.0, 0.0)
				layer_mask[idx] = LAYER_EMPTY

func render_to_canvas(
	canvas: Control,
	start_x: float,
	start_y: float,
	dot_radius: float,
	dot_spacing: float,
	unlit_color: Color,
	suppress_unlit: bool = false
) -> void:
	for r: int in range(rows):
		var row_offset: int = r * cols
		var py: float = start_y + float(r) * dot_spacing
		for c: int in range(cols):
			var px: float = start_x + float(c) * dot_spacing
			var pos: Vector2 = Vector2(px, py)
			var idx: int = row_offset + c
			var col: Color = cells[idx]
			var layer: int = int(layer_mask[idx])
			
			if layer != LAYER_EMPTY and col.a > 0.01:
				if layer == LAYER_BASE_FACE:
					canvas.draw_circle(pos, dot_radius * 1.5, Color(col.r, col.g, col.b, 0.25 * col.a))
					canvas.draw_circle(pos, dot_radius, col)
				else:
					var fx_a: float = clampf(col.a, 0.0, 1.0)
					canvas.draw_circle(pos, dot_radius * 1.45, Color(col.r, col.g, col.b, 0.22 * fx_a))
					canvas.draw_circle(pos, dot_radius * lerpf(0.75, 1.0, fx_a), col)
			elif not suppress_unlit:
				canvas.draw_circle(pos, dot_radius * 0.6, unlit_color)
