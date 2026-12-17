class_name Enemy
extends CharacterBody3D

const _Grenade := preload("res://scripts/grenade.gd")
const Blood := preload("res://scripts/blood.gd")
const _AmmoPickup := preload("res://scripts/ammo_pickup.gd")
const EnemyTexRef := preload("res://scripts/enemy_tex.gd")

signal died(enemy: Enemy)

const WORLD_LAYER := 1
## Hostiles are built a touch larger than the operative so they read at range.
const BODY_SCALE := 1.16
const _RIM_SHADER := preload("res://shaders/hostile_rim.gdshader")
static var _rim_mat: ShaderMaterial
## Bodies stay down for a while; only the newest few are kept.
const CORPSE_LIFETIME := 16.0
const MAX_CORPSES := 10
static var _corpses: Array[Node3D] = []
var _dropped_rifle: Node3D
# Execute: the kill is decided instantly but the body is held, frozen and lit,
# until the operative's shot actually reaches it.
static var _exec_rim_mat: ShaderMaterial
var _exec_hold := false
var _ds: Dictionary = {}
# Story-mode posting: unaware guards idle or patrol until they notice Nocturne.
var dormant := false
var _post_look := Vector3.ZERO
var _patrol_pts: Array[Vector3] = []
var _patrol_i := 0
var _suspicion := 0.0
## Seconds left turning toward a heard footstep, and where it came from.
var _heard_t := 0.0
var _heard_pos := Vector3.ZERO
var _alert_delay := -1.0
var _spot_pause := 0.0
var _melee_knock := Vector3.ZERO
## How far a guard on station can pick Nocturne out (dusk shortens it), and how fast.
var sight_range := 22.0
var notice_mult := 1.0
## Rooftop missions: never walk off a roof edge (gaps between buildings, street below).
var edge_guard := false
var body_scale := BODY_SCALE
var _held_from := Vector3.ZERO
var _held_away := Vector3.ZERO

var health := 100.0
var dead := false
var tagged := false
var tag_index := -1
var death_cause := ""
var move_speed := 2.15
var shoot_interval := 2.4
var shot_damage := 8.0
var tutorial_passive := false
var tutorial_no_shoot := false
var is_grenadier := false
## rifleman | grenadier | breacher | marksman | juggernaut
var kind := "rifleman"
var helmet_armored := false
var score_bonus := 0
var _burst_left := 0
var _burst_t := 0.0
var _burst_gap := 0.11
var _burst_spread := 0.22
var _wave_num := 1
var _fire_kick := 0.0
var _laser_w := 0.015
var _armor_helmet: Node3D

var ping: PingMarker
var head_point: Marker3D
var muzzle_point: Marker3D
var visor_mat: StandardMaterial3D
var laser: MeshInstance3D

var _windup := 0.0
var _cooldown := 1.2
var _aim_point := Vector3.ZERO
var _dest := Vector3.ZERO
var _wait := 0.4
var _strafe_dir := 1.0
var _strafe_time := 1.0
var _visor_flash := 0.0
var _stagger_time := 0.0
var _grenade_cd := 5.0
var _grenade_windup := 0.0
var _grenade_follow := 0.0
var _grenade_target := Vector3.ZERO
var _grenadier_gear_built := false
var _flinch := 0.0
var _flinch_pitch := 0.0
var _flinch_yaw := 0.0
var _flinch_roll := 0.0
var _flinch_push := Vector3.ZERO
var _flinch_visual_kick := Vector3.ZERO
var _anim_t := 0.0
var _walk_bob := 0.0

## Tactical cover & combat evasion state: "none" | "seeking" | "hiding" | "peeking"
var cover_state := "none"
var cover_low := true
var _cover_spot := Vector3.ZERO
var _cover_normal := Vector3.ZERO
var _cover_peek_side := 0.0
var _cover_hold_t := 0.0
var _cover_peek_t := 0.0
var _cover_peeks_left := 0
var _cover_search_cd := 0.8
var _cover_seek_t := 0.0
var _crouch_blend := 0.0
var _peek_lean_blend := 0.0
var _evade_t := 0.0
var _evade_dir := Vector3.ZERO
var _evade_cd := 2.0
var _avoid_side := 1.0
# Steering is the AI's most expensive step (a fan of wall rays); reuse a result briefly
# while the wanted heading hasn't really changed.
var _steer_cache_t := 0.0
var _head_hit_area: Area3D = null
var _match_cache: Node = null
var _kit_merged := false
var _body_shape: CollisionShape3D = null
var _steer_cache_wish := Vector3.ZERO
var _steer_cache_out := Vector3.ZERO
var _steer_cache_probe := 0.0
var _wall_follow_t := 0.0
var _wall_follow_dir := Vector3.ZERO
var _stuck_t := 0.0
var _stuck_sample_t := 0.0
var _stuck_origin := Vector3.ZERO
var _nav_repath_t := 0.0
var _door_bias := 0.0

var _visual: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_shin: Node3D
var _right_shin: Node3D
var _torso: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_forearm: Node3D
var _right_forearm: Node3D
var _head_node: Node3D
var _rifle: Node3D
var _hand_grenade: Node3D = null


func _ready() -> void:
	add_to_group("enemy")
	set_process(false)
	_anim_t = randf() * TAU
	_avoid_side = 1.0 if randf() < 0.5 else -1.0
	_door_bias = randf_range(-0.22, 0.22)
	_stuck_origin = global_position
	_build_body()
	_cooldown = randf_range(1.20, 1.95)
	_cover_search_cd = randf_range(0.35, 1.25)
	var shooter := get_tree().get_first_node_in_group("player")
	if shooter and shooter.has_method("_on_enemy_died") and not died.is_connected(shooter._on_enemy_died):
		died.connect(shooter._on_enemy_died)


func configure(wave: int, grenadier: bool = false, kind_id: String = "") -> void:
	tutorial_passive = false
	tutorial_no_shoot = false
	_wave_num = maxi(wave, 1)
	kind = kind_id if kind_id != "" else ("grenadier" if grenadier else "rifleman")
	is_grenadier = kind == "grenadier"
	move_speed = 2.15 + minf(float(wave), 6.0) * 0.14
	shoot_interval = maxf(0.85, 1.85 - float(wave) * 0.10)
	shot_damage = 5.5 + float(wave) * 0.35
	match kind:
		"grenadier":
			health = 120.0
			shoot_interval = maxf(1.05, 1.95 - float(wave) * 0.09)
			shot_damage = 5.2 + float(wave) * 0.32
			_grenade_cd = randf_range(3.6, 5.2)
			_apply_grenadier_look()
		"breacher":
			# Shotgun rusher: fast and fragile, closes the gap and blasts buckshot.
			health = 70.0
			move_speed = 4.2 + minf(float(wave), 8.0) * 0.08
			shoot_interval = 1.10
			shot_damage = 4.2 + float(wave) * 0.24
			score_bonus = 30
			_apply_breacher_look()
		"marksman":
			# Holds long range and lines up high-velocity precision sniper rounds.
			health = 90.0
			move_speed = 1.95
			shoot_interval = 2.15
			shot_damage = 22.0 + float(wave) * 0.75
			score_bonus = 60
			_laser_w = 0.032
			_apply_marksman_look()
		"juggernaut":
			# Armoured heavy: relentless suppressive LMG bursts. Helmet stops one headshot.
			health = 340.0 + float(wave) * 10.0
			move_speed = 1.42
			shoot_interval = 1.45
			shot_damage = 4.8 + float(wave) * 0.28
			helmet_armored = true
			score_bonus = 150
			_set_body_scale(1.42)
			_apply_juggernaut_look()
	if _visual:
		if not _kit_merged:
			_kit_merged = true
			PropUtil.merge_enemy_meshes(_visual)
		_apply_rim(_visual)


func _windup_time() -> float:
	match kind:
		"breacher":
			return 0.32
		"marksman":
			return 0.98
		"juggernaut":
			return 0.48
		"grenadier":
			return 0.45
	return 0.42


func _fire_range() -> float:
	match kind:
		"breacher":
			return 10.0
		"marksman":
			return 38.0
		"juggernaut":
			return 26.0
	return 26.0


func _sight_range() -> float:
	return 44.0 if kind == "marksman" else 34.0


func configure_tutorial(passive: bool, can_shoot: bool = false, hp: float = 100.0) -> void:
	tutorial_passive = passive
	tutorial_no_shoot = not can_shoot
	health = hp
	move_speed = 0.0 if passive else 1.85
	shoot_interval = 2.6
	shot_damage = 4.0


func head_position() -> Vector3:
	if head_point:
		return head_point.global_position
	return global_position + Vector3(0, 1.64 * body_scale, 0)


func set_tagged(on: bool, index: int) -> void:
	tagged = on
	tag_index = index
	if ping == null:
		return
	if on:
		if ping.showing and not ping.shattering:
			ping.set_number(index + 1)
		else:
			ping.show_index(index + 1)
	else:
		ping.dismiss()


func telegraph_lock(on: bool) -> void:
	if visor_mat == null:
		return
	if on:
		visor_mat.albedo_color = Color(0.82, 0.8, 0.74)
	else:
		visor_mat.albedo_color = PropUtil.VISOR


func take_body_hit(amount: float, from: Vector3 = Vector3.ZERO, hit_pos: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	health -= amount
	# Only a guard who survives the hit raises the alarm; a clean kill is as loud as the gun.
	if health > 0.0:
		_wake_from_hit()
	_visor_flash = 1.0
	var src := from if from != Vector3.ZERO else (global_position - global_transform.basis.z * 4.0)
	var wound := hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0.0, 1.15 * body_scale, 0.0)
	Blood.hit(self, wound, wound - src, false)
	if health <= 0.0:
		death_cause = "body"
		_die(false, src)
		return

	var strength := clampf(amount / 34.0, 0.65, 1.55)
	if kind == "juggernaut":
		strength *= 0.4
	var local_from := global_transform.basis.inverse() * (src - global_position)
	var front_sign := 1.0 if local_from.z <= 0.15 else -1.0
	var side_sign := 0.0
	if hit_pos != Vector3.ZERO:
		var local_hit := global_transform.basis.inverse() * (hit_pos - global_position)
		if absf(local_hit.x) > 0.035:
			side_sign = signf(local_hit.x)
	if side_sign == 0.0:
		side_sign = -1.0 if randf() < 0.5 else 1.0

	_flinch = clampf(maxf(_flinch, 0.88) + 0.16, 0.0, 1.22)
	_flinch_pitch = clampf(front_sign * randf_range(22.0, 29.0) * strength, -34.0, 36.0)
	_flinch_yaw = clampf(-side_sign * front_sign * randf_range(16.0, 23.0) * strength, -28.0, 28.0)
	_flinch_roll = clampf(-side_sign * randf_range(7.0, 12.0) * strength, -15.0, 15.0)

	var away := global_position - src
	away.y = 0.0
	if away.length_squared() > 0.001:
		away = away.normalized()
	else:
		away = global_transform.basis.z
	_flinch_push = away * clampf(2.4 * strength, 1.6, 4.2)
	var local_away := global_transform.basis.inverse() * away
	_flinch_visual_kick = Vector3(local_away.x * 0.055, -0.022, local_away.z * 0.075) * minf(strength, 1.35)

	if _windup > 0.0:
		_windup = minf(_windup + 0.22 * strength, maxf(0.78, _windup_time() + 0.2))
		_aim_point += Vector3(randf_range(-0.45, 0.45), randf_range(0.2, 0.55), randf_range(-0.45, 0.45)) * strength
	if _grenade_windup > 0.0:
		_grenade_windup = minf(_grenade_windup + 0.22 * strength, 0.95)
	# Tactical hit reaction: duck back into cover early, or scramble/sidestep to safety!
	if not tutorial_passive and not tutorial_no_shoot:
		if cover_state == "peeking":
			_cover_peek_t = minf(_cover_peek_t, 0.14)
		elif cover_state == "none":
			if _can_use_cover():
				_cover_search_cd = 0.0
			if _evade_cd <= 0.0 and kind in ["rifleman", "grenadier", "breacher"]:
				_trigger_evade(src)

	# Immediate hit-frame pose kick so reactions read immediately, even in time-stop.
	if _visual:
		_visual.position = _visual.position.lerp(_flinch_visual_kick, 0.55)
	if _torso:
		_torso.rotation_degrees = Vector3(
			clampf(_torso.rotation_degrees.x + _flinch_pitch * 0.45, -38.0, 42.0),
			clampf(_torso.rotation_degrees.y + _flinch_yaw * 0.45, -34.0, 34.0),
			clampf(_torso.rotation_degrees.z + _flinch_roll * 0.45, -20.0, 20.0)
		)
	if _head_node:
		if _torso:
			_head_node.position = _torso.transform * Vector3(0.0, 0.62, -0.015)
		_head_node.rotation_degrees = Vector3(
			clampf(_head_node.rotation_degrees.x + _flinch_pitch * 0.55, -45.0, 52.0),
			clampf(_head_node.rotation_degrees.y + _flinch_yaw * 0.4, -36.0, 36.0),
			clampf(_head_node.rotation_degrees.z + _flinch_roll * 0.35, -22.0, 22.0)
		)
	if _rifle:
		var pitch_sign := 1.0 if absf(_flinch_pitch) <= 0.1 else signf(_flinch_pitch)
		_rifle.position += Vector3(_flinch_yaw * 0.002, 0.035, 0.045 * pitch_sign) * 0.5
		_rifle.rotation_degrees += Vector3(8.5 * clampf(strength, 0.7, 1.3), _flinch_yaw * 0.4, _flinch_roll * 0.35)
		if _torso and _right_arm and _right_forearm and _left_arm and _left_forearm:
			var inv_torso := _torso.transform.affine_inverse()
			var r_grip := inv_torso * (_rifle.transform * Vector3(0.0, -0.04, 0.04))
			var l_forend := inv_torso * (_rifle.transform * Vector3(0.0, -0.01, -0.15))
			PropUtil.pose_arm_ik(_right_arm, _right_forearm, r_grip, Vector3(0.45, -0.85, 0.45))
			PropUtil.pose_arm_ik(_left_arm, _left_forearm, l_forend, Vector3(-0.45, -0.85, 0.45))


func take_precision_hit(from: Vector3) -> void:
	if dead:
		return
	if helmet_armored:
		_wake_from_hit()
		_strip_helmet(from)
		return
	health = 0.0
	death_cause = "head"
	_die(true, from)


## Freeze in place for the moment Nocturne closes in to strike (doesn't raise the alarm).
func brace_for_melee(dur: float) -> void:
	if dead:
		return
	_stagger_time = maxf(_stagger_time, dur)
	_windup = 0.0
	_burst_left = 0
	_grenade_windup = 0.0
	if laser:
		laser.visible = false


func melee_kill(from: Vector3, knock: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	_melee_knock = knock
	if knock != Vector3.ZERO:
		# Spit and blood off the point of impact.
		var hp := head_position()
		Blood.hit(self, hp, knock, false)
	if helmet_armored:
		# Too heavy to take down while armoured: the grapple rips the helmet off.
		_strip_helmet(from)
		return
	health = 0.0
	death_cause = "takedown"
	_die(true, from)


func execute_headshot(from: Vector3, hold: bool = false) -> void:
	if dead:
		return
	health = 0.0
	death_cause = "execute"
	_exec_hold = hold
	_die(true, from)


## Plays a held Execute death: shatter the mark, burst, and fall.
func release_execute_death(from: Vector3 = Vector3.ZERO) -> void:
	if not _exec_hold or not is_inside_tree():
		return
	_exec_hold = false
	var src := from if from != Vector3.ZERO else _held_from
	var visual := get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	_clear_rim(visual)
	if ping:
		ping.shatter()
	var hp := head_position()
	Blood.hit(self, hp, hp - src, true)
	_spawn_gel(true)
	_play_death(visual, visual.get_node_or_null("Head") as Node3D, true, _held_away)


## Spawn Bio-Gel Canister pickup in live arena matches.
func _spawn_gel(head: bool) -> void:
	if get_tree() == null or get_tree().get_first_node_in_group("match") == null:
		return
	var gel_amt := 2 if (head or death_cause == "takedown" or death_cause == "execute") else 1
	if kind == "juggernaut":
		gel_amt += 2
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("has_upgrade") and bool(player.call("has_upgrade", "enh_gel_Magnet")):
		if randf() < 0.5:
			gel_amt += 1
	GelPickup.spawn(self, global_position + Vector3(randf_range(-0.25, 0.25), 0.0, randf_range(-0.25, 0.25)), gel_amt)
	# Every hostile drops some ammo next to the gel; heavies carry more.
	var side := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * 0.8
	_AmmoPickup.spawn(self, global_position + side, 2.0 if kind == "juggernaut" else 1.0)


func _hold_for_execute(visual: Node3D) -> void:
	if _exec_rim_mat == null:
		_exec_rim_mat = ShaderMaterial.new()
		_exec_rim_mat.shader = _RIM_SHADER
		_exec_rim_mat.set_shader_parameter("rim_color", Color(1.0, 0.16, 0.10))
		_exec_rim_mat.set_shader_parameter("near_strength", 1.6)
		_exec_rim_mat.set_shader_parameter("far_strength", 2.2)
		_exec_rim_mat.set_shader_parameter("rim_power", 1.5)
	for c in visual.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).material_overlay = _exec_rim_mat
	if ping:
		ping.flare()
	# Safety: never leave a body frozen if the volley is interrupted.
	get_tree().create_timer(4.0, true, false, true).timeout.connect(release_execute_death)


