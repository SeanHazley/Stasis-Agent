extends SceneTree

const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const _MainMenu := preload("res://scripts/main_menu.gd")
const _RunConfig := preload("res://scripts/run_config.gd")
const _Grenade := preload("res://scripts/grenade.gd")
const _StyleChecks := preload("res://tests/style_checks.gd")
const _TexGen := preload("res://scripts/tex_gen.gd")
const _SaveManager := preload("res://scripts/save_manager.gd")
const _LevelDressing := preload("res://scripts/level_dressing.gd")
const _StoryPenthouse := preload("res://scripts/story_penthouse_level.gd")
const _StoryCutscene := preload("res://scripts/story_cutscene.gd")
const _WeaponPickup := preload("res://scripts/weapon_pickup.gd")

class _MockMatchProbe extends Node:
	var new_game_calls: int = 0
	var load_game_calls: int = 0
	var last_load_path: String = ""
	var load_result: bool = true

	func start_new_game(save_path: String = "") -> void:
		new_game_calls += 1

	func load_saved_game(path: String = "") -> bool:
		load_game_calls += 1
		last_load_path = path
		return load_result

var _fails: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	var player := PLAYER_SCENE.instantiate()
	# Disabled so the probe drives it by hand, but kept in the physics space so the
	# hand-driven _move() calls can still move_and_slide().
	(player as CollisionObject3D).disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var enemies: Array[Node] = []
	for i in 4:
		var enemy := ENEMY_SCENE.instantiate()
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(enemy)
		enemies.append(enemy)
	call_deferred("_run", player, enemies)


func _run(player: Node, enemies: Array) -> void:
	await physics_frame
	await _check_marks(player, enemies)
	_check_gauge(player, enemies)
	_check_execute(player, enemies)
	_check_bullet_time(player)
	_check_shootdodge(player)
	_check_gels_store_and_timestop(player, enemies)
	_check_menu_config_and_customization(player)
	_check_enemy_flinch()
	_check_grenadier_and_grenade(player)
	await _check_crouch_and_cover(player)
	_check_aim_and_camera(player)
	_check_save_manager_and_menu()
	_check_level_dressing()
	_check_painterly_style()
	_check_execute_camera_and_bullets(player, enemies)
	await _check_enemy_cover_actions(player)
	_check_qol_audio_settings_and_hud(player)
	_check_story_mission1_penthouse(player)
	_check_ammo_and_reload(player)
	var report := {"pass": _fails.is_empty(), "fails": _fails}
	print("COMBAT_PROBE " + JSON.stringify(report))
	quit(0 if _fails.is_empty() else 1)


func _fail(reason: String) -> void:
	_fails.append(reason)


func _check_marks(player: Node, enemies: Array) -> void:
	player.global_position = Vector3.ZERO
	player.yaw = 0.0
	player.pitch = 0.0
	player._apply_view()
	enemies[0].global_position = Vector3(0, 0, -5)
	enemies[1].global_position = Vector3(0, 0, -20)
	enemies[2].global_position = Vector3(6, 0, -6)
	enemies[3].global_position = Vector3(4, 0, -4)
	_wall(Vector3(6, 1.3, -5.2), Vector3(3.2, 3, 0.8))
	await player.get_tree().physics_frame
	if player.mark_enemy(enemies[0]) != "added":
		_fail("first mark")
	if player.mark_enemy(enemies[1]) != "added":
		_fail("second mark")
	if player.mark_enemy(enemies[2]) != "added":
		_fail("third mark")
	if player.mark_enemy(enemies[3]) != "rejected":
		_fail("fourth mark was not rejected")
	if not player.mark_executable(enemies[0]):
		_fail("in-range clear head should be executable")
	if player.mark_executable(enemies[1]):
		_fail("beyond range should not be executable")
	if player.mark_executable(enemies[2]):
		_fail("blocked head should not be executable")
	if player.mark_enemy(enemies[1]) != "removed":
		_fail("unmark")
	if player.mark_enemy(enemies[3]) != "added":
		_fail("slot not freed")


func _check_gauge(player: Node, enemies: Array) -> void:
	player.execute_gauge = 0.0
	player.adrenaline = 0.5
	var before: float = player.adrenaline
	player.reward_shot(false, false)
	if player.execute_gauge != 0.0:
		_fail("body hit filled gauge")
	var body_gain: float = player.adrenaline - before
	player.adrenaline = 0.5
	player.reward_shot(false, true)
	var head_gain: float = player.adrenaline - 0.5
	player.adrenaline = 0.5
	player.reward_shot(true, true)
	var kill_gain: float = player.adrenaline - 0.5
	if head_gain <= body_gain or kill_gain <= body_gain:
		_fail("head or kill refill was not greater than a body hit")
	player.adrenaline = 0.0
	player.note_hurt()
	if player.adrenaline <= 0.0:
		_fail("damage refill was not positive")
	player.execute_gauge = 0.0
	player.reward_shot(true, false)
	if player.execute_gauge >= 1.0:
		_fail("one gun kill filled the gauge")
	player.reward_shot(true, false)
	player.reward_shot(true, false)
	player.reward_shot(true, false)
	if not is_equal_approx(player.execute_gauge, 1.0):
		_fail("four gun kills did not fill the gauge")
	player.reward_shot(true, false)
	if player.execute_gauge > 1.0:
		_fail("kill banked a second charge")
	player.execute_gauge = 0.0
	enemies[3].global_position = Vector3(0, 0, -1.3)
	enemies[3].dead = false
	if not player.try_takedown():
		_fail("takedown missed a close enemy")
	# The strike is timed (wind-up, contact, recover): run it through.
	if not player.is_meleeing():
		_fail("takedown did not start a strike")
	if player.attack_allowed():
		_fail("could fire mid-strike")
	var guard := 0
	while player.is_meleeing() and guard < 200:
		player._tick_melee(0.02)
		guard += 1
	if not bool(enemies[3].dead):
		_fail("strike did not down the enemy")
	if not is_equal_approx(player.execute_gauge, 1.0):
		_fail("takedown did not fill the gauge")


func _check_execute(player: Node, enemies: Array) -> void:
	player.execute_gauge = 0.5
	var kept: Node = enemies[1]
	if not kept.tagged:
		player.mark_enemy(kept)
	var early: Dictionary = player.commit_execute()
	if bool(early.get("spent", true)):
		_fail("execute below full spent the gauge")
	if not kept.tagged:
		_fail("execute below full changed a mark")
	while player.tags.size() > 0:
		player.mark_enemy(player.tags[0])
	player.mark_enemy(enemies[0])
	player.mark_enemy(enemies[1])
	player.execute_gauge = 1.0
	var done: Dictionary = player.commit_execute()
	if not bool(done.get("spent", false)):
		_fail("full execute did not spend")
	if not enemies[0].dead:
		_fail("executable mark was not headshot")
	if not enemies[1].tagged or enemies[1].dead:
		_fail("white mark was not kept")
	if player.execute_gauge != 0.0:
		_fail("gauge was not emptied")
	player.execute_gauge = 1.0
	var no_red: Dictionary = player.commit_execute()
	if bool(no_red.get("spent", true)):
		_fail("execute with only white marks spent the gauge")
	if not is_equal_approx(player.execute_gauge, 1.0):
		_fail("execute with no red marks wiped the gauge")
	player.execute_gauge = 0.0
	player.executing = true
	player.prone = false
	player.yaw = 0.0
	var moved: Vector3 = player.step_locomotion(Vector2(0, -1), 0.1)
	if Vector2(moved.x, moved.z).length() < 1.0:
		_fail("execute blocked movement")
	player.executing = false
	if not _action_has_key("tag", KEY_ALT):
		_fail("tag (Mark) is not bound to ALT")
	if not _action_has_key("execute", KEY_CTRL):
		_fail("execute is not bound to CTRL")
	if not _action_has_key("dodge", KEY_SPACE) or _action_has_key("dodge", KEY_CTRL):
		_fail("dodge should be bound to SPACE and not CTRL")
	if _action_has_key("jump", KEY_ALT):
		_fail("jump still conflicts with ALT")


func _action_has_key(action_name: String, key_code: Key) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey and (ev as InputEventKey).keycode == key_code:
			return true
	return false


