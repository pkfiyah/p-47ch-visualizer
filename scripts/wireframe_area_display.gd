class_name WireframeAreaDisplay
extends Control

## 3D Spinning Wireframe Area Visualizer
## Renders tactical geometric spell shapes (Cube, Sphere, Cone, Cylinder, Line, Reticle)
## using authentic retro CRT phosphor vector lines via ImmediateMesh and SubViewport.
## Camera auto-frames to the active shape's bounding radius so nothing is ever clipped.

const COLOR_PHOSPHOR_CYAN: Color = Color(0.0, 0.95, 1.0, 1.0)
const COLOR_PHOSPHOR_GREEN: Color = Color(0.1, 1.0, 0.45, 1.0)
const COLOR_PHOSPHOR_AMBER: Color = Color(1.0, 0.75, 0.15, 1.0)
const COLOR_GRID: Color = Color(0.0, 0.35, 0.45, 0.5)

## Camera pitch angle (degrees) for the turntable view
const CAMERA_PITCH_DEG: float = 25.0
## Fraction of viewport half-height the shape should occupy (1.0 = fills viewport, 0.75 = 25% padding)
const CAMERA_FIT_SCALE: float = 0.70
## Vertical FOV used for framing math (should match Camera3D fov in scene)
const CAMERA_VFOV_DEG: float = 42.0

@onready var viewport: SubViewport = $SubViewportContainer/SubViewport
@onready var camera: Camera3D = $SubViewportContainer/SubViewport/Camera3D
@onready var pivot: Node3D = $SubViewportContainer/SubViewport/Pivot3D
@onready var shape_mesh_instance: MeshInstance3D = $SubViewportContainer/SubViewport/Pivot3D/ShapeMeshInstance
@onready var grid_mesh_instance: MeshInstance3D = $SubViewportContainer/SubViewport/GridMeshInstance

@onready var hud_overlay: Control = $HudOverlay
@onready var label_title: Label = %LabelTitle
@onready var label_shape: Label = %LabelShape
@onready var label_dimensions: Label = %LabelDimensions
@onready var label_telemetry: Label = %LabelTelemetry

@export var show_hud_overlay: bool = false

var active_shape: String = "cube"
var active_size_ft: int = 20
var active_origin: String = "point"

var _turntable_speed: float = 0.65
var _shape_material: StandardMaterial3D = null
var _grid_material: StandardMaterial3D = null
var _auto_hide_timer: SceneTreeTimer = null

## Bounding radius of the currently rendered geometry (used for camera framing)
var _current_bounding_radius: float = 1.4

func _ready() -> void:
	if hud_overlay:
		hud_overlay.visible = show_hud_overlay
	_init_materials()
	_build_grid_mesh()
	set_shape(active_shape, active_size_ft, active_origin)
	
	if not Engine.is_editor_hint():
		StateManager.spell_cast_executed.connect(_on_spell_cast_executed)
		# Re-frame camera whenever container is resized
		resized.connect(_update_camera_framing)

func _process(delta: float) -> void:
	if pivot:
		pivot.rotate_y(delta * _turntable_speed)
		if label_telemetry:
			var deg := int(fposmod(rad_to_deg(pivot.rotation.y), 360.0))
			label_telemetry.text = "AZIMUTH: %03d° // ELEV: +25° // GRID: 5-FT" % deg

func _init_materials() -> void:
	_shape_material = StandardMaterial3D.new()
	_shape_material.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	_shape_material.albedo_color = COLOR_PHOSPHOR_CYAN
	_shape_material.render_priority = 1
	
	_grid_material = StandardMaterial3D.new()
	_grid_material.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	_grid_material.albedo_color = COLOR_GRID
	_grid_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grid_material.render_priority = 0

func _build_grid_mesh() -> void:
	if not grid_mesh_instance:
		return
		
	var imm := ImmediateMesh.new()
	imm.surface_begin(Mesh.PRIMITIVE_LINES, _grid_material)
	
	var grid_half: float = 2.5
	var step: float = 0.5
	var y_pos: float = -1.2
	
	# XZ plane grid lines
	var curr: float = -grid_half
	while curr <= grid_half + 0.001:
		imm.surface_add_vertex(Vector3(curr, y_pos, -grid_half))
		imm.surface_add_vertex(Vector3(curr, y_pos, grid_half))
		imm.surface_add_vertex(Vector3(-grid_half, y_pos, curr))
		imm.surface_add_vertex(Vector3(grid_half, y_pos, curr))
		curr += step
		
	imm.surface_end()
	grid_mesh_instance.mesh = imm

