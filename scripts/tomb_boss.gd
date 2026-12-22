extends Enemy

## The Hollow Warden, boss of Mission 04. It sleeps on its plinth as a statue until Nocturne
## enters the pit. It then stalks him, flinging bouncing fireballs, clawing when he is close and
## leaping across the arena. At two thirds and one third health it roars, raises the dead and
## throws more fire. Headshots, takedowns and Execute do heavy damage instead of killing it.

signal woke
signal phase_changed(phase: int)
signal crumbled

const _WardenBody := preload("res://scripts/warden_body.gd")
const _Fireball := preload("res://scripts/bounce_fireball.gd")

const MAX_HEALTH := 3400.0
const HEAD_MULT := 1.8
const EXECUTE_DAMAGE := 380.0
const TAKEDOWN_DAMAGE := 240.0
const CLAW_RANGE := 4.6
const CLAW_DAMAGE := 24.0
const SLAM_RADIUS := 4.4
const SLAM_DAMAGE := 22.0
const WAKE_DUR := 3.4
const DISPLAY_NAME := "THE HOLLOW WARDEN"

var max_health := MAX_HEALTH
var phase := 1
var state := "statue"
var area := Rect2(-20.0, -20.0, 40.0, 40.0)
var fireballs_thrown := 0

var _j: Dictionary = {}
var _t := 0.0
var _idle_t := 1.0
var _last_attack := ""
var _claws := 0 # in a row; hugging it must not switch its fire off
var _hits_left := 0
var _did_hit := false
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _leap_dur := 1.0
var _shadow: MeshInstance3D = null
var _orb: MeshInstance3D = null
var _pending_execute := 0.0
var _orbit := 1.0
var _orbit_t := 0.0
var _heat := 0.0
var _hurt_flash := 0.0
var _step_i := 0
var _floor_y := 0.0
var _fall_v := 0.0
var _pose: Dictionary = {}


func is_boss() -> bool:
	return true


func _make_rig(visual: Node3D) -> Dictionary:
	_j = _WardenBody.build(visual)
	PropUtil.merge_enemy_meshes(visual)
	return {"visor_mat": _j["eyes"], "torso": _j["torso"], "head": _j["head"]}


func _build_body() -> void:
	super()
	_visual.scale = Vector3.ONE
	_kit_merged = true
	var cs := get_node("CollisionShape3D") as CollisionShape3D
	var cap := CapsuleShape3D.new()
	cap.radius = 0.85
	cap.height = 3.9
	cs.shape = cap
	cs.position = Vector3(0.0, 1.95, 0.0)
	var head_area := get_node("HeadHit") as Area3D
	var sph := SphereShape3D.new()
	sph.radius = 0.46
	(head_area.get_child(0) as CollisionShape3D).shape = sph
	_head_hit_area = head_area
	_orb = MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.34
	om.height = 0.68
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color(1.0, 0.72, 0.28)
	om.material = omat
	_orb.mesh = om
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb.position = Vector3(-0.12, -0.55, 0.0)
	_orb.visible = false
	(_j["r_hand"] as Node3D).add_child(_orb)
	_pose_now(_statue_pose())


func configure(_wave: int, _grenadier: bool = false, _kind_id: String = "") -> void:
	kind = "warden"
	body_scale = 2.4 # shoulder width used when steering round pillars
	health = MAX_HEALTH
	move_speed = 2.6
	score_bonus = 0
	# Asleep it is scenery: not a target, not counted, can't be marked.
	remove_from_group("enemy")
	_clear_rim(_visual)


func wake() -> void:
	if state != "statue":
		return
	state = "wake"
	_t = 0.0
	add_to_group("enemy")
	_apply_rim(_visual)
	woke.emit()


func fighting() -> bool:
	return state != "statue" and not dead


# ------------------------------------------------------------------ damage