func _action_has_mouse_button(action_name: String, btn: MouseButton) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == btn:
			return true
	return false


func _check_bullet_time(player: Node) -> void:
	player.adrenaline = 0.2
	player.shootdodge_air = false
	player.update_bullet_time(true, 1.0)
	if player.adrenaline > 0.0 or player.focusing or Engine.time_scale < 0.99:
		_fail("bullet time did not end on an empty meter")
	player.adrenaline = 1.0
	player.update_bullet_time(true, 0.05)
	if Engine.time_scale >= 1.0:
		_fail("bullet time did not slow the world")
	var yaw_before: float = player.yaw
	player.apply_mouse_look(12.0, 0.0)
	var slowed: float = player.yaw - yaw_before
	Engine.time_scale = 1.0
	player.focusing = false
	player.yaw = yaw_before
	player.apply_mouse_look(12.0, 0.0)
	var normal: float = player.yaw - yaw_before
	if not is_equal_approx(slowed, normal):
		_fail("aim step changed under bullet time")
	player.focusing = true
	player.prone = false
	player.dead = false
	player.shootdodge_air = false
	player.yaw = 0.0
	Engine.time_scale = player.BT_SCALE
	Input.action_press("move_forward")
	# Locomotion accelerates (slower in the air); run long enough to reach top speed.
	for _i in 60:
		player._move(0.016 * player.BT_SCALE)
	Input.action_release("move_forward")
	var planar: float = Vector2(player.velocity.x, player.velocity.z).length()
	var expected: float = player.WALK_SPEED / player.BT_SCALE
	if not is_equal_approx(planar, expected):
		_fail("walking was scaled down in bullet time")


func _check_shootdodge(player: Node) -> void:
	player.adrenaline = 0.0
	player.focusing = false
	Engine.time_scale = 1.0
	player.dead = false
	player._shot_cd = 0.0

	# Beat 1: Immediate smooth ramp into stoppage of time upon pressing dive
	player.begin_shootdodge(Vector3(0, 0, -1))
	if player.leap_phase != "freeze" or not player.is_time_stopped():
		_fail("chrono leap did not begin with a stoppage of time")
	if Engine.time_scale >= 0.7:
		_fail("time stop did not start slowing down immediately")
	player.advance_leap_phase(player.LEAP_RAMP_IN_DUR + 0.02)
	if not is_equal_approx(Engine.time_scale, player.FREEZE_TIME_SCALE):
		_fail("time stop did not settle to freeze time scale")
	if not player.attack_allowed():
		_fail("shot refused during initial time stop")

	# Beat 2: Athletic wind-up phase while world remains stopped
	player.advance_leap_phase(player.LEAP_FREEZE_DUR)
	if player.leap_phase != "windup" or not player.is_time_stopped():
		_fail("chrono leap did not enter wind-up phase with time stopped")

	# Beat 3: Long slow-mo dive with free aiming & full-speed shooting
	player.advance_leap_phase(player.LEAP_WINDUP_DUR + 0.02)
	var dive_planar: float = Vector2(player.velocity.x, player.velocity.z).length()
	if player.leap_phase != "dive" or not player.shootdodge_air:
		_fail("wind-up did not launch slow-motion dive")
	player.advance_leap_phase(player.LEAP_LAUNCH_RAMP_DUR + 0.02)
	if not is_equal_approx(Engine.time_scale, player.BT_SCALE):
		_fail("empty-meter shootdodge did not settle to slow-mo scale")
	if not is_equal_approx(dive_planar, player.DIVE_SPEED):
		_fail("shootdodge dive was boosted out of slow motion")
	if is_equal_approx(dive_planar, player.DIVE_SPEED / player.BT_SCALE):
		_fail("shootdodge dive used the bullet-time walk compensation")
	var real_hang: float = (2.0 * float(player.velocity.y) / float(player.DIVE_GRAVITY)) / float(player.BT_SCALE)
	if real_hang < 2.5:
		_fail("slow-mo dive duration too short (%.2fs)" % real_hang)
	var dive_yaw_before: float = player.yaw
	player.apply_mouse_look(10.0, 0.0)
	if is_equal_approx(player.yaw, dive_yaw_before):
		_fail("could not aim during slow-mo dive")
	if not player.attack_allowed():
		_fail("shot refused in the air")
	player._shoot()
	if player._shot_cd <= 0.0:
		_fail("air shot was not accepted")

	player.notify_shootdodge_landed()
	if not player.prone or player.leap_phase != "none":
		_fail("did not transition cleanly to prone after landing")
	if Engine.time_scale < 0.99:
		_fail("slow motion continued after landing on an empty meter")
	var yaw_before: float = player.yaw
	player.apply_mouse_look(9.0, 0.0)
	if is_equal_approx(player.yaw, yaw_before):
		_fail("could not aim while down")
	player.stand_up()
	if player.prone:
		_fail("stand_up left the body down")


func _check_gels_store_and_timestop(player: Node, enemies: Array) -> void:
	# Verify Chrono Leap time-stop freezes enemies & bullets while airborne
	player.begin_shootdodge(Vector3(1, 0, 0))
	if not player.is_time_stopped():
		_fail("chrono leap did not activate time stop")
	player.notify_shootdodge_landed()
	player.stand_up()

	# Verify Bio-Gel collection and Gun Store purchasing
	player.gels = 0
	player.collect_gel(2)
	if player.gels != 2:
		_fail("collect_gel did not add gels")
	if player.buy_or_equip_weapon("coilgun") != "insufficient":
		_fail("bought 7-gel coilgun with only 2 gels")
	if player.buy_or_equip_weapon("smg") != "bought":
		_fail("failed to buy 2-gel smg")
	if player.gels != 0 or player.equipped_weapon != "smg":
		_fail("buying smg did not deduct gels or equip weapon")

	# Buy and test all remaining guns and verify 3D Gun node & Muzzle marker
	player.collect_gel(25)
	for wid in ["shotgun", "magnum", "rifle", "coilgun"]:
		var res: String = player.buy_or_equip_weapon(wid)
		if res != "bought":
			_fail("failed to buy weapon: " + wid)
		if player.owned_weapons.size() > 2 or not player.owned_weapons.has(wid):
			_fail("two-slot loadout broken after buying " + wid + ": " + str(player.owned_weapons))
		var gun_node: Node = player.get_node_or_null("Body/Gun")
		if gun_node == null or gun_node.get_node_or_null("Muzzle") == null:
			_fail("missing 3D Gun or Muzzle for weapon: " + wid)

	# Verify Marksman Rifle extends execute range (enemies[1] is at z=-20, beyond base 12m)
	if not player.owned_weapons.has("rifle"):
		player.owned_weapons[0] = "rifle"
	player.equip_weapon("rifle")
	enemies[1].dead = false
	if not enemies[1].tagged:
		player.mark_enemy(enemies[1])
	if not player.mark_executable(enemies[1]):
		_fail("rifle did not extend execute range to 20m target")

	# Verify Power Upgrade purchase (Quad Neural Link -> MAX_TAGS = 4)
	if player.buy_upgrade("mark_slot4", 2) != "bought" or player.MAX_TAGS != 4:
		_fail("mark_slot4 upgrade did not expand MAX_TAGS to 4")
	player.equip_weapon("pistol")


