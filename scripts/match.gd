extends Node3D

## Story-mode match: builds the selected mission, spawns Nocturne, runs the story director
## (guards posted ahead of him, reinforcements on alarm), saves and loads mid-mission.

const _Loadout := preload("res://scripts/loadout.gd")
const _RunConfig = preload("res://scripts/run_config.gd")
const _StoryPenthouse = preload("res://scripts/story_penthouse_level.gd")
const _StoryCitadel = preload("res://scripts/story_citadel_level.gd")
const _StoryRooftops = preload("res://scripts/story_rooftops_level.gd")
const _StoryTomb := preload("res://scripts/story_tomb_level.gd")
const _Zombie := preload("res://scripts/zombie.gd")
const _TombBoss := preload("res://scripts/tomb_boss.gd")
const _AmmoPickup := preload("res://scripts/ammo_pickup.gd")
const _StoryDirector := preload("res://scripts/story_director.gd")
const _WeaponPickup = preload("res://scripts/weapon_pickup.gd")
const _SaveManager := preload("res://scripts/save_manager.gd")
const _PAINTERLY_SHADER := preload("res://shaders/chrono_grade.gdshader")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")

var current_env: String = ""
var in_main_menu: bool = true
var score := 0
var alive := 0
var player_down := false
var kills := 0
var run_time := 0.0
var _world_root: Node3D = null
var map_bounds: Rect2 = Rect2(-18.5, -18.5, 37.0, 37.0)

# Story Mode
const LEDGER_HEIST_DUR := 1.8
var cutscene_active := false
var story_complete := false
var story_ledger_stolen := false
var story_stealing_ledger := false
var story_heist_t := 0.0
var story_near_ledger := false
var _story_data: Dictionary = {}
var _story_triggered: Dictionary = {}
# Mission extras (alarm bells, the vault ending, the rooftops recall).
var story_alarm_raised := false
var _ending_t := -1.0
var _ending_step := 0
var _rival: Dictionary = {}
var _gas: MeshInstance3D = null
# Mission 03: last solid footing, for the fall recall.
var _last_safe := Vector3.ZERO
var _recall_cd := 0.0
var _director: _StoryDirector = null
# Mission 04: the Hollow Warden.
var _boss: Node3D = null
var boss_active := false
var _boss_dead_t := -1.0
var _shot_mag: Dictionary = {}


func _enter_tree() -> void:
	add_to_group("match")


func is_story() -> bool:
	return current_env.begins_with("story_")


func is_citadel() -> bool:
	return current_env == "story_citadel"


func is_rooftops() -> bool:
	return current_env == "story_rooftops"


func is_tomb() -> bool:
	return current_env == "story_tomb"


## For the HUD's boss bar. Empty when there is no fight on.
func get_boss_status() -> Dictionary:
	if not boss_active or _boss == null or not is_instance_valid(_boss):
		return {}
	return {
		"name": _TombBoss.DISPLAY_NAME,
		"health": float(_boss.get("health")),
		"max_health": float(_boss.get("max_health")),
		"phase": int(_boss.get("phase")),
	}


