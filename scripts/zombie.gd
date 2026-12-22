extends Enemy

## The tomb's dead. No gun, no cover: they claw out of the floor, shamble at Nocturne and
## maul him up close. Kinds: "zombie" (slow, sturdy) and "ghoul" (quick, frail).

const _Undead := preload("res://scripts/undead_mesh.gd")

const REACH := 1.95
const RISE_DUR := 1.5

var _ghoul := false
var _atk_t := -1.0
var _atk_hit := false
var _atk_cd := 0.0
var _rise_t := -1.0
var _groan_t := 0.0
var _lurch := 0.0
var _hand_l := Vector3(-0.16, 0.02, -0.12)
var _hand_r := Vector3(0.16, 0.02, -0.12)
var _limp := 0.0


## Set before the node enters the tree, because the body is built in _ready().
func set_ghoul(on: bool) -> void:
	_ghoul = on


func _make_rig(visual: Node3D) -> Dictionary:
	return _Undead.build_zombie(visual, _ghoul)


func configure(wave: int, _grenadier: bool = false, kind_id: String = "") -> void:
	_wave_num = maxi(wave, 1)
	kind = kind_id if kind_id != "" else "zombie"
	_limp = randf_range(0.15, 0.5)
	_groan_t = randf_range(0.5, 5.0)
	if kind == "ghoul":
		health = 55.0
		move_speed = 5.1
		shot_damage = 9.0 + float(wave) * 0.5
		_set_body_scale(1.08)
	else:
		health = 92.0 + float(wave) * 4.0
		move_speed = randf_range(2.3, 3.0)
		shot_damage = 13.0 + float(wave) * 0.8
		_set_body_scale(randf_range(1.12, 1.22))
	notice_mult = 0.75
	if _visual and not _kit_merged:
		_kit_merged = true
		PropUtil.merge_enemy_meshes(_visual)
	if _visual:
		_apply_rim(_visual)


## Claw up through the floor instead of standing there already.
func rise() -> void:
	_rise_t = 0.0
	collision_layer = 0
	if _visual:
		_visual.position.y = -2.1 * body_scale
	_burst_dirt()
	_groan(0.9)


func _visor_base() -> Color:
	return Color(1.0, 0.50, 0.24) if kind == "ghoul" else Color(0.62, 1.0, 0.72)


func _can_use_cover() -> bool:
	return false


func _drop_ammo() -> void:
	if get_tree() == null or get_tree().get_first_node_in_group("match") == null:
		return
	_AmmoPickup.spawn(self, global_position + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5)), 0.5)


func _groan(chance: float = 1.0) -> void:
	_groan_t = randf_range(3.5, 9.0)
	if randf() <= chance:
		AudioFx.play_3d(self, "zombie_groan_%d" % (1 + randi() % 3), global_position + Vector3(0.0, 1.5, 0.0), -5.0, randf_range(1.25, 1.5) if kind == "ghoul" else randf_range(0.85, 1.1), 30.0)


func _burst_dirt() -> void:
	for i in 5:
		Fx.smoke_trail(self, global_position + Vector3(randf_range(-0.6, 0.6), 0.1, randf_range(-0.6, 0.6)))