func _wound(amount: float) -> void:
	if dead or state in ["statue", "wake"]:
		return
	health = maxf(0.0, health - amount)
	_hurt_flash = 1.0
	if health <= 0.0:
		death_cause = "body"
		_die(false, global_position)
		return
	var want := 3 if health <= max_health / 3.0 else (2 if health <= max_health * 2.0 / 3.0 else 1)
	if want > phase and state != "leap":
		phase = want
		_enter("roar")
		phase_changed.emit(phase)


func take_body_hit(amount: float, from: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO) -> void:
	_wound(amount)
	if from != Vector3.ZERO:
		_flinch_yaw = clampf(_flinch_yaw + randf_range(-5.0, 5.0), -9.0, 9.0)


## Guns report a headshot without a damage figure, so read it off the gun in hand.
func take_precision_hit(_from: Vector3) -> void:
	var dmg := 35.0
	var player := get_tree().get_first_node_in_group("player")
	if player:
		var spec: Dictionary = WeaponCatalog.spec(str(player.get("equipped_weapon")))
		dmg = float(spec.get("damage", 35.0))
	_flinch_pitch = 14.0
	_wound(dmg * HEAD_MULT)


func melee_kill(_from: Vector3, _knock: Vector3 = Vector3.ZERO) -> void:
	_wound(TAKEDOWN_DAMAGE)
	_reel()


func execute_headshot(_from: Vector3, hold: bool = false) -> void:
	tagged = false
	if hold:
		_pending_execute += EXECUTE_DAMAGE
		if ping:
			ping.flare()
	else:
		_wound(EXECUTE_DAMAGE)
		_reel()


func release_execute_death(_from: Vector3 = Vector3.ZERO) -> void:
	if _pending_execute <= 0.0:
		return
	var d := _pending_execute
	_pending_execute = 0.0
	if ping:
		ping.shatter()
	_wound(d)
	_reel()


func _reel() -> void:
	if not dead and state in ["stalk", "throw", "claw"]:
		_enter("reel")


func brace_for_melee(_dur: float) -> void:
	pass


func stagger(_from: Vector3, _duration: float = 0.75) -> void:
	_flinch_pitch = 10.0


func telegraph_lock(_on: bool) -> void:
	pass


func set_dormant(_look: Vector3, _patrol_pts_in: Array) -> void:
	pass


# ------------------------------------------------------------------ brain

func _enter(s: String) -> void:
	state = s
	_t = 0.0
	_did_hit = false
	_orb.visible = false
	if _shadow and s != "leap":
		_shadow.queue_free()
		_shadow = null
	match s:
		"throw":
			_claws = 0
			_hits_left = phase
			AudioFx.play_3d(self, "fire_charge", head_position(), -2.0, 1.0, 60.0)
		"roar", "wake_roar":
			AudioFx.play_3d(self, "warden_roar", head_position(), 3.0, 1.0, 90.0)
			_shake_player(0.12)
		"stalk":
			_idle_t = [1.5, 1.15, 0.8][phase - 1] * randf_range(0.8, 1.2)


func _physics_process(delta: float) -> void:
	if dead:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and bool(player.call("is_time_stopped")):
		return
	if state != "statue" and bool(get_tree().get_meta("executing", false)):
		return
	_t += delta
	_anim_t += delta
	_hurt_flash = move_toward(_hurt_flash, 0.0, delta * 5.0)
	_flinch_yaw = lerpf(_flinch_yaw, 0.0, 1.0 - exp(-6.0 * delta))
	_flinch_pitch = lerpf(_flinch_pitch, 0.0, 1.0 - exp(-6.0 * delta))
	_steer_cache_t -= delta
	_wall_follow_t = maxf(0.0, _wall_follow_t - delta)
	if state == "statue":
		return
	if state != "leap":
		velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	var alive: bool = player != null and not bool(player.get("dead"))
	match state:
		"wake":
			_tick_wake(player)
		"stalk":
			_tick_stalk(player, alive, delta)
		"throw":
			_tick_throw(player, delta)
		"claw":
			_tick_claw(player, delta)
		"leap":
			_tick_leap(player)
		"roar":
			_brake_to_stop(delta)
			if _t > 1.7:
				_enter("stalk")
		"reel":
			_brake_to_stop(delta)
			if _t > 0.9:
				_enter("stalk")
	if state != "leap":
		move_and_slide()
	_animate(delta)