func get_story_status() -> Dictionary:
	var spec := _RunConfig.get_story_spec(current_env)
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var goal_pos: Vector3 = _story_data.get("goal_pos", Vector3(0.0, 0.55, -98.0)) as Vector3
	var ballroom_entry: Vector3 = _story_data.get("ballroom_entry_pos", Vector3(0.0, 0.1, 43.0)) as Vector3
	var ledger_pos: Vector3 = _story_data.get("ledger_pos", Vector3(0.0, 0.45, -64.0)) as Vector3
	var dist_m := 0.0
	var ballroom_dist_m := 0.0
	var ledger_dist_m := 0.0
	if player is Node3D:
		var p3 := player as Node3D
		dist_m = maxf(0.0, p3.global_position.distance_to(goal_pos))
		ballroom_dist_m = maxf(0.0, p3.global_position.distance_to(ballroom_entry))
		ledger_dist_m = maxf(0.0, p3.global_position.distance_to(ledger_pos))
	var guards_alive := 0
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(node) and not bool(node.get("dead")):
				guards_alive += 1
	if is_tomb() and _director:
		# Counts the dead still under the floor too, so it runs down to nothing.
		guards_alive = _director.remaining()
	var heist_prog := clampf(story_heist_t / LEDGER_HEIST_DUR, 0.0, 1.0)
	var objective := "Infiltrate the Upper Spires Gala and reach the Host's Study to steal the Syndicate Ledger."
	var labels := {
		"item": "VAULT LEDGER", "goal": "EXFIL HELIPAD", "take": "STEAL SYNDICATE LEDGER",
		"taking": "SECURING SYNDICATE LEDGER", "complete_title": "MISSION 01 COMPLETE",
		"complete_line": "Nocturne escaped the Upper Spires with the Syndicate Ledger.",
		"complete_stat": "OBJECTIVE COMPLETE  ·  LEDGER SECURED & EXFILTRATED",
	}
	if is_rooftops():
		labels = {
			"item": "EXTRACTION", "goal": "HELIPAD", "take": "", "taking": "",
			"complete_title": "MISSION 03 COMPLETE",
			"complete_line": "Nocturne crossed the Meridian Skyline and made the helipad.",
			"complete_stat": "EXTRACTION REACHED  ·  MERIDIAN SKYLINE",
		}
		var rz := (player as Node3D).global_position.z if player is Node3D else 999.0
		if story_complete:
			objective = "MISSION 03 COMPLETE — EXTRACTED"
		elif rz > 92.0:
			objective = "Cross the rooftops to the helipad. Time leap the gaps — or take the boards."
		elif rz > 58.0:
			objective = "Billboard roof. The fire-escape stairs climb to the garden roof."
		elif rz > 30.0:
			objective = "Garden roof. Board across to the water tanks, or leap it."
		elif rz > -6.0:
			objective = "Climb the fire escape to the Meridian tower roof."
		else:
			objective = "The helipad is across the last gap. Get on it."
	elif is_tomb():
		labels = {
			"item": "THE PIT", "goal": "THE PIT", "take": "", "taking": "",
			"complete_title": "MISSION 04 COMPLETE",
			"complete_line": "The Warden is stone again. Whatever the Syndicate dug for stays buried.",
			"complete_stat": "THE HOLLOW WARDEN DESTROYED",
		}
		var tp := (player as Node3D).global_position if player is Node3D else Vector3(0.0, 0.0, 999.0)
		var ts := _StoryTomb.S
		if story_complete:
			objective = "MISSION 04 COMPLETE — THE WARDEN IS DEAD"
		elif _boss_dead_t >= 0.0:
			objective = "The fire in its ribs is going out."
		elif boss_active:
			objective = "Destroy the Hollow Warden."
		elif tp.y > -1.5:
			objective = "Follow the dirt road to the graveyard. The way down is inside the mausoleum."
		elif tp.z > 36.0 * ts:
			objective = "Ossuary. Go deeper. The dead here don't stay down on their own."
		elif tp.z > -8.0 * ts:
			objective = "Crypt of Sarcophagi. The grand stair is at the north end."
		elif tp.z > -82.0 * ts:
			objective = "Hall of the Buried Kings. Fight through to the last stair."
		else:
			objective = "Something is sitting in the pit. Finish this."
	elif is_citadel():
		labels = {
			"item": "ARCHIVE CIPHER", "goal": "ARCHIVE CIPHER", "take": "TAKE THE CIPHER",
			"taking": "LIFTING THE CIPHER", "complete_title": "MISSION 02 COMPLETE",
			"complete_line": ("Cipher taken without a single bell. Someone was waiting for you anyway." if not story_alarm_raised else "Cipher taken. The bells still ring — and someone was waiting for you."),
			"complete_stat": "CIPHER SECURED  ·  %s" % ("UNSEEN" if not story_alarm_raised else "BELLS RANG"),
		}
		var pz := (player as Node3D).global_position.z if player is Node3D else 999.0
		if story_complete:
			objective = "MISSION 02 COMPLETE — CIPHER SECURED"
		elif story_ledger_stolen:
			objective = "Stasis gas... everything has stopped. Everything but you."
		elif story_stealing_ledger:
			objective = "Lifting the cipher from its cradle... (%d%%)" % int(round(heist_prog * 100.0))
		elif story_near_ledger:
			objective = "Press [E] to take the Archive Cipher."
		elif pz > 72.0:
			objective = "Slip into the citadel. The west postern is quieter than the main gate." if not story_alarm_raised else "The bells are ringing. Fight through the main gate."
		elif pz > 32.0:
			objective = "Cross the courtyard. The west arcade is in deep shadow." if not story_alarm_raised else "Courtyard on alert — force the chapel doors."
		elif pz > -14.0:
			objective = "Through the chapel. A hidden passage runs behind the west wall." if not story_alarm_raised else "Chapel on alert — push through to the scriptorium."
		elif pz > -54.0:
			objective = "Thread the scriptorium stacks to the archive vault." if not story_alarm_raised else "Scriptorium on alert — reach the vault door."
		else:
			objective = "The Archive Cipher sits on the central pedestal."
	elif story_complete:
		objective = "MISSION 01 COMPLETE — LEDGER SECURED & EXFILTRATED"
	elif not story_ledger_stolen:
		if story_stealing_ledger:
			objective = "Securing the Syndicate Ledger from the Vault Pedestal... (%d%%)" % int(round(heist_prog * 100.0))
		elif story_near_ledger:
			objective = "Press [E] at the Vault Pedestal to steal the Syndicate Ledger."
		elif ledger_dist_m < 14.0:
			objective = "Clear Host's Study security and steal the Syndicate Ledger [E]."
		elif player is Node3D and (player as Node3D).global_position.y < float(_story_data.get("street_y", -85.0)) + 60.0:
			var lift := _story_lift()
			var pp := (player as Node3D).global_position
			if lift and bool(lift.call("is_riding")):
				objective = "Going up the outside of the tower. The sky dock is at the top."
			elif pp.z > 168.0:
				objective = "Street level. Slip down the alley to the tower's loading yard."
			elif lift and Vector2(pp.x, pp.z).distance_to(Vector2((lift as Node3D).global_position.x, (lift as Node3D).global_position.z)) < 7.0:
				objective = "Step into the freight lift to ride up to the gala."
			else:
				objective = "Loading yard. Get past the guards to the freight lift on the tower wall."
		elif player is Node3D and (player as Node3D).global_position.z > 72.0:
			objective = "Cross the sky garden to the gala terrace. Guards on station haven't spotted you yet."
		elif ballroom_dist_m > 12.0 and (player is Node3D and (player as Node3D).global_position.z > 44.0):
			objective = "Breach the Grand Gala Ballroom ahead and fight north toward the Host's Study."
		else:
			var pz := (player as Node3D).global_position.z if player is Node3D else 0.0
			if pz > -4.0:
				objective = "Cross the Ballroom. The grand staircase at the north end climbs to the Velvet Gallery."
			elif pz > -16.0:
				objective = "Up the grand staircase. Stay low: a sentry watches the landing."
			elif pz > -58.0:
				objective = "Velvet Gallery, second floor. The service stair north climbs to the Conservatory."
			elif pz > -70.0:
				objective = "Climb the service stair to the Conservatory."
			elif pz > -114.0:
				objective = "Conservatory, third floor. Mind the marksmen on the mezzanines above. The study stair is north."
			else:
				objective = "Up the last stair to the Host's Study and the Vault Ledger."
	else:
		objective = "Alarm triggered! Push across the Skybridge and reach the Extraction Helipad."
	return {
		"active": is_story() and not in_main_menu,
		"complete": story_complete,
		"title": str(spec.get("name", "MISSION 01 // PENTHOUSE")),
		"objective": objective,
		"distance_m": dist_m,
		"ballroom_dist_m": ballroom_dist_m,
		"ledger_dist_m": ledger_dist_m,
		"ledger_pos": ledger_pos,
		"goal_pos": goal_pos,
		"ledger_stolen": story_ledger_stolen,
		"stealing_ledger": story_stealing_ledger,
		"heist_progress": heist_prog,
		"near_ledger": story_near_ledger,
		"guards_alive": guards_alive,
		"labels": labels,
		"alarm": story_alarm_raised,
	}


func get_map_bounds() -> Rect2:
	return map_bounds


## Enemies keep their footing inside the mission's outline.
func is_point_in_playable_area(world_pos: Vector3, margin: float = 0.5) -> bool:
	return map_bounds.grow(-margin).has_point(Vector2(world_pos.x, world_pos.z))


func _ready() -> void:
	_setup_painterly_post()
	_prewarm_enemy_kinds()
	var skip_menu := _RunConfig.skip_menu_on_reload
	_RunConfig.skip_menu_on_reload = false
	var from_checkpoint := _RunConfig.retry_checkpoint
	_RunConfig.retry_checkpoint = false
	var again := skip_menu and _RunConfig.retry_run
	var pick_guns := again and _RunConfig.retry_loadout
	_RunConfig.retry_run = false
	_RunConfig.retry_loadout = false
	if skip_menu:
		load_environment(_RunConfig.selected_story_level)
		_ensure_player_signals()
		if not (from_checkpoint and load_saved_game()):
			start_run(again)
		else:
			var player := get_tree().get_first_node_in_group("player")
			if player:
				player.set("health", 100.0)
		if pick_guns:
			start_mission1_cutscene(false)
	else:
		# The title and menu screens are opaque: nothing is built behind them.
		load_environment("")
		_ensure_player_signals()
		enter_main_menu()