func stagger(from: Vector3, duration: float = 0.75) -> void:
	if dead:
		return
	_wake_from_hit()
	_stagger_time = maxf(_stagger_time, duration)
	_burst_left = 0
	_windup = 0.0
	_grenade_windup = 0.0
	_grenade_follow = 0.0
	if _hand_grenade:
		_hand_grenade.visible = false
	if laser:
		laser.visible = false
	var push := global_position - from
	push.y = 0.0
	if push.length_squared() > 0.01:
		velocity = push.normalized() * 6.5


func face_point(point: Vector3) -> void:
	var flat := point - global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return
	rotation.y = atan2(-flat.x, -flat.z)


func _slide() -> void:
	if edge_guard and is_on_floor():
		var hv := Vector3(velocity.x, 0.0, velocity.z)
		if hv.length_squared() > 0.04:
			var ahead := global_position + hv.normalized() * 0.75
			var q := PhysicsRayQueryParameters3D.create(ahead + Vector3(0.0, 0.6, 0.0), ahead + Vector3(0.0, -1.6, 0.0))
			q.collision_mask = 1
			q.exclude = [get_rid()]
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				velocity.x = 0.0
				velocity.z = 0.0
	move_and_slide()
	if global_position.y < -14.0 and not dead:
		take_body_hit(9999.0, global_position + Vector3(0.0, 4.0, 0.0))


func _physics_process(delta: float) -> void:
	if dead:
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	# Freeze completely while the player's Chrono Leap (or any menu) holds time still.
	if player and player.has_method("is_time_stopped") and bool(player.call("is_time_stopped")):
		if visor_mat:
			visor_mat.albedo_color = Color(0.22, 0.55, 0.68)
		return

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	_visor_flash = move_toward(_visor_flash, 0.0, delta * 3.0)
	_fire_kick = move_toward(_fire_kick, 0.0, delta * 7.5)
	_flinch = move_toward(_flinch, 0.0, delta * 3.6)
	_grenade_follow = maxf(0.0, _grenade_follow - delta)
	_evade_cd = maxf(0.0, _evade_cd - delta)
	_cover_search_cd = maxf(0.0, _cover_search_cd - delta)
	_wall_follow_t = maxf(0.0, _wall_follow_t - delta)
	_nav_repath_t = maxf(0.0, _nav_repath_t - delta)
	_steer_cache_t -= delta
	_flinch_push = _flinch_push.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
	_flinch_visual_kick = _flinch_visual_kick.lerp(Vector3.ZERO, 1.0 - exp(-11.0 * delta))
	if _flinch <= 0.001:
		_flinch_pitch = 0.0
		_flinch_yaw = 0.0
		_flinch_roll = 0.0
	if visor_mat and not tagged:
		if _grenade_windup > 0.0:
			var pulse := 0.5 + 0.5 * sin(_anim_t * 18.0)
			visor_mat.albedo_color = Color(0.88, 0.42, 0.12).lerp(Color(1.0, 0.68, 0.20), pulse)
		else:
			var hot := Color(0.55, 0.22, 0.18)
			var cool := _visor_base()
			visor_mat.albedo_color = cool.lerp(hot, _visor_flash)

	if _stagger_time > 0.0:
		_stagger_time -= delta
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		_slide()
		_animate_body(delta)
		return

	if bool(get_tree().get_meta("executing", false)):
		velocity = Vector3.ZERO
		laser.visible = false
		return

	if dormant:
		_tick_dormant(player, delta)
		_slide()
		_animate_body(delta)
		return

	if _spot_pause > 0.0:
		# The beat between "huh?" and opening fire.
		_spot_pause -= delta
		laser.visible = false
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		if player:
			face_point(player.global_position)
		_slide()
		_animate_body(delta)
		return

	if tutorial_passive:
		_leave_cover()
		laser.visible = false
		velocity.x = 0.0
		velocity.z = 0.0
		if player and not bool(player.get("dead")):
			face_point(player.global_position)
		_slide()
		_animate_body(delta)
		return

	if player == null or bool(player.get("dead")):
		_leave_cover()
		laser.visible = false
		_patrol(delta)
		_slide()
		_animate_body(delta)
		return

	var dist := global_position.distance_to(player.global_position)
	var sees := dist < _sight_range() and _sees(player)
	if _burst_left > 0 and not tutorial_no_shoot:
		_tick_burst(player, delta)
	if not tutorial_no_shoot and _grenade_windup > 0.0:
		laser.visible = false
		face_point(player.global_position)
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		_grenade_windup -= delta
		if _grenade_windup > 0.28:
			_grenade_target = player.global_position
		if _grenade_windup <= 0.0:
			_throw_grenade()
	elif not tutorial_no_shoot and _evade_t > 0.0:
		_evade_t -= delta
		face_point(player.global_position)
		laser.visible = false
		velocity.x = _evade_dir.x * move_speed * 1.95
		velocity.z = _evade_dir.z * move_speed * 1.95
	elif _step_cover(player, dist, delta):
		pass
	elif sees:
		face_point(player.global_position)
		if tutorial_no_shoot:
			_windup = 0.0
			laser.visible = false
			_strafe(player, delta)
		else:
			if is_grenadier and dist < 24.0:
				_grenade_cd -= delta
			if is_grenadier and _grenade_cd <= 0.0 and _windup <= 0.0 and _stagger_time <= 0.0 and _flinch < 0.25 and dist >= 6.0 and dist <= 22.0 and _grenade_follow <= 0.0:
				_begin_grenade_throw(player)
			elif _windup > 0.0:
				_windup -= delta
				_aim_laser()
				if kind == "marksman":
					velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
					velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
				else:
					_combat_move(player, delta)
					velocity.x *= 0.42
					velocity.z *= 0.42
				if _windup <= 0.0:
					_fire_at_player()
					_cooldown = shoot_interval * randf_range(0.82, 1.12)
					laser.visible = false
			else:
				laser.visible = false
				_cooldown -= delta
				if _can_use_cover() and _cover_search_cd <= 0.0 and _burst_left <= 0:
					var found_cover := find_cover_spot(player)
					if not found_cover.is_empty():
						enter_cover_seek(found_cover)
					else:
						_cover_search_cd = randf_range(1.4, 2.3)
				if cover_state == "none":
					if _cooldown <= 0.0 and dist < _fire_range() and _burst_left <= 0:
						_begin_windup(player)
					else:
						_combat_move(player, delta)
						if _burst_left > 0 and kind != "marksman":
							velocity.x *= 0.50
							velocity.z *= 0.50
	else:
		_windup = 0.0
		laser.visible = false
		if is_grenadier and not tutorial_no_shoot and dist < 24.0:
			_grenade_cd -= delta
		if is_grenadier and not tutorial_no_shoot and _grenade_cd <= 0.0 and _stagger_time <= 0.0 and _flinch < 0.25 and dist >= 6.0 and dist <= 22.0 and _grenade_follow <= 0.0:
			face_point(player.global_position)
			_begin_grenade_throw(player)
		elif _can_use_cover() and _cover_search_cd <= 0.0 and dist < _fire_range() + 4.0:
			var hunt_cover := find_cover_spot(player)
			if not hunt_cover.is_empty():
				enter_cover_seek(hunt_cover)
			else:
				_cover_search_cd = randf_range(1.4, 2.4)
		if cover_state == "none":
			# Hunt: route cleanly across multi-chamber doorways and flank around obstacles
			# so waves never stall behind cover or walls.
			_hunt_player(player, delta)
	_separate()
	if _flinch_push.length_squared() > 0.01:
		velocity.x += _flinch_push.x
		velocity.z += _flinch_push.z
	_slide()
	_tick_stuck_recovery(delta, player)
	_animate_body(delta)


func _die(head: bool, from: Vector3) -> void:
	dead = true
	tagged = false
	cover_state = "none"
	_evade_t = 0.0
	_grenade_windup = 0.0
	_grenade_follow = 0.0
	if _hand_grenade:
		_hand_grenade.visible = false
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	laser.visible = false
	if _exec_hold:
		pass
	elif head:
		ping.shatter()
	else:
		ping.dismiss()
	var away := global_position - from
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = global_transform.basis.z
	else:
		away = away.normalized()

	# Held Execute victims drop their gel when the shot actually lands.
	if not _exec_hold:
		_spawn_gel(head)

	died.emit(self)
	var visual := get_node("Visual") as Node3D
	_register_corpse()
	get_tree().create_timer(CORPSE_LIFETIME, false).timeout.connect(_sink_corpse)
	if _exec_hold:
		_held_from = from
		_held_away = away
		_hold_for_execute(visual)
		return
	_clear_rim(visual)
	var head_node := visual.get_node("Head") as Node3D
	if head and death_cause != "takedown":
		var hp := head_position()
		Blood.hit(self, hp, hp - from, true)
	_play_death(visual, head_node, head, away)


## One loose joint of the dying body: a damped spring toward a pose target,
## shoved around by the body's own fall so limbs lag, flop and whip.
class DeathJoint:
	var node: Node3D
	var ang: Vector3
	var vel := Vector3.ZERO
	var target: Vector3
	var k := 60.0
	var c := 9.0
	var inertia := 0.0

	func _init(n: Node3D, start: Vector3) -> void:
		node = n
		ang = start
		target = start

	func step(dt: float, fling: Vector3) -> void:
		var acc := (target - ang) * k - vel * c - fling * inertia
		vel += acc * dt
		ang += vel * dt


