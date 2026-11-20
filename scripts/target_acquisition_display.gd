class_name TargetAcquisitionDisplay
extends Control

## 2D Tactical Vector Radar for Spell & Combat Target Acquisition
## Features authentic phosphor CRT radar visuals: polar distance rings,
## rotating azimuth sweep line with phosphor persistence trail,
## multi-target lock-on brackets [T-01], [T-02], connecting vector vectors,
## and dynamic enemy classification filters (BIO, MECH, SELF, POINT).

@export var sweep_speed: float = 1.3  ## Radians per second for azimuth sweep
@export var radar_color: Color = Color(0.22, 0.92, 0.58, 1.0)  ## Phosphor green/cyan
@export var lock_color: Color = Color(1.0, 0.78, 0.22, 1.0)   ## Amber target lock
@export var alert_color: Color = Color(1.0, 0.35, 0.25, 1.0)  ## Red hostile pip
@export var self_color: Color = Color(0.25, 0.88, 1.0, 1.0)   ## Cyan defensive shield

# Telemetry HUD labels (overlay)
@onready var mode_label: Label = %ModeLabel
@onready var targets_label: Label = %TargetsLabel
@onready var range_label: Label = %RangeLabel
@onready var status_label: Label = %StatusLabel
@onready var radar_canvas: TargetRadarCanvas = find_child("RadarCanvas", true, false) as TargetRadarCanvas

var target_count: int = 1
var target_type: String = "CREATURE"
var target_filter: String = "BIO / CYBER"
var range_ft: int = 30
var raw_target_str: String = ""
var raw_range_str: String = ""

var _sweep_angle: float = 0.0
var _pulse_timer: float = 0.0
var _font: Font = null
var _is_self: bool = false
var _is_point: bool = false

# Pre-defined polar positions (angle in radians, normalized radius 0..1) for up to 8 targets
const TARGET_SLOTS: Array[Vector2] = [
	Vector2(0.66, 0.55),   # Slot 1: ~38 deg, 55% radius
	Vector2(2.48, 0.72),   # Slot 2: ~142 deg, 72% radius
	Vector2(5.06, 0.62),   # Slot 3: ~290 deg, 62% radius
	Vector2(1.31, 0.80),   # Slot 4: ~75 deg, 80% radius
	Vector2(3.66, 0.48),   # Slot 5: ~210 deg, 48% radius
	Vector2(5.85, 0.75),   # Slot 6: ~335 deg, 75% radius
	Vector2(4.20, 0.65),   # Slot 7: ~240 deg, 65% radius
	Vector2(1.85, 0.52),   # Slot 8: ~106 deg, 52% radius
]

func _ready() -> void:
	_font = load("res://fonts/Ac437_IBM_Conv.ttf")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not radar_canvas:
		radar_canvas = find_child("RadarCanvas", true, false) as TargetRadarCanvas
	if radar_canvas:
		radar_canvas.display_controller = self
	_update_hud_text()

func _process(delta: float) -> void:
	_sweep_angle = fmod(_sweep_angle + sweep_speed * delta, TAU)
	_pulse_timer = fmod(_pulse_timer + delta * 3.5, TAU)
	if radar_canvas:
		radar_canvas.queue_redraw()
	else:
		queue_redraw()

## Ingests raw target and range strings from spells database or character actions
func set_target_data(target_text: String, range_text: String = "30ft") -> void:
	raw_target_str = target_text
	raw_range_str = range_text
	
	var parsed: Dictionary = parse_target_specification(target_text, range_text)
	target_count = int(parsed.get("count", 1))
	target_type = str(parsed.get("type", "CREATURE"))
	target_filter = str(parsed.get("filter", "BIO / CYBER"))
	range_ft = int(parsed.get("range_ft", 30))
	_is_self = bool(parsed.get("is_self", false))
	_is_point = bool(parsed.get("is_point", false))
	
	_update_hud_text()
	if radar_canvas:
		radar_canvas.queue_redraw()
	else:
		queue_redraw()

