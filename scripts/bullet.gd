class_name Bullet
extends Node3D

const SPEED := 24.0
const DEFAULT_TRACER := Color(1.0, 0.80, 0.38)

var _velocity := Vector3.ZERO
var _origin := Vector3.ZERO
var _damage := 8.0
var _shooter: Node = null
var _life := 3.2
var _caliber := 1.0
var _whizzed := false


static func spawn(
	from: Vector3,
	target: Vector3,
	damage: float,
	shooter: Node,
	speed: float = SPEED,
	tracer_col: Color = DEFAULT_TRACER,
	caliber: float = 1.0
) -> void:
	var bullet := Bullet.new()
	var world := shooter.get_tree().current_scene
	if world == null:
		world = shooter.get_tree().root
	world.add_child(bullet)
	bullet.global_position = from
	bullet._launch(from, target, damage, shooter, speed, tracer_col, caliber)


func _launch(
	from: Vector3,
	target: Vector3,
	damage: float,
	shooter: Node,
	speed: float = SPEED,
	tracer_col: Color = DEFAULT_TRACER,
	caliber: float = 1.0
) -> void:
	add_to_group("enemy_bullet")
	var dir := target - from
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var spd := maxf(speed, 6.0)
	_origin = from
	_velocity = dir * spd
	_damage = damage
	_shooter = shooter
	_caliber = clampf(caliber, 0.55, 1.8)
	_build_projectile_mesh(spd, tracer_col, _caliber)
	_align()


func _build_projectile_mesh(spd: float, tracer_col: Color, cal: float) -> void:
	# Part 1: Full-metal-jacket copper ogive bullet tip pointing along -Z (travel forward).
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0022 * cal
	tip_mesh.bottom_radius = 0.017 * cal
	tip_mesh.height = 0.068 * cal
	tip_mesh.radial_segments = 24
	tip_mesh.rings = 1
	var tip_mat := PropUtil.finish(Color(0.86, 0.56, 0.26), 0.72, 0.78)
	tip_mat.emission_enabled = true
	tip_mat.emission = Color(0.95, 0.62, 0.24)
	tip_mat.emission_energy_multiplier = 0.35
	tip_mesh.material = tip_mat
	var tip_mi := MeshInstance3D.new()
	tip_mi.name = "BulletTip"
	tip_mi.mesh = tip_mesh
	tip_mi.rotation.x = -PI * 0.5
	tip_mi.position = Vector3(0.0, 0.0, -0.056 * cal)
	tip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tip_mi)

	# Part 2: Brass cylindrical bullet body behind the ogive tip.
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.017 * cal
	body_mesh.bottom_radius = 0.017 * cal
	body_mesh.height = 0.052 * cal
	body_mesh.radial_segments = 24
	body_mesh.rings = 1
	var body_mat := PropUtil.finish(Color(0.78, 0.62, 0.32), 0.74, 0.72)
	body_mat.emission_enabled = true
	body_mat.emission = Color(0.82, 0.58, 0.22)
	body_mat.emission_energy_multiplier = 0.28
	body_mesh.material = body_mat
	var body_mi := MeshInstance3D.new()
	body_mi.name = "BulletBody"
	body_mi.mesh = body_mesh
	body_mi.rotation.x = -PI * 0.5
	body_mi.position = Vector3(0.0, 0.0, 0.004 * cal)
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body_mi)

	# Part 3: White-hot burning tracer base right behind the slug.
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.014 * cal
	core_mesh.bottom_radius = 0.009 * cal
	core_mesh.height = 0.055 * cal
	core_mesh.radial_segments = 24
	core_mesh.rings = 1
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = tracer_col.lerp(Color.WHITE, 0.68)
	core_mat.roughness = 0.8
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.emission_enabled = true
	core_mat.emission = tracer_col.lerp(Color.WHITE, 0.55)
	core_mat.emission_energy_multiplier = 4.2
	core_mesh.material = core_mat
	var core_mi := MeshInstance3D.new()
	core_mi.name = "TracerCore"
	core_mi.mesh = core_mesh
	core_mi.rotation.x = -PI * 0.5
	core_mi.position = Vector3(0.0, 0.0, 0.052 * cal)
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core_mi)

	# Part 4: Sleek needle-tapered supersonic tracer streak trailing along +Z.
	var streak_len := clampf(spd * 0.036 * cal, 0.45, 1.55)
	var streak_mesh := CylinderMesh.new()
	streak_mesh.top_radius = 0.0115 * cal
	streak_mesh.bottom_radius = 0.0016 * cal
	streak_mesh.height = streak_len
	streak_mesh.radial_segments = 24
	streak_mesh.rings = 1
	var streak_mat := StandardMaterial3D.new()
	streak_mat.albedo_color = Color(tracer_col.r, tracer_col.g, tracer_col.b, 0.78)
	streak_mat.roughness = 0.82
	streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	streak_mat.emission_enabled = true
	streak_mat.emission = tracer_col
	streak_mat.emission_energy_multiplier = 3.0
	streak_mesh.material = streak_mat
	var streak_mi := MeshInstance3D.new()
	streak_mi.name = "TracerStreak"
	streak_mi.mesh = streak_mesh
	streak_mi.rotation.x = -PI * 0.5
	streak_mi.position = Vector3(0.0, 0.0, 0.048 * cal + streak_len * 0.5)
	streak_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streak_mi)

	# Part 5: Faint outer air-wake heat sheath so high-speed rounds read cleanly against bright sky or dark walls.
	var wake_mesh := CylinderMesh.new()
	wake_mesh.top_radius = 0.024 * cal
	wake_mesh.bottom_radius = 0.0025 * cal
	wake_mesh.height = streak_len * 0.86
	wake_mesh.radial_segments = 24
	wake_mesh.rings = 1
	var wake_mat := StandardMaterial3D.new()
	wake_mat.albedo_color = Color(tracer_col.r, tracer_col.g, tracer_col.b, 0.22)
	wake_mat.roughness = 0.85
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wake_mat.emission_enabled = true
	wake_mat.emission = tracer_col
	wake_mat.emission_energy_multiplier = 1.6
	wake_mesh.material = wake_mat
	var wake_mi := MeshInstance3D.new()
	wake_mi.name = "TracerWake"
	wake_mi.mesh = wake_mesh
	wake_mi.rotation.x = -PI * 0.5
	wake_mi.position = Vector3(0.0, 0.0, 0.052 * cal + streak_len * 0.43)
	wake_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wake_mi)