func set_shape(shape_type: String, size_ft: int = 20, origin_type: String = "point") -> void:
	active_shape = shape_type.to_lower()
	active_size_ft = maxi(5, size_ft)
	active_origin = origin_type.to_lower()
	
	_update_hud_labels()
	_render_shape_wireframe()
	_update_camera_framing()

func _update_hud_labels() -> void:
	if label_title:
		label_title.text = "[ SPATIAL GEOMETRY ENGINE // TACTICAL RADAR ]"
	if label_shape:
		label_shape.text = "SHAPE: %s" % active_shape.to_upper()
	if label_dimensions:
		label_dimensions.text = "DIM: %d-FT // ORIGIN: %s" % [active_size_ft, active_origin.to_upper()]

## Dynamically positions the camera so the shape fully fits inside the viewport
## with consistent padding, regardless of container aspect ratio.
func _update_camera_framing() -> void:
	if not camera:
		return
	
	var vp_size: Vector2 = size
	if vp_size.x < 1.0 or vp_size.y < 1.0:
		# Not laid out yet — defer until next frame
		await get_tree().process_frame
		vp_size = size
	
	# Aspect ratio of this Control container (the visible window, not the SubViewport texture)
	var aspect: float = vp_size.x / maxf(vp_size.y, 1.0)
	
	# Half-FOV in radians (vertical)
	var vfov_half_rad: float = deg_to_rad(CAMERA_VFOV_DEG * 0.5)
	
	# Horizontal half-FOV derived from aspect
	var hfov_half_rad: float = atan(tan(vfov_half_rad) * aspect)
	
	# The camera must frame the bounding sphere from the most constrained axis
	var limiting_half_fov: float = minf(vfov_half_rad, hfov_half_rad)
	
	# Distance needed so bounding_radius subtends limiting_half_fov with CAMERA_FIT_SCALE padding
	var required_dist: float = (_current_bounding_radius / CAMERA_FIT_SCALE) / tan(limiting_half_fov)
	
	# Maintain 25-degree pitch: camera sits above-and-behind the origin
	var pitch_rad: float = deg_to_rad(CAMERA_PITCH_DEG)
	var cam_y: float = required_dist * sin(pitch_rad)
	var cam_z: float = required_dist * cos(pitch_rad)
	
	camera.transform = Transform3D(
		Basis.from_euler(Vector3(-pitch_rad, 0.0, 0.0)),
		Vector3(0.0, cam_y, cam_z)
	)

func _render_shape_wireframe() -> void:
	if not shape_mesh_instance:
		return
		
	var imm := ImmediateMesh.new()
	imm.surface_begin(Mesh.PRIMITIVE_LINES, _shape_material)
	
	match active_shape:
		"sphere":
			_current_bounding_radius = 1.1
			_draw_wireframe_sphere(imm, 1.1)
		"cone":
			_current_bounding_radius = 1.5
			_draw_wireframe_cone(imm, 1.2, 1.8)
		"cylinder":
			_current_bounding_radius = 1.4
			_draw_wireframe_cylinder(imm, 1.0, 1.6)
		"line":
			_current_bounding_radius = 2.5
			_draw_wireframe_line_beam(imm, 0.4, 2.4)
		"reticle":
			_current_bounding_radius = 1.4
			_draw_wireframe_target_reticle(imm, 1.2)
		_: # Default to Cube
			_current_bounding_radius = 1.4
			_draw_wireframe_cube(imm, 1.4)
			
	imm.surface_end()
	shape_mesh_instance.mesh = imm

# --- Wireframe Shape Primitive Generators ---