func _physics_process(delta: float) -> void:
	if dead:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and player.has_method("is_time_stopped") and bool(player.call("is_time_stopped")):
		visor_mat.albedo_color = Color(0.22, 0.55, 0.68)
		return
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	_visor_flash = move_toward(_visor_flash, 0.0, delta * 3.0)
	_flinch = move_toward(_flinch, 0.0, delta * 3.6)
	_wall_follow_t = maxf(0.0, _wall_follow_t - delta)
	_nav_repath_t = maxf(0.0, _nav_repath_t - delta)
	_atk_cd = maxf(0.0, _atk_cd - delta)
	_steer_cache_t -= delta
	_flinch_push = _flinch_push.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
	_flinch_visual_kick = _flinch_visual_kick.lerp(Vector3.ZERO, 1.0 - exp(-11.0 * delta))
	if not tagged:
		visor_mat.albedo_color = _visor_base().lerp(Color(1.0, 0.35, 0.2), _visor_flash)

	if _rise_t >= 0.0:
		_tick_rise(delta, player)
		return
	if _stagger_time > 0.0:
		_stagger_time -= delta
		_atk_t = -1.0
		_brake(14.0, delta)
		_finish(delta)
		return
	if bool(get_tree().get_meta("executing", false)):
		velocity = Vector3.ZERO
		return
	if dormant:
		_tick_dormant(player, delta)
		_finish(delta)
		return
	if player == null or bool(player.get("dead")):
		_atk_t = -1.0
		_patrol(delta)
		_finish(delta)
		return
	_groan_t -= delta
	if _groan_t <= 0.0:
		_groan(0.7)
	if _spot_pause > 0.0:
		_spot_pause -= delta
		_brake(14.0, delta)
		face_point(player.global_position)
		_finish(delta)
		return

	var to := player.global_position - global_position
	var level := absf(to.y) < 1.3
	to.y = 0.0
	var dist := to.length()
	if _atk_t >= 0.0:
		_tick_attack(delta, player, to, dist, level)
	elif dist < REACH * 0.86 and level and _atk_cd <= 0.0 and _sees(player):
		_atk_t = 0.0
		_atk_hit = false
	elif dist < 26.0 and dist > 0.05 and level and _sees(player):
		# Straight at him, lurching: a burst of speed, a drag, another burst.
		_lurch += delta * (2.6 if kind == "ghoul" else 1.7)
		var pace := 1.0 + 0.32 * sin(_lurch * 2.0)
		if dist > REACH * 0.7:
			var steered := _steer_direction(to / dist, minf(1.6, dist))
			velocity.x = steered.x * move_speed * pace
			velocity.z = steered.z * move_speed * pace
			_turn_to(steered, 8.0, delta)
		else:
			_brake(12.0, delta)
			_turn_to(to, 8.0, delta)
	else:
		_hunt_player(player, delta)
	_separate()
	if _flinch_push.length_squared() > 0.01:
		velocity.x += _flinch_push.x
		velocity.z += _flinch_push.z
	_slide()
	if _atk_t < 0.0:
		_tick_stuck_recovery(delta, player)
	_animate_body(delta)


func _finish(delta: float) -> void:
	_slide()
	_animate_body(delta)


func _brake(rate: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, rate * delta)
	velocity.z = move_toward(velocity.z, 0.0, rate * delta)


func _turn_to(dir: Vector3, rate: float, delta: float) -> void:
	if dir.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-rate * delta))


func _tick_rise(delta: float, player: Node3D) -> void:
	_rise_t += delta
	var k := clampf(_rise_t / RISE_DUR, 0.0, 1.0)
	velocity.x = 0.0
	velocity.z = 0.0
	_slide()
	_animate_body(delta)
	_visual.position.y = lerpf(-2.1 * body_scale, 0.0, 1.0 - pow(1.0 - k, 2.2))
	_sync_head()
	if player:
		face_point(player.global_position)
	if collision_layer == 0 and k > 0.4:
		collision_layer = 4
	if k >= 1.0:
		_rise_t = -1.0


func _windup_dur() -> float:
	return 0.34 if kind == "ghoul" else 0.52


func _tick_attack(delta: float, player: Node3D, to: Vector3, dist: float, level: bool) -> void:
	_atk_t += delta
	var wind := _windup_dur()
	if _atk_t < wind:
		_turn_to(to, 7.0, delta)
		_brake(9.0, delta)
	elif not _atk_hit:
		_atk_hit = true
		AudioFx.play_3d(self, "melee_swing", global_position + Vector3(0.0, 1.3, 0.0), -6.0, randf_range(0.75, 0.9), 20.0)
		if dist > 0.05:
			var d := to / dist
			velocity.x = d.x * 3.4
			velocity.z = d.z * 3.4
		var fwd := -global_transform.basis.z
		if dist < REACH and level and (dist < 0.4 or fwd.dot(to / maxf(dist, 0.01)) > 0.25):
			player.call("hurt", shot_damage, global_position)
			AudioFx.play_3d(self, "melee_hit", player.global_position + Vector3(0.0, 1.2, 0.0), -5.0, randf_range(0.8, 0.95), 20.0)
	else:
		_brake(10.0, delta)
	if _atk_t > wind + 0.42:
		_atk_t = -1.0
		_atk_cd = randf_range(0.25, 0.6) if kind == "ghoul" else randf_range(0.45, 0.95)


func brace_for_melee(dur: float) -> void:
	_atk_t = -1.0
	super(dur)


func _die(head: bool, from: Vector3) -> void:
	_rise_t = -1.0
	_groan(0.6)
	super(head, from)


