extends CharacterBody3D

const _WeaponPickupScript := preload("res://scripts/weapon_pickup.gd")
const _RunConfig := preload("res://scripts/run_config.gd")
const _SaveManager := preload("res://scripts/save_manager.gd")

var MAX_TAGS := 3
const EXECUTE_RANGE := 16.0
const TAKEDOWN_RANGE := 2.25
const GAUGE_PER_KILL := 0.25
const ADRENALINE_BODY := 0.03
const ADRENALINE_HEAD := 0.14
const ADRENALINE_KILL := 0.22
const ADRENALINE_HURT := 0.1
const ADRENALINE_DRAIN := 0.45
const BT_SCALE := 0.24
const FREEZE_TIME_SCALE := 0.04
const LEAP_FREEZE_DUR := 0.34
const LEAP_WINDUP_DUR := 0.30
const LEAP_RAMP_IN_DUR := 0.09
const LEAP_LAUNCH_RAMP_DUR := 0.10
const DIVE_SPEED := 8.5
const DIVE_JUMP_VEL := 5.4
const DIVE_JUMP_VEL_UPG := 6.0
const DIVE_GRAVITY := 13.5
const DIVE_GRAVITY_UPG := 10.8
## Chrono Leap clears obstacles up to this height above the feet.
const LEAP_VAULT_MAX_H := 2.75
const LEAP_VAULT_RANGE := 5.0
## Execute: time all but stops; each marked target gets its own beat.
const EXECUTE_TIME_SCALE := 0.05
const EXECUTE_INTRO := 0.26
const EXECUTE_SHOT_GAP := 0.34
const EXECUTE_OUTRO := 0.34
const WALK_SPEED := 5.5
const SPRINT_SPEED := 8.4
const CROUCH_SPEED := 2.7
## Footstep hearing radii for dormant guards (crouched movement is silent).
const WALK_NOISE_RADIUS := 6.5
const SPRINT_NOISE_RADIUS := 13.0
const COVER_SLIDE_SPEED := 4.4
const COVER_SPRINT_SPEED := 5.9
const COVER_SNAP_RANGE := 3.5
const COVER_SNAP_SPEED := 10.5
const COVER_STANDOFF := 0.44
const COVER_DETACH_HOLD := 0.16
const COVER_SPRINT_DETACH_HOLD := 0.09
const COVER_CORNER_WRAP_HOLD := 0.20
const COVER_WRAP_DUR := 0.24
const STAND_COLLIDER_H := 1.70
const CROUCH_COLLIDER_H := 1.05
const CAM_DISTANCE := 3.45
const MOUSE_SENS := 0.00215
const WORLD_LAYER := 1
const ENEMY_LAYER := 4
const HEAD_LAYER := 8

signal string_finished(count: int)
signal execute_denied(reason: String)
signal gel_changed(new_total: int, delta_amount: int)
signal weapon_changed(weapon_id: String)
signal upgrade_purchased(item_id: String)
signal weapon_locked(weapon_id: String)
signal hit_confirmed(kind: String)
signal damage_taken(from_world: Vector3, amount: float)
signal story_weapon_picked(weapon_id: String)
signal ammo_changed(weapon_id: String, mag: int, mag_max: int, reserve: int)
signal reload_started(weapon_id: String, duration: float)
signal reload_finished(weapon_id: String)
signal ammo_empty(weapon_id: String)

var yaw := 0.0
var pitch := 0.0
var health := 100.0
var dead := false
var executing := false
var tags: Array[Node3D] = []
var aim_kind := "none"
var aim_enemy: Node3D = null
var aiming := false
var story_mode := false
var deny_flash := 0.0
var hurt_flash := 0.0
var gel_flash := 0.0
var leap_flash := 0.0
var shot_log: Array[Dictionary] = []
var execute_gauge := 1.0
var adrenaline := 1.0
var focusing := false
var dodging := false
var shootdodge_air := false
var prone := false
var crouching := false
var in_cover := false
var cover_low := false
var cover_peeking := false
var cover_available := false
var cover_normal := Vector3.ZERO
var cover_point := Vector3.ZERO
var cover_facing := 1.0
var cover_at_edge := 0.0
var cover_can_wrap := false
var cover_entering := false
var cover_wrapping := false
var cover_wrap_progress := 0.0
var cover_detach_progress := 0.0
var cover_peek_dir := 0.0
var crouch_blend := 0.0
var leap_phase := "none"
var menu_open := false
## Scripted moment (story endings): no control, but the world and camera keep running.
var cutscene_lock := false
var in_main_menu := false
var menu_preview_yaw := PI - 0.34
var menu_cam_stage := "main"
var menu_cam_t := 0.0

# Gels, Weapons, Ammo & Augment Upgrades
var gels := 3
var owned_weapons: Array[String] = ["pistol"]
const MAX_GUNS := 2
## A weapon pickup Nocturne is standing on while both gun slots are full ([E] swaps).
var near_swap_pickup: Node3D = null
## Over-the-shoulder side: 1 = right shoulder, -1 = left (middle mouse swaps).
var shoulder_side := 1.0
var _melee_t := -1.0
var _melee_style := ""
var _melee_victim: Node3D = null
var _melee_hit := false
var _melee_hold := 0.0
var _melee_dir := Vector3.FORWARD
var _melee_goal := Vector3.ZERO
var _last_melee_style := ""
var equipped_weapon := "pistol"
var upgrades: Dictionary = {}
var ammo_mag: Dictionary = {}
var ammo_reserve: Dictionary = {}
var reloading := false
var reload_t := 0.0
var reload_dur := 0.0
var _reload_weapon := ""
var _auto_reload_delay := 0.0
var _last_dry_fire_ms := -1000

const GUN_HOLD_POS := Vector3(0.24, 1.24, -0.34)
# Melee strike timeline (real seconds): wind up, swing through, contact, recover.
const MELEE_WINDUP := 0.15
const MELEE_STRIKE := 0.085
const MELEE_RECOVER := 0.32
const MELEE_HITSTOP := 0.075
## Body-space (x right, y up, -z forward) gun / fist key poses per strike: [pos, rot_deg].
const MELEE_POSES := {
	"whip": {"wind": [Vector3(0.36, 1.80, 0.06), Vector3(70.0, 25.0, 35.0)], "hit": [Vector3(-0.04, 1.22, -0.64), Vector3(-80.0, -25.0, -25.0)], "twist": [26.0, -32.0], "lean": [-4.0, 14.0]},
	"backhand": {"wind": [Vector3(-0.30, 1.48, -0.14), Vector3(0.0, 75.0, 90.0)], "hit": [Vector3(0.50, 1.50, -0.56), Vector3(0.0, -70.0, 90.0)], "twist": [-38.0, 36.0], "lean": [0.0, 6.0]},
	"hook": {"wind": [Vector3(-0.44, 1.42, 0.06), Vector3.ZERO], "hit": [Vector3(0.04, 1.56, -0.64), Vector3.ZERO], "twist": [28.0, -38.0], "lean": [-2.0, 10.0]},
	"butt": {"wind": [Vector3(0.26, 1.38, 0.18), Vector3(20.0, 0.0, 0.0)], "hit": [Vector3(0.04, 1.52, -0.78), Vector3(-12.0, 0.0, 0.0)], "twist": [14.0, -8.0], "lean": [-6.0, 16.0]},
}

var _grace := 2.2
var _dodge_dir := Vector3.FORWARD
var _air_time := 0.0
# Chrono Leap vault: world height of the obstacle top being cleared and whether
# full dive speed is still held back until the feet are over it.
var _vault_top_y := -INF
var _crouch_before_cover := false
var execute_total := 0
var execute_done := 0
var _execute_target: Node3D
var _vault_hold := false
var _leap_phase_t := 0.0
var _post_leap_freeze := 0.0
var _headshot_freeze := 0.0
var _stood_up_frame := -1
var _cover_peek_t := 0.0
var _cover_peek_blend := 0.0
var _cover_snap_t := 0.0
var _cover_snap_target := Vector3.ZERO
var _cover_detach_t := 0.0
var _cover_wrap_t := 0.0
var _cover_slide_v := 0.0
var _cover_corner_wrap_cand: Dictionary = {}
var _cover_visual_normal := Vector3.FORWARD
var _cover_facing_blend := 1.0
var _cover_low_blend := 0.0
var _cover_approach_blend := 1.0
var _cover_approach_start_dist := 0.0
var _cover_approach_stuck_t := 0.0
var _cover_wrap_arc_t := 0.0
var _cover_wrap_p0 := Vector3.ZERO
var _cover_wrap_ctrl := Vector3.ZERO
var _cover_wrap_p2 := Vector3.ZERO
var _cover_near_edge := 0.0
var _cover_inside_cd := 0.0
var _was_in_menu := false
var _body: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_shin: Node3D
var _right_shin: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _coat_tail: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_forearm: Node3D
var _right_forearm: Node3D
var _head_mesh: Node3D
var _view_roll := 0.0
var _shake := 0.0
var _kick := 0.0
var _bob := 0.0
var _idle_t := 0.0
# Natural locomotion state: world-space facing of the body, how long the
# operative stays squared up after combat input, and body-language filters.
var _face_world_yaw := 0.0
var _body_yaw_world := 0.0
var _torso_yaw_world := 0.0
var _combat_face_t := 0.0
var _carry := 0.0
## Height of the current cover's top edge above the feet (low cover: ~0.6-1.4 m).
var cover_top_h := 1.1
## 0 = standard low-cover crouch, 1 = deep huddle (head tucked under knee-high cover).
var _cover_depth := 0.0
## Pistol support hand on the grip (two-handed isosceles hold) 0..1.
var _support_w := 0.0
## Free (non-IK) left-arm pose, kept apart so the support-hand IK can blend over it.
var _l_arm_free := Vector3(14.0, 0.0, 6.0)
var _l_fore_free := Vector3(28.0, 0.0, 0.0)
## Distance from the gun's grip origin back to the stock's butt pad (0 for handguns).
var _gun_butt_z := 0.0
var _sprint_amt := 0.0
var _lean_fwd := 0.0
var _lean_side := 0.0
var _turn_lean := 0.0
var _pivot_amt := 0.0
var _turn_step_t := 0.0
var _turn_step_sign := 1.0
var _stride_phase := 0.0
var _move_blend := 0.0
var _prev_planar := Vector2.ZERO
var _land_dip := 0.0
var _land_vel := 0.0
var _air_t := 0.0
var _fall_speed := 0.0
var _peak_fall := 0.0
var _was_on_floor := true
var _coat_pitch := -2.5
var _coat_pitch_v := 0.0
var _coat_roll := 0.0
var _coat_roll_v := 0.0
var _coat_yaw := 0.0
var _shot_cd := 0.0
var _last_proc_usec := 0
var _leap_start_scale := 1.0
var _cam_pivot_h := 1.60
var _cam_dist := CAM_DISTANCE
var _cam_col_dist := CAM_DISTANCE
var _cam_shoulder_x := 0.50
var _cam_lag := Vector3.ZERO
var _cam_lag_ref := Vector3.ZERO
var _cam_lag_init := false
var _cam_peek_off := Vector3.ZERO
var _cam_land_dip := 0.0
var _cam_gait_y := 0.0
var _prev_phys_pos := Vector3.ZERO
var _curr_phys_pos := Vector3.ZERO
var _body_pose_pos := Vector3.ZERO
var _execute_token := 0
var _gun: Node3D
var _muzzle: Marker3D
var _audio: Array[AudioStreamPlayer] = []
var _audio_i := 0
var _streams := {}
var mouse_sens_mult := 1.0
var invert_y := false
var base_fov := 70.0

@onready var camera: Camera3D = $Camera3D
@onready var _collider: CollisionShape3D = $CollisionShape3D


func _enter_tree() -> void:
	add_to_group("player")


func _ready() -> void:
	_install_inputs()
	_reset_all_ammo()
	_build_avatar()
	_build_audio()
	apply_player_settings()
	_prev_phys_pos = global_position
	_curr_phys_pos = global_position
	_last_proc_usec = Time.get_ticks_usec()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _install_inputs() -> void:
	_bind("move_forward", [_key(KEY_W), _key(KEY_UP)])
	_bind("move_back", [_key(KEY_S), _key(KEY_DOWN)])
	_bind("move_left", [_key(KEY_A), _key(KEY_LEFT)])
	_bind("move_right", [_key(KEY_D), _key(KEY_RIGHT)])
	_bind("sprint", [_key(KEY_SHIFT)])
	_bind("jump", [_key(KEY_V)])
	_bind("tag", [_key(KEY_ALT)])
	_bind("aim", [_mouse(MOUSE_BUTTON_RIGHT)])
	_bind("cover", [_key(KEY_Q)])
	_bind("crouch", [_key(KEY_C)])
	_bind("execute", [_key(KEY_CTRL), _key(KEY_F)])
	_bind("takedown", [_key(KEY_E)])
	_bind("shoot", [_mouse(MOUSE_BUTTON_LEFT)])
	_bind("reload", [_key(KEY_R)])
	_bind("restart", [_key(KEY_R)])
	_bind("focus", [_key(KEY_X)])
	_bind("dodge", [_key(KEY_SPACE)])
	_bind("swap_shoulder", [_mouse(MOUSE_BUTTON_MIDDLE)])
	_bind("toggle_menu", [_key(KEY_TAB), _key(KEY_B), _key(KEY_M)])
	_bind("weapon_1", [_key(KEY_1)])
	_bind("weapon_2", [_key(KEY_2)])