func _check_menu_config_and_customization(player: Node) -> void:
	if _RunConfig.ENV_ORDER.size() != 5 or not _RunConfig.ENV_ORDER.has("tutorial") or not _RunConfig.ENV_ORDER.has("rooftop"):
		_fail("expected 5 environments including tutorial and rooftop in RunConfig")
	var tut_spec: Dictionary = _RunConfig.get_env_spec("tutorial")
	if not bool(tut_spec.get("is_tutorial", false)):
		_fail("tutorial spec missing is_tutorial flag")
	for eid in _RunConfig.ENV_ORDER:
		var spec: Dictionary = _RunConfig.get_env_spec(eid)
		if str(spec.get("name", "")).is_empty():
			_fail("empty environment name for: " + str(eid))
	var dummy_guard := enemies_root_probe()
	if dummy_guard != null:
		dummy_guard.configure_tutorial(true, false, 100.0)
		if not dummy_guard.tutorial_passive or dummy_guard.move_speed != 0.0:
			_fail("configure_tutorial did not enable passive guard mode")
		dummy_guard.free()
	_RunConfig.randomize_character()
	player.rebuild_avatar()
	var gun_node: Node = player.get_node_or_null("Body/Gun")
	if gun_node == null or gun_node.get_node_or_null("Muzzle") == null:
		_fail("customized rebuild_avatar lost Body/Gun or Muzzle")
	_RunConfig.reset_character()
	player.rebuild_avatar()

	# Verify Nocturne is the sole playable operative (S-CRO-600 and Harvest Sickle fully removed)
	if _RunConfig.CHAR_ORDER != ["vampire"]:
		_fail("CHAR_ORDER should contain only vampire (NOCTURNE)")
	if _RunConfig.CHARACTERS.has("scro600"):
		_fail("CHARACTERS should no longer contain scro600")
	if WeaponCatalog.WEAPONS.has("sickle"):
		_fail("WeaponCatalog should no longer contain sickle")
	if str(_RunConfig.get_character_spec("vampire").get("name", "")) != "NOCTURNE":
		_fail("vampire spec name mismatch")
	_RunConfig.selected_character = "vampire"
	player.rebuild_avatar()
	var nocturne_body: Node = player.get_node_or_null("Body")
	if player.get_node_or_null("Body/Gun") == null or player.get_node_or_null("Body/Gun/Muzzle") == null:
		_fail("NOCTURNE missing Body/Gun or Muzzle")
	if not _StyleChecks._lit_characters(player, null) or not _StyleChecks._curves_dense(_StyleChecks._walk(nocturne_body)):
		_fail("NOCTURNE failed StyleChecks material/curve density validation")

	# Verify Wave Mode Cinematic Intro -> Press Any -> 3-Tab Main Menu
	var prev_char: String = _RunConfig.selected_character
	_RunConfig.selected_character = "vampire"
	_RunConfig.intro_completed = false
	var mm := _MainMenu.new()
	mm.player = player
	mm.set_active(true)
	if mm.menu_stage != "intro":
		_fail("Wave Mode boot did not initialize in cinematic intro stage")
	mm.advance_intro(mm.INTRO_DURATION + 0.1)
	if mm.menu_stage != "press_any":
		_fail("Wave Mode intro did not advance from intro to press_any prompt")
	mm.confirm_press_any()
	if mm.menu_stage != "to_menu" or not _RunConfig.intro_completed:
		_fail("confirm_press_any did not complete intro and transition to main menu")
	mm.advance_intro(mm.TRANSITION_DURATION + 0.1)
	if mm.menu_stage != "main":
		_fail("MainMenu did not settle into main after transition")
	for pg in ["deploy", "story", "tutorial", "records", "controls"]:
		mm._go_page(pg)
		if mm.page != pg:
			_fail("MainMenu page %s failed to open" % pg)
	mm._back()
	if mm.page != "root":
		_fail("MainMenu back did not return to the root page")
	mm.free()
	_RunConfig.selected_character = prev_char
	_RunConfig.intro_completed = false


func _check_enemy_flinch() -> void:
	var guard := enemies_root_probe()
	if guard == null:
		_fail("failed to instantiate enemy for flinch test")
		return
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(guard)
	guard.global_position = Vector3(0, 0, -5)
	guard.face_point(Vector3.ZERO)
	guard.health = 100.0
	guard._windup = 0.25
	var right_shoulder := guard.global_position + guard.global_transform.basis.x * 0.14 + Vector3(0.0, 1.2, 0.0)
	guard.take_body_hit(34.0, Vector3.ZERO, right_shoulder)
	if guard.dead or not is_equal_approx(guard.health, 66.0):
		_fail("non-lethal flinch hit altered dead/health unexpectedly")
	if guard._flinch <= 0.6:
		_fail("take_body_hit did not trigger enemy _flinch")
	if guard._flinch_pitch <= 10.0:
		_fail("frontal body shot did not pitch enemy backward")
	if guard._flinch_yaw >= -5.0:
		_fail("right-side body shot did not twist struck shoulder backward")
	if guard._windup <= 0.25:
		_fail("body shot did not disrupt/delay enemy _windup")
	if guard._torso == null or guard._torso.rotation_degrees.x <= 5.0:
		_fail("take_body_hit did not apply immediate hit-frame torso kick")
	guard._animate_body(0.05)
	if guard._head_node == null or guard._head_node.rotation_degrees.x <= 5.0:
		_fail("head did not snap back with torso during flinch")
	guard.free()


func _check_grenadier_and_grenade(player: Node) -> void:
	var guard := enemies_root_probe()
	if guard == null:
		_fail("failed to instantiate enemy for grenadier test")
		return
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(guard)
	guard.configure(3, true)
	if not guard.is_grenadier or not is_equal_approx(guard.health, 120.0) or guard._hand_grenade == null:
		_fail("configure(3, true) did not set up Grenadier state and gear")
	var g := _Grenade.spawn(Vector3(0.0, 1.5, -10.0), Vector3(0.0, 0.0, 0.0), guard)
	if g == null or not g.is_in_group("enemy_grenade") or g.velocity.y <= 2.5:
		_fail("Grenade.spawn did not create lobbed grenade in enemy_grenade group")
		guard.free()
		return
	# Verify Chrono Leap time-stop freezes grenade mid-air
	player.begin_shootdodge(Vector3(0, 0, -1))
	var pos_frozen: Vector3 = g.global_position
	g._physics_process(0.1)
	if not g.global_position.is_equal_approx(pos_frozen):
		_fail("grenade did not freeze mid-air during Chrono Leap time stop")
	player.notify_shootdodge_landed()
	player.stand_up()
	for i in 6:
		g.step_simulation(0.05)
	if g.global_position.z <= -10.0:
		_fail("grenade did not advance along lobbed arc toward target")
	player.global_position = g.global_position + Vector3(1.0, 0.0, 0.0)
	player.health = 100.0
	player.dead = false
	player._grace = 0.0
	g.detonate()
	if not g.detonated or player.health >= 100.0:
		_fail("grenade detonation did not damage player inside blast radius")
	player.health = 100.0
	guard.free()