func _physics_process(delta: float) -> void:
	# Freeze enemy projectiles mid-air during Chrono Leap time stop!
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("is_time_stopped") and bool(player.call("is_time_stopped")):
		return

	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	var step := _velocity * delta
	if step.length_squared() < 0.0000001:
		return
	var from := global_position
	var to := from + step
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1 | 2
	if is_instance_valid(_shooter):
		query.exclude = [_shooter]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = to
		_align()
		_check_flyby(from, to)
		return
	global_position = hit.position
	var collider: Object = hit.collider
	var struck: Node = collider as Node
	if struck and struck.is_in_group("player") and struck.has_method("hurt"):
		if bool(struck.get("dodging")):
			global_position = to
			_align()
			return
		struck.hurt(_damage, _origin)
		Fx.impact(self, hit.position, from)
		AudioFx.play_impact(self, hit.position)
	elif _caliber >= 0.78 or randf() < 0.5:
		# Sparks & ricochet audio when enemy gunfire chips cover and masonry.
		Fx.impact(self, hit.position, from)
		AudioFx.play_impact(self, hit.position)
	queue_free()


func _check_flyby(from: Vector3, to: Vector3) -> void:
	if _whizzed:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var cam := vp.get_camera_3d()
	if cam == null:
		return
	var ear := cam.global_position
	var seg := to - from
	var seg_len_sq := seg.length_squared()
	if seg_len_sq < 0.00001:
		return
	var t := clampf((ear - from).dot(seg) / seg_len_sq, 0.0, 1.0)
	var closest := from + seg * t
	if closest.distance_squared_to(ear) <= 2.6 * 2.6:
		_whizzed = true
		AudioFx.play_whiz(self, closest)


func _align() -> void:
	if _velocity.length_squared() < 0.0001:
		return
	var dir := _velocity.normalized()
	var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
	look_at(global_position + dir, up)
