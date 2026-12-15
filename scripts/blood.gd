extends RefCounted
## Blood effects: droplet sprays that obey Engine.time_scale (they hang in the
## air during a time stop), a short mist puff, splats on floors and walls, and
## a slowly spreading pool under corpses. Splats and pools are capped and are
## cleared with the other dynamic entities (group "blood_fx").

const RED := Color(0.46, 0.03, 0.035)
const DARK := Color(0.26, 0.01, 0.018)
const MAX_DECALS := 80
const WORLD_LAYER := 1
const _Self := preload("res://scripts/blood.gd")

static var _splat_tex: ImageTexture
static var _pool_tex: ImageTexture
static var _mist_tex: ImageTexture
static var _drop_mesh: SphereMesh
static var _decals: Array[Node3D] = []
static var _decal_lift := 0.0


## A bullet or blast strike at `at`, travelling along `shot_dir`.
## `heavy` is for headshots and executions: more spray and a bigger mist.
static func hit(host: Node, at: Vector3, shot_dir: Vector3, heavy: bool = false) -> void:
	var world := Fx._world(host)
	if world == null:
		return
	var dir := shot_dir.normalized() if shot_dir.length_squared() > 0.0001 else Vector3.FORWARD
	var floor_y := _floor_below(host, at)
	var spray := Spray.new()
	spray.name = "BloodSpray"
	spray.floor_y = floor_y
	spray.host_ref = weakref(host)
	world.add_child(spray)
	spray.global_position = at
	var count := 26 if heavy else 14
	for i in count:
		# Most of the blood exits along the shot; a little spatters back.
		var back := randf() < 0.22
		var base := -dir if back else dir
		var cone := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 1.0), randf_range(-1.0, 1.0)) * (0.55 if heavy else 0.42)
		var v := (base + cone).normalized() * randf_range(1.6, 4.8 if heavy else 3.6)
		if back:
			v *= 0.45
		spray.add_drop(v, randf_range(0.6, 1.5) * (1.2 if heavy else 1.0))
	_mist(world, at, dir, heavy)
	# Exit splat on whatever is behind the target.
	_wall_splat(host, at, dir, 0.36 if heavy else 0.24)


## A spreading pool under a body lying at `at` (any height; it is dropped to the floor).
static func pool(host: Node, at: Vector3, radius: float = 0.75, grow_time: float = 4.5) -> void:
	var world := Fx._world(host)
	if world == null:
		return
	var y := _floor_below(host, at + Vector3(0.0, 0.6, 0.0))
	var p := _flat_decal(world, Vector3(at.x, y, at.z), _get_pool_tex(), radius * 2.0, true)
	p.scale = Vector3.ONE * 0.08
	var tw := world.create_tween()
	tw.tween_property(p, "scale", Vector3.ONE, grow_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## A floor splat where a droplet lands.
static func floor_splat(host: Node, at: Vector3, size: float) -> void:
	var world := Fx._world(host)
	if world == null:
		return
	var d := _flat_decal(world, at, _get_splat_tex(), size, false)
	d.scale = Vector3.ONE * 0.3
	world.create_tween().tween_property(d, "scale", Vector3.ONE, 0.07)


static func _wall_splat(host: Node, at: Vector3, dir: Vector3, size: float) -> void:
	if host == null or not host.is_inside_tree() or host.get_world_3d() == null:
		return
	var q := PhysicsRayQueryParameters3D.create(at + dir * 0.3, at + dir * 2.6)
	q.collision_mask = WORLD_LAYER
	var hit: Dictionary = host.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3 = hit.normal
	var world := Fx._world(host)
	var dist := (hit.position as Vector3).distance_to(at)
	var s := size * clampf(1.4 - dist * 0.35, 0.5, 1.3)
	var mi := _decal_mesh(_get_splat_tex(), s, false)
	world.add_child(mi)
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD
	mi.global_transform = Transform3D(Basis.looking_at(-n, up), (hit.position as Vector3) + n * 0.012)
	mi.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	# Stretch slightly along the travel direction so it reads as a spatter.
	mi.scale = Vector3(1.0, randf_range(1.0, 1.5), 1.0)
	_register(mi)


static func _mist(world: Node, at: Vector3, dir: Vector3, heavy: bool) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (0.55 if heavy else 0.32)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_mist_tex()
	mat.albedo_color = Color(0.55, 0.05, 0.05, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = false
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = at + dir * 0.12
	var tw := world.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * (2.6 if heavy else 2.0), 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "global_position", at + dir * 0.45, 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(mi.queue_free)


static func _flat_decal(world: Node, at: Vector3, tex: Texture2D, size: float, glossy: bool) -> Node3D:
	var mi := _decal_mesh(tex, size, glossy)
	world.add_child(mi)
	# Tiny stacking lift so overlapping splats never z-fight.
	_decal_lift = fposmod(_decal_lift + 0.0007, 0.012)
	mi.global_position = Vector3(at.x, at.y + 0.008 + _decal_lift, at.z)
	mi.rotation = Vector3(-PI * 0.5, randf() * TAU, 0.0)
	_register(mi)
	return mi


static func _decal_mesh(tex: Texture2D, size: float, glossy: bool) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = DARK if glossy else RED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.12 if glossy else 0.35
	mat.metallic_specular = 0.75
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "BloodDecal"
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("blood_fx")
	return mi


static func _register(n: Node3D) -> void:
	# Plain loop: a typed lambda argument throws on freed entries, which stopped the prune.
	var live: Array[Node3D] = []
	for i in _decals.size():
		var d: Variant = _decals[i]
		if is_instance_valid(d) and not (d as Node3D).is_queued_for_deletion():
			live.append(d as Node3D)
	_decals = live
	_decals.append(n)
	while _decals.size() > MAX_DECALS:
		var old: Node3D = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()


static func _floor_below(host: Node, at: Vector3) -> float:
	if host == null or not host.is_inside_tree() or host.get_world_3d() == null:
		return 0.0
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.1, 0.0), at + Vector3(0.0, -6.0, 0.0))
	q.collision_mask = WORLD_LAYER
	var hit: Dictionary = host.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else 0.0