static var _kinds_prewarmed := false


## Each enemy kind's kit (meshes, procedural textures, merged bodies) is generated the first
## time one is built, which can take a few hundred ms. Do it once while the game boots so
## the first breacher or marksman of a fight never freezes the frame.
func _prewarm_enemy_kinds() -> void:
	if _kinds_prewarmed:
		return
	_kinds_prewarmed = true
	var t0 := Time.get_ticks_msec()
	for k in ["rifleman", "grenadier", "breacher", "marksman", "juggernaut"]:
		var e := ENEMY_SCENE.instantiate() as Enemy
		e.position = Vector3(0.0, -400.0, 0.0)
		add_child(e)
		e.remove_from_group("enemy")
		e.configure(1, k == "grenadier", k)
		e.free()
	for z in ["zombie", "ghoul"]:
		var ze := ENEMY_SCENE.instantiate()
		ze.set_script(_Zombie)
		ze.call("set_ghoul", z == "ghoul")
		(ze as Node3D).position = Vector3(0.0, -400.0, 0.0)
		add_child(ze)
		ze.remove_from_group("enemy")
		ze.call("configure", 1, false, z)
		ze.free()
	print_verbose("Enemy kinds prewarmed in %d ms" % (Time.get_ticks_msec() - t0))


func _ensure_player_signals() -> void:
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_signal("story_weapon_picked") and not player.is_connected("story_weapon_picked", _on_story_weapon_picked):
		player.connect("story_weapon_picked", _on_story_weapon_picked)
	if player and player.has_signal("ammo_changed") and not player.is_connected("ammo_changed", _on_player_ammo_changed):
		player.connect("ammo_changed", _on_player_ammo_changed)


func _on_story_weapon_picked(_weapon_id: String) -> void:
	if is_story() and not in_main_menu and not player_down:
		save_current_game()


func _setup_painterly_post() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.layer = 2
	if get_node_or_null("PainterlyPost") != null:
		return
	var post_layer := CanvasLayer.new()
	post_layer.name = "PainterlyPost"
	post_layer.layer = 0
	var rect := ColorRect.new()
	rect.name = "PainterlyRect"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = _PAINTERLY_SHADER
	rect.material = mat
	post_layer.add_child(rect)
	add_child(post_layer)


func enter_main_menu() -> void:
	in_main_menu = true
	story_complete = false
	cutscene_active = false
	var hud_root := get_node_or_null("HUD/Root")
	if hud_root and hud_root.has_method("stop_story_cutscene"):
		hud_root.call("stop_story_cutscene")
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.set("in_main_menu", true)
		if player.has_method("_apply_view"):
			player.call("_apply_view")
	for grp in ["enemy", "story_pickup", "ammo_pickup"]:
		for node in get_tree().get_nodes_in_group(grp):
			if node is Node3D:
				(node as Node3D).visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _clear_dynamic_entities() -> void:
	if not is_inside_tree():
		return
	for grp in ["enemy", "enemy_bullet", "enemy_grenade", "blood_fx", "story_pickup", "ammo_pickup"]:
		for node in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(node):
				node.remove_from_group(grp)
				if node.get_parent():
					node.get_parent().remove_child(node)
				node.queue_free()


func start_story_mode(level_id: String = "story_penthouse") -> void:
	_RunConfig.selected_story_level = level_id if _RunConfig.STORY_LEVELS.has(level_id) else "story_penthouse"
	_RunConfig.selected_character = "vampire"
	# A fresh mission must rebuild its level (gates, doors and props start untouched).
	_story_data = {}
	start_run()
	# With the loadout screen up the mission is saved on deploy, so backing out keeps the old save.
	if not cutscene_active:
		save_current_game()


func quick_save(path: String = "") -> bool:
	if in_main_menu or player_down or story_complete or not is_story():
		return false
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player and bool(player.get("dead")):
		return false
	return save_current_game(path)


func save_current_game(path: String = "") -> bool:
	if not is_story():
		return false
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var pos: Vector3 = _story_data.get("spawn_pos", Vector3.ZERO) as Vector3
	var pyaw := 0.0
	var hp := 100.0
	var owned_w: Array[String] = []
	var eq_w := "pistol"
	var ups: Dictionary = {}
	var saved_mag: Dictionary = {}
	var saved_res: Dictionary = {}
	if player:
		if player is Node3D:
			pos = _checkpoint_pos(_lift_safe_pos((player as Node3D).global_position))
		pyaw = float(player.get("yaw"))
		hp = float(player.get("health"))
		var raw_owned: Variant = player.get("owned_weapons")
		if raw_owned is Array:
			for w_item in (raw_owned as Array):
				owned_w.append(str(w_item))
		eq_w = str(player.get("equipped_weapon"))
		var raw_ups: Variant = player.get("upgrades")
		if raw_ups is Dictionary:
			ups = (raw_ups as Dictionary).duplicate(true)
		var raw_mag: Variant = player.get("ammo_mag")
		if raw_mag is Dictionary:
			saved_mag = (raw_mag as Dictionary).duplicate(true)
		var raw_res: Variant = player.get("ammo_reserve")
		if raw_res is Dictionary:
			saved_res = (raw_res as Dictionary).duplicate(true)
	if owned_w.is_empty():
		owned_w.append(eq_w)
	var data: Dictionary = {
		"mode": "story",
		"level_id": current_env,
		"character": "vampire",
		"customization": _RunConfig.export_customization_indices(),
		"player_pos": [pos.x, pos.y, pos.z],
		"player_yaw": pyaw,
		"health": hp,
		"score": score,
		"owned_weapons": owned_w,
		"equipped_weapon": eq_w,
		"ammo_mag": saved_mag,
		"ammo_reserve": saved_res,
		"upgrades": ups,
		"loadout": _Loadout.export_active(),
		"story_ledger_stolen": story_ledger_stolen,
		"story_triggered": _story_flags(),
		"story_layout": int(_story_data.get("layout_version", 1)),
		"story_complete": story_complete,
		"saved_at": Time.get_datetime_string_from_system(false, true),
	}
	return _SaveManager.save_game(data, path)