func _check_crouch_and_cover(player: Node) -> void:
	if not _action_has_key("cover", KEY_Q) or not _action_has_key("crouch", KEY_C) or not _action_has_key("focus", KEY_X):
		_fail("cover/crouch/focus bindings incorrect (expected Q/C/X)")
	if _action_has_key("tag", KEY_Q) or _action_has_key("focus", KEY_C):
		_fail("Q or C still bound to old tag/focus actions")

	# Test Crouch toggle & speed + posture height
	player.prone = false
	player.in_cover = false
	player.crouching = false
	player.dead = false
	player.focusing = false
	Engine.time_scale = 1.0
	player.yaw = 0.0
	player.toggle_crouch()
	if not player.crouching or player.target_height() >= 0.95:
		_fail("toggle_crouch did not lower crouching height")
	var crouch_v: Vector3 = player.step_locomotion(Vector2(0, -1), 0.1)
	if not is_equal_approx(Vector2(crouch_v.x, crouch_v.z).length(), player.CROUCH_SPEED):
		_fail("crouching move speed mismatch")
	player.toggle_crouch()
	if player.crouching or player.target_height() <= 1.1:
		_fail("second toggle_crouch did not stand back up")

	# Test High Cover Snap against existing wall at (6, 1.3, -5.2)
	player.global_position = Vector3(6.0, 0.0, -3.8)
	player.yaw = 0.0
	await physics_frame
	if not player.try_enter_cover() or not player.in_cover or player.cover_low or player.cover_normal.length() < 0.9:
		_fail("high cover snap did not attach cleanly to wall")
	player.exit_cover()
	if player.in_cover:
		_fail("exit_cover did not leave cover")

	# Test Low Cover Snap against a 1.15m crate (including extended rush-to-cover range ~2.8m)
	_wall(Vector3(-8.0, 0.575, -5.0), Vector3(2.4, 1.15, 2.4))
	await physics_frame
	player.global_position = Vector3(-8.0, 0.0, -1.0)
	player.yaw = 0.0
	if not player.try_enter_cover() or not player.in_cover or not player.cover_low or not player.crouching or player.target_height() >= 0.9:
		_fail("extended-range low cover snap did not attach cleanly from 2.8m")

	# Verify low-cover peeking pops visual pose & camera cleanly above crouch height
	player.in_main_menu = false
	player.menu_open = false
	player.dead = false
	player.cover_peeking = true
	player._cover_peek_t = 0.45
	player._cover_peek_blend = 1.0
	for _i in 12:
		player._animate_avatar(0.04)
		player._apply_view(0.04)
	if float(player._body_pose_pos.y) <= -0.15 or float(player._cam_pivot_h) <= 1.50:
		_fail("low cover peek stayed crouched or failed to raise camera pivot")
	player.cover_peeking = false
	player._cover_peek_t = 0.0
	player._cover_peek_blend = 0.0

	# Verify corner edge detection & 90-degree corner wrap around the crate's east face
	var old_normal: Vector3 = player.cover_normal
	player.global_position = Vector3(-6.95, 0.0, -3.36)
	player.cover_facing = 1.0
	await physics_frame
	player._refresh_cover_edge()
	if absf(float(player.cover_at_edge)) < 0.5 or not bool(player.cover_can_wrap):
		_fail("cover edge detection did not detect wrappable crate corner")
	else:
		player._execute_corner_wrap(player._cover_corner_wrap_cand)
		if absf(old_normal.dot(player.cover_normal)) > 0.35:
			_fail("corner wrap did not rotate cover_normal onto perpendicular crate face")

	player.begin_shootdodge(Vector3(1, 0, 0))
	if player.in_cover or player.crouching:
		_fail("Chrono Leap from cover did not clear cover/crouch state")
	player.notify_shootdodge_landed()
	player.stand_up()

	# Chrono Leap from right against the 1.15m crate must vault it, not stop dead.
	# (The match pins the operative to the menu preview spot while in the menu.)
	var match_node := get_first_node_in_group("match")
	var was_menu: bool = bool(match_node.get("in_main_menu")) if match_node else false
	if match_node:
		match_node.set("in_main_menu", false)
	player.global_position = Vector3(-8.0, 0.0, -3.3)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	await physics_frame
	player.begin_shootdodge(Vector3(0, 0, -1))
	player.advance_leap_phase(player.LEAP_FREEZE_DUR + 0.02)
	player.advance_leap_phase(player.LEAP_WINDUP_DUR + 0.02)
	# (Bodies don't simulate in this harness, so check the planned launch.)
	var g: float = player.DIVE_GRAVITY
	var apex: float = player.velocity.y * player.velocity.y / (2.0 * g)
	var fwd_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	if absf(float(player._vault_top_y) - 1.15) > 0.05:
		_fail("chrono leap did not detect the 1.15m crate ahead (top %s)" % player._vault_top_y)
	elif apex < 1.15 + 0.15:
		_fail("chrono leap arc too low to clear the crate (apex %.2f)" % apex)
	elif not player._vault_hold or fwd_spd > 3.0:
		_fail("chrono leap hugging cover did not hold forward speed until over the lip")
	if player.shootdodge_air:
		player.notify_shootdodge_landed()
	player.stand_up()
	Engine.time_scale = 1.0
	if match_node:
		match_node.set("in_main_menu", was_menu)


func enemies_root_probe() -> Enemy:
	var scene := preload("res://scenes/enemy.tscn")
	var guard := scene.instantiate() as Enemy
	return guard


func _wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	body.add_child(shape_node)
	body.position = pos
	root.add_child(body)
	return body


func _check_aim_and_camera(player: Node) -> void:
	# Verify RIGHT CLICK is bound to "aim" and ALT is bound to "tag"
	if not _action_has_mouse_button("aim", MOUSE_BUTTON_RIGHT):
		_fail("aim action is not bound to RIGHT CLICK")
	if _action_has_mouse_button("tag", MOUSE_BUTTON_RIGHT):
		_fail("tag action still bound to RIGHT CLICK")
	if not _action_has_key("tag", KEY_ALT):
		_fail("tag action is not bound to ALT")

	# Verify ADS aiming tightens over-the-shoulder camera and widens shoulder offset
	player.reset_for_run(Vector3.ZERO)
	player.in_main_menu = false
	player.menu_open = false
	player.dead = false
	player.aiming = true
	var dist_before: float = float(player._cam_dist)
	var sh_before: float = float(player._cam_shoulder_x)
	player._apply_view(0.1)
	if float(player._cam_dist) >= dist_before or float(player._cam_shoulder_x) <= sh_before:
		_fail("ADS aiming did not tighten _cam_dist or widen _cam_shoulder_x")
	player.aiming = false
	player.reset_for_run(Vector3.ZERO)