func _bind(action: String, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	else:
		InputMap.action_erase_events(action)
	for event in events:
		InputMap.action_add_event(action, event)


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	return event


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	return event


func is_leaping() -> bool:
	return leap_phase != "none"


func is_time_stopped() -> bool:
	return in_main_menu or menu_open or executing or leap_phase == "freeze" or leap_phase == "windup" or _post_leap_freeze > 0.0 or _headshot_freeze > 0.0


func rebuild_avatar() -> void:
	var prev_yaw := _body.rotation.y if (_body and is_instance_valid(_body)) else (menu_preview_yaw if in_main_menu else 0.0)
	if _body and is_instance_valid(_body):
		remove_child(_body)
		_body.queue_free()
		_body = null
	_build_avatar()
	if in_main_menu and _body:
		_body.rotation.y = prev_yaw


func reset_for_run(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	yaw = 0.0
	pitch = 0.0
	health = 100.0
	dead = false
	executing = false
	tags.clear()
	aim_kind = "none"
	aim_enemy = null
	deny_flash = 0.0
	hurt_flash = 0.0
	gel_flash = 0.0
	leap_flash = 0.0
	execute_gauge = 1.0
	adrenaline = 1.0
	focusing = false
	dodging = false
	shootdodge_air = false
	prone = false
	crouching = false
	in_cover = false
	cover_low = false
	cover_peeking = false
	cover_available = false
	cover_normal = Vector3.ZERO
	cover_point = Vector3.ZERO
	cover_facing = 1.0
	cover_at_edge = 0.0
	cover_can_wrap = false
	cover_entering = false
	cover_wrapping = false
	cover_wrap_progress = 0.0
	cover_detach_progress = 0.0
	cover_peek_dir = 0.0
	crouch_blend = 0.0
	_cover_peek_t = 0.0
	_cover_peek_blend = 0.0
	_cover_snap_t = 0.0
	_cover_snap_target = Vector3.ZERO
	_cover_detach_t = 0.0
	_cover_wrap_t = 0.0
	_cover_slide_v = 0.0
	_cover_corner_wrap_cand.clear()
	_cover_visual_normal = Vector3.FORWARD
	_cover_facing_blend = 1.0
	_cover_low_blend = 0.0
	_cover_approach_blend = 1.0
	_cover_approach_start_dist = 0.0
	_cover_approach_stuck_t = 0.0
	_cover_wrap_arc_t = 0.0
	_cover_near_edge = 0.0
	_cover_inside_cd = 0.0
	_face_world_yaw = 0.0
	_body_yaw_world = 0.0
	_torso_yaw_world = 0.0
	_combat_face_t = 0.0
	_carry = 0.0
	_sprint_amt = 0.0
	_lean_fwd = 0.0
	_lean_side = 0.0
	_turn_lean = 0.0
	_pivot_amt = 0.0
	_turn_step_t = 0.0
	_stride_phase = 0.0
	_move_blend = 0.0
	_bob = 0.0
	_prev_planar = Vector2.ZERO
	_land_dip = 0.0
	_land_vel = 0.0
	_air_t = 0.0
	_fall_speed = 0.0
	_peak_fall = 0.0
	_was_on_floor = true
	_coat_pitch = -2.5
	_coat_pitch_v = 0.0
	_coat_roll = 0.0
	_coat_roll_v = 0.0
	_coat_yaw = 0.0
	leap_phase = "none"
	_update_collider_height()
	_leap_phase_t = 0.0
	_prev_phys_pos = spawn_pos
	_curr_phys_pos = spawn_pos
	_body_pose_pos = Vector3.ZERO
	_cam_pivot_h = 1.60
	_cam_dist = CAM_DISTANCE
	_cam_col_dist = CAM_DISTANCE
	_cam_shoulder_x = 0.50 * shoulder_side
	_melee_t = -1.0
	_melee_victim = null
	_cam_lag = Vector3.ZERO
	_cam_lag_ref = spawn_pos
	_cam_lag_init = true
	_cam_peek_off = Vector3.ZERO
	_cam_land_dip = 0.0
	_cam_gait_y = 0.0
	_last_proc_usec = Time.get_ticks_usec()
	_grace = 2.2
	_shot_cd = 0.0
	_post_leap_freeze = 0.0
	_headshot_freeze = 0.0
	_execute_token += 1
	gels = 3
	owned_weapons = ["pistol"]
	equipped_weapon = "pistol"
	upgrades.clear()
	_reset_all_ammo()
	MAX_TAGS = 3
	story_mode = false
	aiming = false
	in_main_menu = false
	menu_open = false
	cutscene_lock = false
	Engine.time_scale = 1.0
	if is_inside_tree():
		get_tree().set_meta("executing", false)
	rebuild_avatar()
	if _body:
		_body.rotation.y = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func configure_story_mission1(spawn_pos: Vector3) -> void:
	_RunConfig.selected_character = "vampire"
	reset_for_run(spawn_pos)
	story_mode = true
	owned_weapons = ["pistol"]
	equipped_weapon = "pistol"
	execute_gauge = 1.0
	adrenaline = 1.0
	yaw = 0.0
	pitch = 0.0
	_update_collider_height()
	rebuild_avatar()
	if _body:
		_body.rotation.y = 0.0
	_play("tag", 0.72, -6.5)


func collect_story_weapon(weapon_id: String, mag: int = -1, reserve: int = -1) -> void:
	if not WeaponCatalog.WEAPONS.has(weapon_id):
		return
	if owned_weapons.has(weapon_id):
		# Already carried: strip the pickup for its ammo.
		var res_max := get_reserve_max(weapon_id)
		if res_max > 0:
			var gain := (maxi(mag, 0) + maxi(reserve, 0)) if mag >= 0 else get_mag_size(weapon_id) * 2
			ammo_reserve[weapon_id] = mini(res_max, get_ammo_reserve(weapon_id) + gain)
	else:
		_swap_out_for(weapon_id)
		owned_weapons.append(weapon_id)
		_init_weapon_ammo(weapon_id, true)
		if mag >= 0:
			ammo_mag[weapon_id] = clampi(mag, 0, get_mag_size(weapon_id))
			ammo_reserve[weapon_id] = clampi(reserve, 0, maxi(get_reserve_max(weapon_id), 0))
	equip_weapon(weapon_id)
	_play("execute", 1.18, -4.0)
	story_weapon_picked.emit(weapon_id)


func weapon_uses_ammo(weapon_id: String = "") -> bool:
	var wid := equipped_weapon if weapon_id.is_empty() else weapon_id
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(wid, {})
	if wspec.is_empty() or bool(wspec.get("melee", false)):
		return false
	return int(wspec.get("mag_size", 0)) > 0


func get_mag_size(weapon_id: String = "") -> int:
	var wid := equipped_weapon if weapon_id.is_empty() else weapon_id
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(wid, {})
	return int(wspec.get("mag_size", 0))


func get_reserve_max(weapon_id: String = "") -> int:
	var wid := equipped_weapon if weapon_id.is_empty() else weapon_id
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(wid, {})
	return int(wspec.get("reserve_max", 0))


func get_ammo_in_mag(weapon_id: String = "") -> int:
	var wid := equipped_weapon if weapon_id.is_empty() else weapon_id
	if not weapon_uses_ammo(wid):
		return 0
	if not ammo_mag.has(wid):
		_init_weapon_ammo(wid, true)
	return int(ammo_mag.get(wid, 0))


func get_ammo_reserve(weapon_id: String = "") -> int:
	var wid := equipped_weapon if weapon_id.is_empty() else weapon_id
	if not weapon_uses_ammo(wid):
		return 0
	if not ammo_reserve.has(wid):
		_init_weapon_ammo(wid, true)
	return int(ammo_reserve.get(wid, 0))


func get_reload_progress() -> float:
	if not reloading or reload_dur <= 0.001:
		return 0.0
	return clampf(1.0 - reload_t / reload_dur, 0.0, 1.0)


func _init_weapon_ammo(weapon_id: String, fill_full: bool = true) -> void:
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(weapon_id, {})
	if wspec.is_empty() or bool(wspec.get("melee", false)):
		return
	var mag_max := int(wspec.get("mag_size", 0))
	var res_max := int(wspec.get("reserve_max", 0))
	if mag_max <= 0:
		return
	if fill_full or not ammo_mag.has(weapon_id):
		ammo_mag[weapon_id] = mag_max
	if fill_full or not ammo_reserve.has(weapon_id):
		ammo_reserve[weapon_id] = res_max


func _reset_all_ammo() -> void:
	ammo_mag.clear()
	ammo_reserve.clear()
	cancel_reload()
	_auto_reload_delay = 0.0
	for wid in WeaponCatalog.WEAPONS.keys():
		_init_weapon_ammo(str(wid), true)


func refill_weapon_ammo(weapon_id: String, mags: int = -1, top_off_mag: bool = false) -> void:
	if not weapon_uses_ammo(weapon_id):
		return
	_init_weapon_ammo(weapon_id, false)
	var mag_max := get_mag_size(weapon_id)
	var res_max := get_reserve_max(weapon_id)
	if mags < 0:
		ammo_mag[weapon_id] = mag_max
		ammo_reserve[weapon_id] = res_max
	else:
		if top_off_mag:
			ammo_mag[weapon_id] = mag_max
		if res_max > 0:
			var cur_res := int(ammo_reserve.get(weapon_id, 0))
			ammo_reserve[weapon_id] = mini(res_max, cur_res + mags * mag_max)
	if weapon_id == equipped_weapon:
		ammo_changed.emit(weapon_id, get_ammo_in_mag(weapon_id), mag_max, get_ammo_reserve(weapon_id))


## True when any owned gun has room in its reserve (ammo drops are left lying otherwise).
func needs_ammo() -> bool:
	for wid in owned_weapons:
		if not weapon_uses_ammo(wid):
			continue
		var res_max := get_reserve_max(wid)
		if res_max > 0 and get_ammo_reserve(wid) < res_max:
			return true
	return false


## Ammo dropped by enemies: a full magazine for the gun in hand, half a magazine for the rest.
func collect_ammo_drop(mags: float = 1.0) -> void:
	for wid in owned_weapons:
		if not weapon_uses_ammo(wid):
			continue
		var res_max := get_reserve_max(wid)
		if res_max <= 0:
			continue
		var share := mags if wid == equipped_weapon else mags * 0.5
		var add := maxi(1, int(ceil(float(get_mag_size(wid)) * share)))
		ammo_reserve[wid] = mini(res_max, get_ammo_reserve(wid) + add)
	_play("reload_start", 1.35, -6.0)
	var w := equipped_weapon
	if weapon_uses_ammo(w):
		ammo_changed.emit(w, get_ammo_in_mag(w), get_mag_size(w), get_ammo_reserve(w))
		if get_ammo_in_mag(w) == 0:
			try_reload()


func refill_all_owned_ammo(mags: int = 1, top_off_mags: bool = false) -> void:
	for wid in owned_weapons:
		refill_weapon_ammo(wid, mags, top_off_mags)


func try_reload() -> bool:
	if dead or executing or reloading:
		return false
	if not weapon_uses_ammo(equipped_weapon):
		return false
	var mag_max := get_mag_size(equipped_weapon)
	var cur_mag := get_ammo_in_mag(equipped_weapon)
	if cur_mag >= mag_max:
		return false
	var cur_res := get_ammo_reserve(equipped_weapon)
	if cur_res == 0:
		return false
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(equipped_weapon, {})
	var dur := float(wspec.get("reload_time", 1.5))
	if has_upgrade("enh_quickdraw"):
		dur *= 0.75
	dur = maxf(dur, 0.35)
	reloading = true
	_reload_weapon = equipped_weapon
	reload_dur = dur
	reload_t = dur
	_auto_reload_delay = 0.0
	_play("reload_start", randf_range(0.96, 1.04), -5.0)
	reload_started.emit(equipped_weapon, dur)
	return true


func cancel_reload() -> void:
	reloading = false
	reload_t = 0.0
	reload_dur = 0.0
	_reload_weapon = ""


func _complete_reload() -> void:
	var wid := _reload_weapon if not _reload_weapon.is_empty() else equipped_weapon
	cancel_reload()
	if not weapon_uses_ammo(wid):
		return
	var mag_max := get_mag_size(wid)
	var cur_mag := get_ammo_in_mag(wid)
	var need := maxi(0, mag_max - cur_mag)
	var cur_res := get_ammo_reserve(wid)
	if cur_res < 0:
		ammo_mag[wid] = mag_max
	elif cur_res > 0 and need > 0:
		var load_n := mini(need, cur_res)
		ammo_mag[wid] = cur_mag + load_n
		ammo_reserve[wid] = cur_res - load_n
	_play("reload_finish", randf_range(0.97, 1.03), -4.5)
	reload_finished.emit(wid)
	ammo_changed.emit(wid, get_ammo_in_mag(wid), mag_max, get_ammo_reserve(wid))


func advance_reload(real_dt: float) -> void:
	if dead or in_main_menu or menu_open:
		return
	if reloading:
		if _reload_weapon != equipped_weapon or executing:
			cancel_reload()
			return
		reload_t = maxf(0.0, reload_t - real_dt)
		if reload_t <= 0.0:
			_complete_reload()
	elif _auto_reload_delay > 0.0:
		_auto_reload_delay = maxf(0.0, _auto_reload_delay - real_dt)
		if _auto_reload_delay <= 0.0 and not executing and weapon_uses_ammo(equipped_weapon):
			if get_ammo_in_mag(equipped_weapon) <= 0:
				try_reload()


func has_upgrade(up_id: String) -> bool:
	return bool(upgrades.get(up_id, false))


func get_gel_magnet_range() -> float:
	return 10.5 if has_upgrade("dash_magnet") else 5.2


func collect_gel(amount: int) -> void:
	if amount <= 0:
		return
	gels += amount
	gel_flash = 1.0
	_play("tag", 1.28, -5.0)
	if has_upgrade("enh_vampiric"):
		health = minf(100.0, health + 12.0)
		adrenaline = minf(1.0, adrenaline + 0.20)
	gel_changed.emit(gels, amount)


func gun_slots_full_for(weapon_id: String) -> bool:
	return not owned_weapons.has(weapon_id) and owned_weapons.size() >= MAX_GUNS


## Two gun slots: taking a third gun drops the one in hand (with its ammo) at Nocturne's feet.
func _swap_out_for(weapon_id: String) -> void:
	if not gun_slots_full_for(weapon_id):
		return
	var old := equipped_weapon if owned_weapons.has(equipped_weapon) else owned_weapons[owned_weapons.size() - 1]
	var mag := int(ammo_mag.get(old, 0))
	var res := int(ammo_reserve.get(old, 0))
	owned_weapons.erase(old)
	ammo_mag.erase(old)
	ammo_reserve.erase(old)
	if is_inside_tree():
		var spec: Dictionary = WeaponCatalog.WEAPONS.get(old, {})
		var drop := global_position + _planar_forward() * 0.6
		drop.y = global_position.y - 0.05
		var wp := _WeaponPickupScript.spawn(self, drop, old, str(spec.get("short_name", old.to_upper())))
		if wp:
			wp.call("mark_dropped", mag, res)


func buy_or_equip_weapon(weapon_id: String) -> String:
	if not WeaponCatalog.WEAPONS.has(weapon_id):
		return "invalid"
	if owned_weapons.has(weapon_id):
		equip_weapon(weapon_id)
		return "equipped"
	var cost := int(WeaponCatalog.WEAPONS[weapon_id].get("cost", 0))
	if gels < cost:
		deny_flash = 1.0
		_play("deny", 0.9, -7.0)
		return "insufficient"
	gels -= cost
	_swap_out_for(weapon_id)
	owned_weapons.append(weapon_id)
	_init_weapon_ammo(weapon_id, true)
	equip_weapon(weapon_id)
	_play("execute", 1.15, -4.0)
	gel_changed.emit(gels, -cost)
	upgrade_purchased.emit(weapon_id)
	return "bought"


func equip_weapon(weapon_id: String) -> bool:
	if not owned_weapons.has(weapon_id) or not WeaponCatalog.WEAPONS.has(weapon_id):
		return false
	if weapon_id != equipped_weapon and reloading:
		cancel_reload()
	_auto_reload_delay = 0.0
	equipped_weapon = weapon_id
	_init_weapon_ammo(weapon_id, false)
	if _body:
		if _gun and is_instance_valid(_gun):
			_gun.free()
		_gun = PropUtil.build_weapon(_body, weapon_id)
		_gun.position = GUN_HOLD_POS
		_muzzle = _gun.get_node("Muzzle") as Marker3D
		_measure_gun_butt()
	_play("tag", 0.85, -8.0)
	weapon_changed.emit(weapon_id)
	if weapon_uses_ammo(weapon_id):
		ammo_changed.emit(weapon_id, get_ammo_in_mag(weapon_id), get_mag_size(weapon_id), get_ammo_reserve(weapon_id))
	return true


func buy_upgrade(up_id: String, cost: int) -> String:
	if has_upgrade(up_id):
		return "already_owned"
	if gels < cost:
		deny_flash = 1.0
		_play("deny", 0.9, -7.0)
		return "insufficient"
	gels -= cost
	upgrades[up_id] = true
	if up_id == "mark_slot4":
		MAX_TAGS = 4
	# Installing a weapon upgrade also tops off that weapon's mag and reserve.
	for wid in WeaponCatalog.WEAPON_ORDER:
		var ups: Array = (WeaponCatalog.WEAPONS[wid] as Dictionary).get("upgrades", [])
		for u in ups:
			if str((u as Dictionary).get("id", "")) == up_id:
				refill_weapon_ammo(wid, -1, true)
	_play("execute", 1.22, -4.0)
	gel_changed.emit(gels, -cost)
	upgrade_purchased.emit(up_id)
	return "bought"


func cycle_weapon(dir: int) -> void:
	if owned_weapons.size() <= 1:
		return
	var idx := owned_weapons.find(equipped_weapon)
	if idx < 0:
		idx = 0
	idx = (idx + dir + owned_weapons.size()) % owned_weapons.size()
	equip_weapon(owned_weapons[idx])


func _unhandled_input(event: InputEvent) -> void:
	if in_main_menu:
		return
	if event.is_action_pressed("toggle_menu"):
		return
	if menu_open:
		return
	if cutscene_lock and not event.is_action_pressed("ui_cancel"):
		return
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not dead:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if dead:
		if event.is_action_pressed("restart"):
			_RunConfig.skip_menu_on_reload = true
			Engine.time_scale = 1.0
			get_tree().set_meta("executing", false)
			get_tree().reload_current_scene()
		elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_M:
			_RunConfig.skip_menu_on_reload = false
			Engine.time_scale = 1.0
			get_tree().set_meta("executing", false)
			get_tree().reload_current_scene()
		return
	var arena := get_tree().get_first_node_in_group("match")
	if arena and (bool(arena.get("tutorial_complete")) or bool(arena.get("run_victory")) or bool(arena.get("story_complete"))):
		if event is InputEventKey and event.pressed and not event.echo:
			var kc := (event as InputEventKey).keycode
			if kc == KEY_M and arena.has_method("return_to_main_menu"):
				arena.call("return_to_main_menu")
				return
			elif kc == KEY_R:
				_RunConfig.skip_menu_on_reload = true
				Engine.time_scale = 1.0
				get_tree().set_meta("executing", false)
				get_tree().reload_current_scene()
				return
		if bool(arena.get("run_victory")) or bool(arena.get("story_complete")):
			return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_weapon(-1)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_weapon(1)
			return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not dead:
		apply_mouse_look(event.relative.x, event.relative.y)
	if event.is_action_pressed("tag") and not event.is_echo():
		_try_tag()
	if event.is_action_pressed("cover") and not event.is_echo():
		if in_cover:
			if cover_can_wrap and absf(cover_at_edge) > 0.5 and not _cover_corner_wrap_cand.is_empty():
				_execute_corner_wrap(_cover_corner_wrap_cand)
			else:
				exit_cover()
		elif not dead and not is_leaping():
			try_enter_cover()
	if event.is_action_pressed("crouch") and not event.is_echo():
		if not dead and not is_leaping():
			if in_cover:
				exit_cover()
				crouching = true
				_update_collider_height()
			else:
				toggle_crouch()
	if event.is_action_pressed("swap_shoulder") and not event.is_echo():
		shoulder_side = -shoulder_side
	if event.is_action_pressed("execute") and not event.is_echo():
		_try_execute()
	if event.is_action_pressed("takedown"):
		if arena and bool(arena.get("story_near_ledger")) and arena.has_method("begin_ledger_heist"):
			arena.call("begin_ledger_heist")
		elif near_swap_pickup != null and is_instance_valid(near_swap_pickup) and _takedown_target() == null:
			var swap_pk := near_swap_pickup
			near_swap_pickup = null
			swap_pk.call("_collect", self)
		else:
			try_takedown()
	if event.is_action_pressed("reload") and not event.is_echo():
		try_reload()
	if event.is_action_pressed("shoot"):
		_shoot()
	if event.is_action_pressed("dodge") and not event.is_echo():
		if prone:
			stand_up()
			_stood_up_frame = Engine.get_physics_frames()
		else:
			begin_shootdodge(Vector3.ZERO)
	for i in range(1, MAX_GUNS + 1):
		if event.is_action_pressed("weapon_%d" % i):
			# Two gun slots: 1 and 2 pick the first and second gun carried.
			var w_id: String = owned_weapons[i - 1] if i - 1 < owned_weapons.size() else ""
			if not w_id.is_empty():
				if w_id != equipped_weapon:
					equip_weapon(w_id)
			else:
				# Number keys never spend gels; purchases happen in the Armory.
				deny_flash = 1.0
				_play("deny", 0.9, -9.0)
				weapon_locked.emit(w_id)


func _physics_process(delta: float) -> void:
	if in_main_menu or menu_open:
		_prev_phys_pos = global_position
		_curr_phys_pos = global_position
		return
	_prev_phys_pos = global_position
	if not dead:
		if cutscene_lock:
			velocity = Vector3(0.0, velocity.y - 20.0 * delta if not is_on_floor() else 0.0, 0.0)
			move_and_slide()
			rotation.y = yaw
		elif _melee_t >= 0.0:
			_melee_motion(delta)
		else:
			_move(delta)
	_curr_phys_pos = global_position
	_grace = maxf(0.0, _grace - delta)
	if not in_cover and not dead and not is_leaping() and not prone:
		cover_available = not find_cover_candidate().is_empty()
	else:
		cover_available = false
	_update_aim()


func _process(delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real := clampf(float(now_usec - _last_proc_usec) * 0.000001, 0.0001, 0.05) if _last_proc_usec > 0 else clampf(delta / maxf(Engine.time_scale, 0.001), 0.0001, 0.05)
	_last_proc_usec = now_usec
	_post_leap_freeze = maxf(0.0, _post_leap_freeze - real)
	_headshot_freeze = maxf(0.0, _headshot_freeze - real)
	if _melee_t >= 0.0:
		_tick_melee(real)
	gel_flash = move_toward(gel_flash, 0.0, real * 2.4)
	leap_flash = move_toward(leap_flash, 0.0, real * 2.0)
	var want_aim := not dead and not in_main_menu and not menu_open and not reloading and _melee_t < 0.0 and not cutscene_lock and Input.is_action_pressed("aim") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	aiming = want_aim
	if (aiming or executing) and in_cover:
		_cover_peek_t = maxf(_cover_peek_t, 0.10)
	_cover_peek_t = maxf(0.0, _cover_peek_t - real)
	var was_peeking := cover_peeking
	cover_peeking = in_cover and _cover_peek_t > 0.0
	if in_cover and not cover_low:
		if absf(cover_at_edge) > 0.5:
			cover_peek_dir = signf(cover_at_edge)
		elif absf(_cover_near_edge) > 0.5:
			cover_peek_dir = signf(_cover_near_edge)
		else:
			cover_peek_dir = 0.0
	else:
		cover_peek_dir = 0.0
	var peek_target := 1.0 if cover_peeking else 0.0
	var peek_rate := 14.5 if cover_peeking else 9.5
	_cover_peek_blend = lerpf(_cover_peek_blend, peek_target, 1.0 - exp(-peek_rate * real))
	if not in_cover:
		_cover_peek_blend = 0.0
	var want_crouch := 1.0 if (crouching and not in_cover and not prone and not is_leaping()) else 0.0
	# A real crouch has weight: the body sinks a touch slower than it springs back up.
	var crouch_rate := 7.0 if want_crouch > crouch_blend else 9.0
	crouch_blend = lerpf(crouch_blend, want_crouch, 1.0 - exp(-crouch_rate * real))
	if cover_peeking != was_peeking:
		_update_collider_height()
	if in_main_menu:
		_was_in_menu = true
		Engine.time_scale = 1.0
		focusing = false
		aiming = false
		_apply_view(real)
		var menu_fov := 58.0
		if menu_cam_stage == "intro":
			menu_fov = lerpf(46.0, 52.0, clampf(menu_cam_t / 4.2, 0.0, 1.0))
		elif menu_cam_stage == "press_any":
			menu_fov = 52.0
		elif menu_cam_stage == "to_menu":
			menu_fov = lerpf(52.0, 58.0, clampf(menu_cam_t / 0.60, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, menu_fov, 1.0 - exp(-8.0 * real))
		_animate_avatar(real)
		if _body:
			_body.rotation.y = lerp_angle(_body.rotation.y, menu_preview_yaw, 1.0 - exp(-10.0 * real))
		return
	if _was_in_menu:
		_was_in_menu = false
		if _body:
			_body.rotation.y = 0.0
	if menu_open:
		Engine.time_scale = 0.05
		return
	_shot_cd = maxf(0.0, _shot_cd - (real if (is_leaping() or focusing) else delta))
	advance_reload(real)
	if not dead:
		advance_leap_phase(real)
	_update_focus(real)
	AudioFx.update_temporal_audio(Engine.time_scale, real)
	track_execute_target(real)
	_apply_view(real)
	if not dead and (is_leaping() or focusing):
		_update_aim()
	_update_facing(real)
	_kick = move_toward(_kick, 0.0, real * 7.5)
	_shake = move_toward(_shake, 0.0, real * 0.55)
	hurt_flash = move_toward(hurt_flash, 0.0, real * 1.8)
	deny_flash = move_toward(deny_flash, 0.0, real * 2.2)
	var target_fov := base_fov
	if executing:
		target_fov = clampf(base_fov - 22.0, 42.0, 62.0)
	elif aiming:
		target_fov = clampf(base_fov - 20.0, 44.0, 64.0)
	elif leap_phase == "freeze":
		target_fov = clampf(base_fov - 7.0, 54.0, 82.0)
	elif leap_phase == "windup":
		target_fov = clampf(base_fov - 4.0, 56.0, 85.0)
	elif shootdodge_air:
		target_fov = clampf(base_fov + 8.0, 68.0, 98.0)
	elif focusing:
		target_fov = clampf(base_fov - 6.0, 54.0, 82.0)
	elif _sprint_amt > 0.05:
		target_fov = base_fov + 5.0 * _sprint_amt
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-8.5 * real))
	_animate_avatar(real)
	_aim_weapon()
	_refresh_mark_colors()

	# Automatic fire when holding shoot with an auto weapon
	if not dead and not executing and Input.is_action_pressed("shoot") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var wspec: Dictionary = WeaponCatalog.WEAPONS.get(equipped_weapon, WeaponCatalog.WEAPONS["pistol"])
		var is_auto := bool(wspec.get("auto", false)) or (equipped_weapon == "rifle" and has_upgrade("rifle_bolt"))
		if is_auto and _shot_cd <= 0.0:
			_shoot()

	if not executing and not dead and is_on_floor() and not prone and not is_leaping():
		var speed := _planar_speed_real()
		if speed > 0.22:
			# Foot-planted stride cadence matched to actual horizontal ground displacement.
			var stride_len := 1.40
			if in_cover and not cover_entering:
				stride_len = lerpf(0.84, 1.14, clampf(speed / COVER_SPRINT_SPEED, 0.0, 1.0))
			elif crouching:
				stride_len = lerpf(0.92, 1.12, clampf(speed / CROUCH_SPEED, 0.0, 1.0))
			else:
				stride_len = lerpf(1.34, 2.24, clampf((speed - 2.0) / maxf(SPRINT_SPEED - 2.0, 0.1), 0.0, 1.0))
			_stride_phase = fposmod(_stride_phase + (speed * real / maxf(stride_len, 0.5)) * TAU, TAU)
			_move_blend = lerpf(_move_blend, clampf(speed / 1.35, 0.0, 1.0), 1.0 - exp(-14.0 * real))
			_bob = _stride_phase / 2.2
		else:
			_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-10.5 * real))
			# Settle phase gently to nearest neutral stance (0 or PI) instead of spinning backward.
			var nearest_rest := 0.0 if (_stride_phase < PI * 0.5 or _stride_phase >= PI * 1.5) else PI
			var d_ph := wrapf(nearest_rest - _stride_phase, -PI, PI)
			_stride_phase = fposmod(_stride_phase + d_ph * (1.0 - exp(-6.0 * real)), TAU)
			_bob = _stride_phase / 2.2
	else:
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-10.0 * real))


func _update_focus(real_delta: float) -> void:
	update_bullet_time(Input.is_action_pressed("focus"), real_delta)


func hurt(amount: float, from_world: Vector3 = Vector3.ZERO) -> void:
	var arena := get_tree().get_first_node_in_group("match") if is_inside_tree() else null
	if dead or in_main_menu or menu_open or _grace > 0.0 or dodging or (arena != null and (bool(arena.get("run_victory")) or bool(arena.get("story_complete")))):
		return
	var mult := 1.0
	if has_upgrade("pain_armor"):
		mult *= 0.75
	if has_upgrade("enh_armor"):
		mult *= 0.80
	var final_dmg := amount * mult
	health = maxf(0.0, health - final_dmg)
	note_hurt()
	hurt_flash = 1.0
	damage_taken.emit(from_world, final_dmg)
	_shake = maxf(_shake, 0.035 if has_upgrade("enh_armor") else 0.055)
	_play("hurt", randf_range(0.94, 1.05), -6.0)
	if health <= 0.0:
		_die()