## Procedural death. The body topples like an inverted pendulum (slow start,
## accelerating fall, one bounce), its hips sink as the knees give, and every
## joint is a loose spring so the head and arms lag and flop. Three styles:
## crumple (knees first, then forward), blown back, and spin down.
func _play_death(visual: Node3D, head_node: Node3D, head: bool, away: Vector3) -> void:
	var local_away := global_transform.basis.inverse() * away
	local_away.y = 0.0
	if local_away.length_squared() < 0.01:
		local_away = Vector3(0.0, 0.0, 1.0)
	local_away = local_away.normalized()
	var style := "back"
	var struck := death_cause == "takedown" and _melee_knock != Vector3.ZERO
	if struck:
		# Knocked off their feet in the direction of the blow.
		style = "spin" if absf(local_away.x) > 0.6 else "back"
	elif death_cause == "takedown":
		style = "crumple"
	elif absf(local_away.x) > 0.55 and not head:
		style = "spin"
	elif not head and randf() < 0.55:
		style = "crumple"
	elif head and randf() < 0.25:
		style = "crumple"
	# Fall direction (visual-local, XZ). Back = away from the shot; crumple = forward.
	var fall := local_away
	if style == "crumple":
		fall = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, randf_range(-0.6, 0.6))
	elif style == "spin":
		fall = (local_away + Vector3(0.0, 0.0, randf_range(-0.5, 0.5))).normalized()
	var react := 0.04 if head else 0.16
	if struck:
		fall = local_away
		react = 0.02
	elif death_cause == "takedown":
		react = 0.10
	var ds := {
		"t": 0.0,
		"style": style,
		"head": head,
		"fall": fall,
		"react": react,
		"theta": deg_to_rad(randf_range(2.0, 6.0)),
		# Initial tip from the hit: headshots and blasts tip fast, crumples barely.
		"omega": (randf_range(1.6, 2.4) if head else randf_range(0.6, 1.1)) * (0.25 if style == "crumple" else 1.0),
		"ground": deg_to_rad(randf_range(84.0, 92.0)),
		"bounced": 0,
		"sink": 0.0,
		"sink_v": 0.0,
		"twist": 0.0,
		"twist_v": (randf_range(4.0, 7.0) * signf(local_away.x if absf(local_away.x) > 0.05 else randf() - 0.5)) if style == "spin" else randf_range(-1.2, 1.2),
		"twist_target": (randf_range(70.0, 130.0) if style == "spin" else randf_range(-25.0, 25.0)),
		"visual": visual,
		"pos0": visual.position,
		"landed_t": -1.0,
		# Hit-stop: the body holds for a beat at the moment of contact.
		"hold": 0.075 if struck else 0.0,
	}
	if struck:
		ds["omega"] = randf_range(2.4, 3.2)
	ds["twist_target"] = deg_to_rad(float(ds["twist_target"]) * signf(float(ds["twist_v"]) + 0.0001))
	# Joints, starting from the live pose.
	var joints := {}
	if _torso:
		joints["torso"] = DeathJoint.new(_torso, _torso.rotation_degrees)
	if head_node:
		joints["head"] = DeathJoint.new(head_node, head_node.rotation_degrees)
	for n in [_left_leg, _right_leg, _left_shin, _right_shin, _left_arm, _right_arm, _left_forearm, _right_forearm]:
		if n:
			joints[n.name] = DeathJoint.new(n, n.rotation_degrees)
	ds["joints"] = joints
	# Hit reaction: an impulse through the spine, head whips, arms fling.
	var back_sign := 1.0 if fall.z > 0.0 else -1.0
	if joints.has("head"):
		var hj: DeathJoint = joints["head"]
		hj.vel = Vector3(back_sign * (520.0 if head else 160.0), randf_range(-200.0, 200.0), randf_range(-160.0, 160.0))
		if struck:
			# The blow snaps the head round: hard yaw + roll toward the strike.
			hj.vel = Vector3(back_sign * 420.0, local_away.x * 760.0, -local_away.x * 620.0)
		hj.k = 70.0
		hj.c = 7.0
		hj.inertia = 0.9
	if joints.has("torso"):
		var tj: DeathJoint = joints["torso"]
		tj.vel = Vector3(back_sign * (90.0 if head else 220.0), randf_range(-120.0, 120.0), -fall.x * 160.0)
		tj.k = 55.0
		tj.c = 10.0
		tj.inertia = 0.25
	for arm_name in ["LeftArm", "RightArm"]:
		if joints.has(arm_name):
			var aj: DeathJoint = joints[arm_name]
			var sgn := -1.0 if arm_name == "LeftArm" else 1.0
			aj.vel = Vector3(randf_range(-260.0, 120.0), 0.0, sgn * randf_range(120.0, 320.0))
			aj.k = 22.0
			aj.c = 5.0
			aj.inertia = 1.2
	for fore_name in ["LeftForearm", "RightForearm"]:
		if joints.has(fore_name):
			var fj: DeathJoint = joints[fore_name]
			fj.k = 26.0
			fj.c = 5.5
			fj.inertia = 0.8
	for leg_name in ["LeftLeg", "RightLeg", "LeftShin", "RightShin"]:
		if joints.has(leg_name):
			var lj: DeathJoint = joints[leg_name]
			lj.k = 70.0
			lj.c = 11.0
			lj.inertia = 0.15
	_set_death_targets(ds, "buckle")
	_ds = ds
	if not head:
		# Stagger a half-step back from the impact before the legs go.
		var t := create_tween()
		t.tween_property(self, "global_position", global_position + away * randf_range(0.25, 0.45), react + 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_drop_rifle(away, react + 0.04)
	set_process(true)


## Pose targets per phase. Rotations are local degrees on the rig's joints.
func _set_death_targets(ds: Dictionary, phase: String) -> void:
	var j: Dictionary = ds["joints"]
	var style := str(ds["style"])
	var fwd := (ds["fall"] as Vector3).z < 0.0
	if phase == "buckle":
		# Knees give way unevenly; crumples drop all the way to the knees.
		var kneel := style == "crumple"
		_jt(j, "LeftLeg", Vector3(randf_range(55.0, 85.0) if kneel else randf_range(20.0, 45.0), 0.0, randf_range(-4.0, 6.0)))
		_jt(j, "RightLeg", Vector3(randf_range(50.0, 80.0) if kneel else randf_range(10.0, 40.0), 0.0, randf_range(-6.0, 4.0)))
		_jt(j, "LeftShin", Vector3(randf_range(-110.0, -85.0) if kneel else randf_range(-70.0, -40.0), 0.0, 0.0))
		_jt(j, "RightShin", Vector3(randf_range(-105.0, -80.0) if kneel else randf_range(-60.0, -30.0), 0.0, 0.0))
		# +x leans back on this rig: forward slump is negative.
		_jt(j, "torso", Vector3((randf_range(-40.0, -25.0) if (kneel or fwd) else randf_range(10.0, 24.0)), randf_range(-15.0, 15.0), randf_range(-8.0, 8.0)))
		_jt(j, "head", Vector3((randf_range(-40.0, -20.0) if fwd else randf_range(15.0, 40.0)), randf_range(-30.0, 30.0), randf_range(-20.0, 20.0)))
		_jt(j, "LeftArm", Vector3(randf_range(-20.0, 30.0), 0.0, randf_range(-35.0, -8.0)))
		_jt(j, "RightArm", Vector3(randf_range(-20.0, 30.0), 0.0, randf_range(8.0, 35.0)))
		_jt(j, "LeftForearm", Vector3(randf_range(10.0, 45.0), 0.0, 0.0))
		_jt(j, "RightForearm", Vector3(randf_range(10.0, 45.0), 0.0, 0.0))
		ds["sink_target"] = (0.42 if kneel else 0.22) * body_scale
	else:
		# Ground pose: uneven, splayed, never a straight plank.
		# Limbs stay in the ground plane: forward swing points into the floor
		# (face down) or at the sky (on the back), so it is used sparingly.
		var bent_left := randf() < 0.5
		var thigh_bent := randf_range(-6.0, 4.0) if fwd else randf_range(22.0, 42.0)
		var shin_bent := randf_range(-75.0, -40.0) if fwd else randf_range(-80.0, -50.0)
		_jt(j, "LeftLeg", Vector3(thigh_bent if bent_left else randf_range(-6.0, 6.0), 0.0, randf_range(-18.0, -4.0)))
		_jt(j, "RightLeg", Vector3(randf_range(-6.0, 6.0) if bent_left else thigh_bent, 0.0, randf_range(4.0, 18.0)))
		_jt(j, "LeftShin", Vector3(shin_bent if bent_left else randf_range(-18.0, -4.0), 0.0, 0.0))
		_jt(j, "RightShin", Vector3(randf_range(-18.0, -4.0) if bent_left else shin_bent, 0.0, 0.0))
		_jt(j, "torso", Vector3(randf_range(-10.0, 12.0), randf_range(-22.0, 22.0), randf_range(-12.0, 12.0)))
		_jt(j, "head", Vector3(randf_range(-15.0, 15.0), (1.0 if randf() < 0.5 else -1.0) * randf_range(35.0, 70.0), randf_range(-15.0, 15.0)))
		# Arms flung out or tucked, asymmetric.
		for arm_side in [-1.0, 1.0]:
			var overhead := randf() < 0.3
			var arm_rot := Vector3(randf_range(-175.0, -150.0), 0.0, arm_side * randf_range(0.0, 25.0)) if overhead \
				else Vector3(randf_range(-14.0, 14.0), 0.0, arm_side * randf_range(12.0, 80.0))
			_jt(j, "LeftArm" if arm_side < 0.0 else "RightArm", arm_rot)
			_jt(j, "LeftForearm" if arm_side < 0.0 else "RightForearm", Vector3(randf_range(4.0, 30.0), 0.0, 0.0))
		for key in j:
			var dj: DeathJoint = j[key]
			dj.k = maxf(dj.k, 34.0)
			dj.c = maxf(dj.c, 8.0)


func _jt(j: Dictionary, key: String, target: Vector3) -> void:
	if j.has(key):
		(j[key] as DeathJoint).target = target


func _process(delta: float) -> void:
	if _ds.is_empty():
		set_process(false)
		return
	var ds := _ds
	var visual := ds["visual"] as Node3D
	if not is_instance_valid(visual):
		_ds = {}
		return
	var dt := minf(delta, 1.0 / 30.0)
	var hold := float(ds.get("hold", 0.0))
	if hold > 0.0:
		ds["hold"] = hold - delta / maxf(Engine.time_scale, 0.001)
		return
	ds["t"] = float(ds["t"]) + dt
	var t := float(ds["t"])
	var react := float(ds["react"])
	var style := str(ds["style"])
	var theta := float(ds["theta"])
	var omega := float(ds["omega"])
	var ground := float(ds["ground"])
	var prev_omega := omega
	# Topple: inverted pendulum about the feet. Crumples hold upright on the
	# knees for a beat before tipping over.
	if t > react:
		var g := 13.0 if style != "crumple" else (4.0 if t < react + 0.32 else 15.0)
		omega += g * sin(theta + 0.05) * dt
		omega *= 1.0 - 0.6 * dt
		theta += omega * dt
	if theta >= ground:
		theta = ground
		if int(ds["bounced"]) < 2 and omega > 0.6:
			omega = -omega * (0.22 if int(ds["bounced"]) == 0 else 0.12)
			ds["bounced"] = int(ds["bounced"]) + 1
			if int(ds["bounced"]) == 1:
				_set_death_targets(ds, "ground")
				ds["landed_t"] = t
				# Impact jolt through the limbs.
				for key in ds["joints"]:
					var dj: DeathJoint = ds["joints"][key]
					dj.vel += Vector3(randf_range(-140.0, 140.0), randf_range(-60.0, 60.0), randf_range(-140.0, 140.0)) * (1.5 if key == "head" else 1.0)
		else:
			omega = 0.0
	ds["theta"] = theta
	ds["omega"] = omega
	# Hips sink as the knees go, then flatten out as the body lands.
	var sink_t := float(ds.get("sink_target", 0.2)) if t > react else 0.0
	var lie_frac := clampf(theta / ground, 0.0, 1.0)
	sink_t *= 1.0 - lie_frac * lie_frac
	var sv := float(ds["sink_v"]) + ((sink_t - float(ds["sink"])) * 90.0 - float(ds["sink_v"]) * 13.0) * dt
	ds["sink_v"] = sv
	ds["sink"] = float(ds["sink"]) + sv * dt
	# Twist about the spine (big for spin-downs).
	var tw_v := float(ds["twist_v"]) + ((float(ds["twist_target"]) - float(ds["twist"])) * 14.0 - float(ds["twist_v"]) * 4.5) * dt
	ds["twist_v"] = tw_v
	ds["twist"] = float(ds["twist"]) + tw_v * dt
	# Root transform: tip toward the fall direction around the feet.
	var fall := ds["fall"] as Vector3
	var axis := Vector3.UP.cross(fall).normalized()
	var basis := Basis(axis, theta) * Basis(Vector3.UP, float(ds["twist"]))
	visual.transform.basis = basis.scaled(Vector3.ONE * body_scale)
	var lie_y := 0.13 * body_scale
	var pos0 := ds["pos0"] as Vector3
	var sink := float(ds["sink"])
	visual.position = Vector3(pos0.x, 0.0, pos0.z) * (1.0 - lie_frac) \
		+ Vector3.UP * (-sink * cos(theta) + lie_y * sin(theta)) \
		+ fall * sink * 0.6 * sin(theta)
	# Limbs: springs, thrown by the body's angular acceleration.
	var ang_acc := rad_to_deg((omega - prev_omega) / maxf(dt, 0.0001))
	var local_fall := fall
	var fling := Vector3(ang_acc * (1.0 if local_fall.z > 0.0 else -1.0), 0.0, ang_acc * -local_fall.x) * 0.02
	var joints: Dictionary = ds["joints"]
	for key in joints:
		var dj: DeathJoint = joints[key]
		dj.step(dt, fling)
		if is_instance_valid(dj.node):
			dj.node.rotation_degrees = dj.ang
	# The head rides on the torso's neck.
	if _torso and joints.has("head"):
		var hj: DeathJoint = joints["head"]
		if is_instance_valid(hj.node):
			hj.node.position = _torso.transform * Vector3(0.0, 0.62, -0.015)
			hj.node.rotation_degrees = _torso.rotation_degrees * 0.6 + hj.ang
	var landed_t := float(ds["landed_t"])
	if landed_t >= 0.0 and t > landed_t + 0.3 and not ds.has("bled"):
		ds["bled"] = true
		_bleed_out(visual, bool(ds["head"]))
	if landed_t >= 0.0 and t > landed_t + 2.2:
		_ds = {}
		set_process(false)


func _bleed_out(visual: Node3D, head: bool) -> void:
	if not is_instance_valid(visual) or not is_inside_tree():
		return
	var chest := visual.to_global(Vector3(0.0, 1.0, 0.0))
	Blood.pool(self, chest, randf_range(0.55, 0.8), randf_range(4.0, 6.0))
	if head:
		Blood.pool(self, visual.to_global(Vector3(0.0, 1.6, 0.0)), randf_range(0.35, 0.5), 3.0)


func _drop_rifle(away: Vector3, delay: float) -> void:
	if _rifle == null or not is_instance_valid(_rifle) or not is_inside_tree():
		return
	var world := Fx._world(self)
	if world == null:
		return
	var xf := _rifle.global_transform
	_rifle.get_parent().remove_child(_rifle)
	world.add_child(_rifle)
	_rifle.global_transform = xf
	_dropped_rifle = _rifle
	_rifle = null
	var side := global_transform.basis.x * randf_range(-0.6, 0.6)
	var land := global_position + away * randf_range(0.2, 0.7) + side
	land.y = Blood._floor_below(self, land + Vector3(0.0, 0.5, 0.0)) + 0.04
	var t := world.create_tween()
	t.set_parallel(true)
	t.tween_property(_dropped_rifle, "global_position", land, 0.45).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(_dropped_rifle, "global_rotation", Vector3(0.0, randf() * TAU, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0)), 0.45).set_delay(delay)


func _register_corpse() -> void:
	# Plain loop: a typed lambda argument throws on freed entries, which stopped the prune.
	var live: Array[Node3D] = []
	for i in _corpses.size():
		var c: Variant = _corpses[i]
		if is_instance_valid(c) and not (c as Node3D).is_queued_for_deletion():
			live.append(c as Node3D)
	_corpses = live
	_corpses.append(self)
	while _corpses.size() > MAX_CORPSES:
		var old: Node3D = _corpses.pop_front()
		if is_instance_valid(old) and old.has_method("_sink_corpse"):
			old.call("_sink_corpse")


func _sink_corpse() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var t := create_tween()
	t.tween_property(self, "global_position", global_position + Vector3(0.0, -0.7, 0.0), 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_free_corpse)


func _free_corpse() -> void:
	if is_instance_valid(_dropped_rifle):
		_dropped_rifle.queue_free()
	queue_free()


func _exit_tree() -> void:
	# Cleared with the arena: take the dropped weapon along.
	if is_instance_valid(_dropped_rifle) and not _dropped_rifle.is_queued_for_deletion():
		_dropped_rifle.queue_free()


func _begin_windup(player: Node3D) -> void:
	var aim_h := float(player.call("target_height")) if player.has_method("target_height") else 1.25
	var chest := player.global_position + Vector3(0, aim_h, 0)
	var side := player.global_transform.basis.x.normalized()
	_aim_point = chest + side * randf_range(-0.2, 0.2) + Vector3(0, randf_range(-0.08, 0.12), 0)
	_windup = _windup_time()
	_aim_laser()


func _aim_laser() -> void:
	var from := muzzle_point.global_position
	var to := _aim_point
	var length := from.distance_to(to)
	if length < 0.05:
		laser.visible = false
		return
	laser.visible = true
	var mesh := laser.mesh as BoxMesh
	mesh.size = Vector3(_laser_w, _laser_w, length)
	var dir := (to - from) / length
	laser.global_position = (from + to) * 0.5
	var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
	laser.look_at(laser.global_position + dir, up)


func _bullet_profile() -> Dictionary:
	match kind:
		"breacher":
			return {"speed": 21.5, "color": Color(1.0, 0.72, 0.28), "caliber": 0.68}
		"marksman":
			return {"speed": 38.0, "color": Color(0.74, 0.94, 1.0), "caliber": 1.35}
		"juggernaut":
			return {"speed": 23.0, "color": Color(1.0, 0.56, 0.22), "caliber": 1.28}
		"grenadier":
			return {"speed": 24.0, "color": Color(1.0, 0.64, 0.26), "caliber": 1.02}
	return {"speed": 25.0, "color": Color(1.0, 0.80, 0.38), "caliber": 0.96}


func _fire_at_player() -> void:
	var from := muzzle_point.global_position
	var prof := _bullet_profile()
	var spd := float(prof["speed"])
	var col: Color = prof["color"]
	var cal := float(prof["caliber"])
	match kind:
		"breacher":
			# Buckshot: tight-to-medium 6-pellet fan, deadly up close and visually unmistakable.
			for i in 6:
				var spread := Vector3(randf_range(-0.46, 0.46), randf_range(-0.30, 0.30), randf_range(-0.46, 0.46))
				Bullet.spawn(from, _aim_point + spread, shot_damage, self, spd * randf_range(0.92, 1.08), col, cal)
		"juggernaut":
			# Heavy 5-round suppressive LMG stream.
			Bullet.spawn(from, _aim_point, shot_damage, self, spd, col, cal)
			_burst_left = 4
			_burst_gap = 0.095
			_burst_t = _burst_gap
			_burst_spread = 0.26
		"marksman":
			# Blistering high-velocity sniper round (occasional double-tap on higher waves).
			Bullet.spawn(from, _aim_point, shot_damage, self, spd, col, cal)
			if _wave_num >= 6 and randf() < 0.45:
				_burst_left = 1
				_burst_gap = 0.24
				_burst_t = _burst_gap
				_burst_spread = 0.14
		"grenadier":
			# 3-round suppressive carbine burst between grenade throws.
			Bullet.spawn(from, _aim_point, shot_damage, self, spd, col, cal)
			_burst_left = 2
			_burst_gap = 0.12
			_burst_t = _burst_gap
			_burst_spread = 0.24
		_:
			# Rifleman: crisp 2-round controlled burst (3-round burst on wave 4+ or 40% chance).
			Bullet.spawn(from, _aim_point, shot_damage, self, spd, col, cal)
			_burst_left = 2 if (_wave_num >= 4 or randf() < 0.40) else 1
			_burst_gap = 0.11
			_burst_t = _burst_gap
			_burst_spread = 0.18
	Fx.muzzle(self, from)
	_play_enemy_shot(from)
	_visor_flash = 1.0
	_fire_kick = 1.0


func _play_enemy_shot(from: Vector3) -> void:
	match kind:
		"breacher":
			AudioFx.play_3d(self, "shot_shotgun", from, -2.0, randf_range(0.92, 1.06), 44.0)
		"marksman":
			AudioFx.play_3d(self, "shot_rifle", from, -1.0, randf_range(0.78, 0.86), 56.0)
		"juggernaut":
			AudioFx.play_3d(self, "shot_magnum", from, -3.5, randf_range(0.72, 0.82), 50.0)
		"grenadier":
			AudioFx.play_3d(self, "shot_rifle", from, -4.0, randf_range(0.92, 1.04), 46.0)
		_:
			AudioFx.play_3d(self, "shot_rifle", from, -4.5, randf_range(0.96, 1.12), 46.0)