func load_saved_game(path: String = "") -> bool:
	var data: Dictionary = _SaveManager.load_game(path)
	# Only story missions are saved now; an old wave-mode run can't be resumed.
	if data.is_empty() or str(data.get("mode", "")) != "story":
		return false
	var level_id: String = str(data.get("level_id", "story_penthouse"))
	if not _RunConfig.STORY_LEVELS.has(level_id):
		level_id = "story_penthouse"
	_RunConfig.selected_story_level = level_id
	_RunConfig.selected_character = "vampire"
	var custom_var: Variant = data.get("customization", {})
	if custom_var is Dictionary:
		_RunConfig.apply_customization_indices(custom_var as Dictionary)

	_clear_dynamic_entities()
	in_main_menu = false
	player_down = false
	kills = 0
	run_time = 0.0
	alive = 0
	score = maxi(0, int(data.get("score", 0)))
	story_complete = bool(data.get("story_complete", false))
	cutscene_active = false
	var hud_root_ld := get_node_or_null("HUD/Root")
	if hud_root_ld and hud_root_ld.has_method("stop_story_cutscene"):
		hud_root_ld.call("stop_story_cutscene")
	story_ledger_stolen = bool(data.get("story_ledger_stolen", false))
	story_stealing_ledger = false
	story_heist_t = LEDGER_HEIST_DUR if story_ledger_stolen else 0.0
	story_near_ledger = false

	_story_triggered.clear()
	_director = null
	_shot_mag.clear()
	_reset_mission_extras()
	var trig_var: Variant = data.get("story_triggered", {})
	if trig_var is Dictionary:
		var trig_dict := trig_var as Dictionary
		for tk in trig_dict.keys():
			_story_triggered[str(tk)] = bool(trig_dict[tk])

	load_environment(level_id)
	_Loadout.import_active(data.get("loadout", {}))

	var default_pos: Vector3 = _story_data.get("spawn_pos", Vector3(0.0, 0.1, 66.0)) as Vector3
	var saved_pos: Vector3 = default_pos
	var pos_var: Variant = data.get("player_pos", [])
	if pos_var is Array and (pos_var as Array).size() >= 3:
		var parr := pos_var as Array
		var candidate := Vector3(float(parr[0]), float(parr[1]), float(parr[2]))
		if map_bounds.has_point(Vector2(candidate.x, candidate.z)):
			saved_pos = _lift_safe_pos(candidate)
	var saved_yaw: float = float(data.get("player_yaw", 0.0))
	if int(data.get("story_layout", 1)) != int(_story_data.get("layout_version", 1)):
		# Save from before the mission was rebuilt: restart the mission from the start.
		saved_pos = default_pos
		saved_yaw = 0.0
		story_ledger_stolen = false
		story_heist_t = 0.0
		story_complete = false
		_story_triggered.clear()

	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var restored_weapons: Array[String] = []
	if player:
		if player.has_method("configure_story_mission1"):
			player.call("configure_story_mission1", saved_pos)
		player.set("yaw", saved_yaw)
		player.set("pitch", 0.0)
		player.set("health", clampf(float(data.get("health", 100.0)), 1.0, 100.0))

		var ups_dict: Dictionary = {}
		var ups_var: Variant = data.get("upgrades", {})
		if ups_var is Dictionary:
			var raw_ups := ups_var as Dictionary
			for uk in raw_ups.keys():
				if bool(raw_ups[uk]):
					ups_dict[str(uk)] = true
		player.set("upgrades", ups_dict)
		player.set("MAX_TAGS", 4 if bool(ups_dict.get("mark_slot4", false)) else 3)

		var ow_var: Variant = data.get("owned_weapons", [])
		if ow_var is Array:
			for wv in (ow_var as Array):
				var wid := str(wv)
				if WeaponCatalog.WEAPONS.has(wid) and not restored_weapons.has(wid):
					restored_weapons.append(wid)
		if restored_weapons.is_empty():
			restored_weapons.append("pistol")
		var eq_w: String = str(data.get("equipped_weapon", restored_weapons[0]))
		if not restored_weapons.has(eq_w):
			eq_w = restored_weapons[0]
		# Two gun slots: older saves may carry more; keep the gun in hand plus one other.
		while restored_weapons.size() > 2:
			var drop_i := restored_weapons.size() - 1
			if restored_weapons[drop_i] == eq_w:
				drop_i -= 1
			restored_weapons.remove_at(drop_i)
		player.set("owned_weapons", restored_weapons)
		player.set("equipped_weapon", eq_w)
		var mag_var: Variant = data.get("ammo_mag", {})
		if mag_var is Dictionary and not (mag_var as Dictionary).is_empty():
			var p_mag: Dictionary = player.get("ammo_mag") if player.get("ammo_mag") is Dictionary else {}
			for mk in (mag_var as Dictionary).keys():
				var mwid := str(mk)
				if WeaponCatalog.WEAPONS.has(mwid):
					var mmax := int(WeaponCatalog.spec(mwid).get("mag_size", 0))
					if mmax > 0:
						p_mag[mwid] = clampi(int((mag_var as Dictionary)[mk]), 0, mmax)
			player.set("ammo_mag", p_mag)
		var res_var: Variant = data.get("ammo_reserve", {})
		if res_var is Dictionary and not (res_var as Dictionary).is_empty():
			var p_res: Dictionary = player.get("ammo_reserve") if player.get("ammo_reserve") is Dictionary else {}
			for rk in (res_var as Dictionary).keys():
				var rwid := str(rk)
				if WeaponCatalog.WEAPONS.has(rwid):
					var rmax := int(WeaponCatalog.spec(rwid).get("reserve_max", 0))
					if rmax < 0:
						p_res[rwid] = -1
					elif rmax > 0:
						var saved_r := int((res_var as Dictionary)[rk])
						# Older saves stored -1 for the (then bottomless) pistol reserve.
						p_res[rwid] = rmax if saved_r < 0 else clampi(saved_r, 0, rmax)
			player.set("ammo_reserve", p_res)
		if player.has_method("rebuild_avatar"):
			player.call("rebuild_avatar")
		if player.has_method("equip_weapon"):
			player.call("equip_weapon", eq_w)
		if player.has_method("_apply_view"):
			player.call("_apply_view")

	if story_ledger_stolen:
		_apply_ledger_stolen_visuals(true)
	_place_boss()
	_place_ammo_boxes(saved_pos)
	var pickups: Array = _story_data.get("pickups", [])
	for pk in pickups:
		if pk is Dictionary:
			var pdict := pk as Dictionary
			var wid := str(pdict.get("weapon_id", ""))
			if not wid.is_empty() and not restored_weapons.has(wid):
				_WeaponPickup.spawn(self, pdict["pos"] as Vector3, wid, str(pdict.get("label", wid.to_upper())))
	if not story_complete:
		_director = _StoryDirector.new()
		_director.setup(self, _story_data, _story_triggered)
		_director.restore(saved_pos)
		if bool(_story_triggered.get("alarm", false)):
			_apply_alarm(true)
		if story_ledger_stolen:
			_director.prime(_director.index_of("exfil"))
	if is_citadel() and story_ledger_stolen and not story_complete:
		# Saved mid-ending: play it out again.
		_start_vault_ending()

	_ensure_player_signals()
	if story_complete:
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