func _check_save_manager_and_menu() -> void:
	const PROBE_SAVE_PATH: String = "user://test_probe_save.json"
	_SaveManager.delete_save(PROBE_SAVE_PATH)
	if _SaveManager.has_save(PROBE_SAVE_PATH):
		_fail("delete_save did not remove isolated probe save before test")
	var empty_summary: Dictionary = _SaveManager.get_save_summary(PROBE_SAVE_PATH)
	if bool(empty_summary.get("exists", true)) or str(empty_summary.get("title", "")) != "NO SAVED GAME":
		_fail("get_save_summary on missing save did not report NO SAVED GAME")

	# 1) Story Mode save JSON round-trip & summary
	var story_file := FileAccess.open(PROBE_SAVE_PATH, FileAccess.WRITE)
	if story_file != null:
		story_file.store_string(JSON.stringify({"version": 1, "mode": "story", "level_id": "story_penthouse", "character": "vampire"}))
		story_file.close()
	var loaded_story: Dictionary = _SaveManager.load_game(PROBE_SAVE_PATH)
	if str(loaded_story.get("mode", "")) != "story" or str(loaded_story.get("level_id", "")) != "story_penthouse":
		_fail("SaveManager.load_game did not load Story Mode save JSON")
	var story_sum: Dictionary = _SaveManager.get_save_summary(PROBE_SAVE_PATH)
	if not bool(story_sum.get("exists", false)) or str(story_sum.get("mode", "")) != "story":
		_fail("SaveManager.get_save_summary did not summarize Story Mode save JSON")

	# 2) Wave Mode state round-trip
	var wave_payload: Dictionary = {
		"mode": "wave",
		"level_id": "citadel",
		"character": "vampire",
		"customization": {
			"coat_idx": 0,
			"trim_idx": 2,
			"skin_idx": 0,
			"hair_style_idx": 0,
			"hair_color_idx": 0,
			"headgear_idx": 1,
			"outfit_idx": 2,
		},
		"player_pos": [-4.0, 0.1, 10.0],
		"player_yaw": -0.5,
		"health": 64.0,
		"score": 1800,
		"wave": 5,
		"gels": 9,
		"owned_weapons": ["pistol", "smg", "rifle"],
		"equipped_weapon": "rifle",
		"upgrades": {"mark_slot4": true},
	}
	if not _SaveManager.save_game(wave_payload, PROBE_SAVE_PATH):
		_fail("SaveManager.save_game failed for Wave Mode state")
	var loaded_wave: Dictionary = _SaveManager.load_game(PROBE_SAVE_PATH)
	if str(loaded_wave.get("mode", "")) != "wave" or str(loaded_wave.get("level_id", "")) != "citadel":
		_fail("SaveManager Wave round-trip mode/level_id mismatch")
	if int(loaded_wave.get("wave", 0)) != 5 or int(loaded_wave.get("gels", -1)) != 9 or int(loaded_wave.get("score", -1)) != 1800:
		_fail("SaveManager Wave round-trip wave/gels/score mismatch")
	if str(loaded_wave.get("equipped_weapon", "")) != "rifle" or (loaded_wave.get("owned_weapons", []) as Array).size() != 3:
		_fail("SaveManager Wave round-trip weapons mismatch")
	var wave_summary: Dictionary = _SaveManager.get_save_summary(PROBE_SAVE_PATH)
	if not bool(wave_summary.get("exists", false)) or str(wave_summary.get("mode", "")) != "wave":
		_fail("SaveManager.get_save_summary failed for Wave save")
	if not str(wave_summary.get("title", "")).contains("WAVE 05") or not str(wave_summary.get("detail", "")).contains("9 GELS"):
		_fail("SaveManager Wave summary title/detail mismatch")

	# 3) MainMenu NEW GAME (new_game) and LOAD GAME (load_game) callable/clickable options
	_RunConfig.intro_completed = true
	var mm := _MainMenu.new()
	var mock_match := _MockMatchProbe.new()
	mm.match_node = mock_match
	if not mm.has_method("start_new_game") or not mm.has_method("load_saved_game"):
		_fail("MainMenu missing start_new_game or load_saved_game methods")
	mm.refresh_save_summary(PROBE_SAVE_PATH)
	if not mm.has_saved_game() or not mm.get_load_game_label().contains("WAVE 05"):
		_fail("MainMenu did not reflect probe save in has_saved_game/get_load_game_label")
	mm._handle_zone_click({"id": "mm_new_game", "kind": "new_game", "rect": Rect2()})
	if mock_match.new_game_calls != 1:
		_fail("MainMenu new_game click zone did not invoke start_new_game")
	mm._handle_zone_click({"id": "mm_load_game", "kind": "load_game", "rect": Rect2()})
	if mock_match.load_game_calls != 1:
		_fail("MainMenu load_game click zone did not invoke load_saved_game")
	if not mm.load_saved_game(PROBE_SAVE_PATH) or mock_match.last_load_path != PROBE_SAVE_PATH:
		_fail("MainMenu.load_saved_game did not forward path to match_node")

	_SaveManager.delete_save(PROBE_SAVE_PATH)
	if _SaveManager.has_save(PROBE_SAVE_PATH):
		_fail("SaveManager.delete_save did not delete isolated probe save cleanly")
	mm.refresh_save_summary(PROBE_SAVE_PATH)
	if mm.has_saved_game() or mm.get_load_game_label() != "NO SAVED GAME":
		_fail("MainMenu did not return NO SAVED GAME after save deletion")

	mock_match.free()
	mm.free()
	_RunConfig.intro_completed = false

	# 4) Verify 10-wave cap & permanent completion rewards in isolated records file
	const PROBE_REC_PATH: String = "user://test_probe_records.json"
	_SaveManager.delete_save(PROBE_REC_PATH)
	if _RunConfig.MAX_WAVES != 10 or _SaveManager.MAX_WAVES != 10:
		_fail("MAX_WAVES is not 10 in RunConfig / SaveManager")
	if _SaveManager.has_any_clear(PROBE_REC_PATH) or _SaveManager.get_starting_gels(PROBE_REC_PATH) != 3:
		_fail("fresh records should have 0 clears and 3 starting gels")
	if _RunConfig.is_swatch_unlocked(_RunConfig.COAT_COLORS, _RunConfig.COAT_COLORS.size() - 1, false):
		_fail("Sovereign Gold coat was unlocked before Wave 10 clear")
	var r1: Dictionary = _SaveManager.record_completion("rooftop", 4200, PROBE_REC_PATH)
	if not bool(r1.get("first_ever_clear", false)) or not bool(r1.get("first_theatre_clear", false)) or int(r1.get("starting_gels", 0)) != 6:
		_fail("first 10-wave completion did not grant expected first-clear rewards (6 gels)")
	if not _SaveManager.is_theatre_cleared("rooftop", PROBE_REC_PATH) or not _SaveManager.has_any_clear(PROBE_REC_PATH):
		_fail("SaveManager did not persist rooftop theatre clear")
	if not _RunConfig.is_swatch_unlocked(_RunConfig.COAT_COLORS, _RunConfig.COAT_COLORS.size() - 1, true) or not _RunConfig.is_swatch_unlocked(_RunConfig.TRIM_COLORS, _RunConfig.TRIM_COLORS.size() - 1, true):
		_fail("Sovereign Gold / Stasis Gold swatches did not unlock after clear")
	var r2: Dictionary = _SaveManager.record_completion("dockyard", 5100, PROBE_REC_PATH)
	if bool(r2.get("first_ever_clear", true)) or not bool(r2.get("first_theatre_clear", false)) or int(r2.get("cleared_count", 0)) != 2 or int(r2.get("starting_gels", 0)) != 7:
		_fail("second theatre clear did not scale cleared_count=2 and starting_gels=7")
	_SaveManager.delete_save(PROBE_REC_PATH)


func _check_level_dressing() -> void:
	if not _RunConfig.ENV_ORDER.has("rooftop") or not _RunConfig.ENVIRONMENTS.has("rooftop"):
		_fail("RunConfig missing rooftop arena")
	for env_id in ["dockyard", "citadel", "foundry", "rooftop", "tutorial"]:
		var arena_root := Node3D.new()
		arena_root.name = "ProbeArena_" + env_id
		root.add_child(arena_root)
		_LevelDressing.dress_arena(arena_root, env_id)
		var dressing := arena_root.get_node_or_null("LevelDressing")
		if dressing == null or dressing.get_child_count() == 0:
			_fail("LevelDressing.dress_arena failed to populate LevelDressing for: " + env_id)
		elif not _StyleChecks._curves_dense(_StyleChecks._walk(dressing)):
			_fail("LevelDressing curve density failed for: " + env_id)
		arena_root.free()


func _check_painterly_style() -> void:
	var sh := load("res://shaders/chrono_grade.gdshader") as Shader
	if sh == null or sh.code.is_empty():
		_fail("chrono_grade.gdshader failed to load")
	for mat in [
		_TexGen.concrete_wall(),
		_TexGen.wood_crate(),
		_TexGen.fabric(Color(0.2, 0.2, 0.24)),
		_TexGen.human_face(),
		_TexGen.gothic_stone(),
		_TexGen.weathered_wood(),
	]:
		if not (mat is StandardMaterial3D):
			_fail("TexGen material is not StandardMaterial3D")
			continue
		var sm := mat as StandardMaterial3D
		if sm.roughness < 0.72:
			_fail("TexGen painterly material roughness below 0.72")
		if sm.albedo_texture == null or sm.normal_texture == null:
			_fail("TexGen painterly material missing albedo or normal texture")


func _check_execute_camera_and_bullets(player: Node, enemies: Array) -> void:
	# 1) Execute camera tracks and aims directly at each eliminated target in sequence
	player.global_position = Vector3.ZERO
	player.yaw = 0.0
	player.pitch = 0.0
	player.executing = true
	var tgt_right := enemies[0] as Node3D
	var tgt_left := enemies[1] as Node3D
	tgt_right.global_position = Vector3(8.0, 0.0, -4.0)
	tgt_left.global_position = Vector3(-7.5, 0.0, -4.0)
	player._execute_target = tgt_right
	for _i in 30:
		player.track_execute_target(0.016)
	player._apply_view(0.016)
	var yaw_right: float = player.yaw
	if yaw_right >= -0.45:
		_fail("execute camera did not turn toward right-hand victim (yaw=%.2f)" % yaw_right)
	# Mouse input must not fight the Execute camera lock-on
	var locked_yaw: float = player.yaw
	player.apply_mouse_look(40.0, 20.0)
	if not is_equal_approx(player.yaw, locked_yaw):
		_fail("mouse look fought execute target-tracking camera")
	# Switching to a second target on the left whips the camera across to track them
	player._execute_target = tgt_left
	for _i in 30:
		player.track_execute_target(0.016)
	player._apply_view(0.016)
	if player.yaw <= 0.45:
		_fail("execute camera did not follow second victim on the left (yaw=%.2f)" % float(player.yaw))
	player._execute_target = null
	player.executing = false

	# 2) Bullet projectile has realistic multi-part slug + tracer geometry and passes curve density
	var shooter := ENEMY_SCENE.instantiate()
	shooter.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(shooter)
	shooter.configure(3, false, "rifleman")
	if Bullet.SPEED < 20.0:
		_fail("Bullet.SPEED should be snappy (>= 20.0)")
	var before_bullets := get_nodes_in_group("enemy_bullet").size()
	Bullet.spawn(Vector3(0, 1.4, -5), Vector3(0, 1.4, 0), 6.0, shooter)
	var all_bullets := get_nodes_in_group("enemy_bullet")
	if all_bullets.size() <= before_bullets:
		_fail("Bullet.spawn did not spawn an enemy_bullet node")
	else:
		var b := all_bullets[all_bullets.size() - 1]
		if b.get_node_or_null("BulletTip") == null or b.get_node_or_null("BulletBody") == null or b.get_node_or_null("TracerStreak") == null:
			_fail("Bullet missing realistic multi-part slug/tracer meshes")
		if not _StyleChecks._curves_dense(_StyleChecks._walk(b)):
			_fail("Bullet meshes failed StyleChecks curve density")
		b.free()

	# 3) Enemy shooting styles: faster cadence + distinct burst/buckshot/high-velocity profiles
	var rifle_iv: float = shooter.shoot_interval
	if rifle_iv > 1.7:
		_fail("rifleman shoot_interval too slow (%.2f)" % rifle_iv)
	shooter._aim_point = Vector3(0, 1.3, 0)
	shooter._fire_at_player()
	if int(shooter._burst_left) < 1:
		_fail("rifleman did not queue burst follow-up shots")
	shooter.configure(3, false, "breacher")
	var pre_buck := get_nodes_in_group("enemy_bullet").size()
	shooter._fire_at_player()
	var post_buck := get_nodes_in_group("enemy_bullet").size()
	if post_buck - pre_buck < 6:
		_fail("breacher did not fire 6-pellet buckshot fan")
	shooter.configure(3, false, "juggernaut")
	shooter._fire_at_player()
	if int(shooter._burst_left) < 4:
		_fail("juggernaut did not fire 5-round suppressive burst")
	shooter.configure(3, false, "marksman")
	var m_prof: Dictionary = shooter._bullet_profile()
	if float(m_prof.get("speed", 0.0)) < 32.0:
		_fail("marksman bullet profile speed too low")
	for node in get_nodes_in_group("enemy_bullet"):
		if is_instance_valid(node):
			node.free()
	shooter.free()