func _tick_burst(player: Node3D, delta: float) -> void:
	_burst_t -= delta
	if _burst_t > 0.0:
		return
	_burst_left -= 1
	_burst_t = _burst_gap
	var s := _burst_spread
	if _sees(player):
		var aim_h := float(player.call("target_height")) if player.has_method("target_height") else 1.25
		var chest := player.global_position + Vector3(0.0, aim_h, 0.0)
		_aim_point = _aim_point.lerp(chest, 0.58)
	# Each follow-up round carries natural recoil climb & dispersion.
	_aim_point += Vector3(randf_range(-s, s), randf_range(-s * 0.25, s * 0.85), randf_range(-s, s))
	var from := muzzle_point.global_position
	var prof := _bullet_profile()
	Bullet.spawn(from, _aim_point, shot_damage, self, float(prof["speed"]), prof["color"] as Color, float(prof["caliber"]))
	Fx.muzzle(self, from)
	_play_enemy_shot(from)
	_visor_flash = maxf(_visor_flash, 0.75)
	_fire_kick = 1.0


## Kind-specific footwork while the player is in sight.
func _combat_move(player: Node3D, delta: float) -> void:
	var to := player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.01:
		return
	var dir := to / dist
	var side := Vector3(-dir.z, 0.0, dir.x)
	match kind:
		"breacher":
			# Charge in a weaving line, then circle at point-blank range.
			var weave := sin(_anim_t * 3.1) * 0.45
			var wish := (dir + side * weave).normalized() * move_speed if dist > 3.0 else side * _strafe_dir * move_speed * 0.5
			var spd := wish.length()
			if spd > 0.05:
				var steered := _steer_direction(wish / spd, 1.25)
				velocity.x = steered.x * spd
				velocity.z = steered.z * spd
			else:
				velocity.x = 0.0
				velocity.z = 0.0
		"marksman":
			# Keep to 14-24 m: back off when rushed, edge closer when too far.
			var wish := side * _strafe_dir * move_speed * 0.35
			if dist < 11.0:
				wish = -dir * move_speed * 1.25 + side * _strafe_dir * move_speed * 0.4
			elif dist > 24.0:
				wish += dir * move_speed * 0.6
			_strafe_time -= delta
			if _strafe_time <= 0.0:
				_strafe_dir *= -1.0
				_strafe_time = randf_range(1.4, 2.6)
			var spd := wish.length()
			if spd > 0.05:
				var steered := _steer_direction(wish / spd, 1.20)
				velocity.x = steered.x * spd
				velocity.z = steered.z * spd
			else:
				velocity.x = 0.0
				velocity.z = 0.0
		"juggernaut":
			# Relentless slow advance.
			var wish := dir * move_speed if dist > 5.0 else side * _strafe_dir * move_speed * 0.4
			var spd := wish.length()
			if spd > 0.05:
				var steered := _steer_direction(wish / spd, 1.35)
				velocity.x = steered.x * spd
				velocity.z = steered.z * spd
			else:
				velocity.x = 0.0
				velocity.z = 0.0
		_:
			_strafe(player, delta)