## again: retrying after dying, so skip the loadout screen and take the same guns back in.
func start_run(again: bool = false) -> void:
	in_main_menu = false
	score = 0
	alive = 0
	player_down = false
	kills = 0
	run_time = 0.0
	story_complete = false
	cutscene_active = false
	story_ledger_stolen = false
	story_stealing_ledger = false
	story_heist_t = 0.0
	story_near_ledger = false
	_story_triggered.clear()
	_director = null
	_shot_mag.clear()
	_reset_mission_extras()
	_clear_dynamic_entities()

	var player := get_tree().get_first_node_in_group("player")
	_RunConfig.selected_character = "vampire"
	if current_env != _RunConfig.selected_story_level or _story_data.is_empty():
		load_environment(_RunConfig.selected_story_level)
	var sp: Vector3 = _story_data.get("spawn_pos", Vector3(0.0, 0.1, 66.0)) as Vector3
	if player and player.has_method("configure_story_mission1"):
		player.call("configure_story_mission1", sp)
	var pickups: Array = _story_data.get("pickups", [])
	for pk in pickups:
		if pk is Dictionary:
			var pdict := pk as Dictionary
			_WeaponPickup.spawn(self, pdict["pos"] as Vector3, str(pdict.get("weapon_id", "smg")), str(pdict.get("label", "WEAPON")))
	# Guards on station near the start; the rest of the building is staffed a room or two
	# ahead of Nocturne by the director.
	_director = _StoryDirector.new()
	_director.setup(self, _story_data, {})
	_director.restore(sp)
	_place_boss()
	_place_ammo_boxes(sp)
	if bool(_story_data.get("goal_only", false)):
		# No item to steal on this one: the run itself is the job.
		story_ledger_stolen = true
	_last_safe = sp
	if again and not _Loadout.active_guns.is_empty():
		deploy_loadout()
	else:
		_Loadout.clear_active()
		start_mission1_cutscene()
	_ensure_player_signals()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if cutscene_active else Input.MOUSE_MODE_CAPTURED


func start_mission1_cutscene(briefing: bool = true) -> void:
	var hud_root := get_node_or_null("HUD/Root")
	if hud_root == null or not hud_root.has_method("start_story_cutscene"):
		return
	cutscene_active = true
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player:
		player.set("menu_open", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud_root.call("start_story_cutscene", current_env, briefing)


func end_story_cutscene(_skipped: bool = false) -> void:
	cutscene_active = false
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player:
		player.set("menu_open", false)
	if not in_main_menu and not player_down and not story_complete:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Hands Nocturne the guns chosen on the loadout screen and saves the start of the mission.
func deploy_loadout() -> void:
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player and player.has_method("apply_loadout") and not _Loadout.active_guns.is_empty():
		player.call("apply_loadout", _Loadout.active_guns)
	_shot_mag.clear()
	save_current_game()


## Quit from the pause menu: keep the mission (same rule as returning to the menu), then exit.
func quit_game() -> void:
	_save_if_live()
	Engine.time_scale = 1.0
	get_tree().quit()


func return_to_main_menu() -> void:
	_save_if_live()
	_RunConfig.skip_menu_on_reload = false
	_RunConfig.retry_checkpoint = false
	Engine.time_scale = 1.0
	if is_inside_tree():
		get_tree().paused = false
		get_tree().set_meta("executing", false)
		get_tree().reload_current_scene()


func _save_if_live() -> void:
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var is_alive := (not player_down) and (player == null or not bool(player.get("dead")))
	if not in_main_menu and not cutscene_active and is_alive and not story_complete:
		save_current_game()


## Builds a mission's level ("" builds nothing: the menus draw their own backdrop).
func load_environment(env_id: String) -> void:
	current_env = env_id if _RunConfig.STORY_LEVELS.has(env_id) else ""
	if not current_env.is_empty():
		_RunConfig.selected_story_level = current_env
	map_bounds = Rect2(-18.5, -18.5, 37.0, 37.0)
	if _world_root and is_instance_valid(_world_root):
		remove_child(_world_root)
		_world_root.queue_free()
		_world_root = null
	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)
	match current_env:
		"story_penthouse":
			_story_data = _StoryPenthouse.build(_world_root)
			var lift_v: Variant = _story_data.get("lift")
			if lift_v is Node:
				(lift_v as Node).connect("ride_started", _on_lift_ride_started)
				(lift_v as Node).connect("ride_finished", _on_lift_ride_finished)
		"story_citadel":
			_story_data = _StoryCitadel.build(_world_root)
		"story_rooftops":
			_story_data = _StoryRooftops.build(_world_root)
		"story_tomb":
			_story_data = _StoryTomb.build(_world_root)
		_:
			_story_data = {}
			# A floor for Nocturne to stand on while the menus are up.
			var floor_body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(40.0, 1.0, 40.0)
			cs.shape = box
			floor_body.add_child(cs)
			floor_body.position = Vector3(0.0, -0.5, 0.0)
			_world_root.add_child(floor_body)
	if _story_data.get("bounds") is Rect2:
		map_bounds = _story_data["bounds"] as Rect2
	if in_main_menu and is_inside_tree():
		var player := get_tree().get_first_node_in_group("player")
		if player is Node3D:
			var preview_pos: Vector3 = _story_data.get("spawn_pos", Vector3(0.0, 0.1, 0.0)) as Vector3
			(player as Node3D).global_position = preview_pos
			player.set("_prev_phys_pos", preview_pos)
			player.set("_curr_phys_pos", preview_pos)
			if player.has_method("_apply_view"):
				player.call("_apply_view")


func add_execute_score(count: int) -> void:
	score += count * 150 + maxi(count - 1, 0) * 75


func on_player_down() -> void:
	player_down = true
	_RunConfig.retry_checkpoint = boss_active
	_RunConfig.retry_run = true


func begin_ledger_heist() -> bool:
	if not is_story() or story_ledger_stolen or story_stealing_ledger:
		return false
	story_stealing_ledger = true
	story_heist_t = 0.0
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player and player.has_method("_play"):
		player.call("_play", "tag", 0.84, -4.5)
	return true