func _tick_wake(player: Node3D) -> void:
	velocity = Vector3.ZERO
	if player:
		_face(player.global_position, 1.2, get_physics_process_delta_time())
	if _t > 1.3 and not _did_hit:
		_did_hit = true
		AudioFx.play_3d(self, "warden_roar", head_position(), 3.0, 0.92, 90.0)
		_shake_player(0.14)
		for i in 10:
			Fx.smoke_trail(self, global_position + Vector3(randf_range(-1.4, 1.4), randf_range(0.5, 4.0), randf_range(-1.0, 1.0)))
	if _t > WAKE_DUR:
		_begin_leap(player, true)


func _tick_stalk(player: Node3D, alive: bool, delta: float) -> void:
	if not alive:
		_brake_to_stop(delta)
		return
	var to := player.global_position - global_position
	to.y = 0.0
	var dist := maxf(to.length(), 0.01)
	var dir := to / dist
	_face(player.global_position, 3.6, delta)
	_orbit_t -= delta
	if _orbit_t <= 0.0:
		_orbit = -_orbit
		_orbit_t = randf_range(2.0, 4.5)
	var side := Vector3(-dir.z, 0.0, dir.x) * _orbit
	var wish := side * 0.75
	if dist > 15.0:
		wish = dir + side * 0.25
	elif dist < 8.0:
		wish = -dir * 0.4 + side
	wish = wish.normalized()
	var nxt := global_position + wish * 2.0
	if not area.has_point(Vector2(nxt.x, nxt.z)):
		var c := area.get_center()
		wish = (Vector3(c.x, 0.0, c.y) - Vector3(global_position.x, 0.0, global_position.z)).normalized()
	var st := _steer_direction(wish, 2.4)
	var sp := move_speed * (1.0 + 0.18 * float(phase - 1))
	velocity.x = lerpf(velocity.x, st.x * sp, 1.0 - exp(-5.0 * delta))
	velocity.z = lerpf(velocity.z, st.z * sp, 1.0 - exp(-5.0 * delta))
	if dist < CLAW_RANGE * 0.85 and _t > 0.35 and _claws < 2:
		_claws += 1
		_enter("claw")
		return
	if _t < _idle_t:
		return
	var sees := _has_los(head_position(), player.global_position + Vector3(0.0, 1.2, 0.0))
	var leap_chance := 0.0 if phase == 1 else (0.28 if phase == 2 else 0.36)
	if _last_attack != "leap" and (randf() < leap_chance or not sees or dist > 26.0):
		_begin_leap(player, false)
	else:
		_last_attack = "throw"
		_enter("throw")


func _tick_throw(player: Node3D, delta: float) -> void:
	_brake_to_stop(delta)
	if player == null:
		_enter("stalk")
		return
	_face(player.global_position, 5.0, delta)
	var wind := 0.75 if fireball_index() == 0 else 0.5
	_orb.visible = not _did_hit
	_orb.scale = Vector3.ONE * clampf(_t / wind, 0.1, 1.0) * (1.0 + 0.08 * sin(_anim_t * 40.0))
	if not _did_hit and _t >= wind:
		_did_hit = true
		_orb.visible = false
		var aim := player.global_position
		var pv: Vector3 = player.get("velocity") as Vector3
		var idx := fireball_index()
		aim += Vector3(pv.x, 0.0, pv.z) * 0.35
		if idx > 0:
			aim += Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
		aim.y = player.global_position.y
		_Fireball.spawn(self, _orb.global_position, aim)
		fireballs_thrown += 1
		_hits_left -= 1
		AudioFx.play_3d(self, "fire_whoosh", _orb.global_position, 0.0, randf_range(0.9, 1.1), 60.0)
	elif _did_hit and _t >= wind + 0.28:
		if _hits_left > 0:
			_t = 0.0
			_did_hit = false
		elif _t >= wind + 0.55:
			_enter("stalk")