func _animate_body(delta: float) -> void:
	if _visual == null or _torso == null:
		return
	_anim_t += delta
	var spd := Vector2(velocity.x, velocity.z).length()
	var fast := kind == "ghoul"
	var moving := spd > 0.25
	if moving:
		_walk_bob += delta * spd * (2.0 if fast else 2.7)
	var amp := clampf(spd / maxf(move_speed, 0.1), 0.0, 1.2) if moving else 0.0
	var s := sin(_walk_bob)
	var c := cos(_walk_bob)
	var sway := sin(_anim_t * 1.3)
	# One leg drags: smaller swing, stiffer knee.
	var drag := 1.0 - _limp
	var ll := s * 30.0 * amp + 6.0
	var rl := -s * 30.0 * amp * drag - 4.0
	var ls := -(10.0 + maxf(0.0, c) * 40.0 * amp)
	var rs := -(8.0 + maxf(0.0, -c) * 40.0 * amp * drag)
	var torso := Vector3((-30.0 if fast else -13.0) + sway * 2.5, s * 9.0 * amp, (s * 7.0 * amp if not fast else 0.0) + sway * 3.0)
	var bob := absf(c) * 0.03 * amp - 0.05
	var head := Vector3(-torso.x * 0.72 + 8.0 * sin(_anim_t * 0.9), sway * 12.0, 14.0 * sin(_anim_t * 0.63 + 1.0) + (12.0 if not fast else 0.0))
	# Hands, in torso space: hang when unaware, reach when hunting.
	var hl := Vector3(-0.22, -0.10 + 0.02 * sway, -0.10)
	var hr := Vector3(0.22, -0.12 - 0.02 * sway, -0.06)
	if not dormant:
		hl = Vector3(-0.15 + 0.03 * sway, 0.34 + 0.05 * sin(_anim_t * 2.1), -0.47)
		hr = Vector3(0.17, 0.24 + 0.06 * sin(_anim_t * 1.7 + 2.0), -0.42)
	if fast and moving:
		hl = Vector3(-0.24, 0.02 - s * 0.10, -0.24 - s * 0.20)
		hr = Vector3(0.24, 0.02 + s * 0.10, -0.24 + s * 0.20)
	if _rise_t >= 0.0:
		var k := _rise_t / RISE_DUR
		hl = Vector3(-0.20, lerpf(0.78, 0.2, k), -0.24)
		hr = Vector3(0.20, lerpf(0.86, 0.2, k), -0.18)
		head.x = 34.0 * (1.0 - k)
	var rate := 10.0
	if _atk_t >= 0.0:
		rate = 22.0
		var wind := _windup_dur()
		if _atk_t < wind:
			torso.x += 20.0
			hl = Vector3(-0.24, 0.72, -0.12)
			hr = Vector3(0.24, 0.78, -0.08)
			head.x -= 12.0
		else:
			torso.x -= 24.0
			torso.y += 14.0
			hl = Vector3(0.05, 0.10, -0.50)
			hr = Vector3(-0.06, 0.04, -0.48)
	var fl := clampf(_flinch, 0.0, 1.25)
	if _stagger_time > 0.0:
		torso += Vector3(22.0, 10.0, 0.0)
	if fl > 0.001:
		torso += Vector3(_flinch_pitch, _flinch_yaw, _flinch_roll) * fl
	var b := 1.0 - exp(-rate * delta)
	if _rise_t < 0.0:
		_visual.position = _visual.position.lerp(_flinch_visual_kick * fl, b)
	_left_leg.rotation_degrees.x = lerpf(_left_leg.rotation_degrees.x, ll, b)
	_right_leg.rotation_degrees.x = lerpf(_right_leg.rotation_degrees.x, rl, b)
	_left_shin.rotation_degrees.x = lerpf(_left_shin.rotation_degrees.x, ls, b)
	_right_shin.rotation_degrees.x = lerpf(_right_shin.rotation_degrees.x, rs, b)
	_torso.rotation_degrees = _torso.rotation_degrees.lerp(torso, b)
	_torso.position.y = lerpf(_torso.position.y, 0.98 + bob, b)
	_head_node.position = _torso.transform * Vector3(0.0, 0.62, -0.015)
	_head_node.rotation_degrees = _head_node.rotation_degrees.lerp(_torso.rotation_degrees * 0.8 + head, b)
	_hand_l = _hand_l.lerp(hl, b)
	_hand_r = _hand_r.lerp(hr, b)
	PropUtil.pose_arm_ik(_left_arm, _left_forearm, _hand_l, Vector3(-0.6, -0.8, 0.2))
	PropUtil.pose_arm_ik(_right_arm, _right_forearm, _hand_r, Vector3(0.6, -0.8, 0.2))
	_sync_head()


## The hunched head is well in front of the feet: headshots have to follow it.
func _sync_head() -> void:
	var p := _visual.transform * (_head_node.position + _head_node.basis * Vector3(0.0, 0.03, -0.03))
	head_point.position = p
	if _head_hit_area == null:
		_head_hit_area = get_node_or_null("HeadHit") as Area3D
	if _head_hit_area:
		_head_hit_area.position = p
	if ping:
		ping.position = p + Vector3(0.0, 0.55, 0.0)