static func _get_drop_mesh() -> SphereMesh:
	if _drop_mesh == null:
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.016
		_drop_mesh.height = 0.032
		_drop_mesh.radial_segments = 6
		_drop_mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.albedo_color = RED
		mat.roughness = 0.2
		_drop_mesh.material = mat
	return _drop_mesh


## Irregular splat: a noisy blob with satellite droplets.
static func _get_splat_tex() -> ImageTexture:
	if _splat_tex == null:
		_splat_tex = _make_tex(0.30, 0.55, 9, 1337)
	return _splat_tex


## Pool: a rounder, smoother blob.
static func _get_pool_tex() -> ImageTexture:
	if _pool_tex == null:
		_pool_tex = _make_tex(0.40, 0.18, 0, 4242)
	return _pool_tex


static func _make_tex(radius: float, wobble: float, satellites: int, seed_v: int) -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 2.6
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var sats: Array[Vector3] = []
	for i in satellites:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(radius * 1.05, 0.47)
		sats.append(Vector3(0.5 + cos(ang) * dist, 0.5 + sin(ang) * dist, rng.randf_range(0.012, 0.035)))
	for y in n:
		for x in n:
			var u := (float(x) + 0.5) / float(n)
			var v := (float(y) + 0.5) / float(n)
			var d := Vector2(u - 0.5, v - 0.5)
			var ang := atan2(d.y, d.x)
			var edge := radius * (1.0 + wobble * 0.5 * noise.get_noise_2d(cos(ang) * 1.3, sin(ang) * 1.3))
			var a := 1.0 - smoothstep(edge - 0.02, edge + 0.01, d.length())
			for s in sats:
				var sd := Vector2(u - s.x, v - s.y).length()
				a = maxf(a, 1.0 - smoothstep(s.z - 0.006, s.z + 0.004, sd))
			# Darker, thicker centre; thinner rim.
			var shade := lerpf(0.75, 1.0, smoothstep(0.0, edge, d.length()))
			img.set_pixel(x, y, Color(shade, shade, shade, a))
	return ImageTexture.create_from_image(img)


static func _get_mist_tex() -> ImageTexture:
	if _mist_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5).length() * 2.0
				var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.8)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_mist_tex = ImageTexture.create_from_image(img)
	return _mist_tex


## A burst of droplets integrated with the scaled frame delta, so a time stop
## freezes them mid-air. Landed droplets leave small floor splats.
class Spray extends Node3D:
	var floor_y := 0.0
	var host_ref: WeakRef
	var _drops: Array[MeshInstance3D] = []
	var _vels: Array[Vector3] = []
	var _life := 0.0
	var _splats_left := 4

	func add_drop(vel: Vector3, size: float) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = _Self._get_drop_mesh()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3(size, size, size * 1.8)
		add_child(mi)
		_drops.append(mi)
		_vels.append(vel)

	func _process(delta: float) -> void:
		_life += delta
		var alive := 0
		for i in _drops.size():
			var d := _drops[i]
			if not d.visible:
				continue
			alive += 1
			_vels[i].y -= 9.8 * delta
			d.position += _vels[i] * delta
			if _vels[i].length_squared() > 0.01:
				var gp := d.global_position
				d.look_at(gp + _vels[i], Vector3.UP if absf(_vels[i].normalized().y) < 0.95 else Vector3.FORWARD)
			if d.global_position.y <= floor_y + 0.01:
				d.visible = false
				if _splats_left > 0 and randf() < 0.55:
					_splats_left -= 1
					var host: Node = host_ref.get_ref() if host_ref else null
					_Self.floor_splat(host if host else self, Vector3(d.global_position.x, floor_y, d.global_position.z), randf_range(0.10, 0.22))
		if alive == 0 or _life > 3.0:
			queue_free()