func _draw_wireframe_cube(imm: ImmediateMesh, size: float) -> void:
	var h: float = size * 0.5
	var corners: Array[Vector3] = [
		Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, -h, h), Vector3(-h, -h, h),
		Vector3(-h,  h, -h), Vector3(h,  h, -h), Vector3(h,  h, h), Vector3(-h,  h, h)
	]
	
	# Bottom 4 edges
	_add_line(imm, corners[0], corners[1])
	_add_line(imm, corners[1], corners[2])
	_add_line(imm, corners[2], corners[3])
	_add_line(imm, corners[3], corners[0])
	
	# Top 4 edges
	_add_line(imm, corners[4], corners[5])
	_add_line(imm, corners[5], corners[6])
	_add_line(imm, corners[6], corners[7])
	_add_line(imm, corners[7], corners[4])
	
	# 4 vertical pillars
	_add_line(imm, corners[0], corners[4])
	_add_line(imm, corners[1], corners[5])
	_add_line(imm, corners[2], corners[6])
	_add_line(imm, corners[3], corners[7])
	
	# Cross diagonals on front face for high-tech HUD look
	_add_line(imm, corners[0], corners[2])
	_add_line(imm, corners[4], corners[6])

func _draw_wireframe_sphere(imm: ImmediateMesh, radius: float) -> void:
	var segments: int = 32
	# Equatorial ring (XZ)
	_draw_circle_ring(imm, radius, Vector3.UP, 0.0, segments)
	# Meridian ring (XY)
	_draw_circle_ring(imm, radius, Vector3.FORWARD, 0.0, segments)
	# Meridian ring (YZ)
	_draw_circle_ring(imm, radius, Vector3.RIGHT, 0.0, segments)
	
	# Auxiliary latitude rings (+/- half radius)
	var r_sub := radius * 0.866
	var y_sub := radius * 0.5
	_draw_circle_ring(imm, r_sub, Vector3.UP, y_sub, segments)
	_draw_circle_ring(imm, r_sub, Vector3.UP, -y_sub, segments)

func _draw_wireframe_cone(imm: ImmediateMesh, radius: float, height: float) -> void:
	var apex := Vector3(0.0, height * 0.6, 0.0)
	var base_y := -height * 0.4
	var segments: int = 24
	
	# Circular base
	_draw_circle_ring(imm, radius, Vector3.UP, base_y, segments)
	
	# 8 radial struts from apex to base ring
	for i in range(8):
		var angle := (float(i) / 8.0) * TAU
		var pt := Vector3(cos(angle) * radius, base_y, sin(angle) * radius)
		_add_line(imm, apex, pt)
		
	# Center plumb line
	_add_line(imm, apex, Vector3(0.0, base_y, 0.0))

func _draw_wireframe_cylinder(imm: ImmediateMesh, radius: float, height: float) -> void:
	var half_h: float = height * 0.5
	var segments: int = 24
	
	# Top and bottom rings
	_draw_circle_ring(imm, radius, Vector3.UP, half_h, segments)
	_draw_circle_ring(imm, radius, Vector3.UP, -half_h, segments)
	
	# 6 vertical struts
	for i in range(6):
		var angle := (float(i) / 6.0) * TAU
		var x := cos(angle) * radius
		var z := sin(angle) * radius
		_add_line(imm, Vector3(x, -half_h, z), Vector3(x, half_h, z))

func _draw_wireframe_line_beam(imm: ImmediateMesh, half_w: float, length: float) -> void:
	var half_l := length * 0.5
	var corners: Array[Vector3] = [
		Vector3(-half_w, -half_w, -half_l), Vector3(half_w, -half_w, -half_l),
		Vector3(half_w, -half_w,  half_l), Vector3(-half_w, -half_w,  half_l),
		Vector3(-half_w,  half_w, -half_l), Vector3(half_w,  half_w, -half_l),
		Vector3(half_w,  half_w,  half_l), Vector3(-half_w,  half_w,  half_l)
	]
	
	# 12 edges of elongated beam
	_add_line(imm, corners[0], corners[1])
	_add_line(imm, corners[1], corners[2])
	_add_line(imm, corners[2], corners[3])
	_add_line(imm, corners[3], corners[0])
	
	_add_line(imm, corners[4], corners[5])
	_add_line(imm, corners[5], corners[6])
	_add_line(imm, corners[6], corners[7])
	_add_line(imm, corners[7], corners[4])
	
	_add_line(imm, corners[0], corners[4])
	_add_line(imm, corners[1], corners[5])
	_add_line(imm, corners[2], corners[6])
	_add_line(imm, corners[3], corners[7])
	
	# Direction chevron arrow in center
	_add_line(imm, Vector3(-half_w, 0.0, 0.0), Vector3(0.0, 0.0, half_l * 0.8))
	_add_line(imm, Vector3(half_w, 0.0, 0.0), Vector3(0.0, 0.0, half_l * 0.8))