func _die() -> void:
	if dead:
		return
	dead = true
	_execute_token += 1
	executing = false
	leap_phase = "none"
	_leap_phase_t = 0.0
	shootdodge_air = false
	dodging = false
	Engine.time_scale = 1.0
	if is_inside_tree():
		get_tree().set_meta("executing", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var arena := get_tree().get_first_node_in_group("match")
	if arena and arena.has_method("on_player_down"):
		arena.on_player_down()


func locomotion_delta(delta: float) -> float:
	if focusing or shootdodge_air:
		return delta / maxf(Engine.time_scale, 0.001)
	return delta


func apply_player_settings(cfg: Dictionary = {}) -> void:
	var s := _SaveManager.get_settings() if cfg.is_empty() else cfg
	mouse_sens_mult = clampf(float(s.get("mouse_sens", 1.0)), 0.35, 2.2)
	invert_y = bool(s.get("invert_y", false))
	base_fov = clampf(float(s.get("base_fov", 70.0)), 60.0, 90.0)
	AudioFx.ensure_bus_effects()
	AudioFx.apply_master_volume(float(s.get("master_volume", 0.85)))


func apply_mouse_look(rel_x: float, rel_y: float = 0.0) -> void:
	if executing:
		return
	var sens_mult := (0.68 if aiming else 1.0) * mouse_sens_mult
	var y_sign := -1.0 if invert_y else 1.0
	yaw -= rel_x * MOUSE_SENS * sens_mult
	pitch -= rel_y * MOUSE_SENS * sens_mult * y_sign
	pitch = clampf(pitch, deg_to_rad(-48.0), deg_to_rad(56.0))


func track_execute_target(real_dt: float) -> void:
	if not executing or not is_instance_valid(_execute_target):
		return
	var dt := clampf(real_dt, 0.0001, 0.05)
	var target_pos: Vector3 = _execute_target.head_position() if _execute_target.has_method("head_position") else (_execute_target.global_position + Vector3(0.0, 1.56, 0.0))
	var eye := _visual_world_pos() + Vector3(0.0, _cam_pivot_h, 0.0)
	var dir := target_pos - eye
	var flat_len := Vector2(dir.x, dir.z).length()
	var target_yaw := atan2(-dir.x, -dir.z)
	# Compensate for the over-the-shoulder camera offset so the crosshair locks dead-center onto the victim.
	var parallax := clampf(atan2(_cam_shoulder_x, maxf(flat_len, 1.4)), deg_to_rad(-14.0), deg_to_rad(14.0))
	target_yaw += parallax
	var target_pitch := clampf(atan2(dir.y, maxf(flat_len, 0.0001)), deg_to_rad(-44.0), deg_to_rad(50.0))
	var whip := 1.0 - exp(-22.0 * dt)
	yaw = lerp_angle(yaw, target_yaw, whip)
	pitch = lerpf(pitch, target_pitch, whip)


func update_bullet_time(held: bool, real_dt: float) -> void:
	if dead:
		focusing = false
		Engine.time_scale = 1.0
		return
	if executing:
		focusing = false
		Engine.time_scale = EXECUTE_TIME_SCALE
		return
	if leap_phase == "freeze":
		if _leap_phase_t >= LEAP_RAMP_IN_DUR:
			Engine.time_scale = FREEZE_TIME_SCALE
		return
	if leap_phase == "windup":
		Engine.time_scale = FREEZE_TIME_SCALE
		return
	if shootdodge_air or leap_phase == "dive":
		if _leap_phase_t >= LEAP_LAUNCH_RAMP_DUR:
			Engine.time_scale = BT_SCALE
		return
	var drain := ADRENALINE_DRAIN * (0.65 if has_upgrade("bt_efficiency") else 1.0)
	var regen := 0.12 * (2.0 if has_upgrade("bt_regen") else 1.0)
	if held and adrenaline > 0.0:
		focusing = true
		adrenaline = maxf(0.0, adrenaline - drain * real_dt)
		if adrenaline <= 0.0:
			focusing = false
			Engine.time_scale = 1.0
		else:
			Engine.time_scale = BT_SCALE
	else:
		focusing = false
		Engine.time_scale = 1.0
		if not held:
			adrenaline = minf(1.0, adrenaline + regen * real_dt)


func reward_shot(lethal: bool, headshot: bool) -> void:
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(equipped_weapon, WeaponCatalog.WEAPONS["pistol"])
	var g_mult := float(wspec.get("gauge_mult", 1.0))
	if has_upgrade("enh_headhunter"):
		g_mult *= 1.2
	if lethal:
		execute_gauge = minf(1.0, execute_gauge + GAUGE_PER_KILL * g_mult)
		adrenaline = minf(1.0, adrenaline + maxf(ADRENALINE_HEAD, ADRENALINE_KILL))
		if shootdodge_air and has_upgrade("leap_reflex"):
			health = minf(100.0, health + 15.0)
		if health < 35.0 and has_upgrade("pain_secondwind"):
			health = minf(100.0, health + 30.0)
		if equipped_weapon == "magnum" and has_upgrade("magnum_explosive"):
			health = minf(100.0, health + 10.0)
			adrenaline = minf(1.0, adrenaline + 0.15)
		if headshot and focusing and has_upgrade("bt_overclock"):
			_headshot_freeze = 1.0
	elif headshot:
		adrenaline = minf(1.0, adrenaline + ADRENALINE_HEAD)
	else:
		var b_gain := ADRENALINE_BODY * (1.35 if has_upgrade("pistol_hp") and equipped_weapon == "pistol" else 1.0)
		adrenaline = minf(1.0, adrenaline + b_gain)


func note_hurt() -> void:
	adrenaline = minf(1.0, adrenaline + ADRENALINE_HURT)


func step_locomotion(input_dir: Vector2, _delta: float) -> Vector3:
	if dead or prone:
		velocity.x = 0.0
		velocity.z = 0.0
		return Vector3.ZERO
	var wish := _planar_right() * input_dir.x + _planar_forward() * (-input_dir.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	if crouching and Input.is_action_pressed("sprint") and input_dir.length() > 0.2:
		crouching = false
		_update_collider_height()
	var backward := clampf(input_dir.y, 0.0, 1.0)
	var speed := WALK_SPEED
	if crouching:
		speed = CROUCH_SPEED
	elif Input.is_action_pressed("sprint") and not aiming and backward < 0.5:
		# Sprinting is a forward commitment: no full-speed backpedal.
		speed = SPRINT_SPEED
	if has_upgrade("dash_speed") and not crouching:
		speed *= 1.2
	if aiming:
		speed *= 0.72
	speed *= lerpf(1.0, 0.78, backward)
	# move_and_slide integrates velocity with the already-scaled physics delta.
	if focusing:
		speed /= maxf(Engine.time_scale, 0.001)
	return Vector3(wish.x * speed, 0.0, wish.z * speed)


func target_height() -> float:
	if prone:
		return 0.42
	if in_cover and not cover_peeking:
		# Ducked: low cover hides almost everything, a tall wall still covers a crouch.
		return 0.62 if cover_low else 0.86
	if crouching:
		return 0.82
	return 1.28


func _has_stand_clearance() -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 0.95, 0.0),
		global_position + Vector3(0.0, STAND_COLLIDER_H + 0.04, 0.0)
	)
	q.collision_mask = WORLD_LAYER
	q.exclude = [self]
	return space.intersect_ray(q).is_empty()


func toggle_crouch() -> void:
	if prone:
		stand_up()
		crouching = true
	elif crouching:
		if _has_stand_clearance():
			crouching = false
	else:
		crouching = true
	_update_collider_height()


func _update_collider_height() -> void:
	if _collider == null or not (_collider.shape is CapsuleShape3D):
		return
	var low_pose := prone or crouching or (in_cover and not cover_peeking)
	var cap := _collider.shape as CapsuleShape3D
	cap.height = CROUCH_COLLIDER_H if low_pose else STAND_COLLIDER_H
	_collider.position.y = cap.height * 0.5


func _probe_cover_low(space: PhysicsDirectSpaceState3D, hit_pos: Vector3, flat_n: Vector3) -> bool:
	for h: float in [1.42, 1.62]:
		var h_from := Vector3(hit_pos.x, global_position.y + h, hit_pos.z) + flat_n * 0.36
		var h_to := Vector3(hit_pos.x, global_position.y + h, hit_pos.z) - flat_n * 0.32
		var hq := PhysicsRayQueryParameters3D.create(h_from, h_to)
		hq.collision_mask = WORLD_LAYER
		hq.exclude = [self]
		if not space.intersect_ray(hq).is_empty():
			return false
	return true


## Height of the cover's top edge above the feet, sampled just inside the face that was hit.
func _measure_cover_top(space: PhysicsDirectSpaceState3D, hit_pos: Vector3, flat_n: Vector3) -> float:
	var best := -1.0
	var tangent := Vector3.UP.cross(flat_n).normalized()
	for side: float in [0.0, -0.22, 0.22]:
		var top_from := Vector3(hit_pos.x, global_position.y + 1.7, hit_pos.z) - flat_n * 0.08 + tangent * side
		var q := PhysicsRayQueryParameters3D.create(top_from, top_from + Vector3.DOWN * 1.5)
		q.collision_mask = WORLD_LAYER
		q.exclude = [self]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.6:
			best = maxf(best, (hit.position as Vector3).y - global_position.y)
	return best if best > 0.0 else 1.4


## Rearmost point of the held gun (its stock's butt pad), in gun-local +Z.
func _measure_gun_butt() -> void:
	_gun_butt_z = 0.0
	if _gun == null or not (equipped_weapon in ["smg", "shotgun", "rifle", "coilgun"]):
		return
	var stack: Array = [[_gun, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var ab: AABB = xf * (n as MeshInstance3D).get_aabb()
			_gun_butt_z = maxf(_gun_butt_z, ab.end.z)
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	_gun_butt_z = clampf(_gun_butt_z, 0.0, 0.40)


func _resolve_cover_standoff(space: PhysicsDirectSpaceState3D, hit_pos: Vector3, flat_n: Vector3) -> Vector3:
	var snap_pos := Vector3(hit_pos.x, global_position.y, hit_pos.z) + flat_n * COVER_STANDOFF
	var tangent := Vector3.UP.cross(flat_n).normalized()
	var probe_base := Vector3(snap_pos.x, global_position.y + 0.72, snap_pos.z)
	for s: float in [-1.0, 1.0]:
		var side_q := PhysicsRayQueryParameters3D.create(probe_base, probe_base + tangent * (s * 0.38))
		side_q.collision_mask = WORLD_LAYER
		side_q.exclude = [self]
		var sh := space.intersect_ray(side_q)
		if not sh.is_empty():
			var d := probe_base.distance_to(sh.position)
			if d < 0.36:
				snap_pos -= tangent * (s * (0.36 - d))
	return snap_pos


func find_cover_candidate() -> Dictionary:
	if not is_inside_tree() or get_world_3d() == null:
		return {}
	var space := get_world_3d().direct_space_state
	var fwd := _planar_forward()
	var right := _planar_right()
	var move_in := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish_dir := right * move_in.x + fwd * (-move_in.y)
	var has_wish := wish_dir.length_squared() > 0.04
	if has_wish:
		wish_dir = wish_dir.normalized()

	var angles: Array[float] = [0.0, 18.0, -18.0, 38.0, -38.0, 62.0, -62.0, 90.0, -90.0, 122.0, -122.0, 152.0, -152.0, 180.0]
	var dirs: Array[Vector3] = []
	if has_wish:
		dirs.append(wish_dir)
	for ang_deg in angles:
		var rad := deg_to_rad(ang_deg)
		dirs.append((fwd * cos(rad) + right * sin(rad)).normalized())

	var best_score := 999.0
	var best := {}
	for dir in dirs:
		var hit := {}
		var ray_from := global_position + Vector3(0.0, 0.72, 0.0)
		for probe_h: float in [0.72, 0.56, 0.94]:
			ray_from = global_position + Vector3(0.0, probe_h, 0.0)
			var q := PhysicsRayQueryParameters3D.create(ray_from, ray_from + dir * COVER_SNAP_RANGE)
			q.collision_mask = WORLD_LAYER
			q.exclude = [self]
			var cand_hit := space.intersect_ray(q)
			if not cand_hit.is_empty() and absf((cand_hit.normal as Vector3).y) < 0.38:
				hit = cand_hit
				break
		if hit.is_empty():
			continue
		var norm: Vector3 = hit.normal
		var flat_n := Vector3(norm.x, 0.0, norm.z).normalized()
		if flat_n.length_squared() < 0.01:
			continue
		# Reject surfaces facing away from the approach ray.
		var face_dot := (-flat_n).dot(dir)
		if face_dot < 0.15:
			continue
		var dist := Vector2((hit.position as Vector3).x - global_position.x, (hit.position as Vector3).z - global_position.z).length()
		var align_bonus := dir.dot(wish_dir) * 1.05 if has_wish else dir.dot(fwd) * 0.62
		var face_bonus := clampf(face_dot, 0.0, 1.0) * 0.32
		# Mild bonus if cover surface has continuous shoulder width (prefers real barriers over tiny poles).
		var tangent := Vector3.UP.cross(flat_n).normalized()
		var w_bonus := 0.0
		for side: float in [-1.0, 1.0]:
			var wp := Vector3((hit.position as Vector3).x, global_position.y + 0.68, (hit.position as Vector3).z) + flat_n * 0.25 + tangent * (side * 0.22)
			var wq := PhysicsRayQueryParameters3D.create(wp, wp - flat_n * 0.55)
			wq.collision_mask = WORLD_LAYER
			wq.exclude = [self]
			if not space.intersect_ray(wq).is_empty():
				w_bonus += 0.12
		var score := dist - align_bonus - face_bonus - w_bonus
		if score < best_score:
			best_score = score
			var snap_pos := _resolve_cover_standoff(space, hit.position, flat_n)
			best = {
				"point": hit.position,
				"normal": flat_n,
				"snap_pos": snap_pos,
				"low": _probe_cover_low(space, hit.position, flat_n),
				"top": _measure_cover_top(space, hit.position, flat_n),
				"dist": dist,
			}
	return best


func try_enter_cover() -> bool:
	var cand := find_cover_candidate()
	if cand.is_empty():
		deny_flash = 0.45
		_play("deny", 1.15, -12.0)
		return false
	if prone:
		prone = false
	in_cover = true
	cover_normal = cand["normal"]
	_cover_visual_normal = cover_normal
	cover_point = cand["point"]
	cover_low = bool(cand["low"])
	cover_top_h = float(cand.get("top", 1.1))
	_cover_low_blend = 1.0 if cover_low else 0.0
	_crouch_before_cover = crouching
	crouching = cover_low
	cover_peeking = false
	cover_wrapping = false
	cover_wrap_progress = 0.0
	cover_detach_progress = 0.0
	cover_peek_dir = 0.0
	_cover_peek_t = 0.0
	_cover_peek_blend = 0.0
	_cover_detach_t = 0.0
	_cover_wrap_t = 0.0
	_cover_wrap_arc_t = 0.0
	_cover_slide_v = 0.0
	_cover_inside_cd = 0.0
	_cover_snap_target = cand["snap_pos"]
	var snap_dist := Vector2(_cover_snap_target.x - global_position.x, _cover_snap_target.z - global_position.z).length()
	cover_entering = snap_dist > 0.12
	_cover_approach_start_dist = maxf(snap_dist, 0.01)
	_cover_approach_blend = 0.0 if cover_entering else 1.0
	_cover_approach_stuck_t = 0.0
	_cover_snap_t = clampf(snap_dist / COVER_SNAP_SPEED + 0.14, 0.08, 0.55) if cover_entering else 0.0
	cover_at_edge = 0.0
	_cover_near_edge = 0.0
	cover_can_wrap = false
	_cover_corner_wrap_cand.clear()
	var tangent := Vector3.UP.cross(cover_normal).normalized()
	var move_in := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := _planar_right() * move_in.x + _planar_forward() * (-move_in.y)
	if wish.length_squared() > 0.04 and absf(wish.dot(tangent)) > 0.15:
		cover_facing = signf(wish.dot(tangent))
	else:
		cover_facing = 1.0 if _planar_right().dot(tangent) >= 0.0 else -1.0
	_cover_facing_blend = cover_facing
	_land_dip = maxf(_land_dip, 0.035)
	_update_collider_height()
	_refresh_cover_edge()
	_play("tag", 0.62, -9.0)
	return true


func exit_cover() -> void:
	if not in_cover:
		return
	if _body:
		_body_yaw_world = yaw + _body.rotation.y
		_face_world_yaw = _body_yaw_world
	in_cover = false
	cover_low = false
	cover_peeking = false
	cover_entering = false
	cover_wrapping = false
	cover_wrap_progress = 0.0
	cover_detach_progress = 0.0
	cover_peek_dir = 0.0
	_cover_peek_t = 0.0
	_cover_peek_blend = 0.0
	_cover_snap_t = 0.0
	_cover_approach_blend = 1.0
	_cover_approach_stuck_t = 0.0
	_cover_detach_t = 0.0
	_cover_wrap_t = 0.0
	_cover_wrap_arc_t = 0.0
	_cover_slide_v = 0.0
	cover_at_edge = 0.0
	_cover_near_edge = 0.0
	cover_can_wrap = false
	_cover_corner_wrap_cand.clear()
	# Low cover forced a crouch; leaving it restores whatever stance came before.
	crouching = _crouch_before_cover if (_crouch_before_cover or _has_stand_clearance()) else true
	_update_collider_height()


func _find_corner_wrap_candidate(edge_dir: float) -> Dictionary:
	if absf(edge_dir) < 0.5 or not is_inside_tree() or get_world_3d() == null:
		return {}
	var space := get_world_3d().direct_space_state
	var tangent := Vector3.UP.cross(cover_normal).normalized()
	var s := signf(edge_dir)
	var base := Vector3(global_position.x, global_position.y + 0.70, global_position.z)
	# Probe slightly past the open corner lip, then sweep behind the front cover plane.
	var corner_clear := base + tangent * (s * 0.56)
	var clear_q := PhysicsRayQueryParameters3D.create(base, corner_clear)
	clear_q.collision_mask = WORLD_LAYER
	clear_q.exclude = [self]
	if not space.intersect_ray(clear_q).is_empty():
		return {}
	for depth: float in [0.68, 0.94]:
		var wrap_from := corner_clear - cover_normal * depth
		var side_q := PhysicsRayQueryParameters3D.create(corner_clear, wrap_from)
		side_q.collision_mask = WORLD_LAYER
		side_q.exclude = [self]
		if not space.intersect_ray(side_q).is_empty():
			continue
		# Cast inward toward the obstacle's side/angled face.
		var cast_dirs: Array[Vector3] = [
			-tangent * s,
			(-tangent * s + cover_normal * 0.38).normalized(),
		]
		for cdir in cast_dirs:
			var hit_q := PhysicsRayQueryParameters3D.create(wrap_from, wrap_from + cdir * 1.25)
			hit_q.collision_mask = WORLD_LAYER
			hit_q.exclude = [self]
			var hit := space.intersect_ray(hit_q)
			if hit.is_empty():
				continue
			var hn: Vector3 = hit.normal
			if absf(hn.y) >= 0.38:
				continue
			var flat_n := Vector3(hn.x, 0.0, hn.z).normalized()
			if flat_n.length_squared() < 0.01 or flat_n.dot(cover_normal) > 0.65:
				continue
			var snap_pos := _resolve_cover_standoff(space, hit.position, flat_n)
			return {
				"point": hit.position,
				"normal": flat_n,
				"snap_pos": snap_pos,
				"low": _probe_cover_low(space, hit.position, flat_n),
				"dir": s,
			}
	return {}


func _execute_corner_wrap(cand: Dictionary) -> void:
	if cand.is_empty():
		return
	var new_n: Vector3 = cand["normal"]
	var old_n := cover_normal
	var old_vis_n := _cover_visual_normal if _cover_visual_normal.length_squared() > 0.01 else old_n
	var edge_s := float(cand.get("dir", cover_facing))
	var old_tan := Vector3.UP.cross(old_n).normalized()
	cover_normal = new_n
	_cover_visual_normal = old_vis_n
	cover_point = cand["point"]
	cover_low = bool(cand["low"])
	cover_top_h = float(cand.get("top", cover_top_h))
	crouching = cover_low
	_cover_snap_target = cand["snap_pos"]
	_cover_snap_t = 0.0
	cover_entering = false
	_cover_approach_blend = 1.0
	# Build a smooth rounded quadratic Bezier arc clearing the obstacle corner vertex cleanly.
	_cover_wrap_p0 = global_position
	_cover_wrap_p2 = _cover_snap_target
	var mid := (_cover_wrap_p0 + _cover_wrap_p2) * 0.5
	var out_bis := old_n + new_n
	if out_bis.length_squared() > 0.01:
		out_bis = out_bis.normalized()
	else:
		out_bis = old_tan * signf(edge_s)
	var chord := Vector2(_cover_wrap_p2.x - _cover_wrap_p0.x, _cover_wrap_p2.z - _cover_wrap_p0.z).length()
	_cover_wrap_ctrl = mid + out_bis * clampf(chord * 0.56, 0.32, 0.76)
	_cover_wrap_ctrl.y = global_position.y
	cover_wrapping = true
	_cover_wrap_arc_t = 0.0
	_cover_wrap_t = 0.0
	cover_wrap_progress = 0.0
	_cover_detach_t = 0.0
	cover_detach_progress = 0.0
	_cover_slide_v = 0.0
	cover_at_edge = 0.0
	_cover_near_edge = 0.0
	cover_can_wrap = false
	_cover_corner_wrap_cand.clear()
	var new_tan := Vector3.UP.cross(cover_normal).normalized()
	cover_facing = 1.0 if (-old_n).dot(new_tan) >= 0.0 else -1.0
	_land_dip = maxf(_land_dip, 0.025)
	_update_collider_height()
	_play("tag", 0.74, -10.0)


func _refresh_cover_edge() -> void:
	if not in_cover or not is_inside_tree() or get_world_3d() == null:
		cover_at_edge = 0.0
		_cover_near_edge = 0.0
		cover_can_wrap = false
		_cover_corner_wrap_cand.clear()
		return
	var space := get_world_3d().direct_space_state
	var tangent := Vector3.UP.cross(cover_normal).normalized()
	var base := Vector3(global_position.x, global_position.y + 0.70, global_position.z)
	var check_dirs: Array[float] = [cover_facing, -cover_facing]
	var found_edge := 0.0
	var found_near := 0.0
	for s in check_dirs:
		var probe_tight := base + tangent * (s * 0.42)
		var pq := PhysicsRayQueryParameters3D.create(probe_tight, probe_tight - cover_normal * 1.08)
		pq.collision_mask = WORLD_LAYER
		pq.exclude = [self]
		var hit := space.intersect_ray(pq)
		if hit.is_empty() or absf((hit.normal as Vector3).y) >= 0.38:
			found_edge = s
			found_near = s
			break
		if absf(found_near) < 0.5:
			var probe_soft := base + tangent * (s * 0.72)
			var sq := PhysicsRayQueryParameters3D.create(probe_soft, probe_soft - cover_normal * 1.12)
			sq.collision_mask = WORLD_LAYER
			sq.exclude = [self]
			var shit := space.intersect_ray(sq)
			if shit.is_empty() or absf((shit.normal as Vector3).y) >= 0.38:
				found_near = s
	cover_at_edge = found_edge
	_cover_near_edge = found_near
	if absf(found_edge) > 0.5:
		_cover_corner_wrap_cand = _find_corner_wrap_candidate(found_edge)
		cover_can_wrap = not _cover_corner_wrap_cand.is_empty()
	else:
		_cover_corner_wrap_cand.clear()
		cover_can_wrap = false


func _move(delta: float) -> void:
	var step := locomotion_delta(delta)
	if Input.is_action_just_pressed("dodge"):
		if prone:
			stand_up()
			_stood_up_frame = Engine.get_physics_frames()
		elif not is_leaping() and Engine.get_physics_frames() != _stood_up_frame:
			begin_shootdodge(Vector3.ZERO)
	if leap_phase == "freeze" or leap_phase == "windup":
		var damp_dt := minf(delta / maxf(Engine.time_scale, 0.02), 0.05)
		velocity.x = move_toward(velocity.x, 0.0, 26.0 * damp_dt)
		velocity.z = move_toward(velocity.z, 0.0, 26.0 * damp_dt)
		if not is_on_floor():
			velocity.y -= 16.0 * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		return
	if shootdodge_air:
		# Advance dive arc with scaled physics delta so BT_SCALE slows the whole leap smoothly.
		_air_time += delta
		var grav := DIVE_GRAVITY_UPG if has_upgrade("leap_hangtime") else DIVE_GRAVITY
		velocity.y -= grav * delta
		if _vault_hold and global_position.y >= _vault_top_y + 0.04:
			# Feet are over the lip: release the full dive.
			_vault_hold = false
			velocity.x = _dodge_dir.x * DIVE_SPEED
			velocity.z = _dodge_dir.z * DIVE_SPEED
		if _leap_phase_t >= LEAP_LAUNCH_RAMP_DUR:
			Engine.time_scale = BT_SCALE
		move_and_slide()
		if _air_time > 0.14 and is_on_floor() and velocity.y <= 0.2:
			notify_shootdodge_landed()
		return
	if in_cover:
		_move_in_cover(delta, step)
		return
	if _ladder_climb(step):
		return
	if not is_on_floor():
		velocity.y -= 22.0 * step
	elif Input.is_action_just_pressed("jump") and not prone:
		if crouching:
			crouching = false
			_update_collider_height()
		velocity.y = 5.7
	elif Input.is_action_just_pressed("jump") and prone:
		stand_up()
		velocity.y = 4.5
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if prone:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * step)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * step)
		if input_dir.length() > 0.55:
			stand_up()
		move_and_slide()
		return
	var wish_now := step_locomotion(input_dir, delta)
	var cur := Vector2(velocity.x, velocity.z)
	var tgt := Vector2(wish_now.x, wish_now.z)
	var focus_inv := (1.0 / maxf(Engine.time_scale, 0.001)) if focusing else 1.0
	var cur_real := cur / focus_inv
	var tgt_real := tgt / focus_inv
	var cur_spd := cur_real.length()
	var tgt_spd := tgt_real.length()
	# Grounded, momentum-aware locomotion: athletic acceleration curve,
	# curved direction cuts/reversals with foot-plant braking, and limited air control.
	if not is_on_floor():
		cur = cur.move_toward(tgt, 12.5 * focus_inv * step)
	elif tgt_spd < 0.05:
		# Friction braking: smooth sprint deceleration settling briskly at low speed.
		if cur_spd > 4.6:
			_pivot_amt = maxf(_pivot_amt, clampf((cur_spd - 4.0) / SPRINT_SPEED, 0.25, 0.85))
		var decel := lerpf(32.0, 22.0, clampf(cur_spd / SPRINT_SPEED, 0.0, 1.0))
		cur = cur.move_toward(Vector2.ZERO, decel * focus_inv * step)
	elif cur_spd > 1.6:
		var cur_dir := cur_real / cur_spd
		var tgt_dir := tgt_real / tgt_spd
		var align := cur_dir.dot(tgt_dir)
		if align < -0.25:
			# Hard 180-degree reversal: strong planted brake before accelerating back.
			_pivot_amt = maxf(_pivot_amt, clampf(cur_spd / SPRINT_SPEED, 0.35, 1.0))
			cur = cur.move_toward(tgt, 32.0 * focus_inv * step)
		elif align < 0.65:
			# Sharp lateral cut: shed perpendicular momentum smoothly while driving into new heading.
			var along_v := cur_real.dot(tgt_dir)
			var lat_vec := cur_real - tgt_dir * along_v
			lat_vec = lat_vec.move_toward(Vector2.ZERO, 24.0 * step)
			var next_along := move_toward(along_v, tgt_spd, 23.0 * step)
			var next_real := tgt_dir * next_along + lat_vec
			if next_real.distance_to(tgt_real) < 0.04:
				next_real = tgt_real
			cur = next_real * focus_inv
		else:
			var accel := 21.5
			if tgt_spd > WALK_SPEED * 1.08 and cur_spd >= WALK_SPEED * 0.85:
				# Athletic surge from walk pace into full sprint.
				accel = 14.0
			elif cur_spd > tgt_spd + 0.25:
				accel = 24.0
			cur = cur.move_toward(tgt, accel * focus_inv * step)
	else:
		# Responsive push-off from standstill.
		cur = cur.move_toward(tgt, 21.5 * focus_inv * step)
	velocity.x = cur.x
	velocity.z = cur.y
	var fall_v := maxf(0.0, -velocity.y)
	if not is_on_floor():
		_peak_fall = maxf(_peak_fall, fall_v)
	move_and_slide()
	if is_on_floor():
		if not _was_on_floor and _air_t > 0.16 and _peak_fall > 2.4:
			var impact := clampf((_peak_fall - 1.8) * 0.022, 0.04, 0.17)
			_land_vel += impact * 16.5
			_cam_land_dip = maxf(_cam_land_dip, impact * 0.70)
		_air_t = 0.0
		_peak_fall = 0.0
	else:
		_air_t += step
	_was_on_floor = is_on_floor()