func _check_enemy_cover_actions(player: Node) -> void:
	# 1) Low cover discovery, crouched hiding, pop-up peek, and flank bailout
	player.global_position = Vector3(-12.0, 0.0, 12.0)
	var low_barrier := _wall(Vector3(-12.0, 0.55, 3.0), Vector3(3.0, 1.10, 0.7))
	var guard := ENEMY_SCENE.instantiate()
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(guard)
	guard.configure(2, false, "rifleman")
	guard.global_position = Vector3(-10.0, 0.0, 1.6)
	await physics_frame
	var spot: Dictionary = guard.find_cover_spot(player)
	if spot.is_empty() or not bool(spot.get("low", false)):
		_fail("rifleman failed to find low cover behind waist-high barrier")
	else:
		guard.enter_cover_seek(spot)
		if guard.cover_state != "seeking":
			_fail("enter_cover_seek did not enter seeking state")
		# Arrive at cover spot -> hiding crouch lowers head_point
		guard.global_position = spot["pos"] as Vector3
		var standing_head_y: float = guard.head_position().y
		guard._step_cover(player, guard.global_position.distance_to(player.global_position), 0.05)
		if guard.cover_state != "hiding":
			_fail("enemy at cover spot did not enter hiding state")
		for _i in 25:
			guard._animate_body(0.03)
		var crouched_head_y: float = guard.head_position().y
		if crouched_head_y >= standing_head_y - 0.30:
			_fail("crouched cover enemy did not lower head_point (stand=%.2f crouch=%.2f)" % [standing_head_y, crouched_head_y])
		# Pop up out of cover when hold timer & cooldown expire
		guard._cover_hold_t = 0.0
		guard._cooldown = 0.0
		guard._step_cover(player, guard.global_position.distance_to(player.global_position), 0.05)
		if guard.cover_state != "peeking":
			_fail("hiding enemy did not pop up into peeking state to fire")
		for _i in 25:
			guard._animate_body(0.03)
		if guard.head_position().y <= crouched_head_y + 0.25:
			_fail("peeking enemy did not rise back up over low cover")
		# Finish peek -> ducks back into hiding
		guard._windup = 0.0
		guard._burst_left = 0
		guard._cover_peek_t = 0.0
		guard._cover_peeks_left = 2
		guard._step_cover(player, guard.global_position.distance_to(player.global_position), 0.05)
		if guard.cover_state != "hiding":
			_fail("enemy did not duck back into hiding after peeking")
		# Flank / rush by player forces bailout
		player.global_position = guard.global_position + Vector3(0.0, 0.0, -2.5)
		guard._step_cover(player, 2.5, 0.05)
		if guard.cover_state != "none":
			_fail("flanked/rushed enemy failed to bail out of cover")

	# 2) High cover corner peek (lean out sideways around tall obstacle)
	low_barrier.free()
	player.global_position = Vector3(-12.0, 0.0, 12.0)
	var tall_pillar := _wall(Vector3(-12.0, 1.35, 3.0), Vector3(1.4, 2.7, 0.8))
	guard.global_position = Vector3(-12.0, 0.0, 1.4)
	await physics_frame
	var tall_spot: Dictionary = guard.find_cover_spot(player)
	if tall_spot.is_empty() or bool(tall_spot.get("low", true)) or absf(float(tall_spot.get("peek_side", 0.0))) < 0.5:
		_fail("rifleman failed to find high-cover corner peek spot")
	else:
		guard.enter_cover_seek(tall_spot)
		guard.global_position = tall_spot["pos"] as Vector3
		guard.cover_state = "peeking"
		var base_head_x: float = guard.head_point.position.x
		for _i in 25:
			guard._animate_body(0.03)
		if float(guard._peek_lean_blend) < 0.7 or absf(guard.head_point.position.x - base_head_x) < 0.35:
			_fail("high-cover peeking enemy did not lean out around corner")

	# 3) Body hit in the open triggers reactive cover scramble + evasive sidestep
	guard._leave_cover()
	guard._evade_cd = 0.0
	guard.take_body_hit(20.0, player.global_position)
	if float(guard._evade_t) <= 0.0:
		_fail("exposed rifleman did not trigger evasive sidestep when hit")
	tall_pillar.free()
	guard.free()