## Which ball of the current volley is next (0 = first).
func fireball_index() -> int:
	return maxi(0, phase - _hits_left)


func _tick_claw(player: Node3D, delta: float) -> void:
	_brake_to_stop(delta)
	if player == null:
		_enter("stalk")
		return
	if _t < 0.55:
		_face(player.global_position, 5.0, delta)
	elif not _did_hit:
		_did_hit = true
		AudioFx.play_3d(self, "melee_swing", global_position + Vector3(0.0, 2.0, 0.0), 2.0, 0.55, 40.0)
		var to := player.global_position - global_position
		var high := to.y
		to.y = 0.0
		if to.length() < CLAW_RANGE and absf(high) < 2.5 and (-global_transform.basis.z).dot(to.normalized()) > 0.1:
			player.call("hurt", CLAW_DAMAGE, global_position)
			_shake_player(0.16)
			AudioFx.play_3d(self, "melee_hit", player.global_position, 1.0, 0.7, 40.0)
	if _t > 1.15:
		_enter("stalk")


func _begin_leap(player: Node3D, off_plinth: bool) -> void:
	_last_attack = "leap"
	_claws = 0
	_leap_from = global_position
	_leap_to = _landing_spot(player, off_plinth)
	_leap_dur = clampf(_leap_from.distance_to(_leap_to) / 15.0, 1.0, 1.5)
	_enter("leap")
	velocity = Vector3.ZERO
	AudioFx.play_3d(self, "wing_flap", global_position + Vector3(0.0, 3.0, 0.0), 2.0, 0.9, 60.0)
	# A plain shadow marks the landing; the fire circles stay unmistakable.
	_shadow = MeshInstance3D.new()
	_shadow.top_level = true
	var cm := CylinderMesh.new()
	cm.top_radius = SLAM_RADIUS
	cm.bottom_radius = SLAM_RADIUS
	cm.height = 0.01
	cm.radial_segments = 40
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	cm.material = m
	_shadow.mesh = cm
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	_shadow.global_position = _leap_to + Vector3(0.0, 0.04, 0.0)


func _landing_spot(player: Node3D, off_plinth: bool) -> Vector3:
	var floor_y := player.global_position.y if player else global_position.y
	var c := area.get_center()
	if off_plinth or player == null:
		return Vector3(c.x, floor_y, c.y - 3.0)
	var base := player.global_position
	for i in 24:
		var a := randf() * TAU
		# Later phases come down right on top of him.
		var r := randf_range(0.0, 3.0) if (phase == 3 or randf() < 0.5) and i < 10 else randf_range(7.0, 13.0)
		var p := Vector3(base.x + cos(a) * r, floor_y, base.z + sin(a) * r)
		if area.has_point(Vector2(p.x, p.z)) and _clear_at(p):
			return p
	return Vector3(c.x, floor_y, c.y)


func _clear_at(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.3
	q.shape = s
	q.transform = Transform3D(Basis(), p + Vector3(0.0, 1.9, 0.0))
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _tick_leap(player: Node3D) -> void:
	var crouch := 0.35
	if _t < crouch:
		return
	var k := clampf((_t - crouch) / _leap_dur, 0.0, 1.0)
	var p := _leap_from.lerp(_leap_to, k)
	p.y += sin(PI * k) * 6.5
	global_position = p
	if _shadow:
		((_shadow.mesh as CylinderMesh).material as StandardMaterial3D).albedo_color.a = 0.6 * k
	if player:
		_face(player.global_position, 4.0, get_physics_process_delta_time())
	if k < 1.0:
		return
	global_position = _leap_to
	velocity = Vector3.ZERO
	Fx.explosion(self, _leap_to + Vector3(0.0, 0.1, 0.0), SLAM_RADIUS * 0.7)
	AudioFx.play_3d(self, "warden_slam", global_position, 2.0, 1.0, 70.0)
	_shake_player(0.16)
	if player and not bool(player.get("dead")):
		var d := Vector2(player.global_position.x - _leap_to.x, player.global_position.z - _leap_to.z).length()
		if d < SLAM_RADIUS and absf(player.global_position.y - _leap_to.y) < 1.2:
			player.call("hurt", SLAM_DAMAGE, global_position)
	_enter("stalk")
	# Damage taken in the air can still have crossed a phase line.
	_wound(0.0)


func _brake_to_stop(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)


func _face(pt: Vector3, rate: float, delta: float) -> void:
	var d := pt - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-rate * delta))