## Cybernetic targeting reticle for direct-target / self / no-AoE spells.
## Dual concentric rings with 4 orthogonal vector prongs and a center diamond.
func _draw_wireframe_target_reticle(imm: ImmediateMesh, radius: float) -> void:
	var segments: int = 32
	var inner_r: float = radius * 0.5
	var prong_len: float = radius * 0.4
	
	# Outer targeting ring
	_draw_circle_ring(imm, radius, Vector3.UP, 0.0, segments)
	# Inner ring (smaller, same plane)
	_draw_circle_ring(imm, inner_r, Vector3.UP, 0.0, segments)
	
	# 4 orthogonal prongs extending outward from outer ring
	var dirs: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	for d: Vector3 in dirs:
		_add_line(imm, d * radius, d * (radius + prong_len))
		# Gap tick mark at 75% out from center
		var tick_a: Vector3 = d * (radius + prong_len * 0.4)
		var perp: Vector3 = Vector3(-d.z, 0.0, d.x) * (prong_len * 0.25)
		_add_line(imm, tick_a - perp, tick_a + perp)
	
	# Center diamond (4 verts, 4 lines)
	var diam: float = radius * 0.15
	var diamond: Array[Vector3] = [
		Vector3(diam, 0.0, 0.0), Vector3(0.0, 0.0, diam),
		Vector3(-diam, 0.0, 0.0), Vector3(0.0, 0.0, -diam)
	]
	for i in range(4):
		_add_line(imm, diamond[i], diamond[(i + 1) % 4])
	
	# Vertical axis indicator (slight elevation cross-hair)
	_draw_circle_ring(imm, inner_r * 0.6, Vector3.FORWARD, 0.0, 16)

func _draw_circle_ring(imm: ImmediateMesh, radius: float, normal: Vector3, offset: float, segments: int) -> void:
	var prev_pt := Vector3.ZERO
	var first_pt := Vector3.ZERO
	
	for i in range(segments + 1):
		var angle := (float(i) / float(segments)) * TAU
		var pt := Vector3.ZERO
		
		if normal == Vector3.UP:
			pt = Vector3(cos(angle) * radius, offset, sin(angle) * radius)
		elif normal == Vector3.FORWARD:
			pt = Vector3(cos(angle) * radius, sin(angle) * radius, offset)
		elif normal == Vector3.RIGHT:
			pt = Vector3(offset, cos(angle) * radius, sin(angle) * radius)
			
		if i == 0:
			first_pt = pt
		else:
			_add_line(imm, prev_pt, pt)
		prev_pt = pt

func _add_line(imm: ImmediateMesh, a: Vector3, b: Vector3) -> void:
	imm.surface_add_vertex(a)
	imm.surface_add_vertex(b)

func show_briefly(duration: float = 4.5) -> void:
	visible = true
	modulate.a = 1.0
	if _auto_hide_timer:
		_auto_hide_timer = null
	_auto_hide_timer = get_tree().create_timer(duration)
	_auto_hide_timer.timeout.connect(func() -> void:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.5)
		tw.tween_callback(func() -> void: visible = false)
	)

func _on_spell_cast_executed(cast_event: Dictionary) -> void:
	var area_info: Variant = cast_event.get("area")
	if area_info is Dictionary:
		var shape_str: String = str(area_info.get("shape", "cube"))
		var size_val: int = int(area_info.get("size_ft", 20))
		var orig_str: String = str(area_info.get("origin", "point"))
		set_shape(shape_str, size_val, orig_str)
		show_briefly(5.0)