func _move_in_cover(_delta: float, step: float) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * step
	else:
		velocity.y = 0.0
	_cover_inside_cd = maxf(0.0, _cover_inside_cd - step)
	var focus_inv := (1.0 / maxf(Engine.time_scale, 0.001)) if focusing else 1.0
	if Input.is_action_just_pressed("jump"):
		var jump_out := cover_normal * 2.2
		exit_cover()
		velocity.x = jump_out.x * focus_inv
		velocity.z = jump_out.z * focus_inv
		velocity.y = 5.5
		move_and_slide()
		return

	# Phase 1: Seamless curved quadratic Bezier wrap around an exterior obstacle corner.
	if cover_wrapping:
		_cover_wrap_arc_t = minf(1.0, _cover_wrap_arc_t + step / COVER_WRAP_DUR)
		var e := _smoothstep(_cover_wrap_arc_t)
		var u := 1.0 - e
		var bez := _cover_wrap_p0 * (u * u) + _cover_wrap_ctrl * (2.0 * u * e) + _cover_wrap_p2 * (e * e)
		var to_bez := bez - global_position
		to_bez.y = 0.0
		var rem_end := Vector2(_cover_wrap_p2.x - global_position.x, _cover_wrap_p2.z - global_position.z).length()
		var v_bez := (to_bez / maxf(step, 0.016))
		var max_wrap_v := 9.2 * focus_inv
		if v_bez.length() > max_wrap_v:
			v_bez = v_bez.normalized() * max_wrap_v
		velocity.x = v_bez.x
		velocity.z = v_bez.z
		if _cover_visual_normal.length_squared() > 0.01:
			_cover_visual_normal = _cover_visual_normal.slerp(cover_normal, clampf(14.0 * step, 0.0, 1.0)).normalized()
		move_and_slide()
		if _cover_wrap_arc_t >= 1.0 or rem_end <= 0.06:
			cover_wrapping = false
			_cover_wrap_arc_t = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
			_refresh_cover_edge()
		return

	# Phase 2: Smooth damped approach glide into cover (athletic run-in + cushion deceleration).
	if cover_entering or _cover_snap_t > 0.0:
		_cover_snap_t = maxf(0.0, _cover_snap_t - step)
		var to_snap := _cover_snap_target - global_position
		to_snap.y = 0.0
		var rem := to_snap.length()
		_cover_approach_blend = clampf(1.0 - rem / maxf(_cover_approach_start_dist, 0.01), 0.0, 1.0)
		if rem <= 0.055:
			cover_entering = false
			_cover_snap_t = 0.0
			_cover_approach_blend = 1.0
			_cover_approach_stuck_t = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
			_refresh_cover_edge()
		else:
			var before_pos := global_position
			# Smooth ease-out speed curve: brisk stride when far, cushioned settle into standoff.
			var desired_spd := clampf(rem * 9.5, 2.2, COVER_SNAP_SPEED) * focus_inv
			var target_v := (to_snap / rem) * desired_spd
			var cur_v := Vector2(velocity.x, velocity.z)
			var next_v := cur_v.move_toward(Vector2(target_v.x, target_v.z), 44.0 * focus_inv * step)
			velocity.x = next_v.x
			velocity.z = next_v.y
			move_and_slide()
			var moved_d := Vector2(global_position.x - before_pos.x, global_position.z - before_pos.z).length()
			if moved_d < 0.004:
				_cover_approach_stuck_t += step
			else:
				_cover_approach_stuck_t = 0.0
			if _cover_approach_stuck_t > 0.28 or _cover_snap_t <= 0.0:
				cover_entering = false
				_cover_snap_t = 0.0
				_cover_approach_blend = 1.0
				_cover_approach_stuck_t = 0.0
				_refresh_cover_edge()
			return

	var space := get_world_3d().direct_space_state if (is_inside_tree() and get_world_3d() != null) else null
	# Verify the cover behind us still exists; smooth normal/standoff continuously across varied shapes.
	var mag_corr := 0.0
	if space:
		var chit := {}
		for probe_h: float in [0.68, 0.54, 0.90]:
			var center_from := Vector3(global_position.x, global_position.y + probe_h, global_position.z)
			var cq := PhysicsRayQueryParameters3D.create(center_from, center_from - cover_normal * 1.18)
			cq.collision_mask = WORLD_LAYER
			cq.exclude = [self]
			var cand_hit := space.intersect_ray(cq)
			if not cand_hit.is_empty() and absf((cand_hit.normal as Vector3).y) < 0.38:
				chit = cand_hit
				break
		if chit.is_empty():
			exit_cover()
			return
		var cn: Vector3 = chit.normal
		var cflat := Vector3(cn.x, 0.0, cn.z).normalized()
		if cflat.length_squared() > 0.01:
			cover_normal = cover_normal.lerp(cflat, clampf(14.0 * step, 0.0, 1.0)).normalized()
			if _cover_visual_normal.length_squared() > 0.01:
				_cover_visual_normal = _cover_visual_normal.slerp(cover_normal, clampf(12.0 * step, 0.0, 1.0)).normalized()
			else:
				_cover_visual_normal = cover_normal
			cover_point = chit.position
			var want_p := Vector3(chit.position.x, global_position.y, chit.position.z) + cover_normal * COVER_STANDOFF
			mag_corr = clampf((want_p - global_position).dot(cover_normal) * 8.0, -3.2, 3.2) * focus_inv
			var is_low := _probe_cover_low(space, chit.position, cover_normal)
			if is_low:
				cover_top_h = _measure_cover_top(space, chit.position, cover_normal)
			if is_low != cover_low:
				cover_low = is_low
				crouching = cover_low
				_update_collider_height()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := _planar_right() * input_dir.x + _planar_forward() * (-input_dir.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var tangent := Vector3.UP.cross(cover_normal).normalized()
	var along := wish.dot(tangent)
	var away_dot := wish.dot(cover_normal)
	var sprinting_out := Input.is_action_pressed("sprint") and not aiming

	# Clean, intentional detaching: never accidentally pop out while aiming; crisp sprint-out escape.
	var pulling_away := false
	var hold_need := COVER_DETACH_HOLD
	if not aiming and input_dir.length() > 0.50:
		if sprinting_out and away_dot > 0.50:
			pulling_away = true
			hold_need = COVER_SPRINT_DETACH_HOLD
		elif away_dot > 0.62 and absf(along) < 0.58:
			pulling_away = true
			hold_need = COVER_DETACH_HOLD
	if pulling_away:
		_cover_detach_t += step
		cover_detach_progress = clampf(_cover_detach_t / hold_need, 0.0, 1.0)
		if _cover_detach_t >= hold_need:
			var exit_spd := (WALK_SPEED * 1.08 if sprinting_out else WALK_SPEED * 0.72) * focus_inv
			var pop_v := wish * exit_spd
			exit_cover()
			velocity.x = pop_v.x
			velocity.z = pop_v.z
			move_and_slide()
			return
	else:
		_cover_detach_t = maxf(0.0, _cover_detach_t - step * 3.5)
		cover_detach_progress = clampf(_cover_detach_t / COVER_DETACH_HOLD, 0.0, 1.0)

	var max_slide := COVER_SPRINT_SPEED if (Input.is_action_pressed("sprint") and not aiming and not cover_peeking) else COVER_SLIDE_SPEED
	if aiming or cover_peeking:
		max_slide *= 0.68
	max_slide *= focus_inv
	var target_slide := 0.0
	var pushing_edge := 0.0

	if absf(along) > 0.08:
		var s := signf(along)
		cover_facing = s
		var can_advance := true
		var near_open_edge := false
		if space:
			var base_p := Vector3(global_position.x, global_position.y + 0.70, global_position.z)
			# Check for an interior perpendicular/angled wall ahead (e.g. inside corner of an L-barricade).
			if _cover_inside_cd <= 0.0:
				var in_q := PhysicsRayQueryParameters3D.create(base_p, base_p + tangent * (s * 0.52))
				in_q.collision_mask = WORLD_LAYER
				in_q.exclude = [self]
				var in_hit := space.intersect_ray(in_q)
				if not in_hit.is_empty() and absf((in_hit.normal as Vector3).y) < 0.38:
					var in_n := Vector3((in_hit.normal as Vector3).x, 0.0, (in_hit.normal as Vector3).z).normalized()
					if in_n.length_squared() > 0.01 and in_n.dot(tangent * s) < -0.52 and in_n.dot(cover_normal) < 0.65:
						# Smoothly transfer onto the interior wall face without getting wedged!
						var old_n_in := cover_normal
						cover_normal = in_n
						cover_point = in_hit.position
						var is_low_in := _probe_cover_low(space, in_hit.position, in_n)
						if is_low_in:
							cover_top_h = _measure_cover_top(space, in_hit.position, in_n)
						if is_low_in != cover_low:
							cover_low = is_low_in
							crouching = cover_low
							_update_collider_height()
						var new_tan_in := Vector3.UP.cross(cover_normal).normalized()
						cover_facing = 1.0 if old_n_in.dot(new_tan_in) >= 0.0 else -1.0
						_cover_inside_cd = 0.28
						_cover_slide_v *= 0.35
						_refresh_cover_edge()
						can_advance = false
			if can_advance:
				# Tight 0.22m edge probe lets the operative cushion right up to the corner lip.
				var probe_origin := base_p + tangent * (s * 0.22)
				var pq := PhysicsRayQueryParameters3D.create(probe_origin, probe_origin - cover_normal * 1.12)
				pq.collision_mask = WORLD_LAYER
				pq.exclude = [self]
				var hit := space.intersect_ray(pq)
				if hit.is_empty() or absf((hit.normal as Vector3).y) >= 0.38:
					can_advance = false
					pushing_edge = s
				else:
					var hn: Vector3 = hit.normal
					var flat_n := Vector3(hn.x, 0.0, hn.z).normalized()
					if flat_n.length_squared() > 0.01:
						cover_normal = cover_normal.lerp(flat_n, clampf(12.0 * step, 0.0, 1.0)).normalized()
						cover_point = hit.position
					# Soft 0.58m lookahead probe for graceful slowdown approaching an open edge.
					var soft_o := base_p + tangent * (s * 0.58)
					var sq := PhysicsRayQueryParameters3D.create(soft_o, soft_o - cover_normal * 1.15)
					sq.collision_mask = WORLD_LAYER
					sq.exclude = [self]
					var shit := space.intersect_ray(sq)
					if shit.is_empty() or absf((shit.normal as Vector3).y) >= 0.38:
						near_open_edge = true
		if can_advance:
			var edge_scale := 0.48 if near_open_edge else 1.0
			target_slide = clampf(along, -1.0, 1.0) * max_slide * edge_scale
			_cover_wrap_t = 0.0
			cover_wrap_progress = 0.0
		else:
			target_slide = 0.0

	# Weighted acceleration & smooth cushion braking along the cover plane.
	var accel := (24.0 if (absf(target_slide) > 0.05 and signf(target_slide) == signf(_cover_slide_v)) else 34.0) * focus_inv
	_cover_slide_v = move_toward(_cover_slide_v, target_slide, accel * step)

	var slide_vec := tangent * _cover_slide_v + cover_normal * mag_corr
	velocity.x = slide_vec.x
	velocity.z = slide_vec.z
	move_and_slide()
	_refresh_cover_edge()

	# Pushing smoothly into an open corner wraps along a curved Bezier arc onto the adjacent face!
	if not aiming and absf(pushing_edge) > 0.5 and cover_can_wrap and signf(cover_at_edge) == signf(pushing_edge):
		_cover_wrap_t += step
		cover_wrap_progress = clampf(_cover_wrap_t / COVER_CORNER_WRAP_HOLD, 0.0, 1.0)
		if _cover_wrap_t >= COVER_CORNER_WRAP_HOLD:
			_execute_corner_wrap(_cover_corner_wrap_cand)
	else:
		_cover_wrap_t = maxf(0.0, _cover_wrap_t - step * 3.5)
		cover_wrap_progress = clampf(_cover_wrap_t / COVER_CORNER_WRAP_HOLD, 0.0, 1.0)


func begin_shootdodge(dir: Vector3 = Vector3.ZERO) -> void:
	if dead or is_leaping() or prone:
		return
	if in_cover:
		exit_cover()
	if crouching:
		crouching = false
		_update_collider_height()
	if dir.length_squared() < 0.01:
		var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = _planar_right() * input_dir.x + _planar_forward() * (-input_dir.y)
	if dir.length_squared() < 0.01:
		dir = _planar_forward()
	_dodge_dir = dir.normalized()
	leap_phase = "freeze"
	_leap_phase_t = 0.0
	_leap_start_scale = clampf(Engine.time_scale, FREEZE_TIME_SCALE, 1.0)
	shootdodge_air = false
	dodging = true
	prone = false
	_air_time = 0.0
	leap_flash = 0.85
	velocity.x *= 0.42
	velocity.z *= 0.42
	velocity.y = minf(velocity.y, 0.0)
	Engine.time_scale = minf(_leap_start_scale, 0.55)
	_play("tag", 0.38, -5.0)
	if is_inside_tree() and get_tree().get_first_node_in_group("match") != null:
		Fx.time_stop_wave(self, global_position, Color(0.32, 0.88, 1.0, 0.78), 10.5)


func advance_leap_phase(real_dt: float) -> void:
	if leap_phase != "freeze" and leap_phase != "windup" and leap_phase != "dive":
		return
	if leap_phase == "dive":
		_leap_phase_t += real_dt
		var lu := clampf(_leap_phase_t / LEAP_LAUNCH_RAMP_DUR, 0.0, 1.0)
		var le := 1.0 - pow(1.0 - lu, 3.0)
		Engine.time_scale = lerpf(0.10, BT_SCALE, le)
		return
	if is_inside_tree():
		var steer_in := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if steer_in.length() > 0.15:
			var wish := _planar_right() * steer_in.x + _planar_forward() * (-steer_in.y)
			if wish.length_squared() > 0.01:
				_dodge_dir = _dodge_dir.lerp(wish.normalized(), 1.0 - exp(-12.0 * real_dt)).normalized()
	_leap_phase_t += real_dt
	if leap_phase == "freeze":
		var ru := clampf(_leap_phase_t / LEAP_RAMP_IN_DUR, 0.0, 1.0)
		var re := 1.0 - pow(1.0 - ru, 3.0)
		Engine.time_scale = lerpf(minf(_leap_start_scale, 0.55), FREEZE_TIME_SCALE, re)
		if _leap_phase_t >= LEAP_FREEZE_DUR:
			leap_phase = "windup"
			_leap_phase_t = 0.0
			Engine.time_scale = FREEZE_TIME_SCALE
			_play("deny", 0.48, -11.0)
	elif leap_phase == "windup":
		Engine.time_scale = FREEZE_TIME_SCALE
		if _leap_phase_t >= LEAP_WINDUP_DUR:
			launch_shootdodge_dive()


func launch_shootdodge_dive() -> void:
	leap_phase = "dive"
	_leap_phase_t = 0.0
	shootdodge_air = true
	dodging = true
	prone = false
	_air_time = 0.0
	leap_flash = 0.75
	Engine.time_scale = lerpf(FREEZE_TIME_SCALE, BT_SCALE, 0.25)
	# Leave dive speed unscaled so move_and_slide + scaled delta launch into true slow motion.
	velocity.x = _dodge_dir.x * DIVE_SPEED
	velocity.z = _dodge_dir.z * DIVE_SPEED
	velocity.y = DIVE_JUMP_VEL_UPG if has_upgrade("leap_hangtime") else DIVE_JUMP_VEL
	_plan_vault()
	_play("tag", 0.64, -5.5)
	if is_inside_tree() and get_tree().get_first_node_in_group("match") != null:
		Fx.time_stop_wave(self, global_position, Color(0.55, 0.94, 1.0, 0.62), 6.5)


## Looks down the dive line for the nearest obstacle and, if it is short enough
## to clear, raises the launch arc (and, right up against it, briefly holds back
## forward speed) so the dive sails over instead of slamming into it.
func _plan_vault() -> void:
	_vault_top_y = -INF
	_vault_hold = false
	if not is_inside_tree() or get_world_3d() == null:
		return
	var space := get_world_3d().direct_space_state
	var dir := Vector3(_dodge_dir.x, 0.0, _dodge_dir.z).normalized()
	if dir.length_squared() < 0.01:
		return
	var feet := global_position
	var near_d := INF
	var near_hit := Vector3.ZERO
	for h in [0.35, 0.8, 1.3, 1.8, 2.3, 2.75]:
		var from := feet + Vector3(0.0, h, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * LEAP_VAULT_RANGE)
		q.collision_mask = WORLD_LAYER
		q.exclude = [self]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5:
			continue
		var d := Vector2(hit.position.x - feet.x, hit.position.z - feet.z).length()
		if d < near_d:
			near_d = d
			near_hit = hit.position
	if near_d == INF:
		return
	# Find the top surface just past the obstacle's face.
	var probe := Vector3(near_hit.x, feet.y, near_hit.z) + dir * 0.14
	var dq := PhysicsRayQueryParameters3D.create(probe + Vector3(0.0, LEAP_VAULT_MAX_H + 0.6, 0.0), probe + Vector3(0.0, 0.05, 0.0))
	dq.collision_mask = WORLD_LAYER
	dq.exclude = [self]
	var top_hit := space.intersect_ray(dq)
	if top_hit.is_empty():
		return
	var top_h: float = (top_hit.position as Vector3).y - feet.y
	if top_h > LEAP_VAULT_MAX_H or top_h < 0.2:
		return
	var grav := DIVE_GRAVITY_UPG if has_upgrade("leap_hangtime") else DIVE_GRAVITY
	var clear_h := top_h + 0.18
	var lead := maxf(near_d - 0.34, 0.0)
	var t := lead / DIVE_SPEED
	var need_v := (clear_h + 0.5 * grav * t * t) / t if t > 0.05 else INF
	var base_v := velocity.y
	if need_v <= base_v:
		return
	_vault_top_y = feet.y + top_h
	var max_v := sqrt(2.0 * grav * (LEAP_VAULT_MAX_H + 0.35))
	if need_v <= max_v:
		velocity.y = need_v
		return
	# Hugging the obstacle: pop up first, then drive forward once over the lip.
	var v := sqrt(2.0 * grav * (clear_h + 0.3))
	velocity.y = v
	var t_rise := (v - sqrt(maxf(v * v - 2.0 * grav * clear_h, 0.0))) / grav
	var h_spd := clampf(maxf(lead, 0.02) / maxf(t_rise, 0.05), 1.2, DIVE_SPEED)
	velocity.x = dir.x * h_spd
	velocity.z = dir.z * h_spd
	_vault_hold = h_spd < DIVE_SPEED


func notify_shootdodge_landed() -> void:
	if not is_leaping() and not shootdodge_air:
		return
	leap_phase = "none"
	_leap_phase_t = 0.0
	shootdodge_air = false
	dodging = false
	_vault_hold = false
	prone = true
	velocity.x = _dodge_dir.x * 2.2
	velocity.z = _dodge_dir.z * 2.2
	if has_upgrade("enh_overcharge"):
		_post_leap_freeze = 0.85
	if has_upgrade("leap_shockwave") and is_inside_tree():
		_trigger_stasis_shockwave()
	if not focusing:
		Engine.time_scale = 1.0


func _trigger_stasis_shockwave() -> void:
	Fx.time_stop_wave(self, global_position, Color(1.0, 0.78, 0.32, 0.85), 11.0)
	_shake = maxf(_shake, 0.06)
	for b in get_tree().get_nodes_in_group("enemy_bullet"):
		if is_instance_valid(b) and (b as Node3D).global_position.distance_to(global_position) < 8.5:
			b.queue_free()
	for g in get_tree().get_nodes_in_group("enemy_grenade"):
		if is_instance_valid(g) and (g as Node3D).global_position.distance_to(global_position) < 8.5:
			Fx.impact(self, (g as Node3D).global_position, global_position)
			g.queue_free()
	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node3D):
			continue
		var enemy := node as Node3D
		if not bool(enemy.get("dead")):
			var d := enemy.global_position.distance_to(global_position)
			if d < 7.5:
				if enemy.has_method("take_body_hit"):
					enemy.take_body_hit(35.0, global_position, enemy.global_position + Vector3(0.0, 1.15, 0.0))
				if not bool(enemy.get("dead")) and enemy.has_method("stagger"):
					enemy.stagger(global_position, 1.2)