func _apply_ledger_stolen_visuals(instant: bool) -> void:
	var lnode: Variant = _story_data.get("ledger_node", null)
	if lnode is Node3D and is_instance_valid(lnode):
		(lnode as Node3D).visible = false
	var bmat: Variant = _story_data.get("ledger_beacon_mat", null)
	if bmat is StandardMaterial3D and not is_citadel():
		var sm := bmat as StandardMaterial3D
		sm.albedo_color = Color(1.0, 0.22, 0.18, 0.72)
		sm.emission = Color(1.0, 0.22, 0.18)
		sm.emission_energy_multiplier = 3.2
	var gate: Variant = _story_data.get("exfil_gate", null)
	if gate is StaticBody3D and is_instance_valid(gate):
		var sb := gate as StaticBody3D
		sb.collision_layer = 0
		if instant:
			sb.position.y += 5.2
			sb.visible = false
		elif is_inside_tree():
			var tw := create_tween()
			tw.tween_property(sb, "position:y", sb.position.y + 5.2, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func() -> void:
				if is_instance_valid(sb):
					sb.visible = false
			)


func _complete_ledger_heist() -> void:
	if story_ledger_stolen:
		return
	story_ledger_stolen = true
	story_stealing_ledger = false
	story_heist_t = LEDGER_HEIST_DUR
	story_near_ledger = false
	score += 300
	_apply_ledger_stolen_visuals(false)
	var ledger_pos: Vector3 = _story_data.get("ledger_pos", Vector3(0.0, 0.45, -64.0)) as Vector3
	if is_inside_tree():
		Fx.time_stop_wave(self, ledger_pos + Vector3(0.0, 1.2, 0.0), Color(0.98, 0.26, 0.22, 0.85), 11.0)
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player:
		player.set("adrenaline", 1.0)
		player.set("execute_gauge", 1.0)
		if player.has_method("_play"):
			player.call("_play", "execute", 1.12, -3.5)
	var hud_root := get_node_or_null("HUD/Root")
	if is_citadel():
		if hud_root and hud_root.has_method("show_story_callout"):
			hud_root.call("show_story_callout", "CIPHER SECURED", 2.4)
		_start_vault_ending()
		save_current_game()
		return
	if hud_root and hud_root.has_method("show_story_callout"):
		hud_root.call("show_story_callout", "LEDGER STOLEN — FIGHT TO THE SKYBRIDGE HELIPAD!", 4.2)
	if _director:
		_director.prime(_director.index_of("exfil"))
		# The whole building heard that alarm.
		_director.noise(ledger_pos, 40.0)
	save_current_game()


func _process(_delta: float) -> void:
	var real_dt := clampf(_delta / maxf(Engine.time_scale, 0.001), 0.0001, 0.08)
	if in_main_menu or player_down or not is_story():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var terminal_open := bool(player.get("menu_open"))
	if not terminal_open:
		run_time += real_dt
	if story_complete or terminal_open:
		return
	var p3 := player as Node3D
	if p3 == null:
		return
	if _ending_t >= 0.0:
		_tick_vault_ending(real_dt, p3)
		return
	if bool(_story_data.get("edge_guard", false)):
		_track_footing(p3, real_dt)
	if _director and _director.tick(real_dt, p3):
		save_current_game()
	if is_tomb():
		_tick_boss(real_dt, p3)
		return
	if not story_ledger_stolen:
		var ledger_pos: Vector3 = _story_data.get("ledger_pos", Vector3(0.0, 0.45, -64.0)) as Vector3
		var ledger_dist := p3.global_position.distance_to(ledger_pos)
		story_near_ledger = (ledger_dist <= 3.8)
		if story_stealing_ledger:
			if ledger_dist <= 5.2:
				story_heist_t += real_dt
				if story_heist_t >= LEDGER_HEIST_DUR:
					_complete_ledger_heist()
			else:
				story_stealing_ledger = false
				story_heist_t = maxf(0.0, story_heist_t - real_dt * 1.5)
	else:
		story_near_ledger = false
	var goal_pos: Vector3 = _story_data.get("goal_pos", Vector3(0.0, 0.55, -98.0)) as Vector3
	if story_ledger_stolen and not is_citadel() and p3.global_position.distance_to(goal_pos) < 5.6:
		story_complete = true
		score += 500
		save_current_game()
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Mission 03: remember solid footing; a fall into the street rewinds Nocturne to it.
func _track_footing(p3: Node3D, dt: float) -> void:
	_recall_cd = maxf(0.0, _recall_cd - dt)
	if p3.global_position.y < -12.0:
		if _recall_cd > 0.0:
			return
		_recall_cd = 1.0
		var hp := float(p3.get("health")) - 20.0
		p3.set("health", maxf(1.0, hp))
		p3.global_position = _last_safe + Vector3(0.0, 0.3, 0.0)
		p3.set("velocity", Vector3.ZERO)
		p3.set("_prev_phys_pos", p3.global_position)
		p3.set("_curr_phys_pos", p3.global_position)
		p3.call("notify_shootdodge_landed")
		Fx.time_stop_wave(self, p3.global_position + Vector3(0.0, 1.0, 0.0), Color(0.4, 0.85, 1.0, 0.8), 6.0)
		if p3.has_method("_play"):
			p3.call("_play", "deny", 0.7, -4.0)
		var hud_root := get_node_or_null("HUD/Root")
		if hud_root and hud_root.has_method("show_story_callout"):
			hud_root.call("show_story_callout", "STASIS RECALL — REWOUND TO SOLID GROUND (-20)", 2.2)
		return
	if bool(p3.call("is_on_floor")) and not bool(p3.get("on_ladder")) and p3.global_position.y > -4.0:
		_last_safe = p3.global_position


## Mission 04: the Warden sits on its plinth from the start, as a statue.
func _place_boss() -> void:
	if not is_tomb() or story_complete:
		return
	var en := ENEMY_SCENE.instantiate() as Node3D
	en.set_script(_TombBoss)
	add_child(en)
	en.global_position = _story_data["boss_pos"] as Vector3
	en.rotation.y = PI
	en.set("area", _story_data["boss_area"])
	en.call("configure", 1, false, "warden")
	en.connect("died", _on_boss_died)
	en.connect("phase_changed", _on_boss_phase)
	_boss = en


func _place_ammo_boxes(from: Vector3) -> void:
	for b in (_story_data.get("ammo_boxes", []) as Array):
		var p := b as Vector3
		# Boxes well behind a loaded save were already collected.
		if p.z < from.z + 6.0:
			_AmmoPickup.spawn(self, p, 1.5)


## Loading mid-fight puts Nocturne back in the pit's doorway, so the fight starts over clean.
func _checkpoint_pos(p: Vector3) -> Vector3:
	if is_tomb() and boss_active and not story_complete:
		return Vector3(0.0, _StoryTomb.Y3 + 0.1, float(_story_data["boss_trigger_z"]) + 5.0)
	return p