func _update_hud_text() -> void:
	if mode_label:
		if _is_self:
			mode_label.text = "SYS: DEFENSE MATRIX // HOST PERIMETER"
		elif _is_point:
			mode_label.text = "SYS: VECTOR GRID // COORD PING"
		else:
			mode_label.text = "SYS: TACTICAL ACQUIRE // 2D RADAR"
			
	if targets_label:
		if _is_self:
			targets_label.text = "TARGET: SELF [CH-04 P-47CH]"
		elif target_count == 1:
			targets_label.text = "TARGET: SINGLE [%s]" % target_filter
		else:
			targets_label.text = "TARGETS: %d UNITS [%s]" % [target_count, target_filter]
			
	if range_label:
		if _is_self:
			range_label.text = "RANGE: ZERO (SELF) // POLAR 360°"
		else:
			range_label.text = "RANGE: %d FT // RADAR SPAN: 100%%" % range_ft
			
	if status_label:
		if _is_self:
			status_label.text = "LOCK: INTERNAL LINK // ACTIVE"
		else:
			status_label.text = "STATUS: LOCK ACQUIRED // AZIMUTH: TRACKING"

func _draw() -> void:
	if not radar_canvas:
		render_radar_canvas(self)

func render_radar_canvas(canvas: Control) -> void:
	var rect_size := canvas.size
	if rect_size.x < 10.0 or rect_size.y < 10.0:
		return
		
	var center := rect_size * 0.5
	var max_radius: float = minf(rect_size.x, rect_size.y) * 0.44
	if max_radius <= 5.0:
		return
		
	# 1. Dark CRT Scope Background
	canvas.draw_circle(center, max_radius, Color(0.012, 0.038, 0.032, 0.95))
	
	# 2. Polar Range Rings (4 equidistant rings: 25%, 50%, 75%, 100%)
	var ring_color := Color(radar_color.r, radar_color.g, radar_color.b, 0.28)
	var major_ring_color := Color(radar_color.r, radar_color.g, radar_color.b, 0.65)
	
	for i in range(1, 5):
		var frac := float(i) / 4.0
		var r := max_radius * frac
		var col := major_ring_color if i == 4 else ring_color
		var width := 1.5 if i == 4 else 1.0
		canvas.draw_arc(center, r, 0.0, TAU, 48, col, width)
		
		# Ring distance labels (e.g. 15ft, 30ft, 45ft, 60ft)
		if _font and not _is_self and i < 4:
			var dist_num: int = int(round(float(range_ft) * frac))
			var dist_str := "%dFT" % dist_num
			var str_pos := center + Vector2(4.0, -r + 11.0)
			canvas.draw_string(_font, str_pos, dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(radar_color.r, radar_color.g, radar_color.b, 0.5))

	# 3. Outer Rim Degree Ticks
	_draw_degree_ticks(canvas, center, max_radius)

	# 4. Crosshairs & Radial Spokes
	var spoke_color := Color(radar_color.r, radar_color.g, radar_color.b, 0.22)
	for a in [0.0, PI * 0.25, PI * 0.5, PI * 0.75]:
		var dir := Vector2(cos(a), sin(a))
		canvas.draw_line(center - dir * max_radius, center + dir * max_radius, spoke_color, 1.0)

	# 5. Rotating Azimuth Sweep Line & Phosphor Trail
	_draw_sweep(canvas, center, max_radius)

	# 6. Targets or Self Defensive Field
	if _is_self:
		_draw_self_matrix(canvas, center, max_radius)
	elif _is_point:
		_draw_point_target(canvas, center, max_radius)
	else:
		_draw_enemy_targets(canvas, center, max_radius)

	# 7. Center Crosshair
	canvas.draw_line(center - Vector2(5, 0), center + Vector2(5, 0), radar_color, 1.5)
	canvas.draw_line(center - Vector2(0, 5), center + Vector2(0, 5), radar_color, 1.5)

func _draw_degree_ticks(canvas: Control, center: Vector2, radius: float) -> void:
	var tick_color := Color(radar_color.r, radar_color.g, radar_color.b, 0.5)
	var major_color := Color(radar_color.r, radar_color.g, radar_color.b, 0.85)
	
	for d in range(0, 360, 15):
		var rad := deg_to_rad(float(d))
		var is_major: bool = (d % 45 == 0)
		var tick_len: float = 6.0 if is_major else 3.0
		var dir := Vector2(cos(rad), sin(rad))
		var p1 := center + dir * radius
		var p2 := center + dir * (radius - tick_len)
		canvas.draw_line(p1, p2, major_color if is_major else tick_color, 1.2 if is_major else 1.0)
		
		# Cardinal labels (000°, 090°, 180°, 270°)
		if is_major and _font and (d % 90 == 0):
			var deg_str := "%03d°" % d
			var text_offset := dir * (radius + 12.0)
			var text_pos := center + text_offset - Vector2(10.0, -4.0)
			canvas.draw_string(_font, text_pos, deg_str, HORIZONTAL_ALIGNMENT_CENTER, -1, 9, tick_color)