# ------------------------------------------------------------------ death

func _die(_head: bool, _from: Vector3) -> void:
	if dead:
		return
	dead = true
	health = 0.0
	var was_leaping := state == "leap"
	state = "dying"
	tagged = false
	collision_layer = 0
	set_physics_process(false)
	_orb.visible = false
	if _shadow:
		_shadow.queue_free()
		_shadow = null
	if ping:
		ping.dismiss()
	_clear_rim(_visual)
	_floor_y = _leap_to.y if was_leaping else global_position.y
	died.emit(self)
	_t = 0.0
	AudioFx.play_3d(self, "warden_death", head_position(), 3.0, 1.0, 90.0)
	set_process(true)


## Falls to its knees, the furnace gutters out, and it turns back to stone and topples.
func _process(delta: float) -> void:
	if not dead:
		set_process(false)
		return
	var before := _t
	_t += delta
	# Killed in mid-leap: come down first.
	if global_position.y > _floor_y:
		_fall_v += 22.0 * delta
		global_position.y = maxf(_floor_y, global_position.y - _fall_v * delta)
	var p := _rest_pose()
	var k := smoothstep(0.0, 1.4, _t)
	p["torso"] = Vector3(-28.0, 0.0, 0.0).lerp(Vector3(-52.0, 0.0, 10.0), k) if _t > 0.7 else Vector3(12.0, 0.0, 0.0)
	p["neck"] = Vector3(-10.0, 0.0, 0.0) if _t > 0.7 else Vector3(38.0, 0.0, 0.0)
	p["jaw"] = Vector3(-34.0, 0.0, 0.0)
	p["l_leg"] = Vector3(lerpf(38.0, 72.0, k), 0.0, 0.0)
	p["r_leg"] = Vector3(lerpf(38.0, 78.0, k), 0.0, 0.0)
	p["l_shin"] = Vector3(lerpf(-72.0, -148.0, k), 0.0, 0.0)
	p["r_shin"] = Vector3(lerpf(-72.0, -150.0, k), 0.0, 0.0)
	p["l_arm"] = Vector3(62.0, 0.0, -14.0)
	p["r_arm"] = Vector3(70.0, 0.0, 10.0)
	p["l_wing"] = Vector3(0.0, 55.0, 35.0)
	p["r_wing"] = Vector3(0.0, -55.0, -35.0)
	_apply_pose(p, 4.0, delta)
	_visual.position.y = lerpf(_visual.position.y, -1.45 * k, 1.0 - exp(-6.0 * delta))
	var out := 1.0 - smoothstep(0.6, 2.8, _t)
	(_j["ember"] as StandardMaterial3D).emission_energy_multiplier = 5.0 * out * (0.7 + 0.3 * sin(_t * 26.0))
	(_j["ember"] as StandardMaterial3D).albedo_color = Color(0.12, 0.10, 0.09).lerp(Color(1.0, 0.42, 0.10), out)
	(_j["glow"] as OmniLight3D).light_energy = 5.0 * out
	(_j["eyes"] as StandardMaterial3D).albedo_color = Color(0.05, 0.05, 0.05).lerp(Color(1.0, 0.62, 0.2), out)
	if _t > 2.6:
		var f := clampf((_t - 2.6) / 0.9, 0.0, 1.0)
		_visual.rotation.x = -f * f * 1.05
	if before < 3.5 and _t >= 3.5:
		_shake_player(0.18)
		AudioFx.play_3d(self, "warden_slam", global_position, 3.0, 0.8, 90.0)
		var fwd := -global_transform.basis.z
		for i in 14:
			Fx.smoke_trail(self, global_position + fwd * randf_range(0.0, 3.5) + Vector3(randf_range(-1.2, 1.2), 0.3, randf_range(-1.2, 1.2)))
		crumbled.emit()
	if _t > 3.6:
		set_process(false)