func _tick_boss(dt: float, p3: Node3D) -> void:
	if _boss_dead_t >= 0.0:
		_boss_dead_t += dt
		if _boss_dead_t > 5.2:
			story_complete = true
			save_current_game()
			Engine.time_scale = 1.0
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if boss_active or _boss == null:
		return
	if p3.global_position.y > _StoryTomb.Y3 + 3.0 or p3.global_position.z > float(_story_data["boss_trigger_z"]):
		return
	boss_active = true
	save_current_game()
	if _director:
		_director.on_room_entered(999)
	var gate := _story_data.get("boss_gate") as Node3D
	if gate:
		var tw := create_tween()
		tw.tween_property(gate, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			AudioFx.play_3d(self, "warden_slam", gate.global_position, 0.0, 1.3, 60.0)
		)
	_boss.call("wake")


func _on_boss_phase(_phase: int) -> void:
	# It roars and the dead answer.
	var n := 2 if _phase == 2 else 4
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var spots: Array = (_story_data.get("boss_graves", []) as Array).duplicate()
	spots.shuffle()
	for i in mini(n, spots.size()):
		var kind_id := "ghoul" if i % 3 == 2 else "zombie"
		var z := spawn_story_unit(kind_id, spots[i] as Vector3, 3, 99, false, player.global_position if player else Vector3.ZERO, [])
		if z:
			z.call("rise")


func _on_boss_died(_enemy: Node) -> void:
	kills += 1
	score += 2000
	_boss_dead_t = 0.0
	# What it raised falls with it, and its fire goes out.
	for f in get_tree().get_nodes_in_group("enemy_grenade"):
		if is_instance_valid(f):
			f.queue_free()
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e != _boss and not bool(e.get("dead")):
			e.call("take_body_hit", 99999.0, (e as Node3D).global_position + Vector3(0.0, 1.0, 1.0))


func _reset_mission_extras() -> void:
	if _boss and is_instance_valid(_boss):
		_boss.queue_free()
	_boss = null
	boss_active = false
	_boss_dead_t = -1.0
	story_alarm_raised = false
	_ending_t = -1.0
	_ending_step = 0
	if not _rival.is_empty() and is_instance_valid(_rival.get("root")):
		(_rival["root"] as Node).queue_free()
	_rival = {}
	if _gas and is_instance_valid(_gas):
		_gas.queue_free()
	_gas = null


## Mission 02: the first guard to raise the alarm rings the citadel bells.
func story_alarm(_enc: int) -> void:
	if not is_story() or not bool(_story_data.get("global_alarm", false)) or story_alarm_raised or _ending_t >= 0.0:
		return
	_apply_alarm(false)
	save_current_game()