func _draw_sweep(canvas: Control, center: Vector2, radius: float) -> void:
	# Trailing wedge polygons simulating CRT persistence
	var trail_steps := 8
	var trail_angle := deg_to_rad(36.0)
	var step_angle := trail_angle / float(trail_steps)
	
	for s in range(trail_steps):
		var a1 := _sweep_angle - float(s + 1) * step_angle
		var a2 := _sweep_angle - float(s) * step_angle
		var alpha := lerpf(0.0, 0.16, 1.0 - (float(s) / float(trail_steps)))
		var wedge_pts := PackedVector2Array([
			center,
			center + Vector2(cos(a1), sin(a1)) * radius,
			center + Vector2(cos(a2), sin(a2)) * radius,
		])
		canvas.draw_polygon(wedge_pts, PackedColorArray([Color(radar_color.r, radar_color.g, radar_color.b, alpha)]))
		
	# Leading sweep vector line
	var sweep_dir := Vector2(cos(_sweep_angle), sin(_sweep_angle))
	canvas.draw_line(center, center + sweep_dir * radius, Color(radar_color.r, radar_color.g, radar_color.b, 0.95), 1.5)

func _draw_enemy_targets(canvas: Control, center: Vector2, max_radius: float) -> void:
	var count_to_draw := clampi(target_count, 1, TARGET_SLOTS.size())
	var pulse_scale := 1.0 + 0.12 * sin(_pulse_timer)
	
	for i in range(count_to_draw):
		var slot: Vector2 = TARGET_SLOTS[i]
		var angle: float = slot.x
		var norm_r: float = slot.y
		var pip_pos := center + Vector2(cos(angle), sin(angle)) * (max_radius * norm_r)
		
		# 1. Connecting dotted vector line from origin to target
		_draw_dashed_line(canvas, center, pip_pos, Color(lock_color.r, lock_color.g, lock_color.b, 0.35), 1.0, 4.0)
		
		# 2. Hostile / Target center pip
		canvas.draw_circle(pip_pos, 2.5, alert_color)
		
		# 3. Pulsing Lock-On Brackets [  ]
		var b_size := 9.0 * pulse_scale
		_draw_bracket(canvas, pip_pos, b_size, lock_color)
		
		# 4. Target Pip Index & Telemetry Label
		if _font:
			var pip_id_str := "[T-%02d]" % (i + 1)
			canvas.draw_string(_font, pip_pos + Vector2(10.0, -2.0), pip_id_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, lock_color)
			
			var dist_val: int = int(round(float(range_ft) * norm_r))
			var dist_str := "%dFT" % dist_val
			canvas.draw_string(_font, pip_pos + Vector2(10.0, 9.0), dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(radar_color.r, radar_color.g, radar_color.b, 0.75))

func _draw_bracket(canvas: Control, pos: Vector2, size_px: float, color: Color) -> void:
	var d := size_px
	var l := size_px * 0.45
	
	# Top-Left corner
	canvas.draw_line(pos + Vector2(-d, -d), pos + Vector2(-d + l, -d), color, 1.2)
	canvas.draw_line(pos + Vector2(-d, -d), pos + Vector2(-d, -d + l), color, 1.2)
	# Top-Right corner
	canvas.draw_line(pos + Vector2(d, -d), pos + Vector2(d - l, -d), color, 1.2)
	canvas.draw_line(pos + Vector2(d, -d), pos + Vector2(d, -d + l), color, 1.2)
	# Bottom-Left corner
	canvas.draw_line(pos + Vector2(-d, d), pos + Vector2(-d + l, d), color, 1.2)
	canvas.draw_line(pos + Vector2(-d, d), pos + Vector2(-d, d - l), color, 1.2)
	# Bottom-Right corner
	canvas.draw_line(pos + Vector2(d, d), pos + Vector2(d - l, d), color, 1.2)
	canvas.draw_line(pos + Vector2(d, d), pos + Vector2(d, d - l), color, 1.2)

func _draw_self_matrix(canvas: Control, center: Vector2, max_radius: float) -> void:
	# Concentric defensive shields around origin
	var pulse_r: float = 28.0 + 4.0 * sin(_pulse_timer * 1.5)
	canvas.draw_arc(center, pulse_r, 0.0, TAU, 32, self_color, 1.5)
	canvas.draw_arc(center, pulse_r + 8.0, 0.0, TAU, 32, Color(self_color.r, self_color.g, self_color.b, 0.4), 1.0)
	
	# Hexagonal perimeter nodes
	for h in range(6):
		var ang := deg_to_rad(float(h * 60)) + _pulse_timer * 0.2
		var p := center + Vector2(cos(ang), sin(ang)) * pulse_r
		canvas.draw_circle(p, 2.0, self_color)
		
	if _font:
		canvas.draw_string(_font, center + Vector2(-28.0, pulse_r + 20.0), "[HOST: LOCKED]", HORIZONTAL_ALIGNMENT_CENTER, -1, 10, self_color)