# ------------------------------------------------------------------ animation

func _statue_pose() -> Dictionary:
	# Crouched on the plinth, wings folded round it, head bowed.
	return {
		"y": -0.95, "torso": Vector3(-42.0, 0.0, 0.0), "neck": Vector3(-14.0, 0.0, 0.0), "head": Vector3(14.0, 0.0, 0.0), "jaw": Vector3.ZERO,
		"l_leg": Vector3(82.0, 0.0, -14.0), "r_leg": Vector3(82.0, 0.0, 14.0), "l_shin": Vector3(-128.0, 0.0, 0.0), "r_shin": Vector3(-128.0, 0.0, 0.0),
		"l_foot": Vector3(46.0, 0.0, 0.0), "r_foot": Vector3(46.0, 0.0, 0.0),
		"l_arm": Vector3(58.0, 0.0, -8.0), "r_arm": Vector3(58.0, 0.0, 8.0), "l_fore": Vector3(18.0, 0.0, 0.0), "r_fore": Vector3(18.0, 0.0, 0.0),
		"l_hand": Vector3.ZERO, "r_hand": Vector3.ZERO, "l_wing": Vector3(0.0, 66.0, 12.0), "r_wing": Vector3(0.0, -66.0, -12.0),
	}


func _rest_pose() -> Dictionary:
	return {
		"y": 0.0, "torso": Vector3(-28.0, 0.0, 0.0), "neck": Vector3(-16.0, 0.0, 0.0), "head": Vector3(38.0, 0.0, 0.0), "jaw": Vector3(-8.0, 0.0, 0.0),
		"l_leg": Vector3(38.0, 0.0, -5.0), "r_leg": Vector3(38.0, 0.0, 5.0), "l_shin": Vector3(-72.0, 0.0, 0.0), "r_shin": Vector3(-72.0, 0.0, 0.0),
		"l_foot": Vector3(34.0, 0.0, 0.0), "r_foot": Vector3(34.0, 0.0, 0.0),
		"l_arm": Vector3(38.0, 0.0, -14.0), "r_arm": Vector3(38.0, 0.0, 14.0), "l_fore": Vector3(26.0, 0.0, 0.0), "r_fore": Vector3(26.0, 0.0, 0.0),
		"l_hand": Vector3.ZERO, "r_hand": Vector3.ZERO, "l_wing": Vector3(0.0, 52.0, 6.0), "r_wing": Vector3(0.0, -52.0, -6.0),
	}


func _pose_now(p: Dictionary) -> void:
	_pose = {}
	_apply_pose(p, 1000.0, 1.0)
	_visual.position.y = float(p["y"])
	_sync_head_point()


func _apply_pose(p: Dictionary, rate: float, delta: float) -> void:
	var b := 1.0 - exp(-rate * delta)
	for key in p:
		if key == "y":
			continue
		var n := _j[key] as Node3D
		var cur: Vector3 = _pose.get(key, p[key]) as Vector3
		cur = cur.lerp(p[key] as Vector3, b)
		_pose[key] = cur
		n.rotation_degrees = cur
	var tail: Array = _j["tail"]
	for i in tail.size():
		(tail[i] as Node3D).rotation_degrees = Vector3(26.0 - 5.0 * float(i), 9.0 * sin(_anim_t * 1.4 - float(i) * 0.6), 0.0)