func _apply_alarm(instant: bool) -> void:
	story_alarm_raised = true
	if _director:
		_director.set_global_alarm()
	# Anyone still on station is jumpy from now on.
	for n in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not bool(n.get("dead")):
			n.set("notice_mult", 2.4)
	var gates: Array = _story_data.get("alarm_gates", [])
	for g in gates:
		if not (g is Node3D) or not is_instance_valid(g):
			continue
		var gn := g as Node3D
		if instant:
			gn.position.y = 0.0
		else:
			var tw := create_tween()
			tw.tween_interval(randf_range(0.2, 0.8))
			tw.tween_property(gn, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if instant:
		return
	var hud_root := get_node_or_null("HUD/Root")
	if hud_root and hud_root.has_method("show_story_callout"):
		hud_root.call("show_story_callout", "THE BELLS ARE RINGING — SIDE GATES BARRED, EVERY ROOM ON ALERT", 4.0)
	_toll_bell(5)


func _toll_bell(times: int) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var bell: Variant = _story_data.get("bell_node", null)
	for i in times:
		var t := get_tree().create_timer(float(i) * 1.7, true, false, true)
		t.timeout.connect(func() -> void:
			if not is_instance_valid(self) or not is_story():
				return
			if player and is_instance_valid(player) and player.has_method("_play"):
				player.call("_play", "bell", randf_range(0.97, 1.02), -3.0)
			if bell is Node3D and is_instance_valid(bell):
				var bn := bell as Node3D
				var sw := create_tween()
				sw.tween_property(bn, "rotation:z", 0.42, 0.4).set_trans(Tween.TRANS_SINE)
				sw.tween_property(bn, "rotation:z", -0.32, 0.7).set_trans(Tween.TRANS_SINE)
				sw.tween_property(bn, "rotation:z", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
		)


## Mission 02 ending: stasis gas floods the vault, the room stops, the rival walks in.
func _start_vault_ending() -> void:
	if _ending_t >= 0.0:
		return
	_ending_t = 0.0
	_ending_step = 0
	if _director:
		_director.on_room_entered(999)
	var center: Vector3 = _story_data.get("gas_center", Vector3(0.0, 0.0, -72.5)) as Vector3
	var gsize: Vector2 = _story_data.get("gas_size", Vector2(27.0, 36.0)) as Vector2
	_gas = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(gsize.x, 1.0, gsize.y)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.45, 0.85, 1.0, 0.0)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.emission_enabled = true
	gm.emission = Color(0.3, 0.75, 1.0)
	gm.emission_energy_multiplier = 0.6
	bm.material = gm
	_gas.mesh = bm
	_gas.position = center + Vector3(0.0, 0.02, 0.0)
	_gas.scale = Vector3(1.0, 0.04, 1.0)
	_world_root.add_child(_gas)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("_play"):
		player.call("_play", "gas_hiss", 1.0, -4.0)
	for vp in (_story_data.get("vents", []) as Array):
		if vp is Vector3:
			Fx.pickup_burst(self, vp as Vector3)


func _tick_vault_ending(dt: float, p3: Node3D) -> void:
	_ending_t += dt
	var t := _ending_t
	var center: Vector3 = _story_data.get("gas_center", Vector3(0.0, 0.0, -72.5)) as Vector3
	if _gas and is_instance_valid(_gas):
		var fill := clampf(t / 2.6, 0.0, 1.0)
		fill = 1.0 - pow(1.0 - fill, 2.0)
		_gas.scale.y = maxf(0.04, fill * 3.4)
		_gas.position.y = _gas.scale.y * 0.5
		var gmat := (_gas.mesh as BoxMesh).material as StandardMaterial3D
		gmat.albedo_color.a = 0.10 + 0.08 * fill + 0.02 * sin(t * 2.0)
	var hud_root := get_node_or_null("HUD/Root")
	if _ending_step == 0 and t >= 0.9:
		_ending_step = 1
		# The room stops. Every guard is caught mid-step.
		Fx.time_stop_wave(self, center + Vector3(0.0, 1.2, 0.0), Color(0.4, 0.85, 1.0, 0.8), 16.0)
		for n in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(n) and not bool(n.get("dead")):
				n.call("brace_for_melee", 999.0)
				n.set("dormant", false)
				(n as Node).set_physics_process(false)
		for b in get_tree().get_nodes_in_group("enemy_bullet"):
			if is_instance_valid(b):
				(b as Node).set_process(false)
				(b as Node).set_physics_process(false)
		if hud_root and hud_root.has_method("show_story_callout"):
			hud_root.call("show_story_callout", "STASIS GAS — EVERYTHING HAS STOPPED. EXCEPT YOU.", 3.2)
	elif _ending_step == 1 and t >= 3.4:
		_ending_step = 2
		_rival = _StoryCitadel.build_rival(_world_root)
		var rs: Vector3 = _story_data.get("rival_spawn", Vector3(0.0, 0.1, -95.0)) as Vector3
		(_rival["root"] as Node3D).global_position = rs
		p3.set("cutscene_lock", true)
	elif _ending_step == 2:
		# Walk out of the vault door to stand a few metres in front of Nocturne.
		var root := _rival.get("root") as Node3D
		if root and is_instance_valid(root):
			var to := p3.global_position - root.global_position
			to.y = 0.0
			var dist := to.length()
			var walking := dist > 4.2
			if walking:
				root.global_position += to.normalized() * minf(1.7 * dt, dist - 4.2)
			root.rotation.y = atan2(-to.x, -to.z)
			var ph := t * 6.2
			var sw := sin(ph) * (24.0 if walking else 0.0)
			for k in [["left_leg", 1.0], ["right_leg", -1.0], ["left_arm", -0.6], ["right_arm", 0.6]]:
				var part: Variant = _rival.get(k[0], null)
				if part is Node3D:
					(part as Node3D).rotation_degrees.x = lerpf((part as Node3D).rotation_degrees.x, sw * float(k[1]), 1.0 - exp(-10.0 * dt))
			var body := _rival.get("body") as Node3D
			if body:
				body.position.y = absf(sin(ph)) * 0.04 if walking else 0.0
			# Turn Nocturne to face them.
			var face := root.global_position - p3.global_position
			p3.set("yaw", lerp_angle(float(p3.get("yaw")), atan2(-face.x, -face.z), 1.0 - exp(-4.0 * dt)))
			if not walking:
				_ending_step = 3
				_ending_t = 100.0
				if hud_root and hud_root.has_method("show_story_callout"):
					hud_root.call("show_story_callout", "\"You're not the only one who can stop the clock, Nocturne.\"", 3.6)
	elif _ending_step == 3 and t >= 104.0:
		_ending_step = 4
		if hud_root and hud_root.has_method("show_story_callout"):
			hud_root.call("show_story_callout", "\"Keep the cipher warm for me. We'll meet properly soon.\"", 3.4)
	elif _ending_step == 4 and t >= 108.0:
		_ending_step = 5
		p3.set("cutscene_lock", false)
		story_complete = true
		score += 500 + (750 if not story_alarm_raised else 0)
		save_current_game()
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Mission 01's freight lift (null on other levels).
func _story_lift() -> Node:
	var v: Variant = _story_data.get("lift")
	return v as Node if v is Node and is_instance_valid(v) else null


## A position saved mid-ride (in the lift shaft) comes back as the top landing.
func _lift_safe_pos(p: Vector3) -> Vector3:
	var lift := _story_lift()
	return lift.call("safe_pos", p) as Vector3 if lift else p


func _on_lift_ride_started() -> void:
	var hr := get_node_or_null("HUD/Root")
	if hr and hr.has_method("show_story_callout"):
		hr.call("show_story_callout", "FREIGHT LIFT  —  GOING UP", 2.6)


func _on_lift_ride_finished() -> void:
	var hr := get_node_or_null("HUD/Root")
	if hr and hr.has_method("show_story_callout"):
		hr.call("show_story_callout", "SKY DOCK  —  THE GALA IS THROUGH THE GARDEN", 3.0)


func spawn_story_unit(raw_kind: String, pos: Vector3, diff_wave: int, enc_idx: int, dormant: bool, look: Vector3, patrol: Array) -> Node:
	var kind_id := "rifleman" if (raw_kind == "trooper" or raw_kind.is_empty()) else raw_kind
	var node := ENEMY_SCENE.instantiate()
	if kind_id in ["zombie", "ghoul"]:
		node.set_script(_Zombie)
		node.call("set_ghoul", kind_id == "ghoul")
	var enemy := node as Enemy
	add_child(enemy)
	enemy.global_position = pos
	enemy.configure(diff_wave, kind_id == "grenadier", kind_id)
	enemy.set_meta("story_enc", enc_idx)
	if look != Vector3.ZERO:
		enemy.face_point(look)
	if dormant:
		enemy.set_dormant(look, patrol)
	if _story_data.has("sight_range"):
		enemy.sight_range = float(_story_data["sight_range"])
	if story_alarm_raised:
		enemy.notice_mult = 2.4
	enemy.edge_guard = bool(_story_data.get("edge_guard", false))
	enemy.died.connect(_on_enemy_died)
	if in_main_menu:
		enemy.visible = false
	alive += 1
	return enemy


func story_enemy_alerted(enemy: Node3D) -> void:
	if is_story() and _director:
		_director.on_enemy_alerted(enemy)


func story_route_goal(from: Vector3, to: Vector3, bias: float) -> Variant:
	if not is_story() or _director == null:
		return null
	return _director.route_goal(from, to, bias)


func _story_flags() -> Dictionary:
	var flags := _story_triggered.duplicate(true)
	if story_alarm_raised:
		flags["alarm"] = true
	if _director:
		_director.flags_into(flags)
	return flags


func _on_player_ammo_changed(weapon_id: String, mag: int, _mag_max: int, _reserve: int) -> void:
	var last := int(_shot_mag.get(weapon_id, -1))
	_shot_mag[weapon_id] = mag
	if not is_story() or _director == null or in_main_menu or mag >= last or last - mag > 1:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	# Suppressed weapons (the 92FS-SD) are never heard.
	if bool(WeaponCatalog.spec(weapon_id).get("suppressed", false)):
		return
	var radius := 18.0
	match weapon_id:
		"smg":
			radius = 10.0
		"shotgun", "magnum", "rifle", "coilgun":
			radius = 28.0
	_director.noise(player.global_position, radius)


func _on_enemy_died(enemy: Node) -> void:
	alive = maxi(alive - 1, 0)
	kills += 1
	var cause := str(enemy.get("death_cause")) if enemy else ""
	if cause == "body":
		score += 40
	elif cause == "head":
		score += 100
	elif cause == "takedown":
		score += 120
	if _director and enemy is Node3D:
		_director.on_enemy_died(enemy as Node3D)
