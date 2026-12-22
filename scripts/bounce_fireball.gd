extends Node3D

## The Warden's fireball. Bounces off the floor a random 1 to 4 times, then explodes on the
## next touch. The blast circle stays hidden until the bounce before the last one, and then
## marks exactly where it will go off. A one-bounce ball has no earlier bounce, so its circle
## shows from the throw. Walls and pillars deflect it without using up a bounce.

const GRAVITY := 17.0
const BLAST_RADIUS := 4.2
const MAX_DAMAGE := 36.0
const MIN_DAMAGE := 12.0
const RADIUS := 0.36
const STEP := 1.0 / 60.0
const HOP_TIMES: Array[float] = [0.86, 0.80, 0.74, 0.68]

## The HUD's grenade markers skip this: the circle on the floor is the only warning.
var hide_warning := true
var velocity := Vector3.ZERO
var detonated := false
var bounces_total := 1
var bounces_done := 0
var ring_shown := false
## Bounce count when the circle appeared (0 = at the throw). For tests.
var ring_shown_at := -1
var blast_point := Vector3.ZERO

var _age := 0.0
var _burned := false
var _ring: Node3D = null
var _ring_mats: Array[StandardMaterial3D] = []
var _core: Node3D = null
var _trail: CPUParticles3D = null


static func spawn(host: Node3D, from: Vector3, target: Vector3, bounces: int = 0) -> Node3D:
	var script: GDScript = load("res://scripts/bounce_fireball.gd")
	var f: Node3D = script.new()
	var world := Fx._world(host)
	if world == null:
		return null
	world.add_child(f)
	f.global_position = from
	f.call("launch", target, bounces if bounces > 0 else randi_range(1, 4))
	return f


func launch(target: Vector3, bounces: int) -> void:
	add_to_group("enemy_grenade")
	bounces_total = clampi(bounces, 1, 4)
	# The first landing falls short; the bounces carry it the rest of the way.
	var to := target - global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var first := flat * (1.6 / (float(bounces_total) + 1.6))
	var t := clampf(first.length() / 10.0, 0.55, 1.05)
	velocity = first / t
	velocity.y = (to.y + 0.5 * GRAVITY * t * t) / t
	_build()
	if bounces_total == 1:
		_show_ring()


func _physics_process(delta: float) -> void:
	if detonated:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and player.has_method("is_time_stopped") and bool(player.call("is_time_stopped")):
		_trail.speed_scale = 0.0
		return
	_trail.speed_scale = 1.0
	_age += delta
	var st := {"p": global_position, "v": velocity}
	var floor_hit := _advance(st, delta)
	global_position = st["p"] as Vector3
	velocity = st["v"] as Vector3
	if floor_hit:
		if bounces_done >= bounces_total:
			detonate()
			return
		bounces_done += 1
		_bounce(player)
	if _age > 12.0:
		detonate()
		return
	_animate(delta)
	if player and not _burned and player.global_position.distance_to(global_position - Vector3(0.0, 0.9, 0.0)) < 0.9:
		_burned = true
		player.call("hurt", 8.0, global_position)


## One step of flight. Returns true when it touches a floor. Shared by the live ball and the
## prediction, so the circle and the explosion always agree.
func _advance(st: Dictionary, dt: float) -> bool:
	var p: Vector3 = st["p"]
	var v: Vector3 = st["v"]
	var nxt := p + v * dt + Vector3(0.0, -0.5 * GRAVITY * dt * dt, 0.0)
	v.y -= GRAVITY * dt
	var dir := nxt - p
	var ln := dir.length()
	if ln < 0.00001:
		st["v"] = v
		return false
	dir /= ln
	var q := PhysicsRayQueryParameters3D.create(p, nxt + dir * RADIUS)
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		st["p"] = nxt
		st["v"] = v
		return false
	var n: Vector3 = hit["normal"]
	st["p"] = (hit["position"] as Vector3) + n * RADIUS
	if n.y > 0.6 and v.y < 0.0:
		st["v"] = Vector3(v.x, 0.0, v.z)
		return true
	st["v"] = v.bounce(n) * 0.85
	return false


func _hop_velocity(v: Vector3, hop: int) -> Vector3:
	return Vector3(v.x, 0.5 * GRAVITY * HOP_TIMES[clampi(hop - 1, 0, HOP_TIMES.size() - 1)], v.z)


func _bounce(player: Node3D) -> void:
	AudioFx.play_3d(self, "fire_bounce", global_position, -2.0, randf_range(0.9, 1.1), 40.0)
	Fx.smoke_trail(self, global_position)
	# It keeps hunting until the circle is down; after that its path is fixed.
	if not ring_shown and player:
		var to := player.global_position - global_position
		to.y = 0.0
		var hops := float(bounces_total - bounces_done + 1)
		var spd := clampf(to.length() / hops / HOP_TIMES[0], 2.4, 11.0)
		var cur := Vector3(velocity.x, 0.0, velocity.z)
		var want := to.normalized() * spd if to.length_squared() > 0.01 else cur
		velocity = cur.lerp(want, 0.8)
	velocity = _hop_velocity(velocity, bounces_done)
	if not ring_shown and bounces_done >= bounces_total - 1:
		_show_ring()