func _sync_head_point() -> void:
	var hd := _j["head"] as Node3D
	var p := to_local(hd.global_position + hd.global_transform.basis * Vector3(0.0, 0.12, -0.12)) if is_inside_tree() else Vector3(0.0, 4.0, -1.0)
	head_point.position = p
	if _head_hit_area:
		_head_hit_area.position = p
	if ping:
		ping.position = p + Vector3(0.0, 1.0, 0.0)


func _animate(delta: float) -> void:
	var p := _rest_pose()
	var rate := 9.0
	var breath := sin(_anim_t * 1.7)
	p["torso"] += Vector3(breath * 2.0 + _flinch_pitch, _flinch_yaw, 0.0)
	p["l_wing"] += Vector3(0.0, breath * 4.0, 0.0)
	p["r_wing"] -= Vector3(0.0, breath * 4.0, 0.0)
	p["l_arm"] += Vector3(breath * 3.0, 0.0, 0.0)
	p["r_arm"] -= Vector3(breath * 3.0, 0.0, 0.0)
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.3 and state != "leap":
		var fwd_sign := 1.0 if (-global_transform.basis.z).dot(velocity) > -0.3 else -1.0
		_walk_bob += delta * spd * 1.35 * fwd_sign
		var s := sin(_walk_bob)
		var c := cos(_walk_bob)
		p["l_leg"] += Vector3(s * 24.0, 0.0, 0.0)
		p["r_leg"] += Vector3(-s * 24.0, 0.0, 0.0)
		p["l_shin"] += Vector3(-maxf(0.0, c) * 34.0 - s * 6.0, 0.0, 0.0)
		p["r_shin"] += Vector3(-maxf(0.0, -c) * 34.0 + s * 6.0, 0.0, 0.0)
		p["l_arm"] += Vector3(-s * 14.0, 0.0, 0.0)
		p["r_arm"] += Vector3(s * 14.0, 0.0, 0.0)
		p["torso"] += Vector3(0.0, -s * 7.0, s * 4.0)
		p["y"] = absf(c) * 0.10 - 0.08
		var step := int(floor(_walk_bob / PI))
		if step != _step_i:
			_step_i = step
			AudioFx.play_3d(self, "warden_step", global_position, -6.0, randf_range(0.9, 1.05), 40.0)
	match state:
		"wake":
			var k := smoothstep(0.2, 1.3, _t)
			var st := _statue_pose()
			for key in p:
				if key == "y":
					p["y"] = lerpf(float(st["y"]), 0.0, k)
				else:
					p[key] = (st[key] as Vector3).lerp(p[key] as Vector3, k)
			if _t > 1.2 and _t < 3.0:
				_roar_pose(p)
			if _t < 1.2:
				p["torso"] += Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))
			_apply_heat(smoothstep(0.2, 1.4, _t), delta)
		"roar":
			_roar_pose(p)
		"throw":
			var wind := 0.75 if fireball_index() == 0 else 0.5
			if not _did_hit:
				p["torso"] += Vector3(16.0, -26.0, 0.0)
				p["r_arm"] = Vector3(168.0, 0.0, 26.0)
				p["r_fore"] = Vector3(58.0, 0.0, 0.0)
				p["l_arm"] = Vector3(78.0, 0.0, -16.0)
				p["jaw"] = Vector3(-22.0, 0.0, 0.0)
				rate = 9.0 if wind > 0.6 else 13.0
			else:
				p["torso"] += Vector3(-20.0, 30.0, 0.0)
				p["r_arm"] = Vector3(62.0, 0.0, -14.0)
				p["r_fore"] = Vector3(10.0, 0.0, 0.0)
				rate = 20.0
		"claw":
			if _t < 0.55:
				p["torso"] += Vector3(12.0, -38.0, 0.0)
				p["r_arm"] = Vector3(105.0, 0.0, 78.0)
				p["r_fore"] = Vector3(42.0, 0.0, 0.0)
				p["jaw"] = Vector3(-30.0, 0.0, 0.0)
			else:
				p["torso"] += Vector3(-26.0, 48.0, 0.0)
				p["r_arm"] = Vector3(74.0, 0.0, -46.0)
				p["r_fore"] = Vector3(14.0, 0.0, 0.0)
				rate = 19.0
		"leap":
			if _t < 0.35:
				p["y"] = -0.75
				p["l_leg"] = Vector3(72.0, 0.0, -8.0)
				p["r_leg"] = Vector3(72.0, 0.0, 8.0)
				p["l_shin"] = Vector3(-118.0, 0.0, 0.0)
				p["r_shin"] = Vector3(-118.0, 0.0, 0.0)
				p["l_wing"] = Vector3(0.0, 30.0, -30.0)
				p["r_wing"] = Vector3(0.0, -30.0, 30.0)
			else:
				var flap := sin((_t - 0.35) * 11.0) * 22.0
				p["torso"] = Vector3(-46.0, 0.0, 0.0)
				p["l_wing"] = Vector3(0.0, 4.0, flap)
				p["r_wing"] = Vector3(0.0, -4.0, -flap)
				p["l_leg"] = Vector3(4.0, 0.0, -6.0)
				p["r_leg"] = Vector3(-6.0, 0.0, 6.0)
				p["l_arm"] = Vector3(100.0, 0.0, -34.0)
				p["r_arm"] = Vector3(100.0, 0.0, 34.0)
				rate = 14.0
		"reel":
			p["torso"] += Vector3(34.0, 14.0, 0.0)
			p["neck"] = Vector3(24.0, 0.0, 0.0)
			p["jaw"] = Vector3(-30.0, 0.0, 0.0)
			p["l_arm"] = Vector3(20.0, 0.0, -50.0)
			p["r_arm"] = Vector3(20.0, 0.0, 50.0)
	_apply_pose(p, rate, delta)
	_visual.position.y = lerpf(_visual.position.y, float(p["y"]), 1.0 - exp(-rate * delta))
	if state != "wake":
		_apply_heat(1.0 + 0.35 * float(phase - 1), delta)
	_sync_head_point()


