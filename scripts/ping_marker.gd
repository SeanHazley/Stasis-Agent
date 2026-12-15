class_name PingMarker
extends Node3D

const AMBER := Color(1.0, 0.72, 0.16, 1.0)
const HOT := Color(1.0, 0.97, 0.88, 1.0)

var showing := false
var punch := 1.0
var shattering := false
var shatter_t := 0.0
var rest_y := 0.0

var _arrow_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _label: Label3D
var _ring: MeshInstance3D


func _ready() -> void:
	rest_y = position.y
	_build()
	visible = false


func show_index(number: int) -> void:
	_label.text = str(number)
	if showing and not shattering:
		return
	showing = true
	shattering = false
	shatter_t = 0.0
	visible = true
	punch = 0.12
	var tw := create_tween()
	tw.tween_property(self, "punch", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_number(number: int) -> void:
	if _label:
		_label.text = str(number)


func set_executable(on: bool) -> void:
	if _arrow_mat == null:
		return
	var color := Color(0.86, 0.16, 0.14) if on else Color(0.9, 0.91, 0.93)
	_arrow_mat.albedo_color = color
	_arrow_mat.emission = color
	_arrow_mat.emission_energy_multiplier = 0.45


func flare() -> void:
	if _arrow_mat:
		_arrow_mat.albedo_color = HOT
		_arrow_mat.emission = HOT


func shatter() -> void:
	if shattering or not visible:
		showing = false
		return
	showing = false
	shattering = true
	shatter_t = 0.0
	flare()


func dismiss() -> void:
	showing = false
	shattering = false
	visible = false
	punch = 1.0


func _process(_delta: float) -> void:
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_face(cam)
	var dist := maxf(cam.global_position.distance_to(global_position), 0.4)
	var screen := clampf(dist * 0.072, 0.38, 1.55) * punch
	if shattering:
		shatter_t += _delta / maxf(Engine.time_scale, 0.001)
		var k := clampf(shatter_t / 0.14, 0.0, 1.0)
		punch = 1.0 + k * 0.9
		screen = clampf(dist * 0.072, 0.38, 1.55) * punch
		scale = Vector3.ONE * screen
		_apply_alpha(1.0 - k)
		if k >= 1.0:
			visible = false
		return
	scale = Vector3.ONE * screen
	var time := Time.get_ticks_msec() / 1000.0
	position.y = rest_y + sin(time * 5.2) * 0.035
	var pulse := fmod(time, 1.15) / 1.15
	_ring.scale = Vector3.ONE * lerpf(0.35, 2.5, pulse)
	var ring_color := AMBER
	ring_color.a = (1.0 - pulse) * 0.8
	_ring_mat.albedo_color = ring_color
	_apply_alpha(1.0)


func _face(cam: Camera3D) -> void:
	var to_cam := cam.global_position - global_position
	if to_cam.length_squared() < 0.0001:
		return
	var up := Vector3.FORWARD if absf(to_cam.normalized().dot(Vector3.UP)) > 0.97 else Vector3.UP
	look_at(cam.global_position, up)


func _apply_alpha(alpha: float) -> void:
	var color := _arrow_mat.albedo_color
	color.a = alpha
	_arrow_mat.albedo_color = color
	_label.modulate.a = alpha
	_label.outline_modulate.a = alpha


func _build() -> void:
	var arrow := MeshInstance3D.new()
	arrow.mesh = _chevron_mesh()
	_arrow_mat = StandardMaterial3D.new()
	_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arrow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arrow_mat.albedo_color = AMBER
	_arrow_mat.emission_enabled = true
	_arrow_mat.emission = AMBER
	_arrow_mat.emission_energy_multiplier = 3.2
	_arrow_mat.no_depth_test = true
	_arrow_mat.render_priority = 10
	arrow.material_override = _arrow_mat
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arrow)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.2
	torus.rings = 8
	torus.ring_segments = 20
	_ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.albedo_color = Color(AMBER.r, AMBER.g, AMBER.b, 0.0)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = AMBER
	_ring_mat.emission_energy_multiplier = 2.4
	_ring_mat.no_depth_test = true
	_ring_mat.render_priority = 9
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	_label = Label3D.new()
	_label.text = "1"
	_label.font_size = 72
	_label.pixel_size = 0.0055
	_label.position = Vector3(0, 0.42, 0)
	_label.modulate = Color(1, 1, 1, 1)
	_label.outline_size = 14
	_label.outline_modulate = Color(0.02, 0.02, 0.03, 1)
	_label.no_depth_test = true
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.render_priority = 11
	add_child(_label)


func _chevron_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Solid arrow head pointing down at the target, with a short tail.
	_tri(st, Vector3(-0.22, 0.14, 0), Vector3(0.22, 0.14, 0), Vector3(0, -0.2, 0))
	_quad(st, Vector3(-0.045, 0.14, 0), Vector3(0.045, 0.14, 0), Vector3(0.045, 0.3, 0), Vector3(-0.045, 0.3, 0))
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal(Vector3(0, 0, 1))
	st.set_color(Color.WHITE)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_normal(Vector3(0, 0, 1))
	st.set_color(Color.WHITE)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)