func _show_ring() -> void:
	ring_shown = true
	ring_shown_at = bounces_done
	blast_point = _predict()
	_build_ring()


func _predict() -> Vector3:
	var st := {"p": global_position, "v": velocity}
	var b := bounces_done
	for i in 720:
		if _advance(st, STEP):
			if b >= bounces_total:
				break
			b += 1
			st["v"] = _hop_velocity(st["v"] as Vector3, b)
	return (st["p"] as Vector3) - Vector3(0.0, RADIUS, 0.0)


func blast_radius() -> float:
	return BLAST_RADIUS


func detonate() -> void:
	if detonated:
		return
	detonated = true
	remove_from_group("enemy_grenade")
	Fx.explosion(self, global_position, BLAST_RADIUS)
	AudioFx.play_3d(self, "grenade_boom", global_position, 1.0, randf_range(0.82, 0.95), 60.0)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		var d := player.global_position.distance_to(global_position - Vector3(0.0, RADIUS, 0.0))
		if d <= BLAST_RADIUS and not bool(player.get("dead")):
			player.call("hurt", lerpf(MIN_DAMAGE, MAX_DAMAGE, 1.0 - d / BLAST_RADIUS), global_position)
			player.set("_shake", maxf(float(player.get("_shake")), 0.14))
		elif d <= 11.0:
			player.set("_shake", maxf(float(player.get("_shake")), 0.05 * (1.0 - d / 11.0)))
	# The dead are not spared.
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Node3D
		if e and not bool(e.get("dead")) and not e.has_method("is_boss") and e.global_position.distance_to(global_position) <= BLAST_RADIUS:
			e.call("take_body_hit", 90.0, global_position, e.global_position + Vector3(0.0, 1.1, 0.0))
	queue_free()


func _build() -> void:
	_core = Node3D.new()
	add_child(_core)
	for layer in [[RADIUS * 0.62, Color(1.0, 0.93, 0.62, 1.0)], [RADIUS * 0.9, Color(1.0, 0.55, 0.12, 0.55)], [RADIUS * 1.25, Color(1.0, 0.24, 0.04, 0.26)]]:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = float(layer[0])
		sm.height = float(layer[0]) * 2.0
		sm.radial_segments = 18
		sm.rings = 10
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = layer[1] as Color
		if (layer[1] as Color).a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.material = m
		mi.mesh = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_core.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.18)
	light.light_energy = 3.2
	light.omni_range = 8.0
	add_child(light)
	_trail = CPUParticles3D.new()
	_trail.local_coords = false
	_trail.amount = 34
	_trail.lifetime = 0.5
	_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = RADIUS * 0.7
	_trail.direction = Vector3.UP
	_trail.spread = 30.0
	_trail.gravity = Vector3(0.0, 2.2, 0.0)
	_trail.initial_velocity_min = 0.2
	_trail.initial_velocity_max = 0.9
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	_trail.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.3, 0.9))
	grad.set_color(1, Color(0.7, 0.08, 0.02, 0.0))
	_trail.color_ramp = grad
	var pm := SphereMesh.new()
	pm.radius = 0.15
	pm.height = 0.3
	pm.radial_segments = 8
	pm.rings = 4
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.vertex_color_use_as_albedo = true
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.material = pmat
	_trail.mesh = pm
	add_child(_trail)


func _build_ring() -> void:
	_ring = Node3D.new()
	_ring.name = "BlastCircle"
	_ring.top_level = true
	add_child(_ring)
	_ring.global_position = blast_point + Vector3(0.0, 0.05, 0.0)
	var disc := CylinderMesh.new()
	disc.top_radius = BLAST_RADIUS
	disc.bottom_radius = BLAST_RADIUS
	disc.height = 0.012
	disc.radial_segments = 56
	var rim := TorusMesh.new()
	rim.inner_radius = BLAST_RADIUS - 0.16
	rim.outer_radius = BLAST_RADIUS
	rim.rings = 56
	rim.ring_segments = 8
	for spec in [[disc, 0.20], [rim, 0.95]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.24, 0.06, float(spec[1]))
		m.disable_fog = true
		_ring_mats.append(m)
		var mi := MeshInstance3D.new()
		mi.mesh = spec[0] as Mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.add_child(mi)


func _animate(_delta: float) -> void:
	_core.scale = Vector3.ONE * (1.0 + 0.10 * sin(_age * 31.0) + 0.06 * sin(_age * 47.0))
	if _ring_mats.size() == 2:
		var pulse := 0.5 + 0.5 * sin(_age * 16.0)
		_ring_mats[0].albedo_color.a = lerpf(0.14, 0.30, pulse)
		_ring_mats[1].albedo_color.a = lerpf(0.70, 1.0, pulse)