## First precision hit (or takedown) on a Juggernaut: the helmet flies off.
func _strip_helmet(from: Vector3) -> void:
	helmet_armored = false
	health -= 40.0
	stagger(from, 1.0)
	var hp := head_position()
	Fx.muzzle(self, hp)
	_shake_player(0.06)
	if _armor_helmet and is_instance_valid(_armor_helmet):
		var world := Fx._world(self)
		if world:
			var xf := _armor_helmet.global_transform
			_armor_helmet.get_parent().remove_child(_armor_helmet)
			world.add_child(_armor_helmet)
			_armor_helmet.global_transform = xf
			var away := global_position - from
			away.y = 0.0
			away = away.normalized() if away.length_squared() > 0.01 else global_transform.basis.z
			var land := hp + away * randf_range(1.2, 2.0)
			land.y = Blood._floor_below(self, land + Vector3(0.0, 0.5, 0.0)) + 0.1
			var peak := hp.lerp(land, 0.45) + Vector3(0.0, 0.7, 0.0)
			var t := world.create_tween()
			t.tween_property(_armor_helmet, "global_position", peak, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.tween_property(_armor_helmet, "global_position", land, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			var spin := world.create_tween()
			spin.tween_property(_armor_helmet, "rotation", Vector3(randf_range(2.0, 4.0), randf_range(-3.0, 3.0), PI * 0.5), 0.42)
			var dropped := _armor_helmet
			world.get_tree().create_timer(12.0, false).timeout.connect(func() -> void:
				if is_instance_valid(dropped):
					dropped.queue_free())
		_armor_helmet = null
	# Bare head: swap the visor to a plain glare so the weak spot reads.
	if visor_mat:
		visor_mat.albedo_color = Color(0.85, 0.30, 0.15)


func _shake_player(amount: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and "_shake" in player:
		player.set("_shake", maxf(float(player.get("_shake")), amount))


func _set_body_scale(s: float) -> void:
	body_scale = s
	if _visual:
		_visual.scale = Vector3.ONE * s
	_scale_collider()
	if head_point:
		head_point.position = Vector3(0, 1.63, -0.12) * s
	var area := get_node_or_null("HeadHit") as Area3D
	if area:
		area.position = head_point.position
		var cs := area.get_child(0) as CollisionShape3D
		if cs and cs.shape is SphereShape3D:
			var sph := (cs.shape as SphereShape3D).duplicate() as SphereShape3D
			sph.radius = 0.2 * s
			cs.shape = sph
	if ping:
		ping.position = Vector3(0, 2.22 * s, 0)


func _begin_grenade_throw(player: Node3D) -> void:
	_windup = 0.0
	laser.visible = false
	_grenade_windup = 0.78
	_grenade_target = player.global_position
	if _hand_grenade:
		_hand_grenade.visible = true


func _throw_grenade() -> void:
	if _hand_grenade:
		_hand_grenade.visible = false
	_grenade_follow = 0.34
	_grenade_cd = randf_range(7.8, 11.2)
	_cooldown = maxf(_cooldown, 1.15)
	var launch_pos := (_hand_grenade.global_position + Vector3(0.0, 0.08, 0.0)) if _hand_grenade and _hand_grenade.is_inside_tree() else (muzzle_point.global_position + Vector3(0.0, 0.42, 0.0))
	var jitter := Vector3(randf_range(-0.65, 0.65), 0.1, randf_range(-0.65, 0.65))
	_Grenade.spawn(launch_pos, _grenade_target + jitter, self)
	_visor_flash = 0.85


func _visor_base() -> Color:
	match kind:
		"grenadier":
			return Color(0.56, 0.40, 0.14)
		"breacher":
			return Color(0.66, 0.14, 0.10)
		"marksman":
			return Color(0.26, 0.62, 0.54)
		"juggernaut":
			return Color(0.42, 0.44, 0.50) if helmet_armored else Color(0.85, 0.30, 0.15)
	return PropUtil.VISOR


func _gear(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r_top: float, r_bot: float, h: float, segs := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	return c


## Recolours every piece of kit tagged with a `kit_role` (see PropUtil.build_enemy_body).
func _recolor_kit(over: Dictionary) -> void:
	if _visual == null:
		return
	for n in _visual.find_children("*", "MeshInstance3D", true, false):
		var role := str(n.get_meta("kit_role", ""))
		if role != "" and over.has(role):
			(n as MeshInstance3D).material_override = PropUtil.enemy_kit_material(role, over[role])


## Hides the standard helmet (and everything mounted on it).
func _hide_std_helmet() -> void:
	if _head_node:
		var h := _head_node.get_node_or_null("Helmet") as Node3D
		if h:
			h.visible = false


## Clears the carbine parts off the weapon node (keeps `Muzzle`) so a kind can
## mount its own weapon; returns the muzzle marker to be repositioned.
func _strip_weapon() -> Marker3D:
	if _rifle == null:
		return null
	_rifle.scale = Vector3.ONE
	var m: Marker3D = null
	for c in _rifle.get_children():
		if c.name == "Muzzle":
			m = c as Marker3D
		else:
			_rifle.remove_child(c)
			c.queue_free()
	return m


## Shell / round laid across a bandolier: cylinder whose axis follows `axis`.
func _round_on(parent: Node3D, pos: Vector3, axis: Vector3, out: Vector3, r: float, l: float, mat: Material) -> MeshInstance3D:
	var y := axis.normalized()
	var z := (out - y * out.dot(y)).normalized()
	var x := y.cross(z).normalized()
	var mi := PropUtil.enemy_cyl(parent, r, l, pos, mat, 10, Vector3.ZERO)
	mi.basis = Basis(x, y, z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Frag grenade (M67-style spheroid with spoon and fuze) at `pos`.
func _frag(parent: Node3D, pos: Vector3, scale_f: float = 1.0) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.scale = Vector3.ONE * scale_f
	parent.add_child(g)
	var body := SphereMesh.new()
	body.radius = 0.026
	body.height = 0.060
	body.radial_segments = 16
	body.rings = 10
	var olive := EnemyTexRef.shell(Color(0.24, 0.27, 0.19), 0.7)
	var metal := EnemyTexRef.steel(Color(0.30, 0.30, 0.28), 0.55, 0.6)
	PropUtil.enemy_mesh(g, body, olive, Vector3.ZERO, Vector3.ZERO, "", false)
	PropUtil.enemy_cyl(g, 0.009, 0.018, Vector3(0.0, 0.036, 0.0), metal, 10, Vector3.ZERO)
	PropUtil.enemy_block(g, Vector3(0.010, 0.052, 0.006), Vector3(0.0, 0.016, -0.026), metal, 0.003, 0.002, Vector3(-8.0, 0.0, 0.0))
	return g


## Breacher: dark brown urban kit, red shemagh, armbands and helmet tape,
## pump shotgun with side-saddle, diagonal shell bandolier.
func _apply_breacher_look() -> void:
	if _torso == null:
		return
	_recolor_kit({
		"shirt": Color(0.27, 0.22, 0.18), "pants": Color(0.24, 0.21, 0.18),
		"carrier": Color(0.15, 0.14, 0.13), "pouch": Color(0.17, 0.15, 0.14),
		"helmet": Color(0.17, 0.16, 0.15), "belt": Color(0.12, 0.11, 0.10),
		"boots": Color(0.10, 0.09, 0.09),
	})
	var red := EnemyTexRef.cloth(Color(0.42, 0.08, 0.06))
	var brass := EnemyTexRef.steel(Color(0.55, 0.45, 0.25), 0.5, 0.75)
	var black := EnemyTexRef.shell(Color(0.10, 0.10, 0.10), 0.65, 0.3)
	var poly := EnemyTexRef.shell(Color(0.12, 0.115, 0.11), 0.8)
	# Loosely wound shemagh over the mock collar.
	PropUtil.enemy_mesh(_torso, HumanMesh.enemy_gaiter(1.22), red)
	if _head_node:
		var helm := _head_node.get_node_or_null("Helmet") as Node3D
		if helm:
			# Red gaffer-tape band round the helmet: reads at range.
			PropUtil.enemy_mesh(helm, HumanMesh.arc_plate("breacher_tape", 0.0, 1.0, [[0.0, 0.105, 0.0991, 0.1126, 0.006], [1.0, 0.083, 0.109, 0.1238, 0.006]], 0.006, 32, true), red)
	for arm in [_left_arm, _right_arm]:
		if arm:
			PropUtil.enemy_mesh(arm, HumanMesh.arc_plate("armband", 0.0, 1.0, [[0.0, -0.070, 0.0625, 0.0685, -0.001], [1.0, -0.118, 0.0600, 0.0660, -0.002]], 0.008, 20, true), red)
	# Diagonal shell bandolier, left shoulder to right hip.
	var path: Array = [
		Vector3(-0.112, 0.420, -0.110), Vector3(-0.080, 0.360, -0.166), Vector3(-0.010, 0.270, -0.176),
		Vector3(0.060, 0.170, -0.176), Vector3(0.125, 0.070, -0.160), Vector3(0.165, -0.005, -0.110),
	]
	var side := Vector3(1.0, 1.0, 0.0).normalized()
	PropUtil.enemy_mesh(_torso, HumanMesh.sweep_band("bandolier", path, side, 0.024, 0.006), EnemyTexRef.rubber(Color(0.17, 0.12, 0.09)), Vector3.ZERO, Vector3.ZERO, "", true)
	var shell_red := EnemyTexRef.shell(Color(0.55, 0.10, 0.08), 0.7)
	for i in 8:
		var t := 0.12 + float(i) * 0.1
		var fi := t * float(path.size() - 1)
		var a := int(floor(fi))
		var p: Vector3 = (path[a] as Vector3).lerp(path[mini(a + 1, path.size() - 1)], fi - float(a))
		var tan_v: Vector3 = (path[mini(a + 1, path.size() - 1)] as Vector3) - (path[a] as Vector3)
		var ax := (side - tan_v.normalized() * side.dot(tan_v.normalized())).normalized()
		var out := Vector3(0.0, 0.0, -1.0)
		_round_on(_torso, p + Vector3(0.0, 0.0, -0.011), ax, out, 0.0095, 0.040, shell_red)
		_round_on(_torso, p + Vector3(0.0, 0.0, -0.011) - ax * 0.024, ax, out, 0.0098, 0.010, brass)
	# Pump shotgun.
	var muzzle := _strip_weapon()
	if _rifle:
		PropUtil.enemy_block(_rifle, Vector3(0.036, 0.056, 0.17), Vector3(0.0, 0.012, 0.0), black, 0.008, 0.005)
		PropUtil.enemy_cyl(_rifle, 0.0115, 0.36, Vector3(0.0, 0.030, -0.26), black, 14)
		PropUtil.enemy_cyl(_rifle, 0.0105, 0.27, Vector3(0.0, 0.004, -0.215), black, 14)
		PropUtil.enemy_block(_rifle, Vector3(0.040, 0.036, 0.11), Vector3(0.0, 0.004, -0.150), poly, 0.014, 0.006)
		for k in 4:
			PropUtil.enemy_block(_rifle, Vector3(0.042, 0.038, 0.006), Vector3(0.0, 0.004, -0.115 - float(k) * 0.024), poly, 0.014, 0.002)
		PropUtil.enemy_block(_rifle, Vector3(0.026, 0.085, 0.034), Vector3(0.0, -0.058, 0.060), poly, 0.010, 0.006, Vector3(20.0, 0.0, 0.0))
		PropUtil.enemy_block(_rifle, Vector3(0.010, 0.006, 0.050), Vector3(0.0, -0.022, 0.020), black, 0.002, 0.002)
		PropUtil.enemy_block(_rifle, Vector3(0.034, 0.066, 0.16), Vector3(0.0, -0.012, 0.165), poly, 0.014, 0.008)
		PropUtil.enemy_block(_rifle, Vector3(0.036, 0.074, 0.014), Vector3(0.0, -0.016, 0.250), EnemyTexRef.rubber(Color(0.08, 0.08, 0.08)), 0.010, 0.004)
		# Side-saddle shell carrier.
		PropUtil.enemy_block(_rifle, Vector3(0.006, 0.030, 0.090), Vector3(-0.021, 0.010, -0.005), poly, 0.003, 0.002)
		for k in 4:
			_round_on(_rifle, Vector3(-0.030, 0.010, 0.030 - float(k) * 0.022), Vector3.UP, Vector3.LEFT, 0.0095, 0.034, shell_red)
		PropUtil.enemy_cyl(_rifle, 0.0125, 0.010, Vector3(0.0, 0.030, -0.44), black, 14)
		if muzzle:
			muzzle.position = Vector3(0.0, 0.030, -0.455)


## Marksman: woodland kit, boonie hat, ghillie shawl, suppressed scoped DMR
## with folded bipod, bright teal targeting laser.
func _apply_marksman_look() -> void:
	if _torso == null:
		return
	_recolor_kit({
		"shirt": Color(0.29, 0.30, 0.22), "pants": Color(0.27, 0.28, 0.21),
		"carrier": Color(0.24, 0.25, 0.18), "pouch": Color(0.23, 0.24, 0.17),
		"belt": Color(0.16, 0.16, 0.13),
	})
	var drab := EnemyTexRef.camo(Color(0.33, 0.33, 0.24))
	var moss := EnemyTexRef.camo_sheet(Color(0.27, 0.29, 0.19))
	var black := EnemyTexRef.shell(Color(0.10, 0.10, 0.10), 0.62, 0.35)
	var poly := EnemyTexRef.shell(Color(0.25, 0.26, 0.20), 0.82)
	if _head_node:
		_hide_std_helmet()
		var hat: Dictionary = HumanMesh.boonie_hat(28)
		PropUtil.enemy_mesh(_head_node, hat.crown, drab)
		PropUtil.enemy_mesh(_head_node, hat.brim, EnemyTexRef.camo_sheet(Color(0.33, 0.33, 0.24)))
	PropUtil.enemy_mesh(_torso, HumanMesh.ghillie_shawl(48), moss)
	var muzzle := _strip_weapon()
	if _rifle:
		PropUtil.enemy_block(_rifle, Vector3(0.034, 0.046, 0.22), Vector3(0.0, 0.020, 0.0), black, 0.008, 0.005)
		PropUtil.enemy_block(_rifle, Vector3(0.044, 0.046, 0.25), Vector3(0.0, 0.012, -0.215), poly, 0.014, 0.008)
		PropUtil.enemy_block(_rifle, Vector3(0.026, 0.050, 0.060), Vector3(0.0, -0.032, -0.030), black, 0.006, 0.004)
		PropUtil.enemy_block(_rifle, Vector3(0.026, 0.085, 0.034), Vector3(0.0, -0.058, 0.060), poly, 0.010, 0.006, Vector3(22.0, 0.0, 0.0))
		PropUtil.enemy_block(_rifle, Vector3(0.038, 0.072, 0.24), Vector3(0.0, -0.010, 0.210), poly, 0.016, 0.010)
		PropUtil.enemy_block(_rifle, Vector3(0.030, 0.020, 0.10), Vector3(0.0, 0.034, 0.200), poly, 0.008, 0.006)
		PropUtil.enemy_block(_rifle, Vector3(0.038, 0.080, 0.014), Vector3(0.0, -0.012, 0.335), EnemyTexRef.rubber(Color(0.08, 0.08, 0.08)), 0.010, 0.004)
		PropUtil.enemy_cyl(_rifle, 0.0095, 0.28, Vector3(0.0, 0.022, -0.47), black, 14)
		PropUtil.enemy_cyl(_rifle, 0.018, 0.15, Vector3(0.0, 0.022, -0.66), black, 18)
		# Scope: rings, tube, bells, turrets, lens.
		PropUtil.enemy_block(_rifle, Vector3(0.026, 0.030, 0.014), Vector3(0.0, 0.054, -0.075), black, 0.006, 0.003)
		PropUtil.enemy_block(_rifle, Vector3(0.026, 0.030, 0.014), Vector3(0.0, 0.054, 0.050), black, 0.006, 0.003)
		PropUtil.enemy_cyl(_rifle, 0.0135, 0.25, Vector3(0.0, 0.076, -0.02), black, 18)
		PropUtil.enemy_cyl(_rifle, 0.022, 0.065, Vector3(0.0, 0.076, -0.165), black, 20)
		PropUtil.enemy_cyl(_rifle, 0.019, 0.05, Vector3(0.0, 0.076, 0.115), black, 20)
		PropUtil.enemy_cyl(_rifle, 0.0085, 0.024, Vector3(0.0, 0.098, -0.02), black, 12, Vector3.ZERO)
		PropUtil.enemy_cyl(_rifle, 0.0085, 0.024, Vector3(0.022, 0.076, -0.02), black, 12, Vector3(0.0, 0.0, 90.0))
		PropUtil.enemy_cyl(_rifle, 0.0195, 0.003, Vector3(0.0, 0.076, -0.199), EnemyTexRef.lens(Color(0.10, 0.30, 0.28)), 20)
		# Folded bipod legs.
		for sx in [-0.012, 0.012]:
			PropUtil.enemy_cyl(_rifle, 0.004, 0.17, Vector3(float(sx), -0.018, -0.26), black, 8)
		if muzzle:
			muzzle.position = Vector3(0.0, 0.022, -0.745)
	if laser and laser.mesh is BoxMesh:
		var lmat := (laser.mesh as BoxMesh).material as StandardMaterial3D
		if lmat:
			lmat = lmat.duplicate() as StandardMaterial3D
			lmat.albedo_color = Color(0.55, 0.95, 0.85, 0.85)
			lmat.emission = Color(0.30, 0.90, 0.75)
			lmat.emission_energy_multiplier = 1.1
			(laser.mesh as BoxMesh).material = lmat


## Juggernaut: articulated hard armour (chest + fauld + back plates, gorget,
## layered pauldrons, thigh and shin guards), full armour helmet with a lit
## visor slit (knocked off by the first headshot), belt-fed LMG.
func _apply_juggernaut_look() -> void:
	if _torso == null:
		return
	_recolor_kit({
		"shirt": Color(0.21, 0.21, 0.18), "pants": Color(0.20, 0.20, 0.17),
		"carrier": Color(0.14, 0.14, 0.15), "pouch": Color(0.15, 0.15, 0.15),
		"belt": Color(0.12, 0.12, 0.12), "boots": Color(0.10, 0.10, 0.10),
	})
	var plate := EnemyTexRef.shell(Color(0.17, 0.18, 0.20), 0.68, 0.3)
	var plate_hi := EnemyTexRef.shell(Color(0.25, 0.26, 0.29), 0.66, 0.3)
	var hazard := EnemyTexRef.shell(Color(0.62, 0.42, 0.10), 0.72)
	var black := EnemyTexRef.shell(Color(0.10, 0.10, 0.10), 0.62, 0.35)
	var poly := EnemyTexRef.shell(Color(0.12, 0.12, 0.12), 0.8)
	# Chest plate, fauld (belly) plate, back plate, gorget.
	PropUtil.enemy_mesh(_torso, HumanMesh.arc_plate("jug_chest", 0.355, 0.645, [[0.0, 0.430, 0.150, 0.150, -0.004], [0.25, 0.360, 0.205, 0.174, -0.004], [0.6, 0.220, 0.200, 0.170, -0.002], [1.0, 0.060, 0.180, 0.152, 0.0]], 0.022, 20), plate)
	PropUtil.enemy_mesh(_torso, HumanMesh.arc_plate("jug_fauld", 0.38, 0.62, [[0.0, 0.050, 0.182, 0.156, 0.0], [1.0, -0.100, 0.178, 0.148, 0.0]], 0.018, 16), plate_hi)
	PropUtil.enemy_mesh(_torso, HumanMesh.arc_plate("jug_back", 0.85, 1.15, [[0.0, 0.430, 0.150, 0.150, 0.004], [0.25, 0.360, 0.200, 0.172, 0.004], [0.6, 0.220, 0.198, 0.168, 0.002], [1.0, 0.060, 0.180, 0.152, 0.0]], 0.022, 20, true), plate)
	PropUtil.enemy_mesh(_torso, HumanMesh.arc_plate("jug_hazard", 0.42, 0.58, [[0.0, 0.322, 0.205, 0.1755, -0.004], [1.0, 0.300, 0.204, 0.1752, -0.004]], 0.004, 10), hazard)
	PropUtil.enemy_mesh(_torso, HumanMesh.arc_plate("jug_gorget", 0.0, 1.0, [[0.0, 0.515, 0.100, 0.100, 0.008], [0.5, 0.470, 0.122, 0.116, 0.006], [1.0, 0.425, 0.150, 0.134, 0.004]], 0.020, 28, true), plate_hi)
	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var arm := _left_arm if s < 0.0 else _right_arm
		if arm:
			var u0 := 0.56 if s > 0.0 else 0.06
			var u1 := 0.94 if s > 0.0 else 0.44
			PropUtil.enemy_mesh(arm, HumanMesh.arc_plate("jug_paul_a_%d" % int(s), u0, u1, [[0.0, 0.075, 0.060, 0.066, 0.0], [0.3, 0.040, 0.094, 0.100, 0.0], [0.7, -0.030, 0.100, 0.106, 0.0], [1.0, -0.080, 0.096, 0.102, 0.0]], 0.020, 18), plate_hi)
			PropUtil.enemy_mesh(arm, HumanMesh.arc_plate("jug_paul_b_%d" % int(s), u0 + 0.03 * s, u1 - 0.03 * s, [[0.0, -0.070, 0.090, 0.096, 0.0], [1.0, -0.140, 0.082, 0.088, 0.0]], 0.016, 16), plate)
	for leg in [_left_leg, _right_leg]:
		if leg:
			PropUtil.enemy_mesh(leg, HumanMesh.arc_plate("jug_thigh", 0.33, 0.67, [[0.0, -0.020, 0.096, 0.106, -0.004], [0.5, -0.135, 0.098, 0.106, -0.008], [1.0, -0.260, 0.086, 0.094, -0.006]], 0.016, 16), plate)
	for shin in [_left_shin, _right_shin]:
		if shin:
			PropUtil.enemy_mesh(shin, HumanMesh.arc_plate("jug_shin", 0.36, 0.64, [[0.0, -0.065, 0.068, 0.078, 0.006], [1.0, -0.255, 0.058, 0.064, 0.004]], 0.012, 14), plate)
	if _head_node:
		_hide_std_helmet()
		var helm := Node3D.new()
		helm.name = "ArmorHelmet"
		_head_node.add_child(helm)
		var dome := PropUtil.enemy_mesh(helm, HumanMesh.enemy_helmet(36), plate_hi)
		dome.scale = Vector3(1.12, 1.08, 1.10)
		PropUtil.enemy_mesh(helm, HumanMesh.arc_plate("jug_face", 0.29, 0.71, [[0.0, 0.078, 0.121, 0.148, -0.004], [0.5, 0.000, 0.126, 0.152, -0.006], [1.0, -0.090, 0.113, 0.138, -0.004]], 0.016, 22), plate)
		# Ear / cheek guards: close the high-cut dome's ear opening beside the faceplate.
		for gi in 2:
			var gu0 := 0.18 if gi == 0 else 0.69
			PropUtil.enemy_mesh(helm, HumanMesh.arc_plate("jug_cheek_%d" % gi, gu0, gu0 + 0.13, [[0.0, 0.086, 0.130, 0.149, 0.003], [0.45, 0.010, 0.133, 0.152, 0.002], [1.0, -0.078, 0.123, 0.141, 0.0]], 0.016, 10), plate_hi)
		PropUtil.enemy_mesh(helm, HumanMesh.arc_plate("jug_slit", 0.40, 0.60, [[0.0, 0.036, 0.1250, 0.1540, -0.0055], [1.0, 0.022, 0.1252, 0.1545, -0.0057]], 0.003, 14), EnemyTexRef.glow(Color(1.0, 0.18, 0.08), 1.4), Vector3.ZERO, Vector3.ZERO, "", false)
		_armor_helmet = helm
	# Belt-fed LMG with ammo box, shroud, carry handle and folded bipod.
	var muzzle := _strip_weapon()
	if _rifle:
		PropUtil.enemy_block(_rifle, Vector3(0.050, 0.068, 0.25), Vector3(0.0, 0.018, 0.0), black, 0.010, 0.006)
		PropUtil.enemy_block(_rifle, Vector3(0.048, 0.020, 0.12), Vector3(0.0, 0.060, -0.010), black, 0.008, 0.005)
		PropUtil.enemy_cyl(_rifle, 0.022, 0.24, Vector3(0.0, 0.030, -0.245), black, 18)
		PropUtil.enemy_cyl(_rifle, 0.011, 0.16, Vector3(0.0, 0.030, -0.44), black, 12)
		PropUtil.enemy_cyl(_rifle, 0.016, 0.05, Vector3(0.0, 0.030, -0.54), black, 14)
		PropUtil.enemy_block(_rifle, Vector3(0.012, 0.030, 0.10), Vector3(0.0, 0.070, -0.20), black, 0.004, 0.004)
		PropUtil.enemy_block(_rifle, Vector3(0.062, 0.095, 0.11), Vector3(-0.006, -0.080, -0.030), EnemyTexRef.cordura(Color(0.20, 0.20, 0.17)), 0.016, 0.010)
		PropUtil.enemy_block(_rifle, Vector3(0.028, 0.090, 0.036), Vector3(0.0, -0.060, 0.070), poly, 0.010, 0.006, Vector3(20.0, 0.0, 0.0))
		PropUtil.enemy_block(_rifle, Vector3(0.042, 0.080, 0.20), Vector3(0.0, -0.004, 0.225), poly, 0.016, 0.010)
		for sx in [-0.014, 0.014]:
			PropUtil.enemy_cyl(_rifle, 0.005, 0.20, Vector3(float(sx), 0.002, -0.33), black, 8)
		if muzzle:
			muzzle.position = Vector3(0.0, 0.030, -0.57)


func _apply_grenadier_look() -> void:
	if _grenadier_gear_built or _torso == null:
		return
	_grenadier_gear_built = true
	if visor_mat and not tagged:
		visor_mat.albedo_color = Color(0.56, 0.40, 0.14)
	_recolor_kit({
		"shirt": Color(0.37, 0.34, 0.25), "pants": Color(0.31, 0.29, 0.22),
		"carrier": Color(0.30, 0.27, 0.18), "pouch": Color(0.29, 0.26, 0.18),
		"helmet": Color(0.32, 0.30, 0.22),
	})
	var amber := EnemyTexRef.cloth(Color(0.60, 0.38, 0.11))
	var pouch := EnemyTexRef.cordura(Color(0.29, 0.26, 0.18))
	# Frags in open-top pouches on the shoulder straps and the belt.
	for p in [Vector3(-0.098, 0.335, -0.150), Vector3(0.098, 0.335, -0.150), Vector3(0.130, -0.030, -0.140)]:
		var pp: Vector3 = p
		PropUtil.enemy_block(_torso, Vector3(0.050, 0.040, 0.040), pp + Vector3(0.0, -0.022, 0.0), pouch, 0.016, 0.008)
		_frag(_torso, pp + Vector3(0.0, 0.012, -0.002))
	# Amber hazard tape round the helmet and on the sleeve panels.
	if _head_node:
		var helm := _head_node.get_node_or_null("Helmet") as Node3D
		if helm:
			PropUtil.enemy_mesh(helm, HumanMesh.arc_plate("breacher_tape", 0.0, 1.0, [[0.0, 0.105, 0.0991, 0.1126, 0.006], [1.0, 0.083, 0.109, 0.1238, 0.006]], 0.006, 32, true), amber)
	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var arm_node := _left_arm if s < 0.0 else _right_arm
		if arm_node:
			PropUtil.enemy_block(arm_node, Vector3(0.008, 0.050, 0.056), Vector3(s * 0.061, -0.085, -0.002), amber, 0.006, 0.003, Vector3(0.0, 0.0, s * -6.0))
	# Under-barrel grenade launcher on the carbine.
	if _rifle:
		var black := EnemyTexRef.shell(Color(0.11, 0.11, 0.12), 0.62, 0.35)
		PropUtil.enemy_cyl(_rifle, 0.021, 0.17, Vector3(0.0, -0.026, -0.215), black, 18)
		PropUtil.enemy_block(_rifle, Vector3(0.030, 0.034, 0.070), Vector3(0.0, -0.030, -0.100), black, 0.008, 0.005)

	# Handheld grenade attached to left forearm (revealed during windup)
	if _left_forearm:
		var hg := Node3D.new()
		hg.name = "HandGrenade"
		hg.position = Vector3(0.0, -0.265, -0.02)
		hg.visible = false
		_left_forearm.add_child(hg)
		_frag(hg, Vector3.ZERO, 1.35)
		var led := SphereMesh.new()
		led.radius = 0.010
		led.height = 0.020
		led.radial_segments = 8
		led.rings = 4
		PropUtil.enemy_mesh(hg, led, EnemyTexRef.glow(Color(1.0, 0.16, 0.08), 1.6), Vector3(0.0, 0.066, 0.0), Vector3.ZERO, "", false)
		_hand_grenade = hg


func _can_use_cover() -> bool:
	return (not tutorial_passive) and (not tutorial_no_shoot) and (kind in ["rifleman", "grenadier", "marksman"])


func _leave_cover() -> void:
	cover_state = "none"
	_cover_peek_side = 0.0
	_cover_hold_t = 0.0
	_cover_peek_t = 0.0
	_cover_seek_t = 0.0


func _trigger_evade(threat_from: Vector3) -> void:
	var away := global_position - threat_from
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = global_transform.basis.z
	away = away.normalized()
	var left_dir := (Vector3(-away.z, 0.0, away.x) * 0.85 + away * 0.35).normalized()
	var right_dir := (Vector3(away.z, 0.0, -away.x) * 0.85 + away * 0.35).normalized()
	var left_clr := _dir_clearance(left_dir, 2.4)
	var right_clr := _dir_clearance(right_dir, 2.4)
	if not _is_point_playable(global_position + left_dir * 1.4, 0.6):
		left_clr *= 0.3
	if not _is_point_playable(global_position + right_dir * 1.4, 0.6):
		right_clr *= 0.3
	if absf(left_clr - right_clr) > 0.35:
		_evade_dir = left_dir if left_clr > right_clr else right_dir
	else:
		_evade_dir = left_dir if randf() < 0.5 else right_dir
	_evade_t = 0.38
	_evade_cd = randf_range(3.0, 4.8)


func _has_los(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = WORLD_LAYER
	q.exclude = [self]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _spot_crowded(spot: Vector3) -> bool:
	if not is_inside_tree():
		return false
	for other in get_tree().get_nodes_in_group("enemy"):
		if other == self or bool(other.get("dead")):
			continue
		if (other as Node3D).global_position.distance_to(spot) < 1.65:
			return true
		if str(other.get("cover_state")) != "none":
			var other_spot: Vector3 = other.get("_cover_spot")
			if other_spot.distance_to(spot) < 1.65:
				return true
	return false


func _get_match() -> Node:
	if not is_inside_tree():
		return null
	if _match_cache == null or not is_instance_valid(_match_cache) or not _match_cache.is_inside_tree():
		_match_cache = get_tree().get_first_node_in_group("match")
	return _match_cache


func _is_point_playable(pt: Vector3, margin: float = 0.65) -> bool:
	var m := _get_match()
	if m == null:
		return true
	if m.has_method("is_point_in_playable_area"):
		return bool(m.call("is_point_in_playable_area", pt, margin))
	if m.has_method("get_active_chamber_bounds"):
		var r: Variant = m.call("get_active_chamber_bounds")
		if r is Rect2 and (r as Rect2).size.length_squared() > 0.1:
			var ir := (r as Rect2).grow(-margin)
			if ir.size.x > 0.2 and ir.size.y > 0.2:
				return ir.has_point(Vector2(pt.x, pt.z))
	if m.has_method("get_map_bounds"):
		var mb: Variant = m.call("get_map_bounds")
		if mb is Rect2 and (mb as Rect2).size.length_squared() > 0.1:
			var imb := (mb as Rect2).grow(-margin)
			if imb.size.x > 0.2 and imb.size.y > 0.2:
				return imb.has_point(Vector2(pt.x, pt.z))
	return absf(pt.x) <= 17.4 and absf(pt.z) <= 17.4


func _chamber_rect_for(world_pos: Vector3) -> Rect2:
	var m := _get_match()
	if m == null:
		return Rect2()
	if m.has_method("get_chamber_at_point"):
		var idx: int = int(m.call("get_chamber_at_point", world_pos))
		var chs: Variant = m.get("chambers")
		if idx >= 0 and chs is Array and idx < (chs as Array).size():
			var entry: Variant = (chs as Array)[idx]
			if entry is Dictionary and entry.get("bounds") is Rect2:
				return entry["bounds"] as Rect2
	if m.has_method("get_active_chamber_bounds"):
		var r: Variant = m.call("get_active_chamber_bounds")
		if r is Rect2 and (r as Rect2).size.length_squared() > 0.1:
			return r as Rect2
	if m.has_method("get_map_bounds"):
		var mb: Variant = m.call("get_map_bounds")
		if mb is Rect2 and (mb as Rect2).size.length_squared() > 0.1:
			return mb as Rect2
	return Rect2(-18.0, -18.0, 36.0, 36.0)


func _clamp_to_rect(pt: Vector3, rect: Rect2, inset: float = 0.95) -> Vector3:
	if rect.size.length_squared() < 0.1:
		return pt
	var min_x := rect.position.x + minf(inset, rect.size.x * 0.35)
	var max_x := rect.end.x - minf(inset, rect.size.x * 0.35)
	var min_z := rect.position.y + minf(inset, rect.size.y * 0.35)
	var max_z := rect.end.y - minf(inset, rect.size.y * 0.35)
	return Vector3(clampf(pt.x, min_x, max_x), pt.y, clampf(pt.z, min_z, max_z))


func _near_open_doorway(pt: Vector3, min_clear: float = 1.45) -> bool:
	var m := _get_match()
	if m == null or not m.has_method("get_open_doorways"):
		return false
	var doors: Variant = m.call("get_open_doorways")
	if not (doors is Array):
		return false
	for d in (doors as Array):
		if d is Dictionary and d.get("pos") is Vector3:
			var dp: Vector3 = d["pos"] as Vector3
			var flat_d := Vector2(pt.x - dp.x, pt.z - dp.z).length()
			if flat_d < min_clear:
				return true
	return false


func _next_doorway_toward(from_ch: int, to_ch: int) -> Dictionary:
	var m := _get_match()
	if m == null or from_ch < 0 or to_ch < 0 or from_ch == to_ch:
		return {}
	if not m.has_method("get_open_doorways"):
		return {}
	var raw_doors: Variant = m.call("get_open_doorways")
	if not (raw_doors is Array) or (raw_doors as Array).is_empty():
		return {}
	var doors := raw_doors as Array
	# BFS over chamber connectivity (typically 4 chambers -> instant).
	var visited: Dictionary = {from_ch: true}
	var queue: Array[Dictionary] = [{"ch": from_ch, "first": {}}]
	var head := 0
	while head < queue.size():
		var cur: Dictionary = queue[head]
		head += 1
		var ch_id := int(cur["ch"])
		for d in doors:
			if not (d is Dictionary):
				continue
			var a := int(d.get("from_chamber", d.get("from", -1)))
			var b := int(d.get("to_chamber", d.get("to", -1)))
			var nxt := -1
			if a == ch_id:
				nxt = b
			elif b == ch_id:
				nxt = a
			if nxt < 0 or visited.has(nxt):
				continue
			var first_door: Dictionary = (cur["first"] as Dictionary) if not (cur["first"] as Dictionary).is_empty() else {
				"pos": d.get("pos", Vector3.ZERO),
				"along_z": bool(d.get("along_z", false)),
				"width": float(d.get("width", 5.4)),
				"next_chamber": nxt,
			}
			if nxt == to_ch:
				return first_door
			visited[nxt] = true
			queue.append({"ch": nxt, "first": first_door})
	return {}


func _probe_floor_y(pt: Vector3) -> Variant:
	if not is_inside_tree() or get_world_3d() == null:
		return null
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pt + Vector3(0.0, 1.15, 0.0), pt + Vector3(0.0, -1.65, 0.0))
	q.collision_mask = WORLD_LAYER
	q.exclude = [self]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	var hn: Vector3 = hit.normal
	if hn.y < 0.65:
		return null
	return (hit.position as Vector3).y


func _spot_has_clearance(spot: Vector3, hit_n: Vector3) -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var space := get_world_3d().direct_space_state
	var origin := spot + Vector3(0.0, 0.72, 0.0)
	var tangent := Vector3.UP.cross(hit_n).normalized()
	var rad := 0.36 * body_scale
	for probe_dir in [hit_n, tangent, -tangent]:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + (probe_dir as Vector3) * rad)
		q.collision_mask = WORLD_LAYER
		q.exclude = [self]
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func find_cover_spot(player: Node3D) -> Dictionary:
	if player == null or not is_inside_tree() or get_world_3d() == null:
		return {}
	var space := get_world_3d().direct_space_state
	var p_pos := player.global_position
	var p_eye := p_pos + Vector3(0.0, 1.45, 0.0)
	var min_d := 10.5 if kind == "marksman" else 4.6
	var max_d := minf(_fire_range() - 1.5, 32.0)
	var ideal_d := 20.0 if kind == "marksman" else 11.5
	var origin := global_position + Vector3(0.0, 0.72, 0.0)
	var has_floor := _probe_floor_y(global_position) != null
	var best: Dictionary = {}
	var best_score := -1e9
	var ray_dirs: Array[Vector3] = []
	for i in 16:
		var ang := float(i) * (TAU / 16.0)
		ray_dirs.append(Vector3(cos(ang), 0.0, sin(ang)))
	var to_p := p_pos - global_position
	to_p.y = 0.0
	if to_p.length_squared() > 0.25:
		ray_dirs.append(to_p.normalized())
	for rdir in ray_dirs:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + rdir * 11.5)
		q.collision_mask = WORLD_LAYER
		q.exclude = [self]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var candidates: Array[Dictionary] = [{"pos": hit.position, "normal": hit.normal}]
		# Also probe the far/shielded face of the same obstacle (away from the player)
		# so enemies beside a barricade, L-corner, or crate tuck behind its shielded side!
		var away := (hit.position as Vector3) - p_pos
		away.y = 0.0
		if away.length_squared() > 0.04:
			var away_dir := away.normalized()
			for back_off in [1.7, 3.2]:
				var back_from := Vector3((hit.position as Vector3).x, origin.y, (hit.position as Vector3).z) + away_dir * float(back_off)
				var back_to := Vector3((hit.position as Vector3).x, origin.y, (hit.position as Vector3).z) - away_dir * 0.2
				var bq := PhysicsRayQueryParameters3D.create(back_from, back_to)
				bq.collision_mask = WORLD_LAYER
				bq.exclude = [self]
				var bhit := space.intersect_ray(bq)
				if not bhit.is_empty():
					candidates.append({"pos": bhit.position, "normal": bhit.normal})
		for cand in candidates:
			var hit_n: Vector3 = cand["normal"]
			hit_n.y = 0.0
			if hit_n.length_squared() < 0.25:
				continue
			hit_n = hit_n.normalized()
			var spot: Vector3 = (cand["pos"] as Vector3) + hit_n * 0.62
			spot.y = global_position.y
			if not _is_point_playable(spot, 0.65):
				continue
			if _near_open_doorway(spot, 1.45):
				continue
			if has_floor:
				var fy: Variant = _probe_floor_y(spot)
				if fy == null or absf(float(fy) - global_position.y) > 0.85:
					continue
				spot.y = float(fy)
			var p_dist := Vector2(spot.x - p_pos.x, spot.z - p_pos.z).length()
			if p_dist < min_d or p_dist > max_d:
				continue
			# Must actually shield crouched torso/head from the player.
			if _has_los(spot + Vector3(0.0, 0.78, 0.0), p_eye):
				continue
			if _spot_crowded(spot):
				continue
			if not _spot_has_clearance(spot, hit_n):
				continue
			# Determine whether we can pop up over low cover or lean out around a high corner.
			var is_low := _has_los(spot + Vector3(0.0, 1.54, 0.0), p_eye)
			var peek_side := 0.0
			if not is_low:
				var tangent := Vector3.UP.cross(hit_n).normalized()
				for s in [-1.0, 1.0]:
					var found_lean := false
					for lean_d in [0.88, 1.08]:
						var lean_pt := spot + tangent * (float(s) * float(lean_d)) + Vector3(0.0, 1.44, 0.0)
						if _has_los(spot + Vector3(0.0, 1.10, 0.0), lean_pt) and _has_los(lean_pt, p_eye):
							peek_side = float(s)
							found_lean = true
							break
					if found_lean:
						break
				if absf(peek_side) < 0.5:
					continue
			var move_d := global_position.distance_to(spot)
			var direct_bonus := 1.1 if _has_los(origin, spot + Vector3(0.0, 0.72, 0.0)) else 0.0
			var score := -move_d * 1.15 - absf(p_dist - ideal_d) * 0.35 + (1.6 if is_low else 0.7) + direct_bonus
			if score > best_score:
				best_score = score
				best = {"pos": spot, "normal": hit_n, "low": is_low, "peek_side": peek_side}
	return best


func enter_cover_seek(spot: Dictionary) -> void:
	if spot.is_empty():
		return
	cover_state = "seeking"
	_cover_spot = spot["pos"] as Vector3
	_cover_normal = spot["normal"] as Vector3
	cover_low = bool(spot.get("low", true))
	_cover_peek_side = float(spot.get("peek_side", 0.0))
	_cover_seek_t = 3.8
	_cover_peeks_left = randi_range(2, 3)
	_windup = 0.0
	if laser:
		laser.visible = false


func _step_cover(player: Node3D, dist: float, delta: float) -> bool:
	if cover_state == "none":
		return false
	if not _can_use_cover():
		_leave_cover()
		return false
	var p_eye := player.global_position + Vector3(0.0, 1.45, 0.0)
	match cover_state:
		"seeking":
			_cover_seek_t -= delta
			var to_spot := _cover_spot - global_position
			to_spot.y = 0.0
			var d := to_spot.length()
			if _cover_seek_t <= 0.0 or dist < 3.6:
				_leave_cover()
				_cover_search_cd = 1.6
				return false
			if d <= 0.52:
				cover_state = "hiding"
				_cover_hold_t = randf_range(0.65, 1.25)
				_cooldown = minf(_cooldown, 0.45)
				velocity.x = 0.0
				velocity.z = 0.0
				face_point(player.global_position)
				return true
			var dir := to_spot / d
			var steered := _steer_direction(dir, minf(1.60, d + 0.35))
			face_point(global_position + steered)
			var dash := move_speed * 1.38
			velocity.x = steered.x * dash
			velocity.z = steered.z * dash
			laser.visible = false
			return true

		"hiding":
			face_point(player.global_position)
			laser.visible = false
			_windup = 0.0
			# Gentle anchor pull onto cover spot.
			var drift := _cover_spot - global_position
			drift.y = 0.0
			velocity.x = clampf(drift.x * 5.0, -move_speed, move_speed)
			velocity.z = clampf(drift.z * 5.0, -move_speed, move_speed)
			# Bail out immediately if flanked or rushed by the player!
			var min_safe := 8.2 if kind == "marksman" else 4.2
			if dist < min_safe or _has_los(global_position + Vector3(0.0, 0.78, 0.0), p_eye):
				_leave_cover()
				_cover_search_cd = 0.55
				if _evade_cd <= 0.0 and kind != "marksman":
					_trigger_evade(player.global_position)
				return false
			# The player has moved on: break cover and advance instead of guarding an empty room.
			if dist > _fire_range() + 5.0:
				_leave_cover()
				_cover_search_cd = 1.4
				return false
			if is_grenadier and dist < 24.0:
				_grenade_cd -= delta
			_cover_hold_t -= delta
			_cooldown -= delta
			if is_grenadier and _grenade_cd <= 0.0 and _stagger_time <= 0.0 and _flinch < 0.25 and dist >= 6.0 and dist <= 22.0 and _grenade_follow <= 0.0:
				cover_state = "peeking"
				_cover_peek_t = 1.25
				_begin_grenade_throw(player)
				return true
			if _cover_hold_t <= 0.0 and _cooldown <= 0.0 and _burst_left <= 0 and dist < _fire_range():
				# Confirm we can still hit the player when popping/leaning out.
				var peek_eye := global_position + Vector3(0.0, 1.54, 0.0)
				if not cover_low and absf(_cover_peek_side) > 0.5:
					var tangent := Vector3.UP.cross(_cover_normal).normalized()
					peek_eye = global_position + tangent * (_cover_peek_side * 0.85) + Vector3(0.0, 1.44, 0.0)
				if not _has_los(peek_eye, p_eye):
					_leave_cover()
					_cover_search_cd = 1.0
					return false
				cover_state = "peeking"
				_begin_windup(player)
				_windup += 0.14
				_cover_peek_t = _windup + 0.72
				return true
			return true

		"peeking":
			face_point(player.global_position)
			var drift := _cover_spot - global_position
			drift.y = 0.0
			velocity.x = clampf(drift.x * 5.0, -move_speed, move_speed)
			velocity.z = clampf(drift.z * 5.0, -move_speed, move_speed)
			_cover_peek_t -= delta
			if _windup > 0.0:
				_windup -= delta
				# Show laser once mostly popped out / leaned out.
				if _crouch_blend < 0.35 and (cover_low or _peek_lean_blend > 0.55):
					_aim_laser()
				else:
					laser.visible = false
				if _windup <= 0.0:
					_fire_at_player()
					_cooldown = shoot_interval * randf_range(0.85, 1.15)
					laser.visible = false
					_cover_peek_t = maxf(_cover_peek_t, 0.36)
			else:
				laser.visible = false
			# Stay exposed until burst finishes + brief counter-shot follow-through, then duck back down.
			if _windup <= 0.0 and _burst_left <= 0 and _grenade_windup <= 0.0 and _cover_peek_t <= 0.0:
				_cover_peeks_left -= 1
				if _cover_peeks_left <= 0 or dist < 4.5:
					_leave_cover()
					_cover_search_cd = randf_range(1.2, 2.2)
				else:
					cover_state = "hiding"
					_cover_hold_t = randf_range(0.85, 1.55)
			return true
	return false


func _sees(player: Node3D) -> bool:
	var from := global_position + Vector3(0, 1.5, 0)
	var aim_h := float(player.call("target_height")) if player.has_method("target_height") else 1.3
	var to := player.global_position + Vector3(0, aim_h, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = WORLD_LAYER
	query.exclude = [self]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _dir_clearance(dir: Vector3, max_dist: float, with_shoulders: bool = true) -> float:
	if not is_inside_tree() or get_world_3d() == null:
		return max_dist
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.0001:
		return max_dist
	d = d.normalized()
	var space := get_world_3d().direct_space_state
	var right := Vector3(-d.z, 0.0, d.x)
	var shoulder := 0.27 * body_scale
	var best_clr := max_dist
	var lats: Array[float] = [0.0]
	if with_shoulders:
		lats = [0.0, -shoulder, shoulder]
	for y_h in [0.36, 0.74]:
		for lat in lats:
			var from := global_position + Vector3(0.0, float(y_h), 0.0) + right * lat
			var q := PhysicsRayQueryParameters3D.create(from, from + d * max_dist)
			q.collision_mask = WORLD_LAYER
			q.exclude = [self]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hd := from.distance_to(hit.position as Vector3)
				if hd < best_clr:
					best_clr = hd
	return best_clr


func _steer_direction(desired: Vector3, probe_dist: float = 1.65) -> Vector3:
	var wish := Vector3(desired.x, 0.0, desired.z)
	if wish.length_squared() < 0.0001:
		return Vector3.ZERO
	wish = wish.normalized()
	if not is_inside_tree() or get_world_3d() == null:
		return wish
	if _steer_cache_t > 0.0 and wish.dot(_steer_cache_wish) > 0.97 and absf(probe_dist - _steer_cache_probe) < 0.35:
		return _steer_cache_out
	var out := _steer_direction_uncached(wish, probe_dist)
	_steer_cache_wish = wish
	_steer_cache_out = out
	_steer_cache_probe = probe_dist
	# Clear paths can be trusted a little longer than tight squeezes around obstacles.
	_steer_cache_t = (0.12 if out.dot(wish) > 0.99 else 0.07) + randf() * 0.03
	return out


func _steer_direction_uncached(wish: Vector3, probe_dist: float) -> Vector3:
	var direct_clr := _dir_clearance(wish, probe_dist)
	if direct_clr >= probe_dist * 0.96 and _wall_follow_t <= 0.0:
		return wish
	if _wall_follow_t > 0.0 and _wall_follow_dir.length_squared() > 0.01:
		if direct_clr >= probe_dist * 0.96 and _wall_follow_t < 0.45:
			_wall_follow_t = 0.0
			return wish
		var wf_clr := _dir_clearance(_wall_follow_dir, probe_dist)
		if wf_clr >= probe_dist * 0.55:
			return _wall_follow_dir
		_wall_follow_t = 0.0

	var space := get_world_3d().direct_space_state
	var candidates: Array[Dictionary] = []
	# Include tangent slide directions along the blocking wall so angled shields & L-barricades glide cleanly.
	var center_from := global_position + Vector3(0.0, 0.65, 0.0)
	var fq := PhysicsRayQueryParameters3D.create(center_from, center_from + wish * (probe_dist + 0.3))
	fq.collision_mask = WORLD_LAYER
	fq.exclude = [self]
	var fhit := space.intersect_ray(fq)
	if not fhit.is_empty():
		var wn: Vector3 = fhit.normal
		wn.y = 0.0
		if wn.length_squared() > 0.1:
			var wall_tan := Vector3.UP.cross(wn.normalized()).normalized()
			for s in [-1.0, 1.0]:
				var td := (wall_tan * float(s) + wn.normalized() * 0.18).normalized()
				var side_sgn := signf(wish.cross(td).y)
				candidates.append({"dir": td, "side": side_sgn, "bonus": 0.22})

	for deg in [24.0, -24.0, 48.0, -48.0, 74.0, -74.0, 102.0, -102.0, 132.0, -132.0, 160.0, -160.0]:
		var rad := deg_to_rad(float(deg))
		var cd := wish.rotated(Vector3.UP, rad).normalized()
		candidates.append({"dir": cd, "side": signf(float(deg)), "bonus": 0.0})

	var best_dir := wish
	var best_score := -1e9
	var best_side := _avoid_side
	var check_len := probe_dist * 1.35
	for c in candidates:
		var cd: Vector3 = c["dir"]
		var clr := _dir_clearance(cd, check_len, false)
		var norm_clr := clr / check_len
		if clr < 0.52:
			continue
		var align := cd.dot(wish)
		var side_v := float(c["side"])
		var consist := 0.32 if (absf(side_v) > 0.1 and signf(side_v) == signf(_avoid_side)) else 0.0
		var play_pen := 0.0 if _is_point_playable(global_position + cd * 1.1, 0.45) else -0.85
		var score := norm_clr * 1.55 + align * 0.95 + consist + float(c["bonus"]) + play_pen
		if score > best_score:
			# Confirm shoulder clearance before committing to a new winning steering vector.
			var sh_clr := _dir_clearance(cd, minf(check_len, 1.35), true)
			if sh_clr < 0.42:
				continue
			best_score = score
			best_dir = cd
			if absf(side_v) > 0.1:
				best_side = signf(side_v)
	if best_score > -1e8:
		_avoid_side = best_side
		return best_dir
	return wish


func _tick_stuck_recovery(delta: float, player: Node3D) -> void:
	var moving_intent := (cover_state == "none" or cover_state == "seeking") \
		and _windup <= 0.0 and _grenade_windup <= 0.0 and _evade_t <= 0.0 \
		and _wait <= 0.0 and Vector2(velocity.x, velocity.z).length() > 0.55
	if not moving_intent:
		_stuck_t = 0.0
		_stuck_sample_t = 0.0
		_stuck_origin = global_position
		return
	_stuck_sample_t += delta
	if _stuck_sample_t < 0.25:
		return
	var moved := Vector2(global_position.x - _stuck_origin.x, global_position.z - _stuck_origin.z).length()
	_stuck_origin = global_position
	var dt_chunk := _stuck_sample_t
	_stuck_sample_t = 0.0
	if moved < 0.16:
		_stuck_t += dt_chunk
	else:
		_stuck_t = maxf(0.0, _stuck_t - dt_chunk * 1.5)
	if _stuck_t >= 0.48:
		_stuck_t = 0.0
		_avoid_side *= -1.0
		# Pick the widest clear bypass angle to escape any barricade corner or jamb.
		var fwd := -global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
		var best_d := fwd.rotated(Vector3.UP, _avoid_side * PI * 0.5)
		var best_c := -1.0
		for deg in [60.0, -60.0, 95.0, -95.0, 135.0, -135.0, 180.0]:
			var cd := fwd.rotated(Vector3.UP, deg_to_rad(float(deg))).normalized()
			var clr := _dir_clearance(cd, 2.8)
			if _is_point_playable(global_position + cd * 1.1, 0.45):
				clr += 0.4
			if clr > best_c:
				best_c = clr
				best_d = cd
		_wall_follow_dir = best_d
		_wall_follow_t = 0.72
		if cover_state == "seeking":
			_leave_cover()
			_cover_search_cd = 1.45
		elif player != null:
			_dest = Vector3.ZERO
			_nav_repath_t = 0.0


func _hunt_player(player: Node3D, delta: float) -> void:
	var m := _get_match()
	if m != null and m.has_method("story_route_goal"):
		var rg: Variant = m.call("story_route_goal", global_position, player.global_position, _door_bias)
		if rg is Vector3:
			_dest = rg as Vector3
			_move_toward_dest(delta, 1.0)
			return
	var target_goal := Vector3.ZERO
	var through_door := false
	var sealed_away := false
	if m != null and m.has_method("is_multi_chamber") and bool(m.call("is_multi_chamber")) and m.has_method("get_chamber_at_point"):
		var my_ch := int(m.call("get_chamber_at_point", global_position))
		var pl_ch := int(m.call("get_chamber_at_point", player.global_position))
		if my_ch >= 0 and pl_ch >= 0 and my_ch != pl_ch:
			var door := _next_doorway_toward(my_ch, pl_ch)
			if not door.is_empty():
				var dpos: Vector3 = door["pos"] as Vector3
				var along_z := bool(door.get("along_z", false))
				var dwidth := float(door.get("width", 5.4))
				var nxt_ch := int(door.get("next_chamber", pl_ch))
				var chs: Variant = m.get("chambers")
				var nxt_center := player.global_position
				if chs is Array and nxt_ch >= 0 and nxt_ch < (chs as Array).size():
					var ce: Variant = (chs as Array)[nxt_ch]
					if ce is Dictionary and ce.get("center") is Vector3:
						nxt_center = ce["center"] as Vector3
				var pass_axis := Vector3(1.0, 0.0, 0.0) if along_z else Vector3(0.0, 0.0, 1.0)
				var lat_axis := Vector3(0.0, 0.0, 1.0) if along_z else Vector3(1.0, 0.0, 0.0)
				if (nxt_center - dpos).dot(pass_axis) < 0.0:
					pass_axis = -pass_axis
				target_goal = dpos + pass_axis * 1.8 + lat_axis * (_door_bias * dwidth)
				target_goal.y = global_position.y
				through_door = true
			else:
				sealed_away = true
	if through_door:
		_dest = target_goal
	elif sealed_away:
		if _dest == Vector3.ZERO or _nav_repath_t <= 0.0 or Vector2(_dest.x - global_position.x, _dest.z - global_position.z).length() < 1.05:
			_dest = _pick_patrol_point()
			_nav_repath_t = randf_range(1.6, 2.8)
	elif _dest == Vector3.ZERO or _nav_repath_t <= 0.0 or Vector2(_dest.x - global_position.x, _dest.z - global_position.z).length() < 1.05:
		var flank_r := 3.2 if kind == "breacher" else 4.8
		var flank := Vector3(randf_range(-flank_r, flank_r), 0.0, randf_range(-flank_r, flank_r))
		var goal := player.global_position + flank
		goal.y = global_position.y
		var rect := _chamber_rect_for(player.global_position)
		if rect.size.length_squared() > 0.1:
			goal = _clamp_to_rect(goal, rect, 1.0)
		elif not _is_point_playable(goal, 0.85):
			goal = player.global_position
			goal.y = global_position.y
		_dest = goal
		_nav_repath_t = randf_range(1.1, 2.0)
	_move_toward_dest(delta, 1.0 if through_door else 0.92)


func set_dormant(look: Vector3, patrol: Array) -> void:
	dormant = true
	_post_look = look if look != Vector3.ZERO else global_position - global_transform.basis.z * 4.0
	_patrol_pts.clear()
	for p in patrol:
		if p is Vector3:
			_patrol_pts.append(p as Vector3)
	_patrol_i = 1 if _patrol_pts.size() > 1 else 0
	_wait = randf_range(0.4, 2.6)
	_dest = Vector3.ZERO
	_suspicion = 0.0
	_heard_t = 0.0
	_alert_delay = -1.0
	face_point(_post_look)


## Wake up, optionally after a delay (a guard hearing a shot takes a moment to react).
func alert(delay: float = 0.0) -> void:
	if dead or not dormant:
		return
	if delay <= 0.0:
		_wake()
	elif _alert_delay < 0.0 or delay < _alert_delay:
		_alert_delay = delay


func _wake_from_hit() -> void:
	if dormant:
		_wake()
		_spot_pause = 0.0


func _wake() -> void:
	if not dormant:
		return
	dormant = false
	_alert_delay = -1.0
	_suspicion = 0.0
	_spot_pause = randf_range(0.35, 0.65)
	_visor_flash = 1.0
	_dest = Vector3.ZERO
	_wait = 0.0
	_cooldown = maxf(_cooldown, 0.8)
	var m := _get_match()
	if m and m.has_method("story_enemy_alerted"):
		m.call("story_enemy_alerted", self)


func _tick_dormant(player: Node3D, delta: float) -> void:
	laser.visible = false
	if _alert_delay > 0.0:
		_alert_delay -= delta
		if _alert_delay <= 0.0:
			_wake()
			return
	var noticing := false
	if player != null and not bool(player.get("dead")):
		var to := player.global_position - global_position
		to.y = 0.0
		var d := to.length()
		var gain := 0.0
		var low := bool(player.get("crouching"))
		# A crouched silhouette is smaller and lower: it has to be closer to be picked out.
		var eye_range := sight_range * (0.72 if low else 1.0)
		var in_sight := false
		if d < eye_range and d > 0.01:
			var fwd := -global_transform.basis.z
			fwd.y = 0.0
			var facing := fwd.normalized().dot(to / d)
			if facing > 0.42:
				gain = 1.0 + (eye_range - d) / eye_range * 3.2
			elif facing > -0.15 and d < (4.5 if low else 7.0):
				gain = 0.6
		if gain > 0.0 and _sees(player):
			in_sight = true
			var sneak := 0.45 if low else 1.0
			_suspicion += gain * notice_mult * sneak * delta
			noticing = _suspicion > 0.3
		else:
			_suspicion = maxf(0.0, _suspicion - delta * 0.45)
		# Hearing: footsteps carry, muffled by walls. Crouched movement makes no sound at all.
		var noise_r := float(player.call("footstep_noise_radius")) if player.has_method("footstep_noise_radius") else 0.0
		if noise_r > 0.0:
			var hd := global_position.distance_to(player.global_position)
			if not in_sight and not _sees(player):
				noise_r *= 0.55
			if hd < noise_r:
				_heard_t = 1.8
				_heard_pos = player.global_position
				# Hearing alone only makes a guard turn and look; it is sight that raises the alarm.
				var ear := (0.5 + (noise_r - hd) / noise_r * 0.8) * notice_mult * delta
				_suspicion = maxf(_suspicion, minf(_suspicion + ear, 0.8))
				noticing = noticing or _suspicion > 0.3
		if _suspicion >= 1.0:
			_wake()
			return
		_visor_flash = maxf(_visor_flash, clampf(_suspicion, 0.0, 1.0) * 0.8)
		if _heard_t > 0.0:
			_heard_t -= delta
		if noticing or _heard_t > 0.0:
			# Stop and stare (or turn toward a sound): a readable warning before the alarm goes up.
			if not noticing:
				to = _heard_pos - global_position
				to.y = 0.0
			var yaw_to := atan2(-to.x, -to.z)
			rotation.y = lerp_angle(rotation.y, yaw_to, 1.0 - exp(-3.0 * delta))
			velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
			return
	if _patrol_pts.size() > 1:
		if _dest == Vector3.ZERO and _wait <= 0.0:
			_dest = _patrol_pts[_patrol_i]
			_patrol_i = (_patrol_i + 1) % _patrol_pts.size()
		var had_dest := _dest != Vector3.ZERO
		_move_toward_dest(delta, 0.42)
		if had_dest and _dest == Vector3.ZERO:
			_wait = randf_range(1.4, 3.6)
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		var flat := _post_look - global_position
		var look_yaw := atan2(-flat.x, -flat.z)
		var glance := sin(_anim_t * 0.33 + float(get_instance_id() % 97)) * 0.5
		rotation.y = lerp_angle(rotation.y, look_yaw + glance, 1.0 - exp(-1.4 * delta))


func _pick_patrol_point() -> Vector3:
	var rect := _chamber_rect_for(global_position)
	if rect.size.length_squared() > 0.1:
		var inset := minf(1.4, minf(rect.size.x, rect.size.y) * 0.25)
		for _try in 6:
			var pt := Vector3(
				randf_range(rect.position.x + inset, rect.end.x - inset),
				global_position.y,
				randf_range(rect.position.y + inset, rect.end.y - inset)
			)
			if _is_point_playable(pt, 0.85) and pt.distance_to(global_position) > 2.5:
				return pt
		return Vector3(rect.get_center().x, global_position.y, rect.get_center().y)
	return global_position + Vector3(randf_range(-7.5, 7.5), 0.0, randf_range(-7.5, 7.5))


func _move_toward_dest(delta: float, speed_mult: float = 0.85) -> void:
	if _wait > 0.0:
		_wait -= delta
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		return
	var dir := _dest - global_position
	dir.y = 0.0
	var dist := dir.length()
	if dist < 0.85:
		_dest = Vector3.ZERO
		return
	dir /= dist
	var steered := _steer_direction(dir, minf(1.75, dist + 0.3))
	face_point(global_position + steered)
	velocity.x = steered.x * move_speed * speed_mult
	velocity.z = steered.z * move_speed * speed_mult


func _patrol(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		return
	if _dest == Vector3.ZERO or Vector2(_dest.x - global_position.x, _dest.z - global_position.z).length() < 0.9:
		_dest = _pick_patrol_point()
		_wait = randf_range(0.25, 0.9)
		velocity.x = 0.0
		velocity.z = 0.0
		return
	_move_toward_dest(delta, 0.85)


func _strafe(player: Node3D, delta: float) -> void:
	var to := player.global_position - global_position
	to.y = 0.0
	if to.length_squared() < 0.01:
		return
	var side := Vector3(-to.z, 0, to.x).normalized()
	_strafe_time -= delta
	if _strafe_time <= 0.0:
		_strafe_dir *= -1.0
		_strafe_time = randf_range(0.7, 1.6)
	var wish := side * _strafe_dir * move_speed * 0.7
	if to.length() < 6.0:
		wish -= to.normalized() * move_speed * 0.45
	elif to.length() > 14.0:
		wish += to.normalized() * move_speed * 0.35
	var spd := wish.length()
	if spd > 0.05:
		var steered := _steer_direction(wish / spd, 1.15)
		velocity.x = steered.x * spd
		velocity.z = steered.z * spd
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _separate() -> void:
	var here := global_position
	for other in get_tree().get_nodes_in_group("enemy"):
		if other == self:
			continue
		var oe := other as Enemy
		if oe == null or oe.dead:
			continue
		var off: Vector3 = here - oe.global_position
		if absf(off.x) > 1.3 or absf(off.z) > 1.3:
			continue
		off.y = 0.0
		var dist := off.length()
		if dist < 1.25 and dist > 0.001:
			velocity += off.normalized() * 3.0


func _animate_body(delta: float) -> void:
	if _visual == null:
		return
	_anim_t += delta
	var breath := sin(_anim_t * 2.2)
	var planar_spd := Vector2(velocity.x, velocity.z).length()
	var crouch_target := 0.0
	if cover_state == "hiding":
		crouch_target = 1.0
	elif cover_state == "seeking":
		crouch_target = 0.35
	var lean_target := 1.0 if (cover_state == "peeking" and not cover_low and absf(_cover_peek_side) > 0.5) else 0.0
	var pose_blend := 1.0 - exp(-12.0 * delta)
	_crouch_blend = lerpf(_crouch_blend, crouch_target, pose_blend)
	_peek_lean_blend = lerpf(_peek_lean_blend, lean_target, pose_blend)

	var local_lean := Vector3.ZERO
	if _peek_lean_blend > 0.005 and _cover_normal.length_squared() > 0.01:
		var tangent := Vector3.UP.cross(_cover_normal).normalized()
		var world_lean := tangent * (_cover_peek_side * 0.64 * _peek_lean_blend)
		local_lean = global_transform.basis.inverse() * world_lean
		local_lean.y = 0.0
	var crouch_drop := -0.44 * body_scale * _crouch_blend

	# Keep head_point, HeadHit, Ping, and capsule collider synced with crouched / leaning cover posture!
	var base_head := Vector3(0.0, 1.63, -0.12) * body_scale
	var live_head := base_head + Vector3(local_lean.x, crouch_drop * 1.06, local_lean.z)
	if head_point:
		head_point.position = live_head
	if _head_hit_area == null:
		_head_hit_area = get_node_or_null("HeadHit") as Area3D
	var h_area := _head_hit_area
	if h_area:
		h_area.position = live_head
	if ping:
		ping.position = Vector3(local_lean.x, 2.22 * body_scale + crouch_drop, local_lean.z)
	if _body_shape == null:
		_body_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	var cs := _body_shape
	if cs and cs.shape is CapsuleShape3D:
		var cap := cs.shape as CapsuleShape3D
		var target_h := lerpf(1.55, 1.02, _crouch_blend) * body_scale
		if absf(cap.height - target_h) > 0.01:
			cap.height = target_h
			cs.position.y = target_h * 0.5

	var l_leg_x := 5.0
	var r_leg_x := -7.0
	var l_shin_x := -9.0
	var r_shin_x := -11.0
	var torso_rot := Vector3(breath * 1.2, -4.0, 0.0)
	var bob_y := breath * 0.005

	if _stagger_time > 0.0:
		l_leg_x = 12.0
		r_leg_x = -16.0
		l_shin_x = -18.0
		r_shin_x = -24.0
		torso_rot = Vector3(16.0, 8.0, 0.0)
	elif _evade_t > 0.0:
		_walk_bob += delta * planar_spd * 2.8
		var stride := sin(_walk_bob)
		var local_ev := global_transform.basis.inverse() * _evade_dir
		l_leg_x = stride * 34.0 + 14.0
		r_leg_x = -stride * 34.0 + 14.0
		l_shin_x = -32.0
		r_shin_x = -32.0
		torso_rot = Vector3(-14.0, -local_ev.x * 18.0, -local_ev.x * 22.0)
		bob_y = -0.08
	elif planar_spd > 0.25:
		_walk_bob += delta * planar_spd * 2.2
		var amp := clampf(planar_spd / maxf(move_speed, 0.1), 0.0, 1.25)
		var stride := sin(_walk_bob) * amp
		l_leg_x = stride * 28.0
		r_leg_x = -stride * 28.0
		var knee_amp := minf(amp, 1.1)
		l_shin_x = -clampf(8.0 + maxf(0.0, cos(_walk_bob)) * 34.0 * knee_amp + maxf(0.0, -sin(_walk_bob)) * 14.0 * knee_amp, 6.0, 48.0)
		r_shin_x = -clampf(8.0 + maxf(0.0, -cos(_walk_bob)) * 34.0 * knee_amp + maxf(0.0, sin(_walk_bob)) * 14.0 * knee_amp, 6.0, 48.0)
		torso_rot = Vector3(-4.0 * minf(amp, 1.0), -stride * 6.5, 0.0)
		bob_y = absf(sin(_walk_bob)) * 0.024 * minf(amp, 1.0)
	elif _grenade_windup > 0.0:
		l_leg_x = 12.0
		r_leg_x = -14.0
		l_shin_x = -16.0
		r_shin_x = -18.0
		torso_rot = Vector3(6.0, 22.0, -5.0)
	elif _grenade_follow > 0.0:
		l_leg_x = -10.0
		r_leg_x = 12.0
		l_shin_x = -14.0
		r_shin_x = -18.0
		torso_rot = Vector3(-10.0, -18.0, 4.0)
	elif _windup > 0.0:
		l_leg_x = 8.0
		r_leg_x = -10.0
		l_shin_x = -14.0
		r_shin_x = -16.0
		torso_rot = Vector3(-5.0, -8.0, 0.0)

	# Overlay crouched cover stance & corner-peek body lean cleanly.
	if _crouch_blend > 0.01:
		l_leg_x = lerpf(l_leg_x, 56.0, _crouch_blend)
		r_leg_x = lerpf(r_leg_x, 42.0, _crouch_blend)
		l_shin_x = lerpf(l_shin_x, -84.0, _crouch_blend)
		r_shin_x = lerpf(r_shin_x, -72.0, _crouch_blend)
		torso_rot = torso_rot.lerp(Vector3(-18.0, -12.0, 0.0), _crouch_blend)
	if _peek_lean_blend > 0.01:
		torso_rot.z += clampf(-local_lean.x * 28.0, -20.0, 20.0)
		torso_rot.x -= 6.0 * _peek_lean_blend

	var flinch_amt := clampf(_flinch, 0.0, 1.25)
	if flinch_amt > 0.001:
		torso_rot += Vector3(_flinch_pitch, _flinch_yaw, _flinch_roll) * flinch_amt
		l_shin_x -= 10.0 * flinch_amt
		r_shin_x -= 10.0 * flinch_amt
		l_leg_x += 5.0 * flinch_amt
		r_leg_x -= 4.0 * flinch_amt
		bob_y -= 0.02 * flinch_amt

	var blend := 1.0 - exp(-(24.0 if flinch_amt > 0.35 else 13.0) * delta)
	var visual_target := Vector3(local_lean.x, crouch_drop, local_lean.z) + _flinch_visual_kick * flinch_amt
	_visual.position = _visual.position.lerp(visual_target, blend)
	if _left_leg:
		_left_leg.rotation_degrees.x = lerpf(_left_leg.rotation_degrees.x, l_leg_x, blend)
	if _right_leg:
		_right_leg.rotation_degrees.x = lerpf(_right_leg.rotation_degrees.x, r_leg_x, blend)
	if _left_shin:
		_left_shin.rotation_degrees.x = lerpf(_left_shin.rotation_degrees.x, l_shin_x, blend)
	if _right_shin:
		_right_shin.rotation_degrees.x = lerpf(_right_shin.rotation_degrees.x, r_shin_x, blend)
	if _torso:
		_torso.rotation_degrees = _torso.rotation_degrees.lerp(torso_rot, blend)
		_torso.position.y = lerpf(_torso.position.y, 0.98 + bob_y, blend)
	if _head_node:
		var head_target := _torso.transform * Vector3(0.0, 0.62, -0.015) if _torso else Vector3(0.0, 1.60 + bob_y, -0.015)
		_head_node.position = _head_node.position.lerp(head_target, blend)
		var head_rot := Vector3.ZERO
		if flinch_amt > 0.001 and _torso:
			head_rot = Vector3(
				_torso.rotation_degrees.x + _flinch_pitch * 0.55 * flinch_amt,
				_torso.rotation_degrees.y * 0.4 + _flinch_yaw * 0.45 * flinch_amt,
				_torso.rotation_degrees.z * 0.5 + _flinch_roll * 0.35 * flinch_amt
			)
		_head_node.rotation_degrees = _head_node.rotation_degrees.lerp(head_rot, blend)
	if _rifle:
		var rifle_target := Vector3(0.19, 1.22 + bob_y, -0.29)
		if _grenade_windup > 0.0 or _grenade_follow > 0.0:
			rifle_target = Vector3(0.24, 1.06 + bob_y, -0.22)
		elif _windup > 0.0 or _burst_left > 0:
			rifle_target = Vector3(0.16, 1.28 + bob_y, -0.32)
		elif cover_state == "hiding":
			rifle_target = Vector3(0.13, 1.05 + bob_y, -0.22)
		if _fire_kick > 0.001:
			rifle_target += Vector3(0.0, 0.014 * _fire_kick, 0.055 * _fire_kick)
		if flinch_amt > 0.001:
			var pitch_sign := 1.0 if absf(_flinch_pitch) <= 0.1 else signf(_flinch_pitch)
			rifle_target += Vector3(_flinch_yaw * 0.0032, 0.065, 0.085 * pitch_sign) * flinch_amt
		_rifle.position = _rifle.position.lerp(rifle_target, blend)
		if (_windup > 0.0 or _burst_left > 0) and _grenade_windup <= 0.0 and _grenade_follow <= 0.0 and cover_state != "hiding" and _rifle.global_position.distance_squared_to(_aim_point) > 0.04:
			_rifle.look_at(_aim_point, Vector3.UP)
			if _fire_kick > 0.01:
				_rifle.rotation_degrees.x += 7.5 * _fire_kick
			if flinch_amt > 0.01:
				_rifle.rotation_degrees += Vector3(16.0 * flinch_amt, _flinch_yaw * 0.75 * flinch_amt, _flinch_roll * 0.65 * flinch_amt)
		else:
			var base_pitch := -24.0 if cover_state == "hiding" else (-18.0 if (_grenade_windup > 0.0 or _grenade_follow > 0.0) else -4.0)
			var base_yaw := -26.0 if cover_state == "hiding" else 4.0
			var rifle_rot := Vector3(base_pitch + 7.5 * _fire_kick + 18.0 * flinch_amt, base_yaw + _flinch_yaw * 0.85 * flinch_amt, _flinch_roll * 0.75 * flinch_amt)
			_rifle.rotation_degrees = _rifle.rotation_degrees.lerp(rifle_rot, blend)
		if _torso and _right_arm and _right_forearm:
			var inv_torso := _torso.transform.affine_inverse()
			var r_grip := inv_torso * (_rifle.transform * Vector3(0.0, -0.04, 0.04))
			PropUtil.pose_arm_ik(_right_arm, _right_forearm, r_grip, Vector3(0.45, -0.85, 0.45))
			if _left_arm and _left_forearm:
				if _grenade_windup > 0.0:
					_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(-145.0, 12.0, -18.0), blend)
					_left_forearm.rotation_degrees = _left_forearm.rotation_degrees.lerp(Vector3(38.0, 0.0, 0.0), blend)
				elif _grenade_follow > 0.0:
					_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(62.0, -14.0, 12.0), blend)
					_left_forearm.rotation_degrees = _left_forearm.rotation_degrees.lerp(Vector3(12.0, 0.0, 0.0), blend)
				else:
					var l_forend := inv_torso * (_rifle.transform * Vector3(0.0, -0.01, -0.15))
					PropUtil.pose_arm_ik(_left_arm, _left_forearm, l_forend, Vector3(-0.45, -0.85, 0.45))


func _scale_collider() -> void:
	var cs := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs == null or not (cs.shape is CapsuleShape3D):
		return
	var cap := (cs.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	cap.radius = 0.32 * body_scale
	cap.height = 1.55 * body_scale
	cs.shape = cap
	cs.position = Vector3(0.0, 0.775 * body_scale, 0.0)


## Hostile rim light: a shared additive overlay on every body mesh.
func _apply_rim(root: Node) -> void:
	if _rim_mat == null:
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = _RIM_SHADER
	for c in root.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).material_overlay = _rim_mat
		_apply_rim(c)


func _clear_rim(root: Node) -> void:
	for c in root.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).material_overlay = null
		_clear_rim(c)


func _build_body() -> void:
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	_visual = visual

	var parts := PropUtil.build_enemy_body(visual)
	visual.scale = Vector3.ONE * body_scale
	_apply_rim(visual)
	_scale_collider()
	_left_leg = parts.get("left_leg") as Node3D
	_right_leg = parts.get("right_leg") as Node3D
	_left_shin = parts.get("left_shin") as Node3D
	_right_shin = parts.get("right_shin") as Node3D
	_torso = parts.get("torso") as Node3D
	_left_arm = parts.get("left_arm") as Node3D
	_right_arm = parts.get("right_arm") as Node3D
	_left_forearm = parts.get("left_forearm") as Node3D
	_right_forearm = parts.get("right_forearm") as Node3D
	_head_node = parts.get("head") as Node3D
	_rifle = parts.get("rifle") as Node3D
	visor_mat = parts.get("visor_mat") as StandardMaterial3D
	muzzle_point = parts.get("muzzle") as Marker3D

	head_point = Marker3D.new()
	head_point.name = "HeadPoint"
	add_child(head_point)
	head_point.position = Vector3(0, 1.63, -0.12) * body_scale

	var area := Area3D.new()
	area.name = "HeadHit"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitorable = true
	area.monitoring = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2 * body_scale
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	area.position = head_point.position

	ping = PingMarker.new()
	ping.name = "Ping"
	ping.position = Vector3(0, 2.22 * body_scale, 0)
	add_child(ping)

	laser = MeshInstance3D.new()
	laser.name = "Laser"
	var beam := BoxMesh.new()
	beam.size = Vector3(0.015, 0.015, 1)
	var lmat := PropUtil.finish(Color(0.65, 0.22, 0.18), 0.82, 0.0)
	lmat.emission_enabled = true
	lmat.emission = Color(0.55, 0.16, 0.12)
	lmat.emission_energy_multiplier = 0.32
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material = lmat
	laser.mesh = beam
	laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laser.visible = false
	add_child(laser)