func _check_qol_audio_settings_and_hud(player: Node) -> void:
	# 1) Realistic gunfire & bullet SFX streams load cleanly + temporal pitch slows under Time Leap
	for clip in [
		"shot_pistol", "shot_smg", "shot_shotgun", "shot_magnum", "shot_rifle", "shot_coilgun",
		"bullet_whiz", "bullet_impact", "casing_clink", "hit_confirm", "grenade_boom"
	]:
		if AudioFx.get_stream(clip) == null:
			_fail("AudioFx failed to load sfx stream: " + clip)
	Engine.time_scale = 1.0
	var normal_p := AudioFx.temporal_pitch(1.0)
	Engine.time_scale = 0.05
	var slow_p := AudioFx.temporal_pitch(1.0)
	Engine.time_scale = 1.0
	if slow_p >= normal_p - 0.15:
		_fail("AudioFx.temporal_pitch did not deepen pitch in Time Leap slow-mo")
	AudioFx.update_temporal_audio(0.05, 0.05)
	AudioFx.update_temporal_audio(1.0, 0.05)

	# 2) Persistent player settings round-trip + live sensitivity & invert-Y behavior
	const PROBE_SET_PATH: String = "user://test_probe_settings.json"
	_SaveManager.delete_save(PROBE_SET_PATH)
	var saved := _SaveManager.save_settings({"mouse_sens": 1.6, "master_volume": 0.6, "base_fov": 80.0, "invert_y": true}, PROBE_SET_PATH)
	var loaded := _SaveManager.get_settings(PROBE_SET_PATH)
	if not is_equal_approx(float(loaded["mouse_sens"]), 1.6) or not is_equal_approx(float(loaded["base_fov"]), 80.0) or not bool(loaded["invert_y"]):
		_fail("SaveManager settings round-trip mismatch")
	_SaveManager.delete_save(PROBE_SET_PATH)

	player.apply_player_settings({"mouse_sens": 1.0, "master_volume": 0.85, "base_fov": 70.0, "invert_y": false})
	player.pitch = 0.0
	player.apply_mouse_look(0.0, 10.0)
	var normal_pitch: float = player.pitch
	player.apply_player_settings({"mouse_sens": 2.0, "master_volume": 0.85, "base_fov": 80.0, "invert_y": true})
	player.pitch = 0.0
	player.apply_mouse_look(0.0, 10.0)
	var inverted_pitch: float = player.pitch
	if signf(inverted_pitch) == signf(normal_pitch) or not is_equal_approx(absf(inverted_pitch), absf(normal_pitch) * 2.0):
		_fail("apply_player_settings did not scale mouse_sens or apply invert_y")
	player.apply_player_settings(_SaveManager.default_settings())

	# 3) Directional damage_taken signal fires with attacker world origin
	var got_dir := [Vector3.ZERO]
	var cb := func(src: Vector3, _amt: float) -> void:
		got_dir[0] = src
	player.connect("damage_taken", cb)
	player.dead = false
	player.in_main_menu = false
	player.menu_open = false
	player._grace = 0.0
	player.dodging = false
	player.health = 100.0
	var attacker_pos := Vector3(5.0, 1.0, -4.0)
	player.hurt(10.0, attacker_pos)
	player.disconnect("damage_taken", cb)
	if got_dir[0].distance_to(attacker_pos) > 0.01:
		_fail("player.hurt did not emit damage_taken with attacker origin")

	# 4) GelPickup force_vacuum flag exists for wave-clear sweeping
	var gp := GelPickup.new()
	gp.force_vacuum = true
	if not gp.force_vacuum:
		_fail("GelPickup missing force_vacuum flag")
	gp.free()

	# 5) Between-wave intermission gives breathing room after picking an augment
	var match_script := load("res://scripts/match.gd") as Script
	var m := Node3D.new()
	m.set_script(match_script)
	m.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(m)
	# Clear the background main-menu wave spawned by _ready(), then simulate Wave 1 clear -> augment draft.
	m.call("_clear_dynamic_entities")
	m.set("in_main_menu", false)
	m.set("player_down", false)
	m.set("run_victory", false)
	m.set("wave", 1)
	m.set("alive", 0)
	m.set("awaiting_augment", true)
	var probe_aug: Array[Dictionary] = [{"id": "boon_patch", "kind": "heal", "name": "FIELD SUTURE", "desc": "Restore 60 Health.", "amount": 60}]
	m.set("augment_choices", probe_aug)
	var chose: bool = bool(m.call("choose_augment", 0))
	if not chose or not bool(m.call("is_intermission")):
		_fail("choose_augment did not start between-wave intermission")
	if int(m.get("alive")) != 0:
		_fail("enemies spawned immediately during intermission instead of waiting")
	if str(m.get("last_unlock_name")) != "FIELD SUTURE":
		_fail("intermission did not record last_unlock_name for HUD card")
	# Timer pauses while Armory/terminal is open
	player.menu_open = true
	var t_before: float = float(m.get("intermission_t"))
	m.call("_process", 1.0)
	if not is_equal_approx(float(m.get("intermission_t")), t_before):
		_fail("intermission timer kept ticking while Armory/terminal was open")
	player.menu_open = false
	m.call("_process", 0.05)
	if float(m.get("intermission_t")) >= t_before:
		_fail("intermission timer did not tick down after closing terminal")
	# Ready-skip launches the wave immediately
	if not bool(m.call("skip_intermission")) or bool(m.call("is_intermission")) or int(m.get("alive")) <= 0:
		_fail("skip_intermission did not launch the next wave")
	m.call("_clear_dynamic_entities")
	m.free()


func _check_story_mission1_penthouse(player: Node) -> void:
	# 1) Story Mode config for Mission 01: Penthouse
	if not _RunConfig.STORY_LEVELS.has("story_penthouse") or _RunConfig.STORY_LEVELS.has("story_cathedral"):
		_fail("RunConfig STORY_LEVELS should contain story_penthouse and not story_cathedral")

	# 2) MainMenu includes STORY MODE root entry
	var mm := _MainMenu.new()
	var items: Array = mm._root_items()
	var has_story_item := false
	for it in items:
		if str((it as Dictionary).get("id", "")) == "story":
			has_story_item = true
			break
	if not has_story_item:
		_fail("MainMenu _root_items() missing story entry")
	mm.free()

	# 3) Mission 01 Penthouse Gala build, anchors, matte roughness & curve density
	var level_root := Node3D.new()
	var sdata: Dictionary = _StoryPenthouse.build(level_root)
	for req_k in ["spawn_pos", "ballroom_entry_pos", "ledger_pos", "ledger_node", "ledger_beacon_mat", "exfil_gate", "goal_pos", "encounters", "pickups", "gel_caches", "bounds"]:
		if not sdata.has(req_k):
			_fail("StoryPenthouseLevel.build missing key: " + req_k)
	var level_nodes := _StyleChecks._walk(level_root)
	if not _StyleChecks._curves_dense(level_nodes):
		_fail("StoryPenthouseLevel failed StyleChecks curve density")
	for row in level_nodes:
		if row is Dictionary and str((row as Dictionary).get("material", "")) == "standard":
			if float((row as Dictionary).get("roughness", 1.0)) < 0.71:
				_fail("StoryPenthouseLevel glossy material roughness: " + str((row as Dictionary).get("roughness", 0.0)))
				break
	level_root.free()

	# 4) Nocturne Mission 01 setup & weapon scavenging
	var sp: Vector3 = sdata.get("spawn_pos", Vector3(0.0, 0.1, 66.0)) as Vector3
	player.configure_story_mission1(sp)
	if _RunConfig.selected_character != "vampire" or player.equipped_weapon != "pistol":
		_fail("configure_story_mission1 did not configure NOCTURNE with 92FS Pistol")
	if float(player.adrenaline) < 0.99:
		_fail("configure_story_mission1 did not grant full Time Leap adrenaline")
	player.collect_story_weapon("smg")
	if player.equipped_weapon != "smg" or not player.owned_weapons.has("smg"):
		_fail("collect_story_weapon(smg) did not grant and equip VX-9 SMG")

	# 5) Live Match Mission 01 Ledger heist & Exfil Gate opening (crash-free verification)
	var match_script: GDScript = load("res://scripts/match.gd")
	var m: Node = match_script.new()
	m.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(m)
	m.call("start_story_mode", "story_penthouse")
	if not bool(m.call("is_story")) or int(m.get("alive")) <= 0:
		_fail("start_story_mode(story_penthouse) did not activate Mission 01 or spawn foyer guards")
	var alive_before_heist: int = int(m.get("alive"))
	if not bool(m.call("begin_ledger_heist")):
		_fail("begin_ledger_heist returned false")
	m.call("_complete_ledger_heist")
	if not bool(m.get("story_ledger_stolen")):
		_fail("_complete_ledger_heist did not mark story_ledger_stolen")
	var m_sdata: Dictionary = m.get("_story_data")
	var lnode: Variant = m_sdata.get("ledger_node", null)
	if lnode is Node3D and (lnode as Node3D).visible:
		_fail("_complete_ledger_heist did not hide the 3D Syndicate Ledger")
	var egate: Variant = m_sdata.get("exfil_gate", null)
	if egate is StaticBody3D and (egate as StaticBody3D).collision_layer != 0:
		_fail("_complete_ledger_heist did not disable ExfilGate collision")
	if int(m.get("alive")) <= alive_before_heist:
		_fail("_complete_ledger_heist did not spawn exfiltration Syndicate security")
	m.call("_clear_dynamic_entities")
	m.free()

	# 6) Director Sand in-game 3D model & Mission 01 opening cutscene (portraits + advance + skip)
	var sand_root := Node3D.new()
	var sand_parts: Dictionary = PropUtil.build_director_sand_body(sand_root)
	if not sand_parts.has("head") or not sand_parts.has("torso") or sand_root.get_node_or_null("Torso/Head/CommsEarpiece") == null:
		_fail("PropUtil.build_director_sand_body missing head, torso, or CommsEarpiece")
	elif not _StyleChecks._curves_dense(_StyleChecks._walk(sand_root)):
		_fail("Director Sand 3D model failed StyleChecks curve density")
	sand_root.free()
	for p_path in ["res://assets/portraits/agent_nocturne.png", "res://assets/portraits/director_sand.png"]:
		if not FileAccess.file_exists(ProjectSettings.globalize_path(p_path)):
			_fail("missing cutscene portrait image: " + p_path)
	var cs := _StoryCutscene.new()
	root.add_child(cs)
	var cs_finished_flag := [false, false]
	cs.connect("cutscene_finished", func(skipped: bool) -> void:
		cs_finished_flag[0] = true
		cs_finished_flag[1] = skipped
	)
	cs.start(_StoryCutscene.MISSION1_DIALOGUE, "MISSION 01 // PENTHOUSE")
	if not cs.is_active() or cs.get_line_count() < 4:
		_fail("StoryCutscene failed to start Mission 01 dialogue")
	if cs.get_current_speaker() != "sand":
		_fail("StoryCutscene expected Director Sand to open Mission 01 dialogue")
	cs.advance() # finishes typing line 0
	cs.advance() # advances to line 1 (Agent Nocturne)
	if cs.get_line_index() != 1 or cs.get_current_speaker() != "nocturne":
		_fail("StoryCutscene advance() did not move to line 1 (Agent Nocturne)")
	cs.skip()
	if cs.is_active() or not bool(cs_finished_flag[0]) or not bool(cs_finished_flag[1]):
		_fail("StoryCutscene skip() did not immediately end cutscene with skipped=true")
	cs.free()

	# 7) WeaponPickup node & SaveManager Story round-trip
	var pk_host := Node3D.new()
	root.add_child(pk_host)
	var pk: Node3D = _WeaponPickup.spawn(pk_host, Vector3(-14.2, 0.0, 8.0), "smg", "VX-9 SMG")
	if pk == null or not _StyleChecks._curves_dense(_StyleChecks._walk(pk)):
		_fail("WeaponPickup failed creation or StyleChecks curve density")
	if pk != null and is_instance_valid(pk):
		pk.free()
	pk_host.free()

	const STORY_SAVE_PATH := "user://probe_story_save.json"
	_SaveManager.delete_save(STORY_SAVE_PATH)
	var ok_sv: bool = _SaveManager.save_game({
		"mode": "story",
		"level_id": "story_penthouse",
		"character": "vampire",
		"story_ledger_stolen": true,
		"score": 420,
	}, STORY_SAVE_PATH)
	var sum_sv: Dictionary = _SaveManager.get_save_summary(STORY_SAVE_PATH)
	if not ok_sv or str(sum_sv.get("mode", "")) != "story" or not str(sum_sv.get("title", "")).begins_with("MISSION 01"):
		_fail("SaveManager Story Mode save/summary failed")
	_SaveManager.delete_save(STORY_SAVE_PATH)

	# Restore clean Wave Mode defaults for probe teardown
	_RunConfig.game_mode = "wave"
	_RunConfig.selected_character = "vampire"
	player.reset_for_run(Vector3(0.0, 0.1, 14.0))