func _roar_pose(p: Dictionary) -> void:
	var tr := sin(_anim_t * 42.0) * 1.6
	p["torso"] = Vector3(4.0 + tr, 0.0, 0.0)
	p["neck"] = Vector3(22.0, 0.0, tr)
	p["head"] = Vector3(18.0, tr * 1.5, 0.0)
	p["jaw"] = Vector3(-46.0, 0.0, 0.0)
	p["l_arm"] = Vector3(24.0, 0.0, -62.0)
	p["r_arm"] = Vector3(24.0, 0.0, 62.0)
	p["l_fore"] = Vector3(48.0, 0.0, 0.0)
	p["r_fore"] = Vector3(48.0, 0.0, 0.0)
	p["l_wing"] = Vector3(0.0, 8.0, -14.0)
	p["r_wing"] = Vector3(0.0, -8.0, 14.0)


func _apply_heat(target: float, delta: float) -> void:
	_heat = lerpf(_heat, target, 1.0 - exp(-4.0 * delta))
	var flick := 0.88 + 0.12 * sin(_anim_t * 9.0) + _hurt_flash * 0.6
	(_j["ember"] as StandardMaterial3D).emission_energy_multiplier = 2.6 * _heat * flick
	(_j["ember"] as StandardMaterial3D).albedo_color = Color(0.16, 0.14, 0.13).lerp(Color(1.0, 0.42, 0.10), clampf(_heat, 0.0, 1.0))
	(_j["glow"] as OmniLight3D).light_energy = 3.2 * _heat * flick
	(_j["eyes"] as StandardMaterial3D).albedo_color = Color(0.1, 0.09, 0.08).lerp(Color(1.0, 0.70, 0.26), clampf(_heat, 0.0, 1.0))