func stand_up() -> void:
	prone = false
	dodging = false
	_update_collider_height()


func attack_allowed() -> bool:
	return not dead and _shot_cd <= 0.0 and _melee_t < 0.0 and not cutscene_lock


func _effective_execute_range() -> float:
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(equipped_weapon, WeaponCatalog.WEAPONS["pistol"])
	var bonus := float(wspec.get("execute_bonus", 0.0))
	if has_upgrade("mark_range"):
		bonus += 6.0
	if equipped_weapon == "rifle" and has_upgrade("rifle_optic"):
		bonus += 6.0
	if equipped_weapon == "coilgun" and has_upgrade("coil_arc"):
		bonus += 4.0
	return EXECUTE_RANGE + bonus


func _update_aim() -> void:
	aim_kind = "none"
	aim_enemy = null
	if dead or executing:
		return
	var hit := _raycast(120.0)
	if hit.is_empty():
		return
	var enemy := _enemy_from_hit(hit)
	if enemy == null or bool(enemy.get("dead")):
		return
	aim_enemy = enemy
	if bool(enemy.get("tagged")):
		aim_kind = "tagged"
	elif hit.collider is Area3D:
		aim_kind = "head"
	else:
		aim_kind = "head" if _ray_passes_head(enemy) else "body"


func _try_tag() -> void:
	if aim_enemy == null:
		return
	var result := mark_enemy(aim_enemy)
	if result == "rejected":
		deny_flash = 1.0
		_play("deny", 1.0, -8.0)
	elif result == "removed":
		_play("tag", 0.72, -12.0)
	elif result == "added":
		_play("tag", 0.9 + float(tags.size()) * 0.08, -8.0)


func mark_enemy(enemy: Node3D) -> String:
	if enemy == null or bool(enemy.get("dead")):
		return "ignored"
	if enemy.has_signal("died") and not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)
	if bool(enemy.get("tagged")):
		tags.erase(enemy)
		if enemy.has_method("set_tagged"):
			enemy.set_tagged(false, -1)
		_renumber()
		_refresh_mark_colors()
		return "removed"
	if tags.size() >= MAX_TAGS:
		return "rejected"
	tags.append(enemy)
	if enemy.has_method("set_tagged"):
		enemy.set_tagged(true, tags.size() - 1)
	_refresh_mark_colors()
	return "added"


func mark_states() -> Array:
	var states: Array = []
	for i in MAX_TAGS:
		if i >= tags.size() or not is_instance_valid(tags[i]) or bool(tags[i].get("dead")):
			states.append("empty")
		elif mark_executable(tags[i]):
			states.append("red")
		else:
			states.append("white")
	return states


func mark_executable(enemy: Node3D) -> bool:
	if enemy == null or not is_instance_valid(enemy) or bool(enemy.get("dead")) or not bool(enemy.get("tagged")):
		return false
	if global_position.distance_to(enemy.global_position) > _effective_execute_range():
		return false
	return _head_clear(enemy)


func _head_clear(enemy: Node3D) -> bool:
	if get_world_3d() == null:
		return true
	var to: Vector3 = enemy.head_position() if enemy.has_method("head_position") else (enemy.global_position + Vector3(0.0, 1.56, 0.0))
	var space := get_world_3d().direct_space_state
	var origins: Array[Vector3] = [global_position + Vector3(0, 1.55, 0)]
	if camera:
		origins.append(camera.global_position)
	for from in origins:
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.collision_mask = WORLD_LAYER
		query.exclude = [self]
		if space.intersect_ray(query).is_empty():
			return true
	return false


func _refresh_mark_colors() -> void:
	for enemy in tags:
		if is_instance_valid(enemy):
			var ping_node = enemy.get("ping")
			if ping_node and ping_node.has_method("set_executable"):
				ping_node.set_executable(mark_executable(enemy))


func _on_enemy_died(enemy: Node3D) -> void:
	var cause := str(enemy.get("death_cause"))
	if tags.has(enemy):
		tags.erase(enemy)
		_renumber()
	if cause == "head":
		reward_shot(true, true)
		if equipped_weapon == "coilgun" and has_upgrade("coil_recycler") and randf() < 0.5:
			collect_gel(1)
	elif cause == "body":
		reward_shot(true, false)
	_refresh_mark_colors()


func _renumber() -> void:
	for i in tags.size():
		if is_instance_valid(tags[i]) and not bool(tags[i].get("dead")):
			if tags[i].has_method("set_tagged"):
				tags[i].set_tagged(true, i)


func _try_execute() -> void:
	if dead or executing:
		return
	var result := commit_execute(true)
	if not bool(result.get("spent", false)):
		_play("deny", 0.85, -10.0)
		deny_flash = 1.0
		execute_denied.emit(str(result.get("reason", "not_charged")))
		return
	var victims: Array = result.get("victims", [])
	if victims.is_empty():
		return
	executing = true
	_volley(victims)


## Spends a full gauge on every red mark. With `hold`, victims die at once but
## their bodies wait, frozen, for the volley's shot to reach them.
func commit_execute(hold: bool = false) -> Dictionary:
	if execute_gauge < 0.999:
		return {"spent": false, "killed": 0, "victims": [], "reason": "not_charged"}
	var victims: Array = []
	var keep: Array[Node3D] = []
	for enemy in tags:
		if is_instance_valid(enemy) and not bool(enemy.get("dead")) and mark_executable(enemy):
			victims.append(enemy)
		else:
			keep.append(enemy)
	if victims.is_empty():
		return {
			"spent": false,
			"killed": 0,
			"victims": [],
			"reason": "no_marks" if tags.is_empty() else "out_of_range"
		}
	execute_gauge = 0.0
	if has_upgrade("mark_refund"):
		execute_gauge = minf(0.6, float(victims.size()) * 0.15)
	tags = keep
	_renumber()
	for enemy in victims:
		if is_instance_valid(enemy) and not bool(enemy.get("dead")) and enemy.has_method("execute_headshot"):
			enemy.execute_headshot(global_position, hold)
	_refresh_mark_colors()
	return {"spent": true, "killed": victims.size(), "victims": victims, "reason": "ok"}


func try_takedown() -> bool:
	if _melee_t >= 0.0 or executing:
		return false
	var victim := _takedown_target()
	if victim == null:
		return false
	if in_cover:
		exit_cover()
	if crouching:
		crouching = false
		_update_collider_height()
	if reloading:
		cancel_reload()
	# Pick a strike that suits what's in hand, never the same one twice running.
	var two_h := equipped_weapon in ["smg", "shotgun", "rifle", "coilgun"]
	var options: Array[String] = []
	options.assign(["butt", "hook"] if two_h else ["whip", "backhand", "hook"])
	options.erase(_last_melee_style)
	_melee_style = options[randi() % options.size()]
	_last_melee_style = _melee_style
	_melee_victim = victim
	_melee_hit = false
	_melee_hold = 0.0
	_melee_t = 0.0
	var to := victim.global_position - global_position
	to.y = 0.0
	_melee_dir = to.normalized() if to.length_squared() > 0.0001 else _planar_forward()
	# Close to striking distance during the wind-up.
	_melee_goal = victim.global_position - _melee_dir * 1.0
	_melee_goal.y = global_position.y
	if to.length() < 1.05:
		_melee_goal = global_position
	if victim.has_method("brace_for_melee"):
		victim.call("brace_for_melee", MELEE_WINDUP + MELEE_STRIKE + 0.2)
	_play("melee_swing", randf_range(0.92, 1.1), -6.0)
	return true


## Story levels can list ladders: {pos: base at the wall face, normal: out from the wall,
## top: roof height}. Push toward the wall to climb, away to climb down, release to cling.
var on_ladder := false


func _ladder_climb(step: float) -> bool:
	on_ladder = false
	var arena := get_tree().get_first_node_in_group("match")
	if arena == null or not arena.has_method("is_story") or not bool(arena.call("is_story")):
		return false
	var data: Dictionary = arena.get("_story_data")
	var ladders: Array = data.get("ladders", [])
	if ladders.is_empty():
		return false
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := _planar_right() * input_dir.x + _planar_forward() * (-input_dir.y)
	for l in ladders:
		var ld := l as Dictionary
		var base: Vector3 = ld["pos"] as Vector3
		var n: Vector3 = ld["normal"] as Vector3
		var top := float(ld["top"])
		var rel := global_position - base
		var out := rel.x * n.x + rel.z * n.z
		var side := rel.x * -n.z + rel.z * n.x
		if absf(side) > 0.75 or out < -0.3 or out > 1.1:
			continue
		if global_position.y < base.y - 0.4 or global_position.y > top + 0.3:
			continue
		var toward := wish.dot(-n)
		if global_position.y > top - 0.15 and is_on_floor() and toward > -0.4:
			return false # standing on the roof by the ladder head
		if toward > 0.35:
			on_ladder = true
			if global_position.y > top - 1.0:
				# Haul up over the lip onto the roof.
				velocity = -n * 3.4 + Vector3.UP * 3.2
			else:
				velocity = -n * 0.8 + Vector3.UP * 3.6
				# Hug the ladder line.
				velocity += Vector3(-n.z, 0.0, n.x) * (-side * 4.0)
		elif toward < -0.35 and not is_on_floor():
			on_ladder = true
			velocity = Vector3(0.0, -3.4, 0.0) - n * 0.3
		elif not is_on_floor() and global_position.y > base.y + 0.3:
			on_ladder = true
			velocity = -n * 0.3
		else:
			return false
		move_and_slide()
		return true
	return false


func is_meleeing() -> bool:
	return _melee_t >= 0.0


func _melee_motion(delta: float) -> void:
	var to_goal := _melee_goal - global_position
	to_goal.y = 0.0
	var lunge := Vector3.ZERO
	if _melee_t < MELEE_WINDUP + MELEE_STRIKE and to_goal.length() > 0.05:
		lunge = to_goal.normalized() * minf(to_goal.length() * 16.0, 9.0)
	velocity.x = lunge.x
	velocity.z = lunge.z
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	move_and_slide()


func _tick_melee(real_dt: float) -> void:
	# Turn to square up with the target during the wind-up.
	var target_yaw := atan2(-_melee_dir.x, -_melee_dir.z)
	if _melee_t < MELEE_WINDUP + MELEE_STRIKE:
		yaw = lerp_angle(yaw, target_yaw, 1.0 - exp(-18.0 * real_dt))
	if _melee_hold > 0.0:
		_melee_hold -= real_dt
		return
	_melee_t += real_dt
	if not _melee_hit and _melee_t >= MELEE_WINDUP + MELEE_STRIKE:
		_melee_hit = true
		_melee_contact()
	if _melee_t >= MELEE_WINDUP + MELEE_STRIKE + MELEE_RECOVER:
		_melee_t = -1.0
		_melee_victim = null


func _melee_contact() -> void:
	_melee_hold = MELEE_HITSTOP
	_shake = maxf(_shake, 0.085)
	_kick = maxf(_kick, 0.6)
	_play("melee_punch" if _melee_style == "hook" else "melee_hit", randf_range(0.94, 1.06), -2.0)
	execute_gauge = 1.0
	if has_upgrade("td_siphon"):
		health = minf(100.0, health + 35.0)
		collect_gel(1)
	var victim := _melee_victim
	if victim == null or not is_instance_valid(victim) or bool(victim.get("dead")):
		return
	# Which way the blow carries the body: overhand whips drive down and across,
	# hooks and backhands snap the head sideways, a rifle butt drives straight back.
	var right := Vector3(-_melee_dir.z, 0.0, _melee_dir.x)
	var knock := _melee_dir
	match _melee_style:
		"whip":
			knock = (_melee_dir * 0.6 - right * 0.8).normalized()
		"backhand":
			knock = (_melee_dir * 0.35 + right * 0.94).normalized()
		"hook":
			knock = (_melee_dir * 0.4 + right * 0.92).normalized()
	if victim.has_method("melee_kill"):
		victim.call("melee_kill", victim.global_position - knock * 3.0, knock)
	elif victim.has_method("execute_headshot"):
		victim.call("execute_headshot", global_position)


func _melee_pose() -> Dictionary:
	## Current blended strike pose: weight (0..1), body-space position/rotation, torso twist/lean.
	var p: Dictionary = MELEE_POSES.get(_melee_style, MELEE_POSES["whip"])
	var wind: Array = p["wind"]
	var hit: Array = p["hit"]
	var tw: Array = p["twist"]
	var ln: Array = p["lean"]
	var t := _melee_t
	var w := 1.0
	var pos: Vector3
	var rot: Vector3
	var twist: float
	var lean: float
	if t < MELEE_WINDUP:
		var e := _smoothstep(t / MELEE_WINDUP)
		w = e
		pos = wind[0] as Vector3
		rot = wind[1] as Vector3
		twist = float(tw[0])
		lean = float(ln[0])
	elif t < MELEE_WINDUP + MELEE_STRIKE:
		var k := (t - MELEE_WINDUP) / MELEE_STRIKE
		k = k * k # accelerate into the blow
		pos = (wind[0] as Vector3).lerp(hit[0] as Vector3, k)
		rot = (wind[1] as Vector3).lerp(hit[1] as Vector3, k)
		twist = lerpf(float(tw[0]), float(tw[1]), k)
		lean = lerpf(float(ln[0]), float(ln[1]), k)
	else:
		var r := clampf((t - MELEE_WINDUP - MELEE_STRIKE) / MELEE_RECOVER, 0.0, 1.0)
		w = 1.0 - _smoothstep(r)
		pos = hit[0] as Vector3
		rot = hit[1] as Vector3
		twist = float(tw[1])
		lean = float(ln[1])
	return {"w": w, "pos": pos, "rot": rot, "twist": twist * w, "lean": lean * w}


func _takedown_target() -> Node3D:
	var best: Node3D = null
	var best_d := 3.8 if has_upgrade("td_lunge") else TAKEDOWN_RANGE
	var forward := _planar_forward()
	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node3D):
			continue
		var enemy := node as Node3D
		if bool(enemy.get("dead")):
			continue
		var offset := enemy.global_position - global_position
		offset.y = 0.0
		var dist := offset.length()
		if dist > best_d or dist < 0.05:
			continue
		if offset.normalized().dot(forward) < 0.35:
			continue
		best = enemy
		best_d = dist
	return best


func _volley(victims: Array) -> void:
	_execute_token += 1
	var token := _execute_token
	execute_total = victims.size()
	execute_done = 0
	if is_inside_tree():
		get_tree().set_meta("executing", true)
	_play("execute", 1.0, -7.0)
	if is_inside_tree() and get_tree().get_first_node_in_group("match") != null:
		Fx.time_stop_wave(self, global_position, Color(1.0, 0.22, 0.16, 0.8), 9.0)
	for candidate in victims:
		if is_instance_valid(candidate):
			_execute_target = candidate
			break
	await _real_wait(EXECUTE_INTRO)
	var index := 0
	for enemy in victims:
		if token != _execute_token or dead:
			break
		if not is_instance_valid(enemy):
			continue
		# Whip the camera and gun directly onto the target, then fire.
		_execute_target = enemy
		var pan_wait := 0.06 if index == 0 else 0.14
		await _real_wait(pan_wait)
		if token != _execute_token or dead or not is_instance_valid(enemy):
			break
		_kick = 1.0
		_shake = maxf(_shake, 0.055)
		pitch = clampf(pitch + 0.022, deg_to_rad(-44.0), deg_to_rad(50.0))
		var head_pos: Vector3 = enemy.head_position() if enemy.has_method("head_position") else (enemy.global_position + Vector3(0.0, 1.56, 0.0))
		var from := _muzzle.global_position if _muzzle else global_position
		Fx.tracer(self, from, head_pos, Color(1.0, 0.30, 0.22), 0.032)
		Fx.muzzle(self, from)
		if enemy.has_method("release_execute_death"):
			enemy.release_execute_death(global_position)
		_play_weapon_shot(equipped_weapon, -3.5)
		_play("headshot", 1.0 + float(index) * 0.06, -3.0)
		hit_confirmed.emit("head")
		index += 1
		execute_done = index
		await _real_wait(maxf(0.14, EXECUTE_SHOT_GAP - pan_wait))
	if token == _execute_token and not dead:
		await _real_wait(EXECUTE_OUTRO)
	# Never leave a held body frozen if the volley was cut short.
	for enemy in victims:
		if is_instance_valid(enemy) and enemy.has_method("release_execute_death"):
			enemy.release_execute_death(global_position)
	_execute_target = null
	if token == _execute_token:
		executing = false
		if is_inside_tree():
			get_tree().set_meta("executing", false)
		if index > 0 and is_inside_tree():
			string_finished.emit(index)
			var arena := get_tree().get_first_node_in_group("match")
			if arena and arena.has_method("add_execute_score"):
				arena.add_execute_score(index)


func _real_wait(seconds: float) -> void:
	if is_inside_tree():
		await get_tree().create_timer(seconds, true, false, true).timeout


func _shoot() -> void:
	if not attack_allowed() or reloading:
		return
	if weapon_uses_ammo(equipped_weapon):
		var cur_mag := get_ammo_in_mag(equipped_weapon)
		if cur_mag <= 0:
			var now_ms := Time.get_ticks_msec()
			if now_ms - _last_dry_fire_ms > 240:
				_last_dry_fire_ms = now_ms
				_play("dry_fire", randf_range(0.94, 1.06), -5.0)
				_shake = maxf(_shake, 0.006)
			if not try_reload():
				ammo_empty.emit(equipped_weapon)
			return
		var next_mag := cur_mag - 1
		ammo_mag[equipped_weapon] = next_mag
		var mag_max := get_mag_size(equipped_weapon)
		var cur_res := get_ammo_reserve(equipped_weapon)
		ammo_changed.emit(equipped_weapon, next_mag, mag_max, cur_res)
		if next_mag == 0 and (cur_res < 0 or cur_res > 0):
			_auto_reload_delay = 0.24
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(equipped_weapon, WeaponCatalog.WEAPONS["pistol"])
	var cd := float(wspec.get("cooldown", 0.2))
	if equipped_weapon == "pistol" and has_upgrade("pistol_match"):
		cd *= 0.75
	elif equipped_weapon == "magnum" and has_upgrade("magnum_ported"):
		cd *= 0.70
	elif equipped_weapon == "rifle" and has_upgrade("rifle_bolt"):
		cd *= 0.72
	if has_upgrade("enh_quickdraw"):
		cd *= 0.82
	if shootdodge_air and has_upgrade("leap_reflex"):
		cd *= 0.67
	_shot_cd = cd

	var recoil_mult := float(wspec.get("recoil", 1.0))
	if is_weapon_suppressed():
		recoil_mult *= 0.8
	if crouching and not in_cover:
		recoil_mult *= 0.75
	_kick = clampf(1.0 * recoil_mult, 0.4, 1.8)
	_shake = maxf(_shake, 0.028 * recoil_mult)
	_play_weapon_shot(equipped_weapon, -3.0)
	if equipped_weapon != "coilgun" and is_inside_tree():
		AudioFx.play_delayed_2d(self, "casing_clink", randf_range(0.28, 0.42), -17.5, randf_range(0.90, 1.14))

	var max_reach := float(wspec.get("range", 90.0))
	var cam_hit := _raycast(max_reach)
	var aim_point := camera.global_position + (-camera.global_transform.basis.z) * max_reach
	if not cam_hit.is_empty():
		aim_point = cam_hit.position
	if in_cover:
		_cover_peek_t = 0.45
		cover_peeking = true
		_update_collider_height()
	var from := _muzzle.global_position if _muzzle else global_position + Vector3(0, 1.2, 0)
	if in_cover and cover_low:
		from.y = maxf(from.y, global_position.y + 1.46)
	elif in_cover and not cover_low:
		var peek_side := cover_peek_dir if absf(cover_peek_dir) > 0.5 else (signf(cover_at_edge) if absf(cover_at_edge) > 0.5 else 0.0)
		if absf(peek_side) > 0.5:
			var tangent := Vector3.UP.cross(cover_normal).normalized()
			from += tangent * (peek_side * 0.46)
	var base_dir := aim_point - from
	if base_dir.length_squared() < 0.0001:
		return
	base_dir = base_dir.normalized()

	var pellets := int(wspec.get("pellets", 1))
	if equipped_weapon == "shotgun" and has_upgrade("shotgun_flechette"):
		pellets += 2
	elif equipped_weapon == "coilgun" and has_upgrade("coil_arc"):
		pellets += 1

	var spread_deg := float(wspec.get("spread", 0.0))
	if equipped_weapon == "smg" and has_upgrade("smg_comp") and (focusing or shootdodge_air):
		spread_deg = 0.0
	elif equipped_weapon == "shotgun" and has_upgrade("shotgun_choke"):
		spread_deg *= 0.6
	if aiming:
		spread_deg *= 0.45
	if crouching and not in_cover:
		spread_deg *= 0.65

	var dmg := float(wspec.get("damage", 34.0))
	if equipped_weapon == "pistol" and has_upgrade("pistol_hp"):
		dmg *= 1.25
	elif equipped_weapon == "smg" and has_upgrade("smg_overpressure"):
		dmg = 32.0
	elif equipped_weapon == "shotgun" and has_upgrade("shotgun_flechette"):
		dmg *= 1.25
	elif equipped_weapon == "coilgun" and shootdodge_air:
		dmg *= 1.35

	var t_col: Color = wspec.get("tracer_color", Color(1.0, 0.9, 0.7))
	var t_width := float(wspec.get("tracer_width", 0.012))

	var played_hs := false
	var played_body := false
	for p_i in pellets:
		var shot_dir := base_dir
		if spread_deg > 0.001 and p_i >= 0:
			var rad := deg_to_rad(spread_deg)
			var right := shot_dir.cross(Vector3.UP).normalized()
			if right.length_squared() < 0.01:
				right = Vector3.RIGHT
			var up := right.cross(shot_dir).normalized()
			var rx := randf_range(-rad, rad)
			var ry := randf_range(-rad, rad)
			shot_dir = (shot_dir + right * rx + up * ry).normalized()

		var query := PhysicsRayQueryParameters3D.create(from, from + shot_dir * max_reach)
		query.collision_mask = WORLD_LAYER | ENEMY_LAYER | HEAD_LAYER
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.exclude = [self]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		var end := from + shot_dir * max_reach
		if not hit.is_empty():
			end = hit.position
			var enemy := _enemy_from_hit(hit)
			if enemy and not bool(enemy.get("dead")):
				var is_head := (hit.collider is Area3D) or (pellets == 1 and _ray_passes_head(enemy))
				if is_head:
					var head_pos: Vector3 = enemy.head_position() if enemy.has_method("head_position") else (enemy.global_position + Vector3(0.0, 1.56, 0.0))
					Fx.impact(self, head_pos, from)
					var was_armored := bool(enemy.get("helmet_armored"))
					if not played_hs:
						_play("headshot", randf_range(0.98, 1.08), -4.0)
						played_hs = true
					if enemy.has_method("take_precision_hit"):
						enemy.take_precision_hit(from)
					hit_confirmed.emit("armor" if was_armored else "head")
				else:
					Fx.impact(self, hit.position, from)
					if enemy.has_method("take_body_hit"):
						enemy.take_body_hit(dmg, from, hit.position)
					var killed_now := bool(enemy.get("dead"))
					if not played_body:
						_play("hit_confirm", randf_range(0.94, 1.08), -7.0)
						played_body = true
					if killed_now:
						hit_confirmed.emit("kill")
					else:
						hit_confirmed.emit("body")
						reward_shot(false, false)
						if equipped_weapon == "shotgun" and enemy.has_method("stagger"):
							enemy.stagger(from, 0.55)
			else:
				Fx.impact(self, hit.position, from)
				if p_i == 0 or (pellets > 1 and p_i % 3 == 0):
					AudioFx.play_impact(self, hit.position)
		Fx.tracer(self, from, end, t_col, t_width)
	if not is_weapon_suppressed():
		Fx.muzzle(self, from)