func _draw_point_target(canvas: Control, center: Vector2, max_radius: float) -> void:
	# Vector coordinate crosshair ping in quadrant
	var ping_pos := center + Vector2(max_radius * 0.4, -max_radius * 0.35)
	var pulse_r: float = 12.0 + 3.0 * sin(_pulse_timer * 2.0)
	canvas.draw_arc(ping_pos, pulse_r, 0.0, TAU, 24, alert_color, 1.2)
	canvas.draw_line(ping_pos - Vector2(16, 0), ping_pos + Vector2(16, 0), alert_color, 1.0)
	canvas.draw_line(ping_pos - Vector2(0, 16), ping_pos + Vector2(0, 16), alert_color, 1.0)
	_draw_dashed_line(canvas, center, ping_pos, Color(radar_color.r, radar_color.g, radar_color.b, 0.4), 1.0, 4.0)
	
	if _font:
		canvas.draw_string(_font, ping_pos + Vector2(12.0, -4.0), "[VECTOR PING]", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, alert_color)

func _draw_dashed_line(canvas: Control, from: Vector2, to: Vector2, color: Color, width: float, dash_len: float) -> void:
	var total_len := from.distance_to(to)
	if total_len <= 1.0:
		return
	var dir := (to - from).normalized()
	var cur := 0.0
	while cur < total_len:
		var step_end := minf(cur + dash_len, total_len)
		canvas.draw_line(from + dir * cur, from + dir * step_end, color, width)
		cur += dash_len * 2.0

## Static parser to break raw spell target/range strings into structured data
static func parse_target_specification(target_str: String, range_str: String) -> Dictionary:
	var res := {
		"count": 1,
		"type": "CREATURE",
		"filter": "BIO / CYBER",
		"range_ft": 30,
		"is_self": false,
		"is_point": false
	}
	
	var t_lower := target_str.to_lower().strip_edges()
	var r_lower := range_str.to_lower().strip_edges()
	
	# Range detection
	if r_lower.contains("touch"):
		res["range_ft"] = 5
	elif r_lower.contains("self"):
		res["range_ft"] = 0
	else:
		var r_num := _extract_first_number(r_lower)
		if r_num > 0:
			res["range_ft"] = r_num
			
	# Target detection
	if t_lower == "self" or r_lower == "self":
		res["is_self"] = true
		res["count"] = 0
		res["type"] = "SELF"
		res["filter"] = "HOST SYSTEM"
		return res
		
	if t_lower.contains("point"):
		res["is_point"] = true
		res["type"] = "POINT"
		res["filter"] = "VECTOR COORD"
		return res
		
	# Extract target count
	var explicit_num := _extract_first_number(t_lower)
	if explicit_num > 0:
		res["count"] = clampi(explicit_num, 1, 8)
	elif t_lower.contains("creatures") or t_lower.contains("targets"):
		# Plural creatures without explicit count (e.g. Magic Missile darts / visible creatures)
		res["count"] = 3
	else:
		res["count"] = 1
		
	# Classification filter
	if t_lower.contains("electronic") or t_lower.contains("device") or t_lower.contains("object"):
		res["filter"] = "BIO / OBJECT"
		res["type"] = "HYBRID"
	elif t_lower.contains("humanoid") or t_lower.contains("beast"):
		res["filter"] = "BIO-CLASSIFIED"
		res["type"] = "CREATURE"
	elif t_lower.contains("falling"):
		res["filter"] = "AERIAL / KINETIC"
		res["type"] = "CREATURE"
	elif t_lower.contains("willing"):
		res["filter"] = "ALLIED / WILLING"
		res["type"] = "CREATURE"
	else:
		res["filter"] = "BIO / CYBER"
		res["type"] = "CREATURE"
		
	return res

static func _extract_first_number(text: String) -> int:
	var num_str := ""
	for i in range(text.length()):
		var c := text[i]
		if c >= "0" and c <= "9":
			num_str += c
		elif num_str != "":
			break
	return int(num_str) if num_str != "" else 0