func _check_ammo_and_reload(player: Node) -> void:
	# 1) WeaponCatalog ammo/reload metadata & SFX clips
	for wid in WeaponCatalog.WEAPON_ORDER:
		var spec: Dictionary = WeaponCatalog.WEAPONS[wid]
		if int(spec.get("mag_size", 0)) <= 0 or float(spec.get("reload_time", 0.0)) <= 0.0:
			_fail("WeaponCatalog missing mag_size or reload_time for: " + str(wid))
	if int((WeaponCatalog.WEAPONS["pistol"] as Dictionary).get("reserve_max", 0)) <= 0:
		_fail("92FS pistol should have a finite reserve (ammo comes from enemy drops)")
	if not _action_has_key("reload", KEY_R):
		_fail("reload action is not bound to KEY_R")
	for clip in ["dry_fire", "reload_start", "reload_finish"]:
		if not ResourceLoader.exists("res://assets/sfx/%s.wav" % clip):
			_fail("missing reload/dry-fire SFX: " + clip)

	# 2) Firing consumes mag, empty mag auto-reloads, pistol retains infinite reserve
	player.reset_for_run(Vector3.ZERO)
	player.in_main_menu = false
	player.menu_open = false
	player.dead = false
	var p_max: int = player.get_mag_size("pistol")
	var p_res_max: int = player.get_reserve_max("pistol")
	if player.get_ammo_in_mag("pistol") != p_max or player.get_ammo_reserve("pistol") != p_res_max or p_res_max <= 0:
		_fail("pistol did not start with full mag and a full, finite reserve")
	player._shot_cd = 0.0
	player._shoot()
	if player.get_ammo_in_mag("pistol") != p_max - 1:
		_fail("firing pistol did not decrement magazine by 1")

	# Empty pistol mag -> shooting triggers dry-fire + auto-reload without consuming shot
	player.ammo_mag["pistol"] = 0
	player._shot_cd = 0.0
	player._shoot()
	if not player.reloading:
		_fail("pulling trigger on empty pistol mag did not auto-start reload")
	player.advance_reload(player.reload_dur + 0.05)
	if player.reloading or player.get_ammo_in_mag("pistol") != p_max or player.get_ammo_reserve("pistol") != p_res_max - p_max:
		_fail("pistol reload did not draw a full magazine from the finite reserve")

	# 3) Finite reserve weapon (SMG): reload draws exact missing rounds, switch cancels reload, gel refills reserve
	player.collect_gel(10)
	if player.buy_or_equip_weapon("smg") != "bought":
		_fail("failed to buy smg in ammo probe")
	var smg_mag: int = player.get_mag_size("smg")
	var smg_res: int = player.get_reserve_max("smg")
	player.ammo_mag["smg"] = smg_mag - 7
	if not player.try_reload() or not player.reloading:
		_fail("try_reload failed on partially spent SMG mag")
	# Switching weapon mid-reload cancels reload cleanly without losing bullets
	player.equip_weapon("pistol")
	if player.reloading or player.get_ammo_in_mag("smg") != smg_mag - 7 or player.get_ammo_reserve("smg") != smg_res:
		_fail("switching weapon mid-reload did not cleanly cancel reload")
	player.equip_weapon("smg")
	if not player.try_reload():
		_fail("SMG reload did not restart after switching back")
	var base_rel_dur: float = player.reload_dur
	player.advance_reload(base_rel_dur + 0.05)
	if player.get_ammo_in_mag("smg") != smg_mag or player.get_ammo_reserve("smg") != smg_res - 7:
		_fail("SMG reload did not transfer exact 7 rounds from reserve to mag")

	# 4) Quickdraw speeds up reload by 25%, and Bio-Gel pickup scavenges +1 mag reserve
	player.upgrades["enh_quickdraw"] = true
	player.ammo_mag["smg"] = smg_mag - 10
	player.ammo_reserve["smg"] = 10
	player.try_reload()
	if player.reload_dur >= base_rel_dur * 0.80:
		_fail("enh_quickdraw did not speed up reload duration")
	player.cancel_reload()
	player.collect_gel(1)
	if player.get_ammo_reserve("smg") != 10:
		_fail("collect_gel should no longer resupply ammo (ammo comes from enemy drops)")
	player.collect_ammo_drop(1.0)
	if player.get_ammo_reserve("smg") != 10 + smg_mag:
		_fail("collect_ammo_drop did not resupply +1 mag reserve ammo for the SMG in hand")

	# 5) SaveManager persists ammo_mag & ammo_reserve cleanly
	const AMMO_SAVE_PATH := "user://probe_ammo_save.json"
	_SaveManager.delete_save(AMMO_SAVE_PATH)
	_SaveManager.save_game({
		"mode": "wave",
		"level_id": "dockyard",
		"ammo_mag": {"pistol": 9, "smg": 17},
		"ammo_reserve": {"pistol": -1, "smg": 90},
	}, AMMO_SAVE_PATH)
	var loaded_a: Dictionary = _SaveManager.load_game(AMMO_SAVE_PATH)
	var lm: Dictionary = loaded_a.get("ammo_mag", {})
	var lr: Dictionary = loaded_a.get("ammo_reserve", {})
	if int(lm.get("smg", 0)) != 17 or int(lr.get("smg", 0)) != 90 or int(lr.get("pistol", 0)) != -1:
		_fail("SaveManager did not round-trip ammo_mag and ammo_reserve")
	_SaveManager.delete_save(AMMO_SAVE_PATH)
	player.reset_for_run(Vector3(0.0, 0.1, 14.0))