func _raycast(reach: float) -> Dictionary:
	var from := camera.global_position
	var to := from + (-camera.global_transform.basis.z) * reach
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = WORLD_LAYER | ENEMY_LAYER | HEAD_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = [self]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _enemy_from_hit(hit: Dictionary) -> Node3D:
	var collider: Object = hit.collider
	if collider is Node3D and (collider as Node).is_in_group("enemy"):
		return collider as Node3D
	if collider is Area3D:
		var parent := (collider as Node).get_parent()
		if parent is Node3D and parent.is_in_group("enemy"):
			return parent as Node3D
	return null


func _ray_passes_head(enemy: Node3D) -> bool:
	var dir := -camera.global_transform.basis.z
	var head: Vector3 = enemy.head_position() if enemy.has_method("head_position") else (enemy.global_position + Vector3(0.0, 1.56, 0.0))
	var rel := head - camera.global_position
	var along := rel.dot(dir)
	if along < 0.4:
		return false
	var closest := camera.global_position + dir * along
	var radius := 0.25 if has_upgrade("enh_headhunter") else 0.2
	return closest.distance_to(head) <= radius


func _angles_toward(point: Vector3) -> Vector2:
	var eye := global_position + Vector3(0.0, 1.58, 0.0)
	var dir := point - eye
	var aim_yaw := atan2(-dir.x, -dir.z)
	var flat_len := Vector2(dir.x, dir.z).length()
	var aim_pitch := atan2(dir.y, maxf(flat_len, 0.0001))
	aim_pitch = clampf(aim_pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
	return Vector2(aim_yaw, aim_pitch)


# yaw 0 -> planar forward (0, 0, -1). forward x up = (1, 0, 0).
func _planar_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _planar_right() -> Vector3:
	return _planar_forward().cross(Vector3.UP)


func _smoothstep(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## Where Nocturne is drawn: interpolated between the last two physics ticks so the body and
## camera glide at any frame rate instead of stepping at the 60 Hz physics rate.
func _visual_world_pos() -> Vector3:
	if not in_main_menu and _prev_phys_pos.distance_squared_to(_curr_phys_pos) < 4.0:
		return _prev_phys_pos.lerp(_curr_phys_pos, Engine.get_physics_interpolation_fraction())
	return global_position


## Planar speed in real-time units (velocity is inflated during Dead-Eye focus).
func _planar_speed_real() -> float:
	var v := Vector2(velocity.x, velocity.z).length()
	if focusing:
		v *= maxf(Engine.time_scale, 0.001)
	return v


## True while the operative should stay squared up to the camera.
func _combat_stance() -> bool:
	return (aiming or focusing or executing or is_leaping() or in_cover or prone or dead
		or Input.is_action_pressed("shoot") or Input.is_action_pressed("tag")
		or Input.is_action_pressed("execute"))


## Free-running turns the body toward its travel direction with the gun held
## low; combat input decouples upper body (tracks aim) from lower body (tracks stride).
func _update_facing(real_dt: float) -> void:
	var dt := clampf(real_dt, 0.0001, 0.05)
	if _combat_stance():
		_combat_face_t = 0.85
	else:
		_combat_face_t = maxf(0.0, _combat_face_t - dt)
	var spd := _planar_speed_real()
	var free := _combat_face_t <= 0.0 and not crouching and not dead
	var body_target := _body_yaw_world
	var body_rate := 0.0
	var torso_target := _torso_yaw_world
	var torso_rate := 0.0

	if executing and is_instance_valid(_execute_target):
		var to_t := _execute_target.global_position - global_position
		var ty := atan2(-to_t.x, -to_t.z)
		body_target = ty
		torso_target = ty
		body_rate = 28.0
		torso_rate = 32.0
	elif in_cover:
		_cover_facing_blend = lerpf(_cover_facing_blend, cover_facing, 1.0 - exp(-10.0 * dt))
		_cover_low_blend = lerpf(_cover_low_blend, 1.0 if cover_low else 0.0, 1.0 - exp(-10.5 * dt))
		# Crouch deep enough that the head (~1.35 m in the standard tuck, ~0.96 m fully
		# huddled) stays a hand's width under the cover's top edge.
		var want_depth := clampf((1.35 - (cover_top_h - 0.07)) / 0.36, 0.0, 1.0) if cover_low else 0.0
		_cover_depth = lerpf(_cover_depth, want_depth, 1.0 - exp(-8.0 * dt))
		if _body:
			_body_yaw_world = yaw + _body.rotation.y
		if cover_peeking or aiming or _cover_peek_blend > 0.08:
			torso_target = yaw
			torso_rate = 22.0
		else:
			_torso_yaw_world = _body_yaw_world
	elif prone or dead or is_leaping():
		if _body:
			_body_yaw_world = yaw + _body.rotation.y
			_torso_yaw_world = _body_yaw_world
	elif not free and _combat_face_t <= 0.0 and spd <= 0.45:
		# Crouched and still, no weapon input: the camera orbits freely; he holds his pose.
		torso_target = _body_yaw_world
		torso_rate = 9.0
	elif not free:
		# Combat / Aiming / Crouch: upper body locks smoothly onto camera aim while
		# hips & legs align organically with the travel vector (upper/lower decoupling).
		torso_target = yaw
		torso_rate = 22.0 if aiming else 16.5
		if spd > 0.45:
			var vel_yaw := atan2(-velocity.x, -velocity.z)
			var rel := wrapf(vel_yaw - yaw, -PI, PI)
			if absf(rel) > PI * 0.56:
				# Backpedaling: align lower body opposite to travel so legs stride cleanly backward.
				vel_yaw = wrapf(vel_yaw + PI, -PI, PI)
				rel = wrapf(vel_yaw - yaw, -PI, PI)
			var clamped_rel := clampf(rel, deg_to_rad(-52.0), deg_to_rad(52.0))
			body_target = wrapf(yaw + clamped_rel, -PI, PI)
			body_rate = 10.5
		else:
			var yaw_diff := wrapf(yaw - _body_yaw_world, -PI, PI)
			if absf(yaw_diff) > deg_to_rad(50.0):
				_turn_step_t = maxf(_turn_step_t, 0.26)
				_turn_step_sign = signf(yaw_diff)
				body_target = yaw
				body_rate = 8.5
			elif aiming:
				body_target = yaw
				body_rate = 7.5
	else:
		# Free locomotion: lower body follows velocity, upper body anticipates slightly into turns.
		if spd > 0.45:
			var vel_yaw := atan2(-velocity.x, -velocity.z)
			body_target = vel_yaw
			torso_target = vel_yaw
			body_rate = 8.5 if spd > WALK_SPEED * 1.1 else 10.8
			torso_rate = 12.5
		else:
			# Standing still: the camera orbits freely around him. He only turns
			# when he moves or brings the gun up.
			torso_target = _body_yaw_world
			torso_rate = 9.0

	var before_body := _body_yaw_world
	if body_rate > 0.0:
		_body_yaw_world = lerp_angle(_body_yaw_world, body_target, 1.0 - exp(-body_rate * dt))
	if torso_rate > 0.0:
		_torso_yaw_world = lerp_angle(_torso_yaw_world, torso_target, 1.0 - exp(-torso_rate * dt))
	_face_world_yaw = _body_yaw_world

	var turn_vel := wrapf(_body_yaw_world - before_body, -PI, PI) / dt
	_turn_lean = lerpf(_turn_lean, clampf(turn_vel * spd * 1.05, -10.5, 10.5), 1.0 - exp(-8.0 * dt))
	var carry_target := 1.0 if (free and not in_cover) else 0.0
	_carry = move_toward(_carry, carry_target, dt * (2.6 if carry_target > _carry else 7.2))
	var sprinting := spd > WALK_SPEED * 1.12 and is_on_floor() and not in_cover
	_sprint_amt = lerpf(_sprint_amt, 1.0 if sprinting else 0.0, 1.0 - exp(-6.5 * dt))

	var planar := Vector2(velocity.x, velocity.z)
	if focusing:
		planar *= maxf(Engine.time_scale, 0.001)
	var acc := (planar - _prev_planar) / dt
	_prev_planar = planar
	var face_fwd := Vector2(-sin(_body_yaw_world), -cos(_body_yaw_world))
	var face_right := Vector2(cos(_body_yaw_world), -sin(_body_yaw_world))
	var acc_fwd := clampf(acc.dot(face_fwd), -26.0, 26.0)
	var acc_side := clampf(acc.dot(face_right), -22.0, 22.0)
	_lean_fwd = lerpf(_lean_fwd, clampf(acc_fwd * 0.36, -9.0, 9.0), 1.0 - exp(-7.5 * dt))
	_lean_side = lerpf(_lean_side, clampf(acc_side * 0.28, -7.0, 7.0), 1.0 - exp(-7.5 * dt))
	_pivot_amt = move_toward(_pivot_amt, 0.0, dt * 3.2)
	_turn_step_t = maxf(0.0, _turn_step_t - dt)

	# Critically-damped landing absorption spring for grounded weight on touchdown.
	var k_land := 115.0
	var d_land := 19.0
	_land_vel += (-k_land * _land_dip - d_land * _land_vel) * dt
	_land_dip = clampf(_land_dip + _land_vel * dt, 0.0, 0.24)
	if _land_dip < 0.001 and absf(_land_vel) < 0.005:
		_land_dip = 0.0
		_land_vel = 0.0
	_cam_land_dip = lerpf(_cam_land_dip, 0.0, 1.0 - exp(-9.5 * dt))


func _apply_view(real_dt: float = 0.016) -> void:
	if in_main_menu:
		rotation.y = 0.0
		var cam_intro := Vector3(3.2, 2.65, 4.5)
		var tgt_intro := Vector3(0.0, 1.15, -0.3)
		var cam_hero := Vector3(0.18, 1.22, 2.85)
		var tgt_hero := Vector3(0.0, 1.12, 0.0)
		var cam_menu := Vector3(-0.62, 1.38, 2.65)
		var tgt_menu := Vector3(-0.56, 1.06, 0.0)

		var off_cam := cam_menu
		var off_tgt := tgt_menu
		if menu_cam_stage == "intro":
			var u := clampf(menu_cam_t / 4.2, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			off_cam = cam_intro.lerp(cam_hero, e)
			off_tgt = tgt_intro.lerp(tgt_hero, e)
		elif menu_cam_stage == "press_any":
			var sway := Vector3(sin(menu_cam_t * 0.45) * 0.16, cos(menu_cam_t * 0.35) * 0.04, 0.0)
			off_cam = cam_hero + sway
			off_tgt = tgt_hero
		elif menu_cam_stage == "to_menu":
			var u := clampf(menu_cam_t / 0.60, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - u, 3.0)
			off_cam = cam_hero.lerp(cam_menu, e)
			off_tgt = tgt_hero.lerp(tgt_menu, e)

		camera.global_position = global_position + off_cam
		camera.look_at(global_position + off_tgt, Vector3.UP)
		camera.rotation.z = 0.0
		return
	var dt := clampf(real_dt, 0.0001, 0.05)
	rotation.y = yaw
	var flat := _planar_forward()
	var right := _planar_right()
	var target_pivot_h := lerpf(1.60, 1.14, crouch_blend)
	var target_dist := lerpf(CAM_DISTANCE, 3.18, crouch_blend)
	var target_shoulder := (0.64 if aiming else 0.50) * shoulder_side
	var desired_peek_off := Vector3.ZERO
	if leap_phase == "freeze":
		var fe := _smoothstep(_leap_phase_t / LEAP_FREEZE_DUR)
		target_pivot_h = lerpf(1.60, 1.46, fe)
		target_dist = lerpf(CAM_DISTANCE, 3.35, fe)
	elif leap_phase == "windup":
		var we := _smoothstep(_leap_phase_t / LEAP_WINDUP_DUR)
		target_pivot_h = lerpf(1.46, 1.18, we)
		target_dist = lerpf(3.35, 3.25, we)
	elif shootdodge_air:
		target_pivot_h = 1.24
		target_dist = 3.95
	elif prone:
		target_pivot_h = 0.78
	elif in_cover:
		var vis_n := _cover_visual_normal if _cover_visual_normal.length_squared() > 0.01 else cover_normal
		var tangent := Vector3.UP.cross(vis_n).normalized() if vis_n.length_squared() > 0.01 else right
		var edge_s := cover_peek_dir if absf(cover_peek_dir) > 0.5 else (signf(cover_at_edge) if absf(cover_at_edge) > 0.5 else 0.0)
		var lead_dir := tangent * (edge_s if absf(edge_s) > 0.5 else _cover_facing_blend)
		var lead_sign := 1.0 if lead_dir.dot(right) >= 0.0 else -1.0
		var lb := _cover_low_blend
		var pb := _cover_peek_blend
		var tucked_h := lerpf(1.34, 1.12, lb)
		var peeked_h := lerpf(1.58, 1.68, lb)
		target_pivot_h = lerpf(tucked_h, peeked_h, pb)
		var tucked_dist := lerpf(3.05, 3.00, lb)
		target_dist = lerpf(tucked_dist, 2.82, pb)
		var tucked_sh := lead_sign * (lerpf(0.76, 0.68, lb) if absf(edge_s) > 0.5 else lerpf(0.58, 0.54, lb))
		var peeked_sh := lead_sign * (0.68 if aiming else 0.58)
		target_shoulder = lerpf(tucked_sh, peeked_sh, pb)
		if not cover_low and absf(edge_s) > 0.5 and pb > 0.01:
			desired_peek_off = tangent * (edge_s * 0.54 * pb)
	if executing and is_instance_valid(_execute_target):
		target_dist = 2.25
		target_shoulder = 0.56 * shoulder_side
		target_pivot_h = maxf(target_pivot_h, 1.66 if (in_cover and cover_low) else 1.62)
	elif aiming and leap_phase != "freeze" and leap_phase != "windup":
		target_dist = 1.95
		if in_cover and cover_low:
			target_pivot_h = maxf(target_pivot_h, 1.68)
		elif not (crouching or prone):
			target_pivot_h = maxf(target_pivot_h, 1.64)
		else:
			target_pivot_h += 0.08
	elif _sprint_amt > 0.05 and not in_cover:
		target_dist += 0.22 * _sprint_amt

	var cam_blend := 1.0 - exp(-12.5 * dt)
	var dist_blend := 1.0 - exp(-9.5 * dt)
	var sh_blend := 1.0 - exp(-10.5 * dt)
	_cam_pivot_h = lerpf(_cam_pivot_h, target_pivot_h, cam_blend)
	_cam_dist = lerpf(_cam_dist, target_dist, dist_blend)
	_cam_shoulder_x = lerpf(_cam_shoulder_x, target_shoulder, sh_blend)
	_cam_peek_off = _cam_peek_off.lerp(desired_peek_off, 1.0 - exp(-12.5 * dt))

	# Subtle critically-damped follow lag: weighty movement feel without making aim sluggish.
	var vis_pos := _visual_world_pos()
	if not _cam_lag_init or vis_pos.distance_squared_to(_cam_lag_ref) > 9.0:
		_cam_lag = Vector3.ZERO
		_cam_lag_ref = vis_pos
		_cam_lag_init = true
	else:
		var moved := vis_pos - _cam_lag_ref
		_cam_lag_ref = vis_pos
		_cam_lag -= moved
		var tight_aim := aiming or executing
		var lag_rate := 26.0 if tight_aim else 15.5
		_cam_lag = _cam_lag.lerp(Vector3.ZERO, 1.0 - exp(-lag_rate * dt))
		var max_h_lag := 0.025 if tight_aim else 0.13
		var max_v_lag := 0.015 if tight_aim else 0.075
		var flat_lag := Vector2(_cam_lag.x, _cam_lag.z)
		if flat_lag.length() > max_h_lag:
			flat_lag = flat_lag.normalized() * max_h_lag
			_cam_lag.x = flat_lag.x
			_cam_lag.z = flat_lag.y
		_cam_lag.y = clampf(_cam_lag.y, -max_v_lag, max_v_lag)

	# Very subtle gait vertical cadence & landing compression (silenced during ADS/execute).
	var gait_tgt := 0.0
	if not aiming and not executing and not in_cover and not prone and not is_leaping() and is_on_floor():
		gait_tgt = sin(_stride_phase * 2.0) * lerpf(0.011, 0.022, _sprint_amt) * _move_blend * (1.0 - crouch_blend * 0.5)
	_cam_gait_y = lerpf(_cam_gait_y, gait_tgt, 1.0 - exp(-14.0 * dt))

	var base_pos := vis_pos + _cam_lag + _cam_peek_off
	var pitch_lift := maxf(0.0, -pitch) * 0.24
	var eff_dist := _cam_dist * (1.0 - absf(pitch) * 0.14)
	var pivot := base_pos + Vector3(0.0, _cam_pivot_h + pitch_lift + _cam_gait_y - _cam_land_dip * 0.52, 0.0) + right * _cam_shoulder_x
	var pitched := flat * cos(pitch) + Vector3.UP * sin(pitch)
	if pitched.length_squared() < 0.0001:
		pitched = flat
	pitched = pitched.normalized()
	var target_col_dist := eff_dist
	if get_world_3d():
		var ray_end := pivot - pitched * eff_dist
		var query := PhysicsRayQueryParameters3D.create(pivot, ray_end)
		query.collision_mask = WORLD_LAYER
		query.exclude = [self]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_d := pivot.distance_to(hit.position as Vector3)
			target_col_dist = maxf(0.32, hit_d - 0.30)
	# Fast pull-in to prevent wall clipping, smooth ease-out when exiting doorways/tight spots.
	if target_col_dist < _cam_col_dist:
		_cam_col_dist = minf(target_col_dist, lerpf(_cam_col_dist, target_col_dist, 1.0 - exp(-34.0 * dt)))
	else:
		_cam_col_dist = lerpf(_cam_col_dist, target_col_dist, 1.0 - exp(-10.0 * dt))
	var desired := pivot - pitched * _cam_col_dist
	camera.global_position = desired
	var look_target := pivot + pitched * 28.0
	if look_target.distance_squared_to(desired) > 0.05:
		camera.look_at(look_target, Vector3.UP)
	var target_roll := 0.0
	if shootdodge_air:
		var de := _smoothstep(_leap_phase_t / 0.22)
		var side_dot := _dodge_dir.dot(_planar_right())
		target_roll = -side_dot * 0.085 * de
	elif not aiming and not executing and not in_cover and not prone:
		target_roll = clampf(deg_to_rad(-_turn_lean * 0.13), -0.020, 0.020) * _move_blend
	_view_roll = lerpf(_view_roll, target_roll, 1.0 - exp(-8.5 * dt))
	camera.rotation.z = _view_roll


func _update_coat_physics(dt: float, target_pitch: float, target_roll: float, target_yaw: float) -> void:
	# Critically-damped secondary cloth spring: trails naturally behind hips/legs (-X pitch -> +Z back),
	# never swinging forward through the thighs like an apron.
	var k_p := 68.0
	var d_p := 14.8
	_coat_pitch_v += (k_p * (target_pitch - _coat_pitch) - d_p * _coat_pitch_v) * dt
	_coat_pitch = clampf(_coat_pitch + _coat_pitch_v * dt, -38.0, 14.0)
	var k_r := 54.0
	var d_r := 13.0
	_coat_roll_v += (k_r * (target_roll - _coat_roll) - d_r * _coat_roll_v) * dt
	_coat_roll = clampf(_coat_roll + _coat_roll_v * dt, -16.0, 16.0)
	_coat_yaw = lerpf(_coat_yaw, clampf(target_yaw, -13.0, 13.0), 1.0 - exp(-9.0 * dt))
	if _coat_tail:
		_coat_tail.rotation_degrees = Vector3(_coat_pitch, _coat_yaw, _coat_roll)


func _animate_avatar(real_dt: float) -> void:
	if _body == null:
		return
	var dt := clampf(real_dt, 0.0001, 0.05)
	_idle_t += dt
	var breath := sin(_idle_t * 2.1)
	var target_pos := Vector3.ZERO
	var target_rot := Vector3.ZERO
	var torso_rot := Vector3.ZERO
	var pelvis_rot := Vector3.ZERO
	var body_yaw_target := 0.0
	var l_leg_x := 4.0
	var r_leg_x := -6.0
	var l_shin_x := -6.0
	var r_shin_x := -8.0
	# Negative X pitch swings the -Y hanging coat tail toward +Z (back behind the legs).
	var tail_x := -3.5 + breath * 0.7
	var tail_z := 0.0
	var tail_y := 0.0
	var head_x := clampf(pitch * 0.55, -0.45, 0.45)
	var head_y := 0.0
	var head_z := 0.0
	var l_arm_x := 14.0
	var l_arm_z := 6.0
	var l_fore_x := 28.0
	var l_leg_z := 0.0
	var r_leg_z := 0.0

	var real_vel := Vector3(velocity.x, 0.0, velocity.z)
	if focusing:
		real_vel *= maxf(Engine.time_scale, 0.001)
	var body_basis := _body.global_transform.basis if is_inside_tree() else Basis.IDENTITY
	var local_vel := body_basis.inverse() * real_vel

	if leap_phase == "freeze":
		# Smooth ease from standing into braced temporal-halt stance.
		var local_dive := global_transform.basis.inverse() * _dodge_dir
		var fe := _smoothstep(_leap_phase_t / LEAP_FREEZE_DUR)
		target_pos = Vector3(0.0, lerpf(0.0, -0.05, fe), 0.0)
		target_rot = Vector3(clampf(local_dive.z * 8.0 * fe, -10.0, 10.0), 0.0, clampf(-local_dive.x * 8.0 * fe, -10.0, 10.0))
		l_leg_x = lerpf(4.0, 18.0, fe)
		r_leg_x = lerpf(-6.0, -10.0, fe)
		l_shin_x = lerpf(-6.0, -26.0, fe)
		r_shin_x = lerpf(-8.0, -20.0, fe)
		tail_x = lerpf(-3.0, -14.0, fe)
		tail_z = clampf(-local_dive.x * 6.0 * fe, -10.0, 10.0)
		torso_rot = Vector3(lerpf(0.0, -8.0, fe), -4.0, 0.0)
		l_arm_x = lerpf(14.0, 18.0, fe)
		l_arm_z = lerpf(6.0, 8.0, fe)
		l_fore_x = lerpf(28.0, 34.0, fe)
	elif leap_phase == "windup":
		# Coiled sprint-crouch tension continuing seamlessly from freeze end values.
		var local_dive := global_transform.basis.inverse() * _dodge_dir
		var e := _smoothstep(_leap_phase_t / LEAP_WINDUP_DUR)
		target_pos = Vector3(0.0, lerpf(-0.05, -0.18, e), 0.0)
		target_rot = Vector3(
			clampf(local_dive.z * lerpf(8.0, 26.0, e), -28.0, 28.0),
			0.0,
			clampf(-local_dive.x * lerpf(8.0, 22.0, e), -24.0, 24.0)
		)
		l_leg_x = lerpf(18.0, 48.0, e)
		r_leg_x = lerpf(-10.0, 22.0, e)
		l_shin_x = lerpf(-26.0, -78.0, e)
		r_shin_x = lerpf(-20.0, -56.0, e)
		tail_x = lerpf(-14.0, -28.0, e)
		tail_z = clampf(-local_dive.x * 10.0 * e, -12.0, 12.0)
		torso_rot = Vector3(lerpf(-8.0, -24.0, e), clampf(-local_dive.x * 12.0 * e, -14.0, 14.0), -target_rot.z * 0.25)
		head_x = clampf(pitch * 0.55 + 0.14 * e, -0.45, 0.55)
		l_arm_x = lerpf(18.0, 44.0, e)
		l_arm_z = lerpf(8.0, -12.0, e)
		l_fore_x = lerpf(34.0, 46.0, e)
	elif shootdodge_air:
		# Smoothly unfold from coiled takeoff into horizontal dive extension.
		var local_dive := global_transform.basis.inverse() * _dodge_dir
		var de := _smoothstep(_leap_phase_t / 0.22)
		var ext := lerpf(0.42, 1.0, de)
		target_pos = Vector3(0.0, lerpf(-0.06, 0.38, de), 0.0)
		target_rot = Vector3(
			clampf(local_dive.z * 66.0 * ext, -70.0, 70.0),
			0.0,
			clampf(-local_dive.x * 62.0 * ext, -65.0, 65.0)
		)
		var forward_mix := clampf((local_dive.z + 1.0) * 0.5, 0.0, 1.0)
		l_leg_x = lerpf(42.0, lerpf(-26.0, 18.0, forward_mix), de)
		r_leg_x = lerpf(20.0, lerpf(-10.0, 8.0, forward_mix), de)
		l_shin_x = lerpf(-72.0, -52.0, de)
		r_shin_x = lerpf(-52.0, -22.0, de)
		# Forward/lateral dive streams the coat behind legs (-34 deg); backward dive drifts lightly (+10 deg).
		var back_dive_t := clampf((local_dive.z - 0.25) / 0.65, 0.0, 1.0)
		var dive_tail_base := lerpf(-33.0, 11.0, back_dive_t)
		tail_x = lerpf(-28.0, dive_tail_base, de) - sin(_idle_t * 18.0) * 3.0 * de
		tail_z = clampf(-local_dive.x * 14.0 * de, -14.0, 14.0)
		torso_rot = Vector3(-target_rot.x * 0.22, clampf(-local_dive.x * 16.0, -18.0, 18.0), -target_rot.z * 0.16)
		head_x = clampf(pitch * 0.55 - deg_to_rad(target_rot.x) * 0.50, -0.55, 0.65)
		head_z = clampf(-deg_to_rad(target_rot.z) * 0.42, -0.35, 0.35)
		l_arm_x = lerpf(42.0, 32.0, de)
		l_arm_z = lerpf(-12.0, -24.0, de)
		l_fore_x = lerpf(44.0, 34.0, de)
	elif dead:
		# Collapsed on the floor, slumped onto one side.
		target_pos = Vector3(0.0, 0.14, 0.42)
		target_rot = Vector3(-84.0, 0.0, 24.0)
		l_leg_x = 10.0
		r_leg_x = -4.0
		l_shin_x = -34.0
		r_shin_x = -12.0
		tail_x = -10.0
		torso_rot = Vector3(22.0, -10.0, -8.0)
		head_x = 0.55
		head_z = 0.35
		l_arm_x = 64.0
		l_arm_z = 30.0
		l_fore_x = 18.0
	elif prone:
		# Lying on the ground after a Chrono Leap, whole body & coat resting ON TOP of floor (y >= 0).
		target_pos = Vector3(0.0, 0.11, 0.48)
		target_rot = Vector3(-82.0, 0.0, 6.0)
		l_leg_x = 4.0
		r_leg_x = 2.0
		l_shin_x = -26.0
		r_shin_x = -14.0
		tail_x = -14.0
		torso_rot = Vector3(30.0, -6.0, -4.0)
		head_x = clampf(pitch * 0.45 + 0.70, -0.15, 0.95)
		l_arm_x = 78.0
		l_arm_z = 12.0
		l_fore_x = 34.0
	elif in_cover:
		# Unified continuous cover posture: blends approach glide -> shoulder-press wall brace ->
		# smooth low/high cover transition -> fluid peeking and easing back into protection.
		var cov_n := _cover_visual_normal if _cover_visual_normal.length_squared() > 0.01 else cover_normal
		var cov_tan := Vector3.UP.cross(cov_n).normalized() if cov_n.length_squared() > 0.01 else _planar_right()
		var fb := _cover_facing_blend
		var lb := _cover_low_blend
		var pb := _smoothstep(_cover_peek_blend)
		var planar_speed := _planar_speed_real()
		var cov_move := clampf(planar_speed / COVER_SLIDE_SPEED, 0.0, 1.35)
		var cov_stride := sin(_stride_phase) * minf(cov_move, 1.15) * _move_blend
		var cov_shuffle := cos(_stride_phase) * minf(cov_move, 1.15) * _move_blend

		# Under knee-high cover he huddles deeper (see _cover_depth) and turns more side-on,
		# shoulder to the wall, so the forward fold keeps his head tight to the cover.
		var dp := _cover_depth * lb
		var wall_ang := deg_to_rad(lerpf(56.0, 74.0, dp))
		# Tucked wall-brace yaw keeps back/shoulder against cover and pivots cleanly through +cov_n.
		var wall_dir := (cov_n * cos(wall_ang) + cov_tan * (fb * sin(wall_ang))).normalized()
		var wall_yaw := atan2(-wall_dir.x, -wall_dir.z)
		var edge_s := cover_peek_dir if absf(cover_peek_dir) > 0.5 else (signf(cover_at_edge) if absf(cover_at_edge) > 0.5 else 0.0)
		var edge_lean := edge_s * 4.5 if absf(edge_s) > 0.5 else 0.0

		# Tucked pose (continuous high <-> low cover via lb; leg angles tuned so boots stay planted on floor)
		var press_world := -cov_n * 0.024 * (1.0 - pb)
		var press_local := global_transform.basis.inverse() * press_world
		var tuck_pos := Vector3(press_local.x, lerpf(-0.13, -0.42, lb) + absf(cov_stride) * lerpf(0.028, 0.036, lb), press_local.z)
		var tuck_l_leg := lerpf(38.0, 80.0, lb) + cov_stride * lerpf(18.0, 14.0, lb)
		var tuck_r_leg := lerpf(28.0, 58.0, lb) - cov_stride * lerpf(18.0, 14.0, lb)
		var tuck_l_shin := lerpf(-68.0, -116.0, lb) - maxf(0.0, cov_shuffle) * 14.0
		var tuck_r_shin := lerpf(-62.0, -124.0, lb) - maxf(0.0, -cov_shuffle) * 14.0
		var tuck_torso := Vector3(lerpf(-5.0, -14.0, lb) + breath * 1.1, fb * lerpf(12.0, 10.0, lb), -fb * 4.5 + edge_lean)
		var tuck_head_x := clampf(pitch * 0.30 - lerpf(0.02, 0.08, lb), -0.38, 0.32)
		var tuck_tail := lerpf(-6.5, -16.5, lb) - minf(cov_move, 1.1) * 4.0
		var tuck_l_arm_x := 18.0
		var tuck_l_arm_z := 12.0
		var tuck_l_fore_x := 64.0
		if dp > 0.001:
			# Deep huddle: weight on the front foot, back knee down on the floor, chest folded
			# over the front thigh, hips sat back toward the wall, head bowed but eyes forward.
			var wall_local := global_transform.basis.inverse() * (-cov_n * 0.07)
			tuck_pos = tuck_pos.lerp(Vector3(tuck_pos.x + wall_local.x, -0.63 + absf(cov_stride) * 0.03, tuck_pos.z + wall_local.z + 0.07), dp)
			tuck_l_leg = lerpf(tuck_l_leg, 95.0 + cov_stride * 10.0, dp)
			tuck_r_leg = lerpf(tuck_r_leg, 54.0 - cov_stride * 10.0, dp)
			tuck_l_shin = lerpf(tuck_l_shin, -150.0, dp)
			tuck_r_shin = lerpf(tuck_r_shin, -152.0, dp)
			tuck_torso = tuck_torso.lerp(Vector3(-46.0 + breath * 1.2, fb * 6.0, -fb * 3.0 + edge_lean), dp)
			tuck_head_x = lerpf(tuck_head_x, clampf(pitch * 0.25, -0.2, 0.25) + 0.16, dp)
			tuck_tail = lerpf(tuck_tail, -24.0, dp)
			tuck_l_arm_x = lerpf(tuck_l_arm_x, 38.0, dp)
			tuck_l_arm_z = lerpf(tuck_l_arm_z, 10.0, dp)
			tuck_l_fore_x = lerpf(tuck_l_fore_x, 70.0, dp)

		# Peeked pose (low cover rises over lip; high cover leans around corner edge)
		var lean_world := cov_tan * (edge_s * 0.50 * pb) if (not cover_low and absf(edge_s) > 0.5) else Vector3.ZERO
		var lean_local := global_transform.basis.inverse() * lean_world
		var peek_pos := Vector3(lean_local.x, lerpf(-0.06, -0.02, lb), lean_local.z)
		var peek_l_leg := lerpf(14.0, 12.0, lb)
		var peek_r_leg := lerpf(-12.0, -10.0, lb)
		var peek_l_shin := lerpf(-20.0, -14.0, lb)
		var peek_r_shin := lerpf(-16.0, -10.0, lb)
		var tilt_sign := signf(lean_local.x) if absf(lean_local.x) > 0.02 else 0.0
		var peek_torso := Vector3(lerpf(-6.0, -8.0, lb), lerpf(-6.0, -8.0, lb), -tilt_sign * 14.0 * pb * (1.0 - lb))
		var peek_head_x := clampf(pitch * 0.55, -0.45, 0.45)
		var peek_tail := lerpf(-8.0, -9.0, lb)

		# Smoothly blend tucked <-> peeked
		var cov_world_yaw := lerp_angle(wall_yaw, yaw, pb)
		target_pos = tuck_pos.lerp(peek_pos, pb)
		l_leg_x = lerpf(tuck_l_leg, peek_l_leg, pb)
		r_leg_x = lerpf(tuck_r_leg, peek_r_leg, pb)
		l_shin_x = lerpf(tuck_l_shin, peek_l_shin, pb)
		r_shin_x = lerpf(tuck_r_shin, peek_r_shin, pb)
		torso_rot = tuck_torso.lerp(peek_torso, pb)
		head_x = lerpf(tuck_head_x, peek_head_x, pb)
		tail_x = lerpf(tuck_tail, peek_tail, pb)
		tail_z = clampf(-local_vel.x * 1.4, -10.0, 10.0)
		l_arm_x = lerpf(tuck_l_arm_x, 14.0, pb)
		l_arm_z = lerpf(tuck_l_arm_z, 6.0, pb)
		l_fore_x = lerpf(tuck_l_fore_x, 26.0, pb)

		# During athletic approach glide from afar, blend smoothly from forward run-in into wall-brace!
		if cover_entering and pb < 0.2 and planar_speed > 0.6:
			var ab := _smoothstep(clampf((_cover_approach_blend - 0.35) / 0.65, 0.0, 1.0))
			var run_yaw := atan2(-velocity.x, -velocity.z)
			cov_world_yaw = lerp_angle(run_yaw, cov_world_yaw, ab)
			var app_stride := sin(_stride_phase) * clampf(planar_speed / WALK_SPEED, 0.0, 1.2)
			var app_pos := Vector3(0.0, -0.10 + absf(app_stride) * 0.035, 0.0)
			target_pos = app_pos.lerp(target_pos, ab)
			l_leg_x = lerpf(app_stride * 42.0, l_leg_x, ab)
			r_leg_x = lerpf(-app_stride * 42.0, r_leg_x, ab)
			l_shin_x = lerpf(-28.0 - maxf(0.0, cos(_stride_phase)) * 34.0, l_shin_x, ab)
			r_shin_x = lerpf(-28.0 - maxf(0.0, -cos(_stride_phase)) * 34.0, r_shin_x, ab)
			torso_rot = Vector3(-16.0, -app_stride * 8.0, 0.0).lerp(torso_rot, ab)
			tail_x = lerpf(-26.0, tail_x, ab)
		body_yaw_target = wrapf(cov_world_yaw - yaw, -PI, PI)
	elif not is_on_floor() and _air_t > 0.10:
		# Jump / fall: knees tucked, coat trailing backward in the slipstream, arm out for balance.
		var rise := clampf(velocity.y / 5.7, -1.0, 1.0)
		body_yaw_target = wrapf(_body_yaw_world - yaw, -PI, PI)
		target_pos = Vector3(0.0, 0.04, 0.0)
		l_leg_x = lerpf(18.0, 40.0, maxf(rise, 0.0))
		r_leg_x = lerpf(-14.0, 6.0, maxf(rise, 0.0))
		l_shin_x = -lerpf(30.0, 70.0, maxf(rise, 0.0))
		r_shin_x = -lerpf(14.0, 36.0, maxf(rise, 0.0))
		tail_x = -14.0 - maxf(-rise, 0.0) * 16.0
		tail_z = clampf(-local_vel.x * 1.4, -12.0, 12.0)
		torso_rot = Vector3(-6.0, clampf(rad_to_deg(wrapf(_torso_yaw_world - _body_yaw_world, -PI, PI)), -48.0, 48.0), 0.0)
		l_arm_x = 30.0
		l_arm_z = 22.0
		l_fore_x = 36.0
	else:
		# Grounded locomotion with smooth stand <-> crouch blending, upper/lower body decoupling,
		# foot-planted stride kinematics, hip counter-twist, turn-in-place step, and natural coat billow.
		body_yaw_target = wrapf(_body_yaw_world - yaw, -PI, PI)
		var torso_aim_twist := clampf(rad_to_deg(wrapf(_torso_yaw_world - _body_yaw_world, -PI, PI)), -54.0, 54.0)
		var cb := _smoothstep(crouch_blend)
		var planar_speed := _planar_speed_real()
		var ref_spd := lerpf(WALK_SPEED, CROUCH_SPEED, cb)
		var move_ratio := clampf(planar_speed / maxf(ref_spd, 0.5), 0.0, 1.6)
		var run := _sprint_amt * (1.0 - cb)
		var face_fwd := Vector3(-sin(_body_yaw_world), 0.0, -cos(_body_yaw_world))
		var face_right := Vector3(cos(_body_yaw_world), 0.0, -sin(_body_yaw_world))
		var v_dir := Vector3(velocity.x, 0.0, velocity.z).normalized() if planar_speed > 0.05 else Vector3.ZERO
		var fwd_amt := v_dir.dot(face_fwd)
		var side_amt := v_dir.dot(face_right)
		var mv := _move_blend

		# Idle / planted stance (blended seamlessly with crouch_blend; boots planted on floor)
		var idle_l_leg := lerpf(10.0 if aiming else 4.0, 60.0, cb)
		var idle_r_leg := lerpf(-10.0 if aiming else -6.0, 44.0, cb)
		var idle_l_shin := lerpf(-10.0 if aiming else -6.0, -102.0, cb)
		var idle_r_shin := lerpf(-6.0 if aiming else -8.0, -104.0, cb)
		var idle_y := lerpf(breath * 0.006, -0.30 + breath * 0.004, cb)
		var long_gun := _gun_butt_z > 0.05
		var aim_lean := (-6.0 if long_gun else -5.0) if (aiming or executing) else 0.0
		var aim_blade := (-12.0 if long_gun else -3.0) if (aiming or executing) else -4.0
		var idle_torso := Vector3(lerpf(breath * (0.6 if aiming else 1.4) + aim_lean, -18.0 + breath * 0.8, cb), aim_blade + torso_aim_twist, 0.0)
		var idle_l_arm_x := lerpf(12.0 + breath * 1.5, 18.0, cb)
		var idle_l_arm_z := lerpf(6.0, 8.0, cb)
		var idle_l_fore_x := lerpf(26.0, 44.0, cb)

		# Turn-in-place foot shuffle when rotating camera past stationary hips
		if _turn_step_t > 0.001 and mv < 0.25:
			var ts := sin(clampf(_turn_step_t / 0.26, 0.0, 1.0) * PI)
			idle_l_leg += ts * 14.0 * _turn_step_sign
			idle_r_leg -= ts * 12.0 * _turn_step_sign
			idle_l_shin -= ts * 18.0
			idle_r_shin -= ts * 14.0
			idle_y += ts * 0.018

		# Moving stride pose (matched to ground displacement _stride_phase)
		var stride_sign := -1.0 if fwd_amt < -0.35 else 1.0
		var ph := _stride_phase * stride_sign
		var stride := sin(ph) * minf(move_ratio, 1.25)
		var cph := cos(ph)
		var stand_swing := lerpf(33.0, 50.0, run) * (0.42 + 0.58 * absf(fwd_amt))
		var mv_l_leg := lerpf(stride * stand_swing, 58.0 + stride * 20.0, cb)
		var mv_r_leg := lerpf(-stride * stand_swing, 42.0 - stride * 20.0, cb)
		var knee_amp := minf(move_ratio, 1.15) * lerpf(1.0, 1.45, run)
		var stand_l_shin := -clampf(6.0 + maxf(0.0, cph) * 44.0 * knee_amp + maxf(0.0, -sin(ph)) * 18.0 * knee_amp, 4.0, 84.0)
		var stand_r_shin := -clampf(6.0 + maxf(0.0, -cph) * 44.0 * knee_amp + maxf(0.0, sin(ph)) * 18.0 * knee_amp, 4.0, 84.0)
		var crouch_l_shin := -100.0 - maxf(0.0, cph) * 18.0 * minf(move_ratio, 1.15)
		var crouch_r_shin := -100.0 - maxf(0.0, -cph) * 18.0 * minf(move_ratio, 1.15)
		var mv_l_shin := lerpf(stand_l_shin, crouch_l_shin, cb)
		var mv_r_shin := lerpf(stand_r_shin, crouch_r_shin, cb)
		var mv_y := lerpf(absf(sin(ph)) * lerpf(0.028, 0.052, run) * minf(move_ratio, 1.0) - run * 0.036, -0.30 + absf(sin(ph)) * 0.022 * minf(move_ratio, 1.0), cb)
		var lean_pitch := lerpf(lerpf(-5.0, -15.5, run) * minf(move_ratio, 1.2) * (1.0 if fwd_amt >= -0.2 else -0.45), -18.0, cb)
		var counter_twist := -stride * lerpf(7.5, 11.5, run) * (1.0 - cb * 0.35)
		var mv_torso := Vector3(lean_pitch - _lean_fwd * 0.85, torso_aim_twist + counter_twist, -_lean_side * 0.35)
		var mv_l_arm_x := lerpf(10.0 - stride * lerpf(28.0, 52.0, run), 20.0 - stride * 14.0, cb)
		var mv_l_arm_z := lerpf(7.0 + run * 4.0, 8.0, cb)
		var mv_l_fore_x := lerpf(28.0 + maxf(0.0, -stride) * 20.0 + run * 40.0, 44.0, cb)

		l_leg_x = lerpf(idle_l_leg, mv_l_leg, mv)
		r_leg_x = lerpf(idle_r_leg, mv_r_leg, mv)
		l_leg_z = side_amt * sin(ph) * 11.0 * minf(move_ratio, 1.0) * mv * (1.0 - cb * 0.5)
		r_leg_z = -l_leg_z
		l_shin_x = lerpf(idle_l_shin, mv_l_shin, mv)
		r_shin_x = lerpf(idle_r_shin, mv_r_shin, mv)
		target_pos = Vector3(0.0, lerpf(idle_y, mv_y, mv), 0.0)
		torso_rot = idle_torso.lerp(mv_torso, mv)
		torso_rot.x -= _lean_fwd * (1.0 - mv) * 0.55
		# Grounded pivot lean & athletic turn banking
		var bank_z := -_turn_lean - side_amt * 3.2 * minf(move_ratio, 1.0) * mv - _lean_side * 0.40
		target_rot = Vector3(_pivot_amt * 4.5, 0.0, clampf(bank_z, -14.0, 14.0))
		pelvis_rot = Vector3(
			0.0,
			stride * lerpf(5.5, 9.5, run) * mv * (1.0 - cb * 0.4),
			cph * lerpf(2.0, 3.8, run) * mv * (1.0 - cb * 0.5)
		)
		l_arm_x = lerpf(idle_l_arm_x, mv_l_arm_x, mv)
		l_arm_z = lerpf(idle_l_arm_z, mv_l_arm_z, mv)
		l_fore_x = lerpf(idle_l_fore_x, mv_l_fore_x, mv)

		# Overcoat target billow: NEGATIVE X pitch trails backward (+Z) behind the legs!
		var fwd_spd := clampf(-local_vel.z, -5.0, 10.5)
		var speed_billow := 0.0
		if fwd_spd >= 0.0:
			speed_billow = -clampf(fwd_spd / SPRINT_SPEED, 0.0, 1.15) * 29.0
			var flutter := (sin(_idle_t * 12.5) * 2.2 + sin(_idle_t * 20.5) * 1.0) * (0.25 + 0.75 * run) * mv
			speed_billow -= absf(stride) * 3.8 * mv + flutter
		else:
			# Backpedaling: coat stays draped naturally near hips (never swinging forward like an apron).
			speed_billow = clampf(-fwd_spd * 0.65, 0.0, 2.5)
		var crouch_tail := lerpf(0.0, -20.0, cb)
		var brake_tail := clampf(-_lean_fwd * 0.55, -4.0, 2.5)
		tail_x = clampf(-3.5 + breath * 0.7 + speed_billow + crouch_tail + brake_tail, -36.5, 2.0)
		tail_z = clampf(-local_vel.x * 1.55 + _turn_lean * 0.95, -15.0, 15.0)
		tail_y = clampf(-_turn_lean * 0.85 - stride * 3.5 * mv, -12.0, 12.0)

		# Head glance tracks camera aim when free-running/idle; locks smoothly down sights in combat.
		head_x = clampf(pitch * 0.55 - deg_to_rad(lean_pitch * mv) * 0.35, -0.45, 0.55)
		if _carry < 0.5:
			head_x = clampf(pitch * 0.55, -0.45, 0.45)
			head_y = clampf(wrapf(yaw - _torso_yaw_world, -PI, PI), deg_to_rad(-28.0), deg_to_rad(28.0))
		else:
			head_y = clampf(wrapf(yaw - _torso_yaw_world, -PI, PI), deg_to_rad(-48.0), deg_to_rad(48.0))

	# Apply grounded landing knee compression on top of standing/moving posture.
	if _land_dip > 0.002 and not prone and not dead and not shootdodge_air:
		var lf := clampf(_land_dip / 0.14, 0.0, 1.2)
		l_leg_x += lf * 24.0
		r_leg_x += lf * 20.0
		l_shin_x -= lf * 40.0
		r_shin_x -= lf * 36.0
		torso_rot.x -= lf * 8.0
	target_pos.y -= _land_dip

	var blend_rate := 14.5 if in_cover else 11.5
	var blend := 1.0 - exp(-blend_rate * dt)
	_body_pose_pos = _body_pose_pos.lerp(target_pos, blend)
	var vis_off := _visual_world_pos() - global_position
	var local_vis_off := global_transform.basis.inverse() * vis_off if (not in_main_menu and vis_off.length_squared() < 4.0) else Vector3.ZERO
	_body.position = _body_pose_pos + local_vis_off
	if in_main_menu:
		_body.rotation_degrees.x = lerpf(_body.rotation_degrees.x, 0.0, blend)
		_body.rotation_degrees.z = lerpf(_body.rotation_degrees.z, 0.0, blend)
	else:
		var keep_y := _body.rotation.y
		_body.rotation_degrees = _body.rotation_degrees.lerp(target_rot, blend)
		if in_cover or prone or dead or is_leaping():
			_body.rotation.y = lerp_angle(keep_y, body_yaw_target, blend)
		else:
			# Lower-body facing is already smoothed in world space by _update_facing.
			_body.rotation.y = body_yaw_target
	if _pelvis:
		_pelvis.rotation_degrees = _pelvis.rotation_degrees.lerp(pelvis_rot, blend)
	if _torso:
		_torso.rotation_degrees = _torso.rotation_degrees.lerp(torso_rot, blend)
	if _left_leg:
		_left_leg.rotation_degrees.x = lerpf(_left_leg.rotation_degrees.x, l_leg_x, blend)
		_left_leg.rotation_degrees.z = lerpf(_left_leg.rotation_degrees.z, l_leg_z, blend)
	if _right_leg:
		_right_leg.rotation_degrees.x = lerpf(_right_leg.rotation_degrees.x, r_leg_x, blend)
		_right_leg.rotation_degrees.z = lerpf(_right_leg.rotation_degrees.z, r_leg_z, blend)
	if _left_shin:
		_left_shin.rotation_degrees.x = lerpf(_left_shin.rotation_degrees.x, l_shin_x, blend)
	if _right_shin:
		_right_shin.rotation_degrees.x = lerpf(_right_shin.rotation_degrees.x, r_shin_x, blend)
	_update_coat_physics(dt, tail_x, tail_z, tail_y)
	if (aiming or executing) and not prone and not dead and not is_leaping() and not reloading and (not in_cover or _cover_peek_blend > 0.5):
		if _gun_butt_z > 0.05:
			# Cheek down onto the stock.
			head_x -= 0.22
			head_z -= 0.15
		else:
			head_x -= 0.05
	if _head_mesh:
		_head_mesh.rotation.x = lerpf(_head_mesh.rotation.x, head_x, blend)
		_head_mesh.rotation.y = lerpf(_head_mesh.rotation.y, head_y, blend)
		_head_mesh.rotation.z = lerpf(_head_mesh.rotation.z, head_z, blend)
	if _gun:
		var hold := GUN_HOLD_POS
		var torso_space := false
		if leap_phase == "freeze":
			hold = GUN_HOLD_POS + Vector3(0.0, -0.04, 0.0)
		elif leap_phase == "windup":
			var wp := clampf(_leap_phase_t / LEAP_WINDUP_DUR, 0.0, 1.0)
			var e := wp * wp * (3.0 - 2.0 * wp)
			hold = GUN_HOLD_POS + Vector3(0.0, lerpf(-0.04, -0.16, e), -0.04)
		elif prone:
			hold = Vector3(0.22, 1.46, -0.14)
		elif in_cover:
			# Tucked: compressed ready, gun in close to the chest. Peeking: up and aimed.
			var tuck_h := Vector3(0.16, lerpf(1.02, 1.00, _cover_low_blend), -0.20)
			if _torso:
				tuck_h = _torso.transform * (Vector3(0.10, 0.08, -0.24) if _gun_butt_z > 0.05 else Vector3(0.05, 0.16, -0.27))
			hold = tuck_h.lerp(_aim_hold(), _smoothstep(_cover_peek_blend))
			torso_space = true
		elif shootdodge_air:
			var local_dive := global_transform.basis.inverse() * _dodge_dir
			var fwd_dive := clampf(-local_dive.z, 0.0, 1.0)
			hold = Vector3(0.24, lerpf(1.20, 1.44, fwd_dive), lerpf(-0.34, -0.16, fwd_dive))
		elif reloading:
			var rp := get_reload_progress()
			var dip := sin(rp * PI)
			var seat_jolt := sin(clampf((rp - 0.62) / 0.16, 0.0, 1.0) * PI) * 0.045
			hold = Vector3(lerpf(0.22, 0.06, dip), lerpf(1.20, 1.08, dip) + seat_jolt - crouch_blend * 0.22, lerpf(-0.34, -0.26, dip))
		elif aiming or executing:
			hold = _aim_hold() + Vector3(0.0, breath * 0.003, 0.0)
			torso_space = true
		else:
			hold = GUN_HOLD_POS + Vector3(0.0, lerpf(breath * 0.006, -0.26 + breath * 0.004, crouch_blend), lerpf(0.0, -0.05, crouch_blend))
			if _carry > 0.0:
				var two_h := equipped_weapon in ["smg", "shotgun", "rifle", "coilgun"]
				var low := Vector3(0.18, 1.06, -0.24) if two_h else Vector3(0.26, 0.98, -0.12)
				var sway := sin(_stride_phase) * 0.045 * minf(_planar_speed_real() / WALK_SPEED, 1.2) * _move_blend
				low += Vector3(0.0, absf(sway) * 0.3, -sway if not two_h else 0.0)
				hold = hold.lerp(low, _smoothstep(_carry))
			var ccb := _smoothstep(crouch_blend)
			if ccb > 0.001 and _torso:
				# Crouched: compressed ready, gun in at the chest, ready to punch out.
				var comp := _torso.transform * (Vector3(0.10, 0.20, -0.26) if _gun_butt_z > 0.05 else Vector3(0.05, 0.27, -0.30))
				hold = hold.lerp(comp, ccb)
				torso_space = ccb > 0.5
		# Rotate gun hold offset with upper-body torso twist so arms & IK track decoupled hips cleanly.
		if _torso and not in_main_menu and not prone and not dead and not in_cover and not torso_space:
			var twist_y := _torso.rotation.y
			if absf(twist_y) > 0.01:
				var hz := Vector3(hold.x, 0.0, hold.z).rotated(Vector3.UP, twist_y)
				hold.x = hz.x
				hold.z = hz.z
		_gun.visible = true
		_gun.position = _gun.position.lerp(hold, blend)
		if _melee_t >= 0.0 and _melee_style != "hook":
			var mp := _melee_pose()
			_gun.position = hold.lerp(mp["pos"] as Vector3, float(mp["w"]))
	if _melee_t >= 0.0 and _torso:
		var mp2 := _melee_pose()
		_torso.rotation_degrees.y += float(mp2["twist"]) * minf(1.0, blend * 6.0)
		_torso.rotation_degrees.x -= float(mp2["lean"]) * minf(1.0, blend * 6.0)

	var two_handed := equipped_weapon in ["smg", "shotgun", "rifle", "coilgun"]
	_l_arm_free = _l_arm_free.lerp(Vector3(l_arm_x, 0.0, l_arm_z), blend)
	_l_fore_free = _l_fore_free.lerp(Vector3(l_fore_x, 0.0, 0.0), blend)
	if not two_handed:
		if _left_arm:
			_left_arm.rotation_degrees = _l_arm_free
		if _left_forearm:
			_left_forearm.rotation_degrees = _l_fore_free
	# Handguns go two-handed whenever the gun is up or tucked (aim, cover, crouch); the
	# off hand swings free while walking, sprinting, diving and leaping.
	var want_support := 0.0
	if not two_handed and not reloading and _melee_t < 0.0 and not prone and not dead and not shootdodge_air and not is_leaping() and not in_main_menu:
		if aiming or executing or in_cover or crouch_blend > 0.5:
			want_support = 1.0
	_support_w = move_toward(_support_w, want_support, dt * (6.5 if want_support > _support_w else 5.0))


## Where the gun sits when it is up and aimed (body-local). Handguns: a two-handed
## isosceles push-out, arms just short of locked, sights under the eye line. Long guns:
## butt pad seated in the right shoulder pocket. Arms pivot at the shoulders with the
## aim pitch, and everything rides on the torso's lean and twist.
func _aim_hold() -> Vector3:
	if _torso == null:
		return Vector3(0.24, 1.38, -0.40)
	var pt := clampf(pitch, -1.1, 1.1)
	if _gun_butt_z > 0.05:
		var pocket := Vector3(0.115, 0.455, -0.07)
		var dir := Vector3(0.0, sin(pt), -cos(pt))
		return _torso.transform * (pocket + dir * _gun_butt_z + Vector3(0.0, -0.01, 0.0))
	var off := Vector3(0.07, 0.19, -0.50).rotated(Vector3.RIGHT, pt * 0.9)
	return _torso.transform * (Vector3(0.0, 0.375, 0.0) + off)


## Gun orientation tucked behind cover: compressed ready, muzzle angled down and across,
## relative to the (possibly deeply hunched) torso.
func _cover_tuck_quat() -> Quaternion:
	var long_gun := _gun_butt_z > 0.05
	var rel := Quaternion.from_euler(Vector3(deg_to_rad(-48.0 if long_gun else -36.0), deg_to_rad(_cover_facing_blend * (-24.0 if long_gun else -14.0)), 0.0))
	if _torso == null:
		return rel
	return Quaternion(_torso.transform.basis.orthonormalized()) * rel


func _aim_weapon() -> void:
	if _gun == null:
		return
	if reloading:
		var rp := get_reload_progress()
		var dip := sin(rp * PI)
		var rack := sin(clampf((rp - 0.72) / 0.22, 0.0, 1.0) * PI)
		var rel_rot := Vector3(lerpf(-8.0, -34.0, dip) + rack * 10.0, lerpf(0.0, 42.0, dip), lerpf(0.0, 32.0, dip))
		_gun.rotation_degrees = _gun.rotation_degrees.lerp(rel_rot, 0.32)
	elif in_cover and _cover_peek_blend < 0.08:
		_gun.quaternion = _gun.quaternion.normalized().slerp(_cover_tuck_quat(), 0.25)
	else:
		var view_fwd := -camera.global_transform.basis.z
		var aim := camera.global_position + view_fwd * 40.0
		var hit := _raycast(40.0) if get_world_3d() else {}
		if executing and is_instance_valid(_execute_target) and _execute_target.has_method("head_position"):
			hit = {"position": _execute_target.head_position()}
		# Ignore hits on geometry right at (or behind) the muzzle, such as the lip
		# of the cover being peeked over; they would fold the gun back at the head.
		if not hit.is_empty() and ((hit.position as Vector3) - _gun.global_position).dot(view_fwd) > 1.2:
			aim = hit.position
		# Never let the barrel point back into the operative's chest (use decoupled torso forward!).
		var chest_fwd := -_torso.global_transform.basis.z if _torso else (-_body.global_transform.basis.z if _body else view_fwd)
		var to_aim := (aim - _gun.global_position)
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.0001 and to_aim.normalized().dot(Vector3(chest_fwd.x, 0.0, chest_fwd.z).normalized()) < 0.15:
			aim = _gun.global_position + Vector3(chest_fwd.x, 0.0, chest_fwd.z).normalized() * 10.0 + Vector3(0.0, view_fwd.y * 10.0, 0.0)
		if _gun.global_position.distance_squared_to(aim) > 0.04:
			_gun.look_at(aim, Vector3.UP)
		_gun.rotate_object_local(Vector3.RIGHT, _kick * 0.14)
		if in_cover and _cover_peek_blend < 0.99:
			_gun.quaternion = _cover_tuck_quat().slerp(_gun.quaternion.normalized(), _smoothstep(_cover_peek_blend))
		elif _carry > 0.001:
			var two_h := equipped_weapon in ["smg", "shotgun", "rifle", "coilgun"]
			var carry_rot := Vector3(deg_to_rad(-34.0), deg_to_rad(28.0), deg_to_rad(-10.0)) if two_h else Vector3(deg_to_rad(-62.0), deg_to_rad(6.0), 0.0)
			var carry_q := Quaternion.from_euler(carry_rot)
			var ccb := _smoothstep(crouch_blend)
			if ccb > 0.001 and _torso:
				# Crouched compressed ready: muzzle angled down in front of the knees.
				var comp_q := Quaternion(_torso.transform.basis.orthonormalized()) * Quaternion.from_euler(Vector3(deg_to_rad(-40.0 if two_h else -32.0), deg_to_rad(10.0 if two_h else 0.0), 0.0))
				carry_q = carry_q.slerp(comp_q, ccb)
			_gun.quaternion = _gun.quaternion.normalized().slerp(carry_q, _smoothstep(_carry))
	if _melee_t >= 0.0 and _melee_style != "hook":
		var mp := _melee_pose()
		var mq := Quaternion.from_euler((mp["rot"] as Vector3) * (PI / 180.0))
		_gun.quaternion = _gun.quaternion.normalized().slerp(mq, float(mp["w"]))
	if _torso and _right_arm and _right_forearm:
		var inv_torso := _torso.transform.affine_inverse()
		var r_grip := inv_torso * (_gun.transform * Vector3(0.0, -0.05, 0.03))
		PropUtil.pose_arm_ik(_right_arm, _right_forearm, r_grip, Vector3(0.42, -0.85, 0.45))
		var two_handed := equipped_weapon in ["smg", "shotgun", "rifle", "coilgun"]
		if reloading and _left_arm and _left_forearm:
			var rp := get_reload_progress()
			var mag_pull := sin(clampf(rp / 0.52, 0.0, 1.0) * PI)
			var mag_local := Vector3(-0.02, -0.09 - mag_pull * 0.16, 0.02)
			var l_mag := inv_torso * (_gun.transform * mag_local)
			PropUtil.pose_arm_ik(_left_arm, _left_forearm, l_mag, Vector3(-0.42, -0.85, 0.45))
		elif two_handed and _left_arm and _left_forearm and not (_melee_t >= 0.0 and _melee_style == "hook"):
			var l_forend := inv_torso * (_gun.transform * Vector3(0.0, -0.02, -0.15))
			PropUtil.pose_arm_ik(_left_arm, _left_forearm, l_forend, Vector3(-0.55, -0.80, 0.25))
		elif not two_handed and _support_w > 0.001 and _left_arm and _left_forearm and not (_melee_t >= 0.0 and _melee_style == "hook"):
			# Support hand wraps the firing hand on the grip (isosceles / compressed ready).
			var free_a := _left_arm.quaternion.normalized()
			var free_f := _left_forearm.quaternion.normalized()
			var l_sup := inv_torso * (_gun.transform * Vector3(-0.032, -0.072, 0.018))
			PropUtil.pose_arm_ik(_left_arm, _left_forearm, l_sup, Vector3(-0.42, -0.85, 0.45))
			if _support_w < 0.999:
				var sw := _smoothstep(_support_w)
				_left_arm.quaternion = free_a.slerp(_left_arm.quaternion.normalized(), sw)
				_left_forearm.quaternion = free_f.slerp(_left_forearm.quaternion.normalized(), sw)
		if _melee_t >= 0.0 and _melee_style == "hook" and _left_arm and _left_forearm:
			# Left hook: drive the fist from the guard through the jaw line.
			var hp := _melee_pose()
			var guard := Vector3(-0.22, 1.30, -0.22)
			var fist := guard.lerp(hp["pos"] as Vector3, float(hp["w"]))
			PropUtil.pose_arm_ik(_left_arm, _left_forearm, inv_torso * fist, Vector3(-0.85, -0.55, 0.25))


func _build_avatar() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var parts := PropUtil.build_player_body(_body, equipped_weapon)
	_left_leg = parts.get("left_leg") as Node3D
	_right_leg = parts.get("right_leg") as Node3D
	_left_shin = parts.get("left_shin") as Node3D
	_right_shin = parts.get("right_shin") as Node3D
	_pelvis = parts.get("pelvis") as Node3D
	_torso = parts.get("torso") as Node3D
	_coat_tail = parts.get("coat_tail") as Node3D
	_left_arm = parts.get("left_arm") as Node3D
	_right_arm = parts.get("right_arm") as Node3D
	_left_forearm = parts.get("left_forearm") as Node3D
	_right_forearm = parts.get("right_forearm") as Node3D
	_head_mesh = parts.get("head") as Node3D
	_gun = parts.get("gun") as Node3D
	_muzzle = _gun.get_node("Muzzle") as Marker3D
	_measure_gun_butt()


func _build_audio() -> void:
	for clip in [
		"tag", "deny", "shot", "headshot", "hurt", "execute",
		"shot_pistol", "shot_smg", "shot_shotgun", "shot_magnum", "shot_rifle", "shot_coilgun",
		"hit_confirm", "casing_clink", "dry_fire", "reload_start", "reload_finish",
		"melee_swing", "melee_hit", "melee_punch", "bell", "gas_hiss"
	]:
		var stream := load("res://assets/sfx/%s.wav" % clip)
		if stream:
			_streams[clip] = stream
	for i in 10:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_audio.append(player)


func _play_weapon_shot(weapon_id: String, volume_db: float) -> void:
	var clip := "shot_" + weapon_id
	if not _streams.has(clip):
		clip = "shot"
	var p := AudioFx.temporal_pitch(randf_range(0.95, 1.05))
	if is_weapon_suppressed(weapon_id):
		# Subsonic suppressed report: a low, muffled cough rather than a crack.
		p *= 0.62
		volume_db -= 9.0
	_play(clip, p, volume_db)


## True when the weapon is fitted with a suppressor (guards never hear it).
func is_weapon_suppressed(weapon_id: String = "") -> bool:
	var wid := equipped_weapon if weapon_id.is_empty() else weapon_id
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(wid, {})
	return bool(wspec.get("suppressed", false))


## How far away dormant guards can hear Nocturne's footsteps right now (metres).
## Crouching, hugging cover, standing still and being airborne are all silent.
func footstep_noise_radius() -> float:
	if dead or prone or executing or in_cover or crouching or is_leaping() or not is_on_floor():
		return 0.0
	var speed := _planar_speed_real()
	if speed < 0.6:
		return 0.0
	if speed > WALK_SPEED + 0.6:
		return SPRINT_NOISE_RADIUS
	return WALK_NOISE_RADIUS * clampf(speed / WALK_SPEED, 0.5, 1.0)


func _play(stream_name: String, pitch_shift: float, volume_db: float) -> void:
	if not _streams.has(stream_name) or _audio.is_empty():
		return
	var voice := _audio[_audio_i]
	_audio_i = (_audio_i + 1) % _audio.size()
	voice.stream = _streams[stream_name]
	voice.pitch_scale = pitch_shift
	voice.volume_db = volume_db
	voice.play()
