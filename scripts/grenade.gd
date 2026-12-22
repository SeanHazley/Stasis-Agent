class_name Grenade
extends Node3D

const Blood := preload("res://scripts/blood.gd")
const WORLD_LAYER := 1
const GRAVITY := 14.5
const BLAST_RADIUS := 3.8
const MAX_DAMAGE := 32.0
const MIN_DAMAGE := 10.0

var velocity := Vector3.ZERO
var fuse := 2.0
var fuse_total := 2.0
var detonated := false

var _shooter: Node = null
var _spin := Vector3.ZERO
var _bounced := false
var _landing_hint := Vector3.ZERO
## Height of the floor it was thrown at (levels run from the street to deep underground).
var _floor_y := 0.0
var _trail_t := 0.0
var _blink_t := 0.0
var _body_root: Node3D = null
var _led_mat: StandardMaterial3D = null
var _halo_mat: StandardMaterial3D = null
var _blink_light: OmniLight3D = null
var _ring: MeshInstance3D = null
var _ring_mat: StandardMaterial3D = null


static func spawn(from: Vector3, target: Vector3, shooter: Node = null) -> Grenade:
	var g := Grenade.new()
	var world: Node = null
	if shooter and is_instance_valid(shooter) and shooter.get_tree():
		world = shooter.get_tree().current_scene
		if world == null:
			world = shooter.get_tree().root
	if world != null:
		world.add_child(g)
	g.global_position = from
	g.launch(from, target, shooter)
	return g


func launch(from: Vector3, target: Vector3, shooter: Node = null) -> void:
	add_to_group("enemy_grenade")
	_shooter = shooter
	_floor_y = Blood._floor_below(self, target + Vector3(0.0, 0.5, 0.0)) if is_inside_tree() else target.y
	_landing_hint = Vector3(target.x, _floor_y + 0.05, target.z)

	var delta_pos := target - from
	var horiz := Vector2(delta_pos.x, delta_pos.z).length()
	var flight_t := clampf(horiz / 10.2, 0.85, 1.45)
	velocity = Vector3(
		delta_pos.x / flight_t,
		(delta_pos.y + 0.5 * GRAVITY * flight_t * flight_t) / flight_t,
		delta_pos.z / flight_t
	)
	fuse_total = flight_t + 0.95
	fuse = fuse_total
	_spin = Vector3(randf_range(5.5, 9.0), randf_range(-4.0, 4.0), randf_range(-6.0, 6.0))
	_build_visual()


func _build_visual() -> void:
	if _body_root != null:
		return
	_body_root = Node3D.new()
	add_child(_body_root)

	# Olive-steel grenade body
	var shell := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.058
	cyl.bottom_radius = 0.055
	cyl.height = 0.145
	cyl.radial_segments = 18
	cyl.material = PropUtil.finish(Color(0.24, 0.29, 0.21), 0.78, 0.34)
	shell.mesh = cyl
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(shell)

	# Brass fuse collar + spoon
	var collar := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.036
	cmesh.bottom_radius = 0.042
	cmesh.height = 0.042
	cmesh.radial_segments = 14
	cmesh.material = PropUtil.finish(PropUtil.BRASS, 0.75, 0.52)
	collar.mesh = cmesh
	collar.position = Vector3(0.0, 0.088, 0.0)
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(collar)

	var spoon := MeshInstance3D.new()
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.022, 0.095, 0.016)
	smesh.material = PropUtil.finish(PropUtil.BRASS, 0.75, 0.52)
	spoon.mesh = smesh
	spoon.position = Vector3(0.0, 0.055, 0.055)
	spoon.rotation_degrees = Vector3(12.0, 0.0, 0.0)
	spoon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(spoon)

	# Blinking red beacon LED on top + outer red glow halo + red flash light
	var led := MeshInstance3D.new()
	var lmesh := SphereMesh.new()
	lmesh.radius = 0.036
	lmesh.height = 0.072
	lmesh.radial_segments = 14
	lmesh.rings = 8
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = Color(1.0, 0.06, 0.05)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.06, 0.04)
	_led_mat.emission_energy_multiplier = 10.0
	lmesh.material = _led_mat
	led.mesh = lmesh
	led.position = Vector3(0.0, 0.125, 0.0)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(led)

	var halo := MeshInstance3D.new()
	var hmesh := SphereMesh.new()
	hmesh.radius = 0.095
	hmesh.height = 0.19
	hmesh.radial_segments = 12
	hmesh.rings = 6
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.albedo_color = Color(1.0, 0.06, 0.04, 0.52)
	_halo_mat.emission_enabled = true
	_halo_mat.emission = Color(1.0, 0.06, 0.04)
	_halo_mat.emission_energy_multiplier = 5.5
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmesh.material = _halo_mat
	halo.mesh = hmesh
	halo.position = led.position
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(halo)

	_blink_light = OmniLight3D.new()
	_blink_light.light_color = Color(1.0, 0.06, 0.04)
	_blink_light.light_energy = 4.0
	_blink_light.omni_range = 3.2
	_blink_light.shadow_enabled = false
	add_child(_blink_light)

	# Floor blast-radius telegraph ring
	_ring = MeshInstance3D.new()
	_ring.top_level = true
	var tmesh := TorusMesh.new()
	tmesh.inner_radius = BLAST_RADIUS - 0.09
	tmesh.outer_radius = BLAST_RADIUS
	tmesh.rings = 10
	tmesh.ring_segments = 40
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(1.0, 0.08, 0.06, 0.36)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.08, 0.06)
	_ring_mat.emission_energy_multiplier = 1.8
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmesh.material = _ring_mat
	_ring.mesh = tmesh
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_ring.global_position = _landing_hint


func fuse_ratio() -> float:
	return clampf(fuse / maxf(fuse_total, 0.01), 0.0, 1.0)


func blast_radius() -> float:
	return BLAST_RADIUS


func _physics_process(delta: float) -> void:
	if detonated:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("is_time_stopped") and bool(player.call("is_time_stopped")):
		return
	step_simulation(delta)


func step_simulation(delta: float) -> void:
	if detonated:
		return
	fuse -= delta
	velocity.y -= GRAVITY * delta

	var step := velocity * delta
	var world_3d := get_world_3d() if is_inside_tree() else null
	if world_3d != null and step.length_squared() > 0.000001:
		var from := global_position
		var to := from + step
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.collision_mask = WORLD_LAYER
		if is_instance_valid(_shooter):
			query.exclude = [_shooter]
		var hit := world_3d.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var norm := (hit.normal as Vector3).normalized()
			global_position = hit.position + norm * 0.075
			_bounced = true
			var vn := velocity.dot(norm)
			var vt := velocity - norm * vn
			velocity = vt * 0.42 - norm * vn * 0.32
			_spin *= 0.45
			if velocity.length() < 0.45 and norm.y > 0.6:
				velocity = Vector3.ZERO
				_spin = Vector3.ZERO
		else:
			global_position = to
	else:
		global_position += step

	# Never sink through the floor it was thrown at (a stair below it is allowed for).
	if global_position.y < _floor_y - 6.0:
		global_position.y = _floor_y - 6.0
		_bounced = true
		if velocity.y < 0.0:
			velocity = Vector3(velocity.x * 0.42, -velocity.y * 0.32, velocity.z * 0.42)
			_spin *= 0.45
			if velocity.length() < 0.45:
				velocity = Vector3.ZERO
				_spin = Vector3.ZERO

	if _body_root:
		_body_root.rotation += _spin * delta

	var r := fuse_ratio()
	_blink_t += delta * lerpf(11.5, 3.2, r)
	var blink := 1.0 if sin(_blink_t * TAU) > -0.1 else 0.0
	if _led_mat:
		if blink > 0.5:
			_led_mat.albedo_color = Color(1.0, 0.10, 0.08)
			_led_mat.emission_energy_multiplier = 12.0
		else:
			_led_mat.albedo_color = Color(0.22, 0.02, 0.02)
			_led_mat.emission_energy_multiplier = 0.15
	if _halo_mat:
		_halo_mat.albedo_color = Color(1.0, 0.06, 0.04, 0.58 * blink)
		_halo_mat.emission_energy_multiplier = 6.5 * blink
	if _blink_light:
		_blink_light.light_energy = 4.2 * blink

	if _ring and _ring_mat:
		if _bounced:
			_ring.global_position = Vector3(global_position.x, Blood._floor_below(self, global_position) + 0.05, global_position.z)
		else:
			_ring.global_position = _landing_hint
		var danger_ramp := lerpf(0.75, 0.24, r)
		_ring_mat.albedo_color = Color(1.0, 0.08, 0.06, danger_ramp * (0.45 + 0.55 * blink))
		_ring_mat.emission_energy_multiplier = lerpf(1.0, 3.6, blink)

	_trail_t -= delta
	if _trail_t <= 0.0 and not _bounced and is_inside_tree():
		_trail_t = 0.055
		Fx.smoke_trail(self, global_position)

	if fuse <= 0.0:
		detonate()


func detonate() -> void:
	if detonated:
		return
	detonated = true
	if is_in_group("enemy_grenade"):
		remove_from_group("enemy_grenade")
	if is_inside_tree():
		Fx.explosion(self, global_position, BLAST_RADIUS)
		AudioFx.play_3d(self, "grenade_boom", global_position, 1.5, randf_range(0.92, 1.08), 55.0)
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player:
			var d := player.global_position.distance_to(global_position)
			if d <= BLAST_RADIUS and not bool(player.get("dead")):
				var falloff := clampf(1.0 - (d / BLAST_RADIUS), 0.0, 1.0)
				var dmg := lerpf(MIN_DAMAGE, MAX_DAMAGE, falloff)
				if player.has_method("hurt"):
					player.call("hurt", dmg, global_position)
				player.set("_shake", maxf(float(player.get("_shake")), 0.14))
			elif d <= 9.5:
				player.set("_shake", maxf(float(player.get("_shake")), 0.055 * (1.0 - d / 9.5)))
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Node3D
			if enemy and not bool(enemy.get("dead")) and enemy.has_method("take_body_hit"):
				var ed := enemy.global_position.distance_to(global_position)
				if ed <= BLAST_RADIUS:
					enemy.call("take_body_hit", 22.0, global_position, enemy.global_position + Vector3(0.0, 1.15, 0.0))
	queue_free()
