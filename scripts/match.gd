extends Node3D

const _TexGen = preload("res://scripts/tex_gen.gd")
const _ArenaProps = preload("res://scripts/arena_props.gd")
const _RunConfig = preload("res://scripts/run_config.gd")
const _StoryPenthouse = preload("res://scripts/story_penthouse_level.gd")
const _StoryCitadel = preload("res://scripts/story_citadel_level.gd")
const _StoryRooftops = preload("res://scripts/story_rooftops_level.gd")
const _StoryDirector := preload("res://scripts/story_director.gd")
const _WeaponPickup = preload("res://scripts/weapon_pickup.gd")
const _SaveManager := preload("res://scripts/save_manager.gd")
const _LevelDressing := preload("res://scripts/level_dressing.gd")
const _PAINTERLY_SHADER := preload("res://shaders/chrono_grade.gdshader")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")

const SPAWNS: Array[Vector3] = [
	Vector3(-15, 0.1, -14),
	Vector3(15, 0.1, -13),
	Vector3(-16, 0.1, 1),
	Vector3(16, 0.1, -1),
	Vector3(-6, 0.1, -15),
	Vector3(14, 0.1, 7),
	Vector3(-14, 0.1, -6),
	Vector3(8, 0.1, -15),
	Vector3(0, 0.1, -16),
	Vector3(-16, 0.1, 11),
]

const GEL_CACHE_POSITIONS: Array[Vector3] = [
	Vector3(-4.5, 0.05, 4.5),
	Vector3(4.5, 0.05, -2.5),
	Vector3(0.0, 0.05, -13.0),
]

const CITADEL_GEL_CACHES: Array[Vector3] = [
	Vector3(-5.2, 0.05, 4.2),
	Vector3(5.2, 0.05, -3.5),
	Vector3(0.0, 0.05, -12.8),
]

const FOUNDRY_GEL_CACHES: Array[Vector3] = [
	Vector3(-5.5, 0.05, 4.5),
	Vector3(5.5, 0.05, -3.0),
	Vector3(0.0, 0.05, -13.2),
]

const ROOFTOP_GEL_CACHES: Array[Vector3] = [
	Vector3(-4.6, 0.05, 3.6),
	Vector3(4.6, 0.05, -2.8),
	Vector3(0.0, 0.05, -13.4),
]

const TUTORIAL_GEL_CACHES: Array[Vector3] = [
	Vector3(-3.0, 0.05, 8.0),
	Vector3(3.0, 0.05, 8.0),
	Vector3(0.0, 0.05, 2.0),
]

const MAX_WAVES := 10
const CLEAR_SCORE_BONUS := 2500
const INTERMISSION_DURATION := 9.0
const PLAYER_START_POS := Vector3(0.0, 0.1, 14.0)
## 10-wave assault rhythm across the 4 interconnected chambers:
## Breach In (0->1->2->3), Counter-Assault Sweep (2->1->0), Final Push to Sanctum (1->2->3).
const WAVE_CHAMBER_SEQUENCE: Array[int] = [0, 1, 2, 3, 2, 1, 0, 1, 2, 3]

var current_env: String = "dockyard"
var in_main_menu: bool = true
var wave := 1
var score := 0
var alive := 0
var player_down := false
var run_victory := false
var victory_rewards: Dictionary = {}
var _advancing := false
var intermission_t := 0.0
var last_unlock_name := ""
var last_unlock_desc := ""
## Name and counter-tip shown the first time each hostile type appears in a run.
const KIND_INFO := {
	"grenadier": ["GRENADIER", "LOBS FRAGS  ·  KEEP MOVING"],
	"breacher": ["BREACHER", "SHOTGUN RUSHER  ·  LEAP CLEAR OR TAKE IT DOWN"],
	"marksman": ["MARKSMAN", "LONG-RANGE SHOT  ·  BREAK LINE OF SIGHT FROM THE TEAL LASER"],
	"juggernaut": ["JUGGERNAUT", "HELMET STOPS ONE HEADSHOT  ·  EXECUTE IGNORES ARMOUR"],
}
var new_threats: Array[String] = []
var _seen_kinds: Dictionary = {}
var run_new_record := false
var awaiting_augment := false
var augment_choices: Array[Dictionary] = []
var run_augments: Array[String] = []
var kills := 0
var run_time := 0.0
var _world_root: Node3D = null

# Multi-Chamber Progression State (public API for enemy.gd, hud.gd, player.gd)
var chambers: Array[Dictionary] = []
var chamber_gates: Array[Dictionary] = []
var active_chamber_index: int = 0
var target_chamber_index: int = 0
var unlocked_chamber_max: int = 0
var chamber_state: String = "combat" # "combat" | "clearing" | "advance" | "tutorial"
var active_chamber_name: String = ""
var next_chamber_name: String = ""
var next_chamber_waypoint: Vector3 = Vector3.ZERO
var map_bounds: Rect2 = Rect2(-18.5, -18.5, 37.0, 37.0)
var _chamber_trigger_cooldown: float = 0.0

# Interactive Tutorial State
var tutorial_step := 0
var tutorial_complete := false
var _tut_did_leap := false
var _tut_did_takedown := false
var _tut_did_execute := false
var _tut_step_targets_total := 0
var _tut_advancing := false

# Story Mode State (Mission 01: Penthouse)
const LEDGER_HEIST_DUR := 1.8
var cutscene_active := false
var story_complete := false
var story_ledger_stolen := false
var story_stealing_ledger := false
var story_heist_t := 0.0
var story_near_ledger := false
var _story_data: Dictionary = {}
var _story_triggered: Dictionary = {}
## Mission 02: the citadel bells have rung (side routes barred, every room on alert).
var story_alarm_raised := false
var _ending_t := -1.0
var _ending_step := 0
var _rival: Dictionary = {}
var _gas: MeshInstance3D = null
## Mission 03: last solid roof Nocturne stood on (falls rewind here).
var _last_safe := Vector3.ZERO
var _recall_cd := 0.0
var _director: _StoryDirector = null
var _shot_mag: Dictionary = {}


func _enter_tree() -> void:
	add_to_group("match")


func is_story() -> bool:
	return current_env.begins_with("story_")


func is_citadel() -> bool:
	return current_env == "story_citadel"


func is_rooftops() -> bool:
	return current_env == "story_rooftops"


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


func is_tutorial() -> bool:
	return current_env == "tutorial"


func is_multi_chamber() -> bool:
	return (not is_tutorial()) and (not is_story()) and chambers.size() > 1


func get_chamber_count() -> int:
	return maxi(chambers.size(), 1)


func get_player_spawn() -> Vector3:
	return PLAYER_START_POS


func get_map_bounds() -> Rect2:
	return map_bounds


func get_active_chamber_bounds() -> Rect2:
	if active_chamber_index >= 0 and active_chamber_index < chambers.size():
		return chambers[active_chamber_index]["bounds"] as Rect2
	return map_bounds


func get_chamber_waypoint() -> Vector3:
	return next_chamber_waypoint


func get_chamber_at_point(world_pos: Vector3) -> int:
	if chambers.is_empty():
		return 0
	var p2 := Vector2(world_pos.x, world_pos.z)
	for c in chambers:
		var r: Rect2 = c["bounds"]
		if r.grow(0.45).has_point(p2):
			return int(c["index"])
	var best_idx := 0
	var best_d := 1e12
	for c in chambers:
		var ctr: Vector3 = c["center"]
		var d := Vector2(ctr.x - world_pos.x, ctr.z - world_pos.z).length_squared()
		if d < best_d:
			best_d = d
			best_idx = int(c["index"])
	return best_idx


func is_point_in_playable_area(world_pos: Vector3, margin: float = 0.5) -> bool:
	var p2 := Vector2(world_pos.x, world_pos.z)
	if chambers.is_empty():
		return map_bounds.grow(-margin).has_point(p2)
	for c in chambers:
		if not bool(c.get("unlocked", false)):
			continue
		var r: Rect2 = c["bounds"]
		var inset := minf(margin, minf(r.size.x, r.size.y) * 0.35)
		if r.grow(-inset).has_point(p2):
			return true
	# Also allow open doorway threshold corridors connecting unlocked chambers.
	for g in chamber_gates:
		if not bool(g.get("open", false)):
			continue
		var gp: Vector3 = g["pos"]
		var w := maxf(float(g.get("width", 6.0)) * 0.5 - margin * 0.4, 1.0)
		var along_z := bool(g.get("along_z", false))
		var half_x := 1.4 if along_z else w
		var half_z := w if along_z else 1.4
		if absf(world_pos.x - gp.x) <= half_x and absf(world_pos.z - gp.z) <= half_z:
			return true
	return false


func get_open_doorways() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g in chamber_gates:
		if bool(g.get("open", false)):
			out.append({
				"index": int(g["index"]),
				"pos": g["pos"] as Vector3,
				"along_z": bool(g["along_z"]),
				"width": float(g["width"]),
				"from_chamber": int(g["from_chamber"]),
				"to_chamber": int(g["to_chamber"]),
			})
	return out


func get_chamber_hud_info() -> Dictionary:
	var ch_list: Array[Dictionary] = []
	for c in chambers:
		var idx := int(c["index"])
		ch_list.append({
			"index": idx,
			"id": str(c["id"]),
			"name": str(c["name"]),
			"bounds": c["bounds"] as Rect2,
			"center": c["center"] as Vector3,
			"unlocked": bool(c.get("unlocked", false)),
			"cleared": bool(c.get("cleared", false)),
			"active": idx == active_chamber_index,
			"target": idx == target_chamber_index and chamber_state == "advance",
		})
	var g_list: Array[Dictionary] = []
	for g in chamber_gates:
		g_list.append({
			"index": int(g["index"]),
			"pos": g["pos"] as Vector3,
			"along_z": bool(g["along_z"]),
			"width": float(g["width"]),
			"open": bool(g.get("open", false)),
			"from": int(g["from_chamber"]),
			"to": int(g["to_chamber"]),
		})
	return {
		"multi_chamber": is_multi_chamber(),
		"state": chamber_state,
		"active_index": active_chamber_index,
		"target_index": target_chamber_index,
		"total": get_chamber_count(),
		"active_name": active_chamber_name,
		"next_name": next_chamber_name,
		"waypoint": next_chamber_waypoint,
		"awaiting_entry": chamber_state == "advance" and not awaiting_augment and not in_main_menu and not player_down and not run_victory,
		"intermission_t": intermission_t,
		"unlocked_max": unlocked_chamber_max,
		"map_bounds": map_bounds,
		"chambers": ch_list,
		"gates": g_list,
	}


func get_tutorial_status() -> Dictionary:
	var titles := [
		"DRILL 01 // MOVEMENT & PRECISION",
		"DRILL 02 // TIME LEAP",
		"DRILL 03 // CQC TAKEDOWN",
		"DRILL 04 // MARK & EXECUTE",
		"DRILL 05 // BIO-GELS & GUN STORE",
		"FINAL DRILL // LIVE COMBAT TEST",
	]
	var objectives := [
		"Move with WASD and eliminate the range target with Left-Click (aim for the head!).",
		"Press SPACE to freeze time, wind up & dive in slow-mo — shoot 2 targets!",
		"Sprint [SHIFT] up close to the target and press E for a melee Takedown (fills Execute!).",
		"Hold RMB to aim, press ALT to MARK all 3 targets (they turn RED in range), then press CTRL to Execute!",
		"Grab Bio-Gels, press TAB (or B) to open the Store, buy a weapon/upgrade & close.",
		"Use Time Leap, Mark & Execute, and your new gun to clear 3 live guards!",
	]
	var s := clampi(tutorial_step, 0, titles.size() - 1)
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var done_cnt := maxi(0, _tut_step_targets_total - alive)
	var prog := ""
	if tutorial_complete:
		prog = "ALL DRILLS CLEARED  |  [M] MAIN MENU  |  [R] REPLAY"
	elif s == 0:
		prog = "TARGET: %d / %d" % [done_cnt, _tut_step_targets_total]
	elif s == 1:
		var leap_tag := "LEAP: DONE" if _tut_did_leap else "PRESS SPACE"
		if alive == 0 and not _tut_did_leap:
			leap_tag = "NOW PRESS SPACE TO TIME LEAP!"
		prog = "%s   |   TARGETS: %d / %d" % [leap_tag, done_cnt, _tut_step_targets_total]
	elif s == 2:
		prog = "APPROACH WITHIN 2m & PRESS [E]   |   TARGET: %d / %d" % [done_cnt, _tut_step_targets_total]
	elif s == 3:
		var tags_n := (player.get("tags") as Array).size() if (player and player.get("tags") is Array) else 0
		prog = "MARKED: %d / 3   |   REMAINING: %d" % [tags_n, alive]
	elif s == 4:
		var gels_n := int(player.get("gels")) if player else 0
		var w_cnt := (player.get("owned_weapons") as Array).size() if (player and player.get("owned_weapons") is Array) else 1
		var up_cnt := (player.get("upgrades") as Dictionary).size() if (player and player.get("upgrades") is Dictionary) else 0
		if w_cnt >= 2 or up_cnt >= 1:
			prog = "PURCHASE COMPLETE — CLOSE STORE [TAB / ESC] TO ADVANCE"
		else:
			prog = "GELS: %d   |   PRESS [TAB / B] & BUY A GUN OR UPGRADE" % gels_n
	elif s == 5:
		prog = "GUARDS CLEARED: %d / %d" % [done_cnt, _tut_step_targets_total]
	return {
		"active": is_tutorial() and not in_main_menu,
		"complete": tutorial_complete,
		"step": s,
		"total_steps": titles.size(),
		"title": titles[s],
		"objective": objectives[s],
		"progress": prog,
	}


func _ready() -> void:
	_setup_painterly_post()
	_prewarm_enemy_kinds()
	var skip_menu := _RunConfig.skip_menu_on_reload
	_RunConfig.skip_menu_on_reload = false
	if skip_menu and _RunConfig.game_mode == "story":
		current_env = _RunConfig.selected_story_level
	else:
		_RunConfig.game_mode = "wave"
		current_env = _RunConfig.selected_env
	load_environment(current_env)
	_ensure_player_signals()
	if skip_menu:
		start_run()
	else:
		_spawn_gel_caches(2)
		_spawn_wave()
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
	run_victory = false
	victory_rewards = {}
	intermission_t = 0.0
	last_unlock_name = ""
	last_unlock_desc = ""
	tutorial_complete = false
	story_complete = false
	cutscene_active = false
	var hud_root := get_node_or_null("HUD/Root")
	if hud_root and hud_root.has_method("stop_story_cutscene"):
		hud_root.call("stop_story_cutscene")
	_tut_advancing = false
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.set("in_main_menu", true)
		var body := player.get_node_or_null("Body")
		if body is Node3D:
			(body as Node3D).rotation.y = float(player.get("menu_preview_yaw"))
		if player.has_method("_apply_view"):
			player.call("_apply_view")
	for grp in ["enemy", "gel_pickup", "story_pickup"]:
		for node in get_tree().get_nodes_in_group(grp):
			if node is Node3D:
				(node as Node3D).visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _clear_dynamic_entities() -> void:
	if not is_inside_tree():
		return
	for grp in ["enemy", "enemy_bullet", "enemy_grenade", "gel_pickup", "blood_fx", "story_pickup"]:
		for node in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(node):
				node.remove_from_group(grp)
				if node.get_parent():
					node.get_parent().remove_child(node)
				node.queue_free()


func start_story_mode(level_id: String = "story_penthouse") -> void:
	_RunConfig.game_mode = "story"
	_RunConfig.selected_story_level = level_id if _RunConfig.STORY_LEVELS.has(level_id) else "story_penthouse"
	_RunConfig.selected_character = "vampire"
	# A fresh mission must rebuild its level (gates, doors and props start untouched).
	_story_data = {}
	start_run()
	save_current_game()


func start_new_game(save_path: String = "") -> void:
	start_run()
	if not is_tutorial():
		save_current_game(save_path)


func quick_save(path: String = "") -> bool:
	if in_main_menu or player_down or run_victory or story_complete or is_tutorial() or awaiting_augment:
		return false
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player and bool(player.get("dead")):
		return false
	return save_current_game(path)


func save_current_game(path: String = "") -> bool:
	if is_tutorial():
		return false
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var pos := PLAYER_START_POS
	var pyaw := 0.0
	var hp := 100.0
	var gels_n := 3
	var owned_w: Array[String] = []
	var eq_w := "pistol"
	var ups: Dictionary = {}
	var saved_mag: Dictionary = {}
	var saved_res: Dictionary = {}
	if player:
		if player is Node3D:
			pos = (player as Node3D).global_position
		pyaw = float(player.get("yaw"))
		hp = float(player.get("health"))
		gels_n = int(player.get("gels"))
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

	var save_ch_state := "advance" if chamber_state == "advance" else "combat"
	var data: Dictionary = {
		"mode": "story" if is_story() else "wave",
		"level_id": current_env,
		"character": "vampire",
		"customization": _RunConfig.export_customization_indices(),
		"player_pos": [pos.x, pos.y, pos.z],
		"player_yaw": pyaw,
		"health": hp,
		"score": score,
		"wave": wave,
		"chamber_index": active_chamber_index,
		"target_chamber_index": target_chamber_index,
		"unlocked_chamber_max": unlocked_chamber_max,
		"chamber_state": save_ch_state,
		"chamber_name": active_chamber_name,
		"gels": gels_n,
		"owned_weapons": owned_w,
		"equipped_weapon": eq_w,
		"ammo_mag": saved_mag,
		"ammo_reserve": saved_res,
		"upgrades": ups,
		"story_ledger_stolen": story_ledger_stolen,
		"story_triggered": _story_flags(),
		"story_layout": int(_story_data.get("layout_version", 1)),
		"story_complete": story_complete,
		"saved_at": Time.get_datetime_string_from_system(false, true),
	}
	return _SaveManager.save_game(data, path)


func load_saved_game(path: String = "") -> bool:
	var data: Dictionary = _SaveManager.load_game(path)
	if data.is_empty():
		return false

	var mode: String = str(data.get("mode", "wave"))
	var level_id: String = str(data.get("level_id", "story_penthouse" if mode == "story" else "dockyard"))
	if mode == "story":
		if not _RunConfig.STORY_LEVELS.has(level_id):
			level_id = "story_penthouse"
		_RunConfig.game_mode = "story"
		_RunConfig.selected_story_level = level_id
	else:
		if not _RunConfig.ENVIRONMENTS.has(level_id) or level_id == "tutorial":
			level_id = "dockyard"
		_RunConfig.game_mode = "wave"
		_RunConfig.selected_env = level_id

	var char_id: String = "vampire"
	_RunConfig.selected_character = char_id

	var custom_var: Variant = data.get("customization", {})
	if custom_var is Dictionary:
		_RunConfig.apply_customization_indices(custom_var as Dictionary)

	_clear_dynamic_entities()

	in_main_menu = false
	player_down = false
	run_victory = false
	victory_rewards = {}
	intermission_t = 0.0
	last_unlock_name = ""
	last_unlock_desc = ""
	_advancing = false
	awaiting_augment = false
	augment_choices = []
	run_augments = []
	kills = 0
	run_time = 0.0
	tutorial_complete = false
	_tut_advancing = false
	alive = 0
	wave = clampi(int(data.get("wave", 1)), 1, MAX_WAVES)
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

	var default_pos: Vector3 = _story_data.get("spawn_pos", Vector3(0.0, 0.1, 66.0)) as Vector3 if mode == "story" else PLAYER_START_POS
	var saved_pos: Vector3 = default_pos
	var pos_var: Variant = data.get("player_pos", [])
	if pos_var is Array and (pos_var as Array).size() >= 3:
		var parr := pos_var as Array
		var candidate := Vector3(float(parr[0]), float(parr[1]), float(parr[2]))
		# Guard against legacy Harvest Road coordinates when loading Mission 01
		if mode != "story" or map_bounds.has_point(Vector2(candidate.x, candidate.z)):
			saved_pos = candidate
	var saved_yaw: float = float(data.get("player_yaw", 0.0))
	if mode == "story" and int(data.get("story_layout", 1)) != int(_story_data.get("layout_version", 1)):
		# Save from before the mission was rebuilt: restart the mission from the landing dock.
		saved_pos = default_pos
		saved_yaw = 0.0
		story_ledger_stolen = false
		story_heist_t = 0.0
		story_complete = false
		_story_triggered.clear()
	_director = null
	_shot_mag.clear()

	if mode != "story":
		var max_ch := maxi(chambers.size() - 1, 0)
		var default_ch := _chamber_for_wave(wave)
		active_chamber_index = clampi(int(data.get("chamber_index", default_ch)), 0, max_ch)
		target_chamber_index = clampi(int(data.get("target_chamber_index", active_chamber_index)), 0, max_ch)
		var default_unlocked := clampi(mini(wave - 1, max_ch), 0, max_ch)
		unlocked_chamber_max = clampi(
			maxi(int(data.get("unlocked_chamber_max", default_unlocked)), maxi(active_chamber_index, target_chamber_index)),
			0,
			max_ch
		)
		var loaded_state := str(data.get("chamber_state", "combat"))
		chamber_state = "advance" if (loaded_state == "advance" and is_multi_chamber()) else "combat"
		_sync_chamber_unlocks(true)
		_refresh_chamber_labels()
		if not is_point_in_playable_area(saved_pos, 0.25) and not chambers.is_empty():
			var fallback_c := chambers[active_chamber_index]
			saved_pos = (fallback_c["center"] as Vector3) + Vector3(0.0, 0.1, 0.0)

	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var restored_weapons: Array[String] = []
	if player:
		if mode == "story" and player.has_method("configure_story_mission1"):
			player.call("configure_story_mission1", saved_pos)
		elif player.has_method("reset_for_run"):
			player.call("reset_for_run", saved_pos)

		_RunConfig.selected_character = char_id
		player.set("yaw", saved_yaw)
		player.set("pitch", 0.0)
		player.set("health", clampf(float(data.get("health", 100.0)), 1.0, 100.0))
		player.set("gels", maxi(0, int(data.get("gels", 3))))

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
					var mmax := int((WeaponCatalog.WEAPONS[mwid] as Dictionary).get("mag_size", 0))
					if mmax > 0:
						p_mag[mwid] = clampi(int((mag_var as Dictionary)[mk]), 0, mmax)
			player.set("ammo_mag", p_mag)
		var res_var: Variant = data.get("ammo_reserve", {})
		if res_var is Dictionary and not (res_var as Dictionary).is_empty():
			var p_res: Dictionary = player.get("ammo_reserve") if player.get("ammo_reserve") is Dictionary else {}
			for rk in (res_var as Dictionary).keys():
				var rwid := str(rk)
				if WeaponCatalog.WEAPONS.has(rwid):
					var rmax := int((WeaponCatalog.WEAPONS[rwid] as Dictionary).get("reserve_max", 0))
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

	if mode == "story":
		if story_ledger_stolen:
			_apply_ledger_stolen_visuals(true)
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
	elif chamber_state == "advance":
		_spawn_gel_caches_for_chamber(target_chamber_index, 1)
		_update_chamber_waypoint(player as Node3D)
	else:
		_spawn_gel_caches_for_chamber(active_chamber_index, 2)
		_spawn_wave()

	_ensure_player_signals()
	if story_complete:
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


func start_run() -> void:
	in_main_menu = false
	wave = 1
	score = 0
	alive = 0
	player_down = false
	run_victory = false
	victory_rewards = {}
	_advancing = false
	intermission_t = 0.0
	last_unlock_name = ""
	last_unlock_desc = ""
	run_new_record = false
	awaiting_augment = false
	augment_choices = []
	run_augments = []
	kills = 0
	run_time = 0.0
	tutorial_complete = false
	_tut_advancing = false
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
	_seen_kinds = {}
	new_threats = []
	_chamber_trigger_cooldown = 0.0

	_clear_dynamic_entities()

	var player := get_tree().get_first_node_in_group("player")
	if _RunConfig.game_mode == "story":
		_RunConfig.selected_character = "vampire"
		if current_env != _RunConfig.selected_story_level or _story_data.is_empty():
			load_environment(_RunConfig.selected_story_level)
		var sp: Vector3 = _story_data.get("spawn_pos", Vector3(0.0, 0.1, 66.0)) as Vector3
		if player and player.has_method("configure_story_mission1"):
			player.call("configure_story_mission1", sp)
		elif player and player.has_method("reset_for_run"):
			player.call("reset_for_run", sp)
		var pickups: Array = _story_data.get("pickups", [])
		for pk in pickups:
			if pk is Dictionary:
				var pdict := pk as Dictionary
				_WeaponPickup.spawn(self, pdict["pos"] as Vector3, str(pdict.get("weapon_id", "smg")), str(pdict.get("label", "WEAPON")))
		var story_caches: Array = _story_data.get("gel_caches", [])
		for gc in story_caches:
			if gc is Vector3:
				GelPickup.spawn(self, gc as Vector3, 2)
		# Guards on station in the sky garden and on the gala terrace; the rest of the
		# building is staffed a room or two ahead of Nocturne by the director.
		_director = _StoryDirector.new()
		_director.setup(self, _story_data, {})
		_director.restore(sp)
		if bool(_story_data.get("goal_only", false)):
			# No item to steal on this one: the run itself is the job.
			story_ledger_stolen = true
		_last_safe = sp
		start_mission1_cutscene()
	else:
		if is_story() or current_env != _RunConfig.selected_env:
			load_environment(_RunConfig.selected_env)
		_reset_chambers_for_new_run()
		if player and player.has_method("reset_for_run"):
			player.call("reset_for_run", PLAYER_START_POS)
		if is_tutorial():
			chamber_state = "tutorial"
			_start_tutorial()
		else:
			# Apply permanent 10-wave completion rewards (bonus starting Bio-Gels & Quad Mark Link)
			if player:
				player.set("gels", _SaveManager.get_starting_gels())
				if _SaveManager.has_any_clear():
					var ups: Dictionary = player.get("upgrades")
					ups["mark_slot4"] = true
					player.set("MAX_TAGS", 4)
			_spawn_gel_caches_for_chamber(0, 2)
			_trigger_chamber_encounter(0, false)
	_ensure_player_signals()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if cutscene_active else Input.MOUSE_MODE_CAPTURED


func start_mission1_cutscene() -> void:
	var hud_root := get_node_or_null("HUD/Root")
	if hud_root == null or not hud_root.has_method("start_story_cutscene"):
		return
	cutscene_active = true
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player:
		player.set("menu_open", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud_root.call("start_story_cutscene", current_env)


func end_story_cutscene(_skipped: bool = false) -> void:
	cutscene_active = false
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player:
		player.set("menu_open", false)
	if not in_main_menu and not player_down and not story_complete:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Quit from the pause menu: keep the run (same rule as returning to the menu), then exit.
func quit_game() -> void:
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var is_alive := (not player_down) and (player == null or not bool(player.get("dead")))
	if not in_main_menu and is_alive and not run_victory and not story_complete and not is_tutorial():
		save_current_game()
	Engine.time_scale = 1.0
	get_tree().quit()


func return_to_main_menu() -> void:
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var is_alive := (not player_down) and (player == null or not bool(player.get("dead")))
	if not in_main_menu and is_alive and not run_victory and not story_complete and not is_tutorial():
		save_current_game()
	_RunConfig.game_mode = "wave"
	_RunConfig.skip_menu_on_reload = false
	Engine.time_scale = 1.0
	if is_inside_tree():
		get_tree().paused = false
		get_tree().set_meta("executing", false)
		get_tree().reload_current_scene()


func load_environment(env_id: String) -> void:
	if _RunConfig.STORY_LEVELS.has(env_id):
		current_env = env_id
		_RunConfig.selected_story_level = env_id
	else:
		current_env = env_id if _RunConfig.ENVIRONMENTS.has(env_id) else "dockyard"
		_RunConfig.selected_env = current_env
	chambers.clear()
	chamber_gates.clear()
	active_chamber_index = 0
	target_chamber_index = 0
	unlocked_chamber_max = 0
	chamber_state = "tutorial" if current_env == "tutorial" else "combat"
	active_chamber_name = ""
	next_chamber_name = ""
	next_chamber_waypoint = Vector3.ZERO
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
		"story_citadel":
			_story_data = _StoryCitadel.build(_world_root)
		"story_rooftops":
			_story_data = _StoryRooftops.build(_world_root)
		"tutorial":
			_story_data = {}
			_build_tutorial(_world_root)
		"citadel":
			_story_data = {}
			_build_citadel(_world_root)
		"foundry":
			_story_data = {}
			_build_foundry(_world_root)
		"rooftop":
			_story_data = {}
			_build_rooftop(_world_root)
		_:
			_story_data = {}
			_build_dockyard(_world_root)

	_finalize_chamber_bounds()
	_reset_chambers_for_new_run()

	if in_main_menu and is_inside_tree():
		var player := get_tree().get_first_node_in_group("player")
		if player is Node3D:
			var preview_pos: Vector3 = _story_data.get("spawn_pos", Vector3(0.0, 0.1, 66.0)) if is_story() else PLAYER_START_POS
			(player as Node3D).global_position = preview_pos
			player.set("_prev_phys_pos", preview_pos)
			player.set("_curr_phys_pos", preview_pos)
			if player.has_method("_apply_view"):
				player.call("_apply_view")


func _finalize_chamber_bounds() -> void:
	if is_story() and _story_data.get("bounds") is Rect2:
		map_bounds = _story_data["bounds"] as Rect2
		return
	if chambers.is_empty():
		map_bounds = Rect2(-18.5, -18.5, 37.0, 37.0)
		return
	var merged: Rect2 = chambers[0]["bounds"]
	for i in range(1, chambers.size()):
		merged = merged.merge(chambers[i]["bounds"] as Rect2)
	map_bounds = merged


func _reset_chambers_for_new_run() -> void:
	active_chamber_index = 0
	target_chamber_index = 0
	unlocked_chamber_max = 0
	chamber_state = "tutorial" if is_tutorial() else "combat"
	for c in chambers:
		var idx := int(c["index"])
		c["cleared"] = false
		c["unlocked"] = (idx == 0)
	for g in chamber_gates:
		g["open"] = false
		g["open_t"] = 0.0
		g["target_open"] = 0.0
		_ArenaProps.set_chamber_gate_state(g, 0.0, false)
	_refresh_chamber_labels()


func _sync_chamber_unlocks(instant_gates: bool) -> void:
	for c in chambers:
		var idx := int(c["index"])
		c["unlocked"] = idx <= unlocked_chamber_max
		if idx < unlocked_chamber_max:
			c["cleared"] = true
	for g_idx in chamber_gates.size():
		if g_idx < unlocked_chamber_max:
			_unlock_gate(g_idx, instant_gates)
		else:
			var g := chamber_gates[g_idx]
			g["open"] = false
			g["open_t"] = 0.0
			g["target_open"] = 0.0
			_ArenaProps.set_chamber_gate_state(g, 0.0, false)


func _unlock_gate(gate_idx: int, instant: bool = false) -> void:
	if gate_idx < 0 or gate_idx >= chamber_gates.size():
		return
	var g := chamber_gates[gate_idx]
	var was_open := bool(g.get("open", false))
	g["open"] = true
	g["target_open"] = 1.0
	if instant:
		g["open_t"] = 1.0
		_ArenaProps.set_chamber_gate_state(g, 1.0, true)
	elif not was_open:
		# Flip beacon immediately and play spatial unlock pulse & chime while doors slide open.
		_ArenaProps.set_chamber_gate_state(g, float(g.get("open_t", 0.0)), true)
		var gpos: Vector3 = (g["pos"] as Vector3) + Vector3(0.0, 1.4, 0.0)
		if is_inside_tree():
			Fx.time_stop_wave(self, gpos, Color(0.28, 0.96, 0.72, 0.78), 7.5)
			AudioFx.play_3d(self, "execute", gpos, -5.0, 0.72, 60.0)


func _chamber_for_wave(wv: int) -> int:
	if chambers.is_empty():
		return 0
	var idx := clampi(wv - 1, 0, WAVE_CHAMBER_SEQUENCE.size() - 1)
	return clampi(WAVE_CHAMBER_SEQUENCE[idx], 0, chambers.size() - 1)


func _pick_next_chamber(next_wave: int) -> int:
	var planned := _chamber_for_wave(next_wave)
	if chambers.size() <= 1:
		return 0
	# Waves 1..4 always unlock & breach forward sequentially 0 -> 1 -> 2 -> 3.
	if next_wave <= chambers.size():
		return planned
	# Waves 5..10: avoid targeting the exact chamber the player is already standing in.
	var player := get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	if player != null and get_chamber_at_point(player.global_position) == planned:
		var alt := planned - 1 if planned > 0 else planned + 1
		return clampi(alt, 0, chambers.size() - 1)
	return planned


func _refresh_chamber_labels() -> void:
	if chambers.is_empty():
		active_chamber_name = "TRAINING BAY" if is_tutorial() else ""
		next_chamber_name = ""
		next_chamber_waypoint = Vector3.ZERO
		return
	active_chamber_index = clampi(active_chamber_index, 0, chambers.size() - 1)
	target_chamber_index = clampi(target_chamber_index, 0, chambers.size() - 1)
	active_chamber_name = str(chambers[active_chamber_index]["name"])
	if chamber_state == "advance":
		next_chamber_name = str(chambers[target_chamber_index]["name"])
		var player := get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
		_update_chamber_waypoint(player)
	else:
		next_chamber_name = ""
		next_chamber_waypoint = Vector3.ZERO


func _update_chamber_waypoint(player: Node3D) -> void:
	if chambers.is_empty() or chamber_state != "advance":
		next_chamber_waypoint = Vector3.ZERO
		return
	var tgt := chambers[clampi(target_chamber_index, 0, chambers.size() - 1)]
	var tgt_center: Vector3 = (tgt["center"] as Vector3) + Vector3(0.0, 1.55, 0.0)
	if player == null:
		var g_idx := int(tgt.get("gate_index", -1))
		if g_idx >= 0 and g_idx < chamber_gates.size():
			next_chamber_waypoint = (chamber_gates[g_idx]["pos"] as Vector3) + Vector3(0.0, 1.55, 0.0)
		else:
			next_chamber_waypoint = tgt_center
		return
	var p_ch := get_chamber_at_point(player.global_position)
	if p_ch == target_chamber_index:
		next_chamber_waypoint = tgt_center
		return
	# Guide through the next gate along the path from player's current chamber to target_chamber_index.
	var step_dir := 1 if target_chamber_index > p_ch else -1
	var next_hop := p_ch + step_dir
	var gate_idx := mini(p_ch, next_hop)
	if gate_idx >= 0 and gate_idx < chamber_gates.size():
		var gpos: Vector3 = (chamber_gates[gate_idx]["pos"] as Vector3) + Vector3(0.0, 1.55, 0.0)
		var flat_d := Vector2(player.global_position.x - gpos.x, player.global_position.z - gpos.z).length()
		if flat_d < 3.4 and next_hop == target_chamber_index:
			next_chamber_waypoint = tgt_center
		else:
			next_chamber_waypoint = gpos
	else:
		next_chamber_waypoint = tgt_center


func _trigger_chamber_encounter(ch_idx: int, play_fx: bool = true) -> void:
	if not chambers.is_empty():
		active_chamber_index = clampi(ch_idx, 0, chambers.size() - 1)
		target_chamber_index = active_chamber_index
		unlocked_chamber_max = maxi(unlocked_chamber_max, active_chamber_index)
		chambers[active_chamber_index]["unlocked"] = true
	chamber_state = "combat"
	intermission_t = 0.0
	_advancing = false
	_refresh_chamber_labels()
	if play_fx and is_inside_tree():
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var fx_pos := player.global_position if player != null else (chambers[active_chamber_index]["center"] as Vector3)
		Fx.time_stop_wave(self, fx_pos, Color(0.96, 0.42, 0.22, 0.55), 6.2)
		AudioFx.play_2d(self, "tag", -6.5, 0.78, false)
	_spawn_wave()
	if not in_main_menu and not is_tutorial():
		save_current_game()


func get_spawns() -> Array[Vector3]:
	if active_chamber_index >= 0 and active_chamber_index < chambers.size():
		var raw: Variant = chambers[active_chamber_index].get("spawns", [])
		if raw is Array and not (raw as Array).is_empty():
			var out: Array[Vector3] = []
			for pt in (raw as Array):
				if pt is Vector3:
					out.append(pt as Vector3)
			if not out.is_empty():
				return out
	return SPAWNS


func get_gel_caches() -> Array[Vector3]:
	if active_chamber_index >= 0 and active_chamber_index < chambers.size():
		var raw: Variant = chambers[active_chamber_index].get("gel_caches", [])
		if raw is Array and not (raw as Array).is_empty():
			var out: Array[Vector3] = []
			for pt in (raw as Array):
				if pt is Vector3:
					out.append(pt as Vector3)
			if not out.is_empty():
				return out
	match current_env:
		"tutorial":
			return TUTORIAL_GEL_CACHES
		"citadel":
			return CITADEL_GEL_CACHES
		"foundry":
			return FOUNDRY_GEL_CACHES
		"rooftop":
			return ROOFTOP_GEL_CACHES
		_:
			return GEL_CACHE_POSITIONS


func add_execute_score(count: int) -> void:
	score += count * 150 + maxi(count - 1, 0) * 75


func on_player_down() -> void:
	player_down = true
	awaiting_augment = false
	intermission_t = 0.0
	if not is_story():
		run_new_record = _SaveManager.record_run(current_env, wave, score)
		# Roguelite rules: a fallen operative's wave run cannot be resumed.
		if not is_tutorial():
			_SaveManager.delete_save()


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


## True between the last kill of a wave and the next wave/draft transition.
func is_wave_clearing() -> bool:
	return _advancing and intermission_t <= 0.0 and chamber_state != "advance" and not awaiting_augment and not in_main_menu and not player_down and not run_victory


## True during the breathing/prep window after picking an augment.
func is_intermission() -> bool:
	return intermission_t > 0.0 and not in_main_menu and not player_down and not run_victory and not awaiting_augment


## True when a chamber is cleared, the next gate is open, and the player should advance into the next chamber.
func is_awaiting_chamber_entry() -> bool:
	return is_multi_chamber() and chamber_state == "advance" and not in_main_menu and not player_down and not run_victory and not awaiting_augment


## Player can press ENTER during intermission / advance to deploy the next encounter right away.
func skip_intermission() -> bool:
	if not is_intermission() and not is_awaiting_chamber_entry():
		return false
	intermission_t = 0.0
	_launch_intermission_wave()
	return true


func _launch_intermission_wave() -> void:
	if in_main_menu or player_down or run_victory:
		return
	intermission_t = 0.0
	_advancing = false
	if is_multi_chamber():
		_trigger_chamber_encounter(target_chamber_index, true)
	else:
		_spawn_wave()
		save_current_game()


func get_best_record() -> Dictionary:
	return _SaveManager.get_best(current_env)


func _process(_delta: float) -> void:
	var real_dt := clampf(_delta / maxf(Engine.time_scale, 0.001), 0.0001, 0.08)
	_step_gate_animations(real_dt)
	if in_main_menu or player_down or run_victory:
		return
	var p0 := get_tree().get_first_node_in_group("player")
	var terminal_open := p0 != null and bool(p0.get("menu_open"))
	if not awaiting_augment and not terminal_open:
		run_time += real_dt
		if _chamber_trigger_cooldown > 0.0:
			_chamber_trigger_cooldown = maxf(0.0, _chamber_trigger_cooldown - real_dt)
		if intermission_t > 0.0:
			intermission_t = maxf(0.0, intermission_t - real_dt)
			# In single-chamber mode, expiry auto-spawns; in multi-chamber mode,
			# combat waits cleanly until the player crosses into the next chamber's trigger!
			if intermission_t <= 0.0 and not is_multi_chamber():
				_launch_intermission_wave()

		# Multi-chamber entry trigger check & live waypoint updates
		if is_multi_chamber() and chamber_state == "advance" and p0 is Node3D:
			var p3 := p0 as Node3D
			_update_chamber_waypoint(p3)
			if _chamber_trigger_cooldown <= 0.0 and target_chamber_index >= 0 and target_chamber_index < chambers.size():
				var trig: Rect2 = chambers[target_chamber_index]["trigger"]
				if trig.has_point(Vector2(p3.global_position.x, p3.global_position.z)):
					_trigger_chamber_encounter(target_chamber_index, true)

	var player := p0
	if player == null:
		return
	if is_story():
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
		return
	if not is_tutorial() or tutorial_complete or _tut_advancing:
		return
	if tutorial_step == 1:
		if player.has_method("is_leaping") and bool(player.call("is_leaping")):
			_tut_did_leap = true
		if alive == 0 and _tut_did_leap:
			_advance_tutorial_step("TIME LEAP COMPLETE")
	elif tutorial_step == 4:
		var owned_w := (player.get("owned_weapons") as Array).size() if player.get("owned_weapons") is Array else 1
		var up_d := (player.get("upgrades") as Dictionary).size() if player.get("upgrades") is Dictionary else 0
		var m_open := bool(player.get("menu_open"))
		if (owned_w >= 2 or up_d >= 1) and not m_open:
			_advance_tutorial_step("ARSENAL EQUIPPED")


func _step_gate_animations(real_dt: float) -> void:
	for g in chamber_gates:
		var cur_t := float(g.get("open_t", 0.0))
		var tgt_t := float(g.get("target_open", 0.0))
		if absf(cur_t - tgt_t) > 0.001:
			var next_t := move_toward(cur_t, tgt_t, real_dt / 0.85)
			g["open_t"] = next_t
			_ArenaProps.set_chamber_gate_state(g, next_t, bool(g.get("open", false)))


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


func _reset_mission_extras() -> void:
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
			Fx.gel_burst(self, vp as Vector3)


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


func spawn_story_unit(raw_kind: String, pos: Vector3, diff_wave: int, enc_idx: int, dormant: bool, look: Vector3, patrol: Array) -> Node:
	var kind_id := "rifleman" if (raw_kind == "trooper" or raw_kind.is_empty()) else raw_kind
	var enemy := ENEMY_SCENE.instantiate() as Enemy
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
	if bool((WeaponCatalog.WEAPONS.get(weapon_id, {}) as Dictionary).get("suppressed", false)):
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
	if enemy and not is_tutorial() and not is_story():
		score += int(enemy.get("score_bonus"))
	if is_story():
		if _director and enemy is Node3D:
			_director.on_enemy_died(enemy as Node3D)
		return
	if is_tutorial():
		if cause == "takedown":
			_tut_did_takedown = true
		elif cause == "execute":
			_tut_did_execute = true
		_check_tutorial_enemy_clear()
		return
	if alive == 0 and not player_down and not _advancing and not in_main_menu:
		if active_chamber_index >= 0 and active_chamber_index < chambers.size():
			chambers[active_chamber_index]["cleared"] = true
		chamber_state = "clearing"
		_advancing = true
		_advance_wave()


func _start_tutorial() -> void:
	tutorial_step = 0
	tutorial_complete = false
	_tut_did_leap = false
	_tut_did_takedown = false
	_tut_did_execute = false
	_tut_advancing = false
	_begin_tutorial_step(0)


func _begin_tutorial_step(step_idx: int) -> void:
	tutorial_step = step_idx
	alive = 0
	_tut_advancing = false
	var player := get_tree().get_first_node_in_group("player")
	var p_pos := (player as Node3D).global_position if player is Node3D else PLAYER_START_POS
	match step_idx:
		0:
			_tut_step_targets_total = 1
			_spawn_tutorial_enemy(Vector3(0.0, 0.1, 4.0), true, false, 90.0)
		1:
			_tut_did_leap = false
			_tut_step_targets_total = 2
			if player:
				player.set("adrenaline", 1.0)
			_spawn_tutorial_enemy(Vector3(-4.5, 0.1, -3.5), false, false, 80.0)
			_spawn_tutorial_enemy(Vector3(4.5, 0.1, -3.5), false, false, 80.0)
		2:
			_tut_did_takedown = false
			_tut_step_targets_total = 1
			if player:
				player.set("execute_gauge", 0.75)
			var t_z := clampf(p_pos.z - 6.5, -14.0, 10.0)
			var t_x := clampf(p_pos.x, -12.0, 12.0)
			_spawn_tutorial_enemy(Vector3(t_x, 0.1, t_z), true, false, 100.0)
		3:
			_tut_did_execute = false
			_tut_step_targets_total = 3
			if player:
				player.set("execute_gauge", 1.0)
			_spawn_tutorial_enemy(Vector3(-4.8, 0.1, -3.0), true, false, 100.0)
			_spawn_tutorial_enemy(Vector3(0.0, 0.1, -4.5), true, false, 100.0)
			_spawn_tutorial_enemy(Vector3(4.8, 0.1, -3.0), true, false, 100.0)
		4:
			_tut_step_targets_total = 0
			if player and int(player.get("gels")) < 3:
				player.set("gels", 3)
			GelPickup.spawn(self, Vector3(-2.5, 0.05, 4.5), 2)
			GelPickup.spawn(self, Vector3(2.5, 0.05, 4.5), 2)
		5:
			_tut_step_targets_total = 3
			if player:
				player.set("health", 100.0)
				player.set("execute_gauge", 1.0)
				player.set("adrenaline", 1.0)
			_spawn_tutorial_enemy(Vector3(-7.5, 0.1, -7.0), false, true, 85.0)
			_spawn_tutorial_enemy(Vector3(0.0, 0.1, -10.5), false, true, 85.0)
			_spawn_tutorial_enemy(Vector3(7.5, 0.1, -7.0), false, true, 85.0)


func _spawn_tutorial_enemy(pos: Vector3, passive: bool, can_shoot: bool, hp: float = 100.0) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	add_child(enemy)
	enemy.global_position = pos
	enemy.configure_tutorial(passive, can_shoot, hp)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	enemy.face_point(player.global_position if player else Vector3(0, 0, 14))
	enemy.died.connect(_on_enemy_died)
	if in_main_menu:
		enemy.visible = false
	alive += 1


func _check_tutorial_enemy_clear() -> void:
	if player_down or in_main_menu or tutorial_complete or _tut_advancing:
		return
	if alive > 0:
		return
	if tutorial_step == 0:
		_advance_tutorial_step("RANGE TARGET DOWN")
	elif tutorial_step == 1 and _tut_did_leap:
		_advance_tutorial_step("TIME LEAP COMPLETE")
	elif tutorial_step == 2:
		_advance_tutorial_step("TAKEDOWN COMPLETE" if _tut_did_takedown else "TARGET ELIMINATED")
	elif tutorial_step == 3:
		_advance_tutorial_step("EXECUTION VOLLEY COMPLETE" if _tut_did_execute else "TARGETS CLEARED")
	elif tutorial_step == 5:
		_advance_tutorial_step("TRAINING BAY CLEARED")


func _advance_tutorial_step(_callout: String) -> void:
	if _tut_advancing or tutorial_complete:
		return
	_tut_advancing = true
	await get_tree().create_timer(0.85, true, false, true).timeout
	while bool(get_tree().get_meta("executing", false)):
		await get_tree().create_timer(0.1, true, false, true).timeout
	if player_down or in_main_menu or not is_tutorial():
		_tut_advancing = false
		return
	_tut_advancing = false
	if tutorial_step >= 5:
		tutorial_complete = true
		SaveManager.mark_tutorial_done()
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	_begin_tutorial_step(tutorial_step + 1)


func vacuum_all_gels(collect_remaining: bool = false) -> void:
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for node in get_tree().get_nodes_in_group("gel_pickup"):
		if not is_instance_valid(node):
			continue
		if collect_remaining and player != null and not bool(player.get("dead")):
			if node.has_method("_collect"):
				node.call("_collect", player)
		else:
			node.set("force_vacuum", true)


func _advance_wave() -> void:
	# Sweep all dropped Bio-Gel canisters cleanly to the player during the chamber-clear beat.
	vacuum_all_gels(false)
	await get_tree().create_timer(2.2, true, false, true).timeout
	while bool(get_tree().get_meta("executing", false)):
		await get_tree().create_timer(0.1, true, false, true).timeout
	if player_down or in_main_menu or run_victory:
		_advancing = false
		return
	vacuum_all_gels(true)
	if wave >= MAX_WAVES:
		complete_run()
		return
	# Roguelite draft: offer three free augments before unlocking the next chamber.
	var player := get_tree().get_first_node_in_group("player")
	var owned: Dictionary = player.get("upgrades") if player else {}
	var weapons: Array = player.get("owned_weapons") if player else ["pistol"]
	augment_choices = WeaponCatalog.roll_augments(owned, weapons, 3)
	awaiting_augment = true
	if player:
		player.set("menu_open", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Finalizes a victorious 10-wave theatre clear and unlocks permanent rewards.
func complete_run(records_path: String = "") -> Dictionary:
	if run_victory:
		return victory_rewards
	run_victory = true
	_advancing = false
	awaiting_augment = false
	augment_choices = []
	score += CLEAR_SCORE_BONUS
	var target_rec := _SaveManager.RECORDS_PATH if records_path.is_empty() else records_path
	victory_rewards = _SaveManager.record_completion(current_env, score, target_rec)
	run_new_record = bool(victory_rewards.get("new_record", false))
	if not is_tutorial():
		_SaveManager.delete_save()
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player:
		player.set("menu_open", false)
		if player.has_method("_play"):
			player.call("_play", "execute", 1.18, -3.5)
		if player is Node3D and is_inside_tree():
			Fx.time_stop_wave(self, (player as Node3D).global_position, Color(0.95, 0.78, 0.34, 0.85), 14.0)
	Engine.time_scale = 1.0
	if is_inside_tree():
		get_tree().set_meta("executing", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return victory_rewards


## Called by the HUD when the player picks one of the offered augments.
func choose_augment(index: int) -> bool:
	if not awaiting_augment or index < 0 or index >= augment_choices.size():
		return false
	var pick: Dictionary = augment_choices[index]
	var player := get_tree().get_first_node_in_group("player")
	if player:
		match str(pick.get("kind", "upgrade")):
			"heal":
				player.set("health", minf(100.0, float(player.get("health")) + float(pick.get("amount", 60))))
			"gels":
				if player.has_method("collect_gel"):
					player.call("collect_gel", int(pick.get("amount", 4)))
			"charge":
				player.set("execute_gauge", 1.0)
				player.set("adrenaline", 1.0)
			_:
				var ups: Dictionary = player.get("upgrades")
				ups[str(pick["id"])] = true
				if str(pick["id"]) == "mark_slot4":
					player.set("MAX_TAGS", 4)
				if player.has_signal("upgrade_purchased"):
					player.emit_signal("upgrade_purchased", str(pick["id"]))
		# Between-chamber recovery: restore a breather of vitals + full Focus adrenaline + ammo resupply.
		var heal_bonus := 28.0 if (player.has_method("has_upgrade") and bool(player.call("has_upgrade", "pain_armor"))) else 18.0
		player.set("health", minf(100.0, float(player.get("health")) + heal_bonus))
		player.set("adrenaline", 1.0)
		if player.has_method("refill_all_owned_ammo"):
			player.call("refill_all_owned_ammo", 2, true)
		player.set("menu_open", false)
	run_augments.append(str(pick.get("name", "")))
	last_unlock_name = str(pick.get("name", ""))
	last_unlock_desc = str(pick.get("desc", ""))
	awaiting_augment = false
	augment_choices = []
	wave += 1
	_SaveManager.record_run(current_env, wave, score)

	if is_multi_chamber():
		target_chamber_index = _pick_next_chamber(wave)
		unlocked_chamber_max = maxi(unlocked_chamber_max, target_chamber_index)
		for c in chambers:
			if int(c["index"]) <= unlocked_chamber_max:
				c["unlocked"] = true
		for g_idx in range(mini(unlocked_chamber_max, chamber_gates.size())):
			_unlock_gate(g_idx, false)
		chamber_state = "advance"
		_chamber_trigger_cooldown = 0.25
		_refresh_chamber_labels()
		_spawn_gel_caches_for_chamber(target_chamber_index, 1)
	else:
		_spawn_gel_caches(1)

	# Keep breather timer for the unlock banner & Armory pause; in multi-chamber mode
	# the wave waits for the player to enter the next chamber's trigger (or press ENTER).
	intermission_t = INTERMISSION_DURATION
	_advancing = false
	save_current_game()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


func _spawn_gel_caches(count: int) -> void:
	var caches := get_gel_caches()
	for i in mini(count, caches.size()):
		var pos := caches[(wave + i) % caches.size()]
		GelPickup.spawn(self, pos, 1)


func _spawn_gel_caches_for_chamber(ch_idx: int, count: int) -> void:
	if ch_idx >= 0 and ch_idx < chambers.size():
		var raw: Variant = chambers[ch_idx].get("gel_caches", [])
		if raw is Array and not (raw as Array).is_empty():
			var list := raw as Array
			for i in mini(count, list.size()):
				var pos: Vector3 = list[(wave + i) % list.size()]
				GelPickup.spawn(self, pos, 1)
			return
	_spawn_gel_caches(count)


## Which hostile types make up a wave. Specials ramp in over the first
## waves; at least two plain riflemen always remain.
func wave_roster(wv: int, count: int) -> Array[String]:
	var specials: Array[String] = []
	var plan := {
		"breacher": 0 if wv < 2 else (1 if wv < 4 else (2 if wv < 7 else 3)),
		"grenadier": 0 if wv < 3 else (1 if wv < 5 else 2),
		"marksman": 0 if wv < 3 else (1 if wv < 6 else 2),
		"juggernaut": 0 if wv < 4 else (1 if wv < 8 else 2),
	}
	for k in ["juggernaut", "breacher", "marksman", "grenadier"]:
		for n in int(plan[k]):
			specials.append(k)
	var room := maxi(0, count - 2)
	var roster: Array[String] = []
	for i in mini(room, specials.size()):
		roster.append(specials[i])
	while roster.size() < count:
		roster.append("rifleman")
	roster.shuffle()
	return roster


func _spawn_wave() -> void:
	var spawns := get_spawns()
	var count := mini(3 + wave, spawns.size())
	var roster := wave_roster(wave, count)

	# Curated per-chamber specialist accent (e.g., breachers in tight canyons, marksmen in halls, juggernaut in vaults)
	if active_chamber_index >= 0 and active_chamber_index < chambers.size() and wave >= 2 and count >= 4:
		var bias := str(chambers[active_chamber_index].get("roster_bias", ""))
		if not bias.is_empty() and not roster.has(bias):
			var r_idx := roster.find("rifleman")
			if r_idx >= 0 and roster.count("rifleman") > 2:
				roster[r_idx] = bias

	new_threats = []
	for k in roster:
		if k != "rifleman" and not _seen_kinds.has(k):
			_seen_kinds[k] = true
			new_threats.append(k)

	var player := get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	var p_pos := player.global_position if player != null else PLAYER_START_POS
	var look_target := p_pos
	if active_chamber_index >= 0 and active_chamber_index < chambers.size() and player == null:
		look_target = chambers[active_chamber_index]["entry_point"] as Vector3

	# Prefer spawn points at a fair distance (>= 5.2m) from the player so no hostile pops on top of them.
	var ordered_spawns: Array[Vector3] = []
	var near_spawns: Array[Vector3] = []
	for sp in spawns:
		if Vector2(sp.x - p_pos.x, sp.z - p_pos.z).length() >= 5.2:
			ordered_spawns.append(sp)
		else:
			near_spawns.append(sp)
	ordered_spawns.append_array(near_spawns)

	for i in count:
		var enemy := ENEMY_SCENE.instantiate() as Enemy
		add_child(enemy)
		enemy.global_position = ordered_spawns[i % ordered_spawns.size()]
		enemy.configure(wave, false, roster[i])
		enemy.face_point(look_target)
		enemy.died.connect(_on_enemy_died)
		if in_main_menu:
			enemy.visible = false
		alive += 1


# ==============================================================================
# CHAMBER & GATE REGISTRATION HELPERS
# ==============================================================================
func _register_chamber(
	idx: int,
	id: String,
	display_name: String,
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float,
	trigger_rect: Rect2,
	entry_point: Vector3,
	gate_index: int,
	spawns: Array[Vector3],
	gel_caches: Array[Vector3],
	roster_bias: String = "",
	ceil_y: float = 6.0
) -> Dictionary:
	var b := Rect2(min_x, min_z, max_x - min_x, max_z - min_z)
	var entry := {
		"index": idx,
		"id": id,
		"name": display_name,
		"min_x": min_x,
		"max_x": max_x,
		"min_z": min_z,
		"max_z": max_z,
		"floor_y": 0.0,
		"ceil_y": ceil_y,
		"bounds": b,
		"trigger": trigger_rect,
		"center": Vector3((min_x + max_x) * 0.5, 0.0, (min_z + max_z) * 0.5),
		"entry_point": entry_point,
		"gate_index": gate_index,
		"spawns": spawns,
		"gel_caches": gel_caches,
		"roster_bias": roster_bias,
		"cleared": false,
		"unlocked": idx == 0,
		"doors": [],
	}
	chambers.append(entry)
	return entry


func _register_gate(
	root: Node3D,
	gate_idx: int,
	from_ch: int,
	to_ch: int,
	pos: Vector3,
	width: float,
	height: float,
	along_z: bool,
	theme: String
) -> Dictionary:
	var g := _ArenaProps.chamber_gate(root, pos, width, height, along_z, theme, true)
	g["index"] = gate_idx
	g["from_chamber"] = from_ch
	g["to_chamber"] = to_ch
	g["pos"] = pos
	g["width"] = width
	g["along_z"] = along_z
	g["open"] = false
	g["open_t"] = 0.0
	g["target_open"] = 0.0
	chamber_gates.append(g)
	var door_info := {"pos": pos, "width": width, "along_z": along_z}
	if from_ch >= 0 and from_ch < chambers.size():
		(chambers[from_ch]["doors"] as Array).append(door_info)
	if to_ch >= 0 and to_ch < chambers.size():
		(chambers[to_ch]["doors"] as Array).append(door_info)
	return g


func _dress_current_world(root: Node3D, env_id: String) -> void:
	# Support both 2-arg and 3-arg LevelDressing.dress_arena seamlessly.
	var dress_chambers: Array = []
	for c in chambers:
		dress_chambers.append({
			"id": str(c["id"]),
			"name": str(c["name"]),
			"min_x": float(c["min_x"]),
			"max_x": float(c["max_x"]),
			"min_z": float(c["min_z"]),
			"max_z": float(c["max_z"]),
			"floor_y": float(c["floor_y"]),
			"ceil_y": float(c["ceil_y"]),
			"doors": c["doors"],
		})
	_LevelDressing.dress_arena(root, env_id, dress_chambers)


# ==============================================================================
# ENVIRONMENT 1: BLACKWATER DOCKYARD (4-Chamber Freight Complex)
# Ch0: Cargo Staging Apron -> Ch1: Container Canyon -> Ch2: Crane Warehouse Floor -> Ch3: Pier Security Vault
# ==============================================================================
func _build_dockyard(root: Node3D) -> void:
	_setup_env(
		root,
		Color(0.05, 0.08, 0.12), Color(0.15, 0.20, 0.26), Color(0.04, 0.05, 0.07), Color(0.11, 0.15, 0.19), 0.74,
		Color(0.32, 0.37, 0.44), 0.64,
		0.0085, Color(0.14, 0.19, 0.25)
	)
	_add_key_and_fill_lights(root, Vector3(-48, -36, 0), Color(0.80, 0.87, 0.98), 1.05, Vector3(-24, 144, 0), Color(0.98, 0.80, 0.58), 0.48)

	# Register all 4 interconnected Dockyard chambers
	_register_chamber(
		0, "cargo_apron", "CARGO STAGING APRON",
		-16.0, 16.0, -10.0, 18.0,
		Rect2(-15.5, -9.5, 31.0, 27.0),
		PLAYER_START_POS, -1,
		[
			Vector3(-8.0, 0.1, -6.5),
			Vector3(8.0, 0.1, -6.5),
			Vector3(0.0, 0.1, -5.8),
			Vector3(-13.8, 0.1, 4.5),
			Vector3(13.8, 0.1, 4.5),
			Vector3(-8.5, 0.1, 0.5),
			Vector3(8.5, 0.1, 0.5),
		],
		[Vector3(-7.5, 0.05, 9.5), Vector3(7.5, 0.05, 0.5)],
		"", 6.0
	)
	_register_chamber(
		1, "container_canyon", "CONTAINER CANYON",
		-10.0, 10.0, -36.0, -10.8,
		Rect2(-9.4, -35.4, 18.8, 22.8),
		Vector3(0.0, 0.1, -12.8), 0,
		[
			Vector3(7.8, 0.1, -21.5),
			Vector3(-7.8, 0.1, -22.5),
			Vector3(-1.0, 0.1, -23.5),
			Vector3(-7.5, 0.1, -32.5),
			Vector3(7.5, 0.1, -33.0),
			Vector3(-2.8, 0.1, -31.5),
			Vector3(2.5, 0.1, -19.5),
		],
		[Vector3(-7.8, 0.05, -18.5), Vector3(7.8, 0.05, -29.5)],
		"breacher", 6.0
	)
	_register_chamber(
		2, "crane_warehouse", "CRANE WAREHOUSE FLOOR",
		-22.0, 14.0, -64.0, -36.8,
		Rect2(-21.2, -63.2, 34.4, 24.4),
		Vector3(-3.0, 0.1, -38.8), 1,
		[
			Vector3(-18.5, 0.1, -44.5),
			Vector3(-18.5, 0.1, -59.5),
			Vector3(-6.5, 0.1, -61.0),
			Vector3(2.0, 0.1, -61.0),
			Vector3(10.5, 0.1, -58.5),
			Vector3(10.0, 0.1, -45.5),
			Vector3(-15.0, 0.1, -51.5),
			Vector3(8.5, 0.1, -50.5),
		],
		[Vector3(-15.5, 0.05, -46.5), Vector3(8.5, 0.05, -54.5)],
		"marksman", 6.0
	)
	_register_chamber(
		3, "security_vault", "PIER SECURITY VAULT",
		14.8, 36.8, -64.0, -36.0,
		Rect2(16.6, -63.0, 19.4, 26.0),
		Vector3(16.8, 0.1, -50.0), 2,
		[
			Vector3(25.5, 0.1, -39.5),
			Vector3(25.5, 0.1, -60.5),
			Vector3(31.8, 0.65, -50.0),
			Vector3(31.8, 0.65, -47.5),
			Vector3(31.8, 0.65, -52.5),
			Vector3(26.2, 0.1, -50.0),
			Vector3(20.0, 0.1, -39.0),
			Vector3(20.0, 0.1, -61.0),
		],
		[Vector3(20.5, 0.05, -46.0), Vector3(28.5, 0.05, -50.0)],
		"juggernaut", 6.0
	)

	var floor_col := Color(0.32, 0.35, 0.39)
	var seam_col := Color(0.14, 0.15, 0.17)
	var line_col := Color(0.52, 0.42, 0.20)
	var wall_col := Color(0.30, 0.33, 0.37)
	var stripe_col := Color(0.15, 0.17, 0.20)

	# Continuous floors for all 4 chambers
	_chamber_floor(root, -16.0, 16.0, -10.0, 18.0, floor_col, seam_col, line_col)
	_chamber_floor(root, -10.0, 10.0, -36.0, -10.8, floor_col.darkened(0.05), seam_col, line_col)
	_chamber_floor(root, -22.0, 14.0, -64.0, -36.8, floor_col, seam_col, line_col)
	_chamber_floor(root, 14.8, 36.8, -64.0, -36.0, floor_col.darkened(0.08), seam_col, Color(0.46, 0.24, 0.18))

	# Airtight multi-chamber perimeter & partition walls (wall_h = 6.0, door_h = 3.8)
	# Chamber 0 outer walls
	_wall_span_x(root, -16.8, 16.8, 18.4, 6.0, wall_col, stripe_col)
	_wall_span_z(root, -10.8, 18.8, -16.4, 6.0, wall_col, stripe_col)
	_wall_span_z(root, -10.8, 18.8, 16.4, 6.0, wall_col, stripe_col)
	# Partition 0 (Ch0 <-> Ch1 at z = -10.4, door x = 0.0, w = 6.0)
	_partition_wall_x(root, -16.8, 16.8, -10.4, 0.0, 6.0, 6.0, 3.8, wall_col, stripe_col)
	# Chamber 1 side walls
	_wall_span_z(root, -36.8, -10.0, -10.4, 6.0, wall_col, stripe_col)
	_wall_span_z(root, -36.8, -10.0, 10.4, 6.0, wall_col, stripe_col)
	# Partition 1 (Ch1 <-> Ch2 at z = -36.4, door x = -3.0, w = 6.0, spans full Ch2 width [-22.8, 14.8])
	_partition_wall_x(root, -22.8, 14.8, -36.4, -3.0, 6.0, 6.0, 3.8, wall_col, stripe_col)
	# Chamber 2 west & shared Ch2+Ch3 north wall
	_wall_span_z(root, -64.8, -36.0, -22.4, 6.0, wall_col, stripe_col)
	_wall_span_x(root, -22.8, 37.6, -64.4, 6.0, wall_col, stripe_col)
	# Partition 2 (Ch2 <-> Ch3 at x = 14.4, door z = -50.0, w = 6.0)
	_partition_wall_z(root, -64.8, -35.6, 14.4, -50.0, 6.0, 6.0, 3.8, wall_col, stripe_col)
	# Chamber 3 south & east walls
	_wall_span_x(root, 14.0, 37.6, -35.6, 6.0, wall_col, stripe_col)
	_wall_span_z(root, -64.8, -35.2, 37.2, 6.0, wall_col, stripe_col)

	# 3 Controllable Blast Gates
	_register_gate(root, 0, 0, 1, Vector3(0.0, 0.0, -10.4), 6.0, 3.8, false, "dockyard")
	_register_gate(root, 1, 1, 2, Vector3(-3.0, 0.0, -36.4), 6.0, 3.8, false, "dockyard")
	_register_gate(root, 2, 2, 3, Vector3(14.4, 0.0, -50.0), 6.0, 3.8, true, "dockyard")

	# Industrial architecture across all 4 chambers (trusses, pilasters, clerestory windows, lighting)
	_build_dockyard_multi_architecture(root)

	# Per-Chamber Lighting (varied warm sodium vs cool harbor moonlight per sector)
	# Ch0: Cargo Staging Apron
	_pendant_light(root, Vector3(0.0, 4.8, 4.0), Color(1.0, 0.80, 0.50), 2.1, 20.0)
	_pendant_light(root, Vector3(-9.5, 4.6, -4.5), Color(0.72, 0.86, 1.0), 1.55, 17.0)
	_pendant_light(root, Vector3(9.5, 4.6, -4.5), Color(1.0, 0.78, 0.48), 1.55, 17.0)
	_fill_omni(root, Vector3(0.0, 4.5, 14.5), Color(0.62, 0.80, 1.0), 1.25, 18.0)
	# Ch1: Container Canyon (moody cool steel + amber choke)
	_pendant_light(root, Vector3(0.0, 4.8, -17.5), Color(0.64, 0.84, 1.0), 1.85, 18.0)
	_pendant_light(root, Vector3(0.0, 4.8, -29.5), Color(1.0, 0.72, 0.40), 1.95, 18.0)
	# Ch2: Crane Warehouse Floor (broad dramatic bay)
	_pendant_light(root, Vector3(-13.5, 5.0, -45.5), Color(1.0, 0.80, 0.48), 2.1, 21.0)
	_pendant_light(root, Vector3(-13.5, 5.0, -56.5), Color(0.70, 0.86, 1.0), 1.75, 20.0)
	_pendant_light(root, Vector3(4.0, 5.0, -45.5), Color(0.70, 0.86, 1.0), 1.75, 20.0)
	_pendant_light(root, Vector3(4.0, 5.0, -56.5), Color(1.0, 0.80, 0.48), 2.1, 21.0)
	# Ch3: Pier Security Vault (high-contrast security amber & cyan)
	_pendant_light(root, Vector3(23.5, 4.8, -44.0), Color(0.62, 0.88, 1.0), 1.85, 19.0)
	_pendant_light(root, Vector3(23.5, 4.8, -56.0), Color(1.0, 0.64, 0.34), 1.95, 19.0)
	_pendant_light(root, Vector3(31.8, 4.8, -50.0), Color(1.0, 0.78, 0.44), 2.15, 19.0)

	# === CHAMBER 0 OBSTACLES: CARGO STAGING APRON ===
	# Keeps player spawn (0, 14) & kinds_probe strip x[-6.5,6.5] z[0,8.5] unobstructed.
	_ArenaProps.l_barricade(root, Vector3(-9.2, 0.0, 6.0), 3.4, 2.8, 1.18, 0.0, "dockyard", true)
	_ArenaProps.l_barricade(root, Vector3(9.2, 0.0, 6.0), 3.4, 2.8, 1.18, -PI * 0.5, "dockyard", true)
	_ArenaProps.dockyard_cargo_rack(root, Vector3(-12.2, 0.0, -2.5), 3.8, 1.35, 2.55, PI * 0.5, true)
	_ArenaProps.dockyard_forklift_choke(root, Vector3(11.2, 0.0, -2.0), -0.35, true)
	_ArenaProps.angled_cover_shield(root, Vector3(-4.8, 0.0, -4.2), 3.2, 1.22, 0.85, 0.42, "dockyard", true)
	_ArenaProps.angled_cover_shield(root, Vector3(4.8, 0.0, -4.2), 3.2, 1.22, 0.85, -0.42, "dockyard", true)
	_ArenaProps.shipping_container(root, Vector3(-12.6, 1.25, 13.5), Vector3(4.8, 2.5, 2.2), _ArenaProps.CONTAINER_RUST, true)
	_ArenaProps.shipping_container(root, Vector3(12.6, 1.25, 13.5), Vector3(4.8, 2.5, 2.2), _ArenaProps.CONTAINER_TEAL, true)
	_ArenaProps.crate_pallet(root, Vector3(-11.2, 0.60, -8.2), Vector3(2.4, 1.2, 2.0), true)
	_ArenaProps.drum_crate_cluster(root, Vector3(11.2, 0.85, -8.2), Vector3(1.8, 1.7, 1.8), true)

	# === CHAMBER 1 OBSTACLES: CONTAINER CANYON (S-Curve Tight Freight Choke) ===
	_ArenaProps.shipping_container(root, Vector3(-4.2, 1.25, -18.5), Vector3(5.4, 2.5, 2.3), _ArenaProps.CONTAINER_TEAL, true)
	_ArenaProps.shipping_container(root, Vector3(4.4, 1.25, -26.5), Vector3(5.4, 2.5, 2.3), _ArenaProps.CONTAINER_RUST, true)
	_ArenaProps.dockyard_cargo_bulkhead(root, Vector3(6.2, 0.0, -17.0), 3.4, 1.24, -0.45, true)
	_ArenaProps.split_cover_cluster(root, Vector3(-5.0, 0.0, -25.8), 4.2, 1.2, 1.16, 0.0, "dockyard", true)
	_ArenaProps.l_barricade(root, Vector3(2.4, 0.0, -31.8), 2.8, 2.4, 1.18, PI, "dockyard", true)
	_ArenaProps.jersey_barrier(root, Vector3(-7.4, 0.48, -14.2), Vector3(2.4, 0.96, 1.1), true)
	_ArenaProps.catwalk_overhang(root, Vector3(0.0, 0.0, -22.5), 18.4, 2.4, 3.6, false, "dockyard", false)

	# === CHAMBER 2 OBSTACLES: CRANE WAREHOUSE FLOOR (Broad Asymmetric Crane Bay) ===
	_ArenaProps.pillar_with_wings(root, Vector3(-10.5, 0.0, -46.5), 2.9, 2.0, 1.18, 0.0, "dockyard", true, true)
	_ArenaProps.pillar_with_wings(root, Vector3(3.5, 0.0, -46.5), 2.9, 2.0, 1.18, PI * 0.5, "dockyard", true, true)
	_ArenaProps.pillar_with_wings(root, Vector3(-10.5, 0.0, -56.5), 2.9, 2.0, 1.18, PI * 0.5, "dockyard", true, true)
	_ArenaProps.dockyard_forklift_choke(root, Vector3(-3.2, 0.0, -51.5), 0.30, true)
	_ArenaProps.dockyard_cargo_rack(root, Vector3(-18.2, 0.0, -51.0), 4.2, 1.4, 2.6, PI * 0.5, true)
	_ArenaProps.l_barricade(root, Vector3(4.2, 0.0, -56.2), 3.4, 2.8, 1.20, PI * 0.5, "dockyard", true)
	_ArenaProps.angled_cover_shield(root, Vector3(-15.0, 0.0, -41.5), 3.4, 1.22, 0.85, 0.50, "dockyard", true)
	_ArenaProps.split_cover_cluster(root, Vector3(-3.0, 0.0, -42.5), 4.6, 1.3, 1.16, 0.0, "dockyard", true)
	_ArenaProps.dockyard_cargo_bulkhead(root, Vector3(8.5, 0.0, -41.5), 3.4, 1.24, -0.40, true)
	_ArenaProps.gantry_crane_bridge(root, Vector3(-4.0, 5.45, -51.5), 34.5)

	# === CHAMBER 3 OBSTACLES: PIER SECURITY VAULT (Fortified East Apex Vault) ===
	_ArenaProps.tactical_platform(root, Vector3(31.8, 0.0, -50.0), Vector3(5.4, 0.55, 8.8), ["-x", "+z", "-z"], "dockyard", true, true)
	_ArenaProps.split_cover_cluster(root, Vector3(23.2, 0.0, -50.0), 5.0, 1.35, 1.22, PI * 0.5, "dockyard", true)
	_ArenaProps.angled_cover_shield(root, Vector3(21.5, 0.0, -42.5), 3.4, 1.24, 0.85, -0.52, "dockyard", true)
	_ArenaProps.angled_cover_shield(root, Vector3(21.5, 0.0, -57.5), 3.4, 1.24, 0.85, 0.52, "dockyard", true)
	_ArenaProps.pillar_with_wings(root, Vector3(26.2, 0.0, -42.5), 2.9, 1.75, 1.18, 0.0, "dockyard", true, true)
	_ArenaProps.pillar_with_wings(root, Vector3(26.2, 0.0, -57.5), 2.9, 1.75, 1.18, 0.0, "dockyard", true, true)
	_ArenaProps.shipping_container(root, Vector3(33.4, 1.25, -39.0), Vector3(4.4, 2.5, 2.1), _ArenaProps.CONTAINER_RUST, true)
	_ArenaProps.shipping_container(root, Vector3(33.4, 1.25, -61.0), Vector3(4.4, 2.5, 2.1), _ArenaProps.CONTAINER_TEAL, true)
	_ArenaProps.catwalk_overhang(root, Vector3(25.8, 0.0, -38.4), 16.0, 2.0, 3.6, false, "dockyard", false)

	_build_particles(root, Color(0.95, 0.88, 0.74, 0.42), Color(0.86, 0.90, 0.96, 0.36), Vector3(0.4, 0.15, 0.3), 360, Vector3(7.5, 2.4, -23.0), Vector3(31.0, 2.4, 42.0))
	_dress_current_world(root, "dockyard")


# ==============================================================================
# ENVIRONMENT 2: ASHEN CITADEL COURTYARD (4-Chamber Sunset Stone Citadel)
# Ch0: Outer Cloister -> Ch1: Sunken Arcade -> Ch2: Obelisk Courtyard -> Ch3: High Rotunda
# ==============================================================================
func _build_citadel(root: Node3D) -> void:
	_setup_env(
		root,
		Color(0.16, 0.12, 0.14), Color(0.54, 0.33, 0.22), Color(0.10, 0.08, 0.08), Color(0.32, 0.22, 0.17), 0.96,
		Color(0.56, 0.45, 0.38), 0.74,
		0.0072, Color(0.34, 0.23, 0.18)
	)
	_add_key_and_fill_lights(root, Vector3(-34, -44, 0), Color(1.0, 0.76, 0.46), 1.32, Vector3(-28, 136, 0), Color(0.56, 0.68, 0.88), 0.48)

	_register_chamber(
		0, "outer_cloister", "OUTER CLOISTER",
		-15.0, 15.0, -10.0, 18.0,
		Rect2(-14.5, -9.5, 29.0, 27.0),
		PLAYER_START_POS, -1,
		[
			Vector3(-11.5, 0.1, -4.5),
			Vector3(11.5, 0.1, -4.0),
			Vector3(-5.5, 0.1, -6.5),
			Vector3(4.0, 0.1, -6.8),
			Vector3(-12.0, 0.1, 3.0),
			Vector3(12.0, 0.1, 3.0),
			Vector3(2.8, 0.1, 0.5),
		],
		[Vector3(-8.5, 0.05, 9.0), Vector3(8.5, 0.05, 1.5)],
		"", 6.0
	)
	_register_chamber(
		1, "sunken_arcade", "SUNKEN ARCADE",
		-6.0, 18.0, -38.0, -10.8,
		Rect2(-5.2, -37.2, 22.4, 24.4),
		Vector3(4.0, 0.1, -12.8), 0,
		[
			Vector3(-2.5, 0.1, -16.0),
			Vector3(15.0, 0.1, -17.5),
			Vector3(8.5, 0.1, -24.0),
			Vector3(15.0, 0.1, -33.5),
			Vector3(1.5, 0.1, -34.5),
			Vector3(-2.5, 0.1, -33.5),
			Vector3(8.5, 0.1, -15.5),
		],
		[Vector3(14.5, 0.05, -24.0), Vector3(-1.0, 0.05, -34.5)],
		"breacher", 6.0
	)
	_register_chamber(
		2, "obelisk_courtyard", "OBELISK COURTYARD",
		-34.0, -6.8, -54.0, -14.0,
		Rect2(-33.2, -53.2, 24.6, 38.4),
		Vector3(-8.8, 0.1, -27.0), 1,
		[
			Vector3(-31.0, 0.1, -26.0),
			Vector3(-31.0, 0.1, -42.0),
			Vector3(-20.0, 0.1, -49.5),
			Vector3(-11.0, 0.1, -49.5),
			Vector3(-11.0, 0.1, -17.0),
			Vector3(-26.5, 0.1, -27.5),
			Vector3(-15.5, 0.1, -40.5),
			Vector3(-24.5, 0.1, -18.5),
		],
		[Vector3(-12.0, 0.05, -24.5), Vector3(-29.0, 0.05, -39.5)],
		"marksman", 6.0
	)
	_register_chamber(
		3, "high_rotunda", "HIGH ROTUNDA",
		-32.0, -8.0, -82.0, -54.8,
		Rect2(-31.0, -81.0, 22.0, 24.4),
		Vector3(-20.0, 0.1, -56.8), 2,
		[
			Vector3(-29.0, 0.1, -69.5),
			Vector3(-11.0, 0.1, -69.5),
			Vector3(-25.0, 0.1, -78.5),
			Vector3(-15.0, 0.1, -78.5),
			Vector3(-22.2, 0.65, -71.5),
			Vector3(-17.8, 0.65, -71.5),
			Vector3(-28.5, 0.1, -60.0),
			Vector3(-11.5, 0.1, -60.0),
		],
		[Vector3(-26.0, 0.05, -69.5), Vector3(-14.0, 0.05, -69.5)],
		"juggernaut", 6.0
	)

	var floor_col := Color(0.56, 0.48, 0.38)
	var seam_col := Color(0.30, 0.24, 0.19)
	var line_col := Color(0.66, 0.55, 0.38)
	var wall_col := Color(0.54, 0.46, 0.37)
	var trim_col := Color(0.32, 0.26, 0.22)

	_chamber_floor(root, -15.0, 15.0, -10.0, 18.0, floor_col, seam_col, line_col)
	_chamber_floor(root, -6.0, 18.0, -38.0, -10.8, floor_col.darkened(0.05), seam_col, line_col)
	_chamber_floor(root, -34.0, -6.8, -54.0, -14.0, floor_col.lightened(0.03), seam_col, line_col)
	_chamber_floor(root, -32.0, -8.0, -82.0, -54.8, floor_col.darkened(0.03), seam_col, Color(0.74, 0.60, 0.36))

	# Airtight sandstone cloister walls & arched partition walls
	# Ch0 outer walls
	_wall_span_x(root, -15.8, 15.8, 18.4, 6.0, wall_col, trim_col)
	_wall_span_z(root, -10.8, 18.8, -15.4, 6.0, wall_col, trim_col)
	_wall_span_z(root, -10.8, 18.8, 15.4, 6.0, wall_col, trim_col)
	# Partition 0 (Ch0 <-> Ch1 at z = -10.4, door x = 4.0, w = 6.0, spans [-15.8, 18.8])
	_partition_wall_x(root, -15.8, 18.8, -10.4, 4.0, 6.0, 6.0, 3.8, wall_col, trim_col)
	# Ch1 east & north walls
	_wall_span_z(root, -38.8, -10.0, 18.4, 6.0, wall_col, trim_col)
	_wall_span_x(root, -6.8, 18.8, -38.4, 6.0, wall_col, trim_col)
	# Partition 1 (Ch1 <-> Ch2 at x = -6.4, door z = -27.0, w = 6.0, spans [-54.8, -10.0])
	_partition_wall_z(root, -54.8, -10.0, -6.4, -27.0, 6.0, 6.0, 3.8, wall_col, trim_col)
	# Ch2 south & west walls
	_wall_span_x(root, -34.8, -6.0, -13.6, 6.0, wall_col, trim_col)
	_wall_span_z(root, -54.8, -13.2, -34.4, 6.0, wall_col, trim_col)
	# Partition 2 (Ch2 <-> Ch3 at z = -54.4, door x = -20.0, w = 6.4, spans [-34.8, -6.0])
	_partition_wall_x(root, -34.8, -6.0, -54.4, -20.0, 6.4, 6.0, 3.8, wall_col, trim_col)
	# Ch3 west, east, & north walls
	_wall_span_z(root, -82.8, -54.0, -32.4, 6.0, wall_col, trim_col)
	_wall_span_z(root, -82.8, -54.0, -7.6, 6.0, wall_col, trim_col)
	_wall_span_x(root, -32.8, -7.2, -82.4, 6.0, wall_col, trim_col)

	# 3 Controllable Citadel Gates
	_register_gate(root, 0, 0, 1, Vector3(4.0, 0.0, -10.4), 6.0, 3.8, false, "citadel")
	_register_gate(root, 1, 1, 2, Vector3(-6.4, 0.0, -27.0), 6.0, 3.8, true, "citadel")
	_register_gate(root, 2, 2, 3, Vector3(-20.0, 0.0, -54.4), 6.4, 3.8, false, "citadel")

	_build_citadel_multi_architecture(root)

	# Warm sunset sky fills across all 4 chambers
	for rim_pos in [
		Vector3(0.0, 5.4, 4.0),
		Vector3(6.0, 5.4, -24.0),
		Vector3(-20.4, 5.6, -26.0),
		Vector3(-20.4, 5.6, -42.0),
		Vector3(-20.0, 5.6, -69.5),
	]:
		_fill_omni(root, rim_pos, Color(0.98, 0.74, 0.46), 1.35, 22.0)

	# === CHAMBER 0 OBSTACLES: OUTER CLOISTER ===
	_ArenaProps.citadel_balustrade(root, Vector3(-7.8, 0.0, 6.2), 3.6, 1.15, 0.18, true)
	_ArenaProps.citadel_balustrade(root, Vector3(7.8, 0.0, 6.2), 3.6, 1.15, -0.18, true)
	_ArenaProps.fallen_column(root, Vector3(-8.2, 0.60, -2.5), Vector3(3.4, 1.2, 1.4), true)
	_ArenaProps.l_barricade(root, Vector3(8.5, 0.0, -2.2), 3.2, 2.6, 1.18, PI * 0.5, "citadel", true)
	_ArenaProps.citadel_statue_plinth(root, Vector3(-1.8, 0.0, -3.5), 0.0, true)
	_ArenaProps.stone_planter_wall(root, Vector3(-9.5, 0.60, -7.2), Vector3(3.2, 1.2, 1.4), true)
	_ArenaProps.angled_cover_shield(root, Vector3(11.0, 0.0, -6.8), 3.0, 1.18, 0.85, -0.45, "citadel", true)
	for bpos in [
		Vector3(-10.5, 0.0, 11.5), Vector3(10.5, 0.0, 11.5),
		Vector3(-11.5, 0.0, -7.5), Vector3(11.5, 0.0, 1.5),
		Vector3(0.5, 0.0, -8.5), Vector3(7.5, 0.0, -8.5),
	]:
		_ArenaProps.brazier_lantern(root, bpos, 1.0)

	# === CHAMBER 1 OBSTACLES: SUNKEN ARCADE (Twin Colonnade Isles) ===
	_ArenaProps.citadel_colonnade_arch(root, Vector3(4.0, 0.0, -18.5), 4.8, 4.2, 0.0, false, true)
	_ArenaProps.citadel_colonnade_arch(root, Vector3(4.0, 0.0, -29.5), 4.8, 4.2, 0.0, true, true)
	_ArenaProps.pillar_with_wings(root, Vector3(12.2, 0.0, -19.0), 2.9, 1.9, 1.16, PI * 0.5, "citadel", true, true)
	_ArenaProps.pillar_with_wings(root, Vector3(12.2, 0.0, -29.5), 2.9, 1.9, 1.16, PI * 0.5, "citadel", true, true)
	_ArenaProps.split_cover_cluster(root, Vector3(4.2, 0.0, -24.0), 4.4, 1.25, 1.15, 0.0, "citadel", true)
	_ArenaProps.citadel_balustrade(root, Vector3(-1.2, 0.0, -19.5), 3.6, 1.15, PI * 0.5, true)
	_ArenaProps.l_barricade(root, Vector3(6.5, 0.0, -34.2), 3.0, 2.4, 1.16, PI, "citadel", true)
	for bpos in [
		Vector3(-3.5, 0.0, -14.0), Vector3(15.5, 0.0, -14.0),
		Vector3(15.5, 0.0, -34.5), Vector3(-3.8, 0.0, -23.0), Vector3(-3.8, 0.0, -31.0),
	]:
		_ArenaProps.brazier_lantern(root, bpos, 1.0)

	# === CHAMBER 2 OBSTACLES: OBELISK COURTYARD (Grand Sunlit Plaza) ===
	_ArenaProps.stone_obelisk_fountain(root, Vector3(-20.4, 0.65, -34.0), Vector3(3.2, 1.3, 3.2), true)
	_ArenaProps.citadel_balustrade(root, Vector3(-20.4, 0.0, -25.8), 3.8, 1.15, 0.0, true)
	_ArenaProps.citadel_balustrade(root, Vector3(-20.4, 0.0, -42.2), 3.8, 1.15, 0.0, true)
	_ArenaProps.angled_cover_shield(root, Vector3(-13.5, 0.0, -34.0), 3.4, 1.20, 0.85, 0.48, "citadel", true)
	_ArenaProps.angled_cover_shield(root, Vector3(-27.2, 0.0, -34.0), 3.4, 1.20, 0.85, -0.48, "citadel", true)
	_ArenaProps.l_barricade(root, Vector3(-13.2, 0.0, -20.0), 3.2, 2.6, 1.18, -PI * 0.5, "citadel", true)
	_ArenaProps.l_barricade(root, Vector3(-27.5, 0.0, -46.5), 3.2, 2.6, 1.18, 0.0, "citadel", true)
	_ArenaProps.citadel_statue_plinth(root, Vector3(-28.0, 0.0, -21.0), 0.4, true)
	_ArenaProps.fallen_column(root, Vector3(-13.2, 0.60, -46.2), Vector3(3.2, 1.2, 1.4), true)
	for bpos in [
		Vector3(-24.2, 0.0, -34.0), Vector3(-16.6, 0.0, -34.0),
		Vector3(-31.5, 0.0, -17.5), Vector3(-9.5, 0.0, -17.5),
		Vector3(-31.5, 0.0, -50.5), Vector3(-9.5, 0.0, -50.5),
	]:
		_ArenaProps.brazier_lantern(root, bpos, 1.0)

	# === CHAMBER 3 OBSTACLES: HIGH ROTUNDA (Octagonal Sanctum + Raised Marble Dais) ===
	_ArenaProps.tactical_platform(root, Vector3(-20.0, 0.0, -69.5), Vector3(7.4, 0.55, 7.4), ["+z", "-x", "+x"], "citadel", true, true)
	_ArenaProps.citadel_statue_plinth(root, Vector3(-20.0, 0.55, -69.5), 0.0, true)
	_ArenaProps.citadel_colonnade_arch(root, Vector3(-20.0, 0.0, -59.5), 5.0, 4.4, 0.0, true, true)
	_ArenaProps.angled_cover_shield(root, Vector3(-27.8, 0.0, -64.0), 3.2, 1.20, 0.85, 0.55, "citadel", true)
	_ArenaProps.angled_cover_shield(root, Vector3(-12.2, 0.0, -64.0), 3.2, 1.20, 0.85, -0.55, "citadel", true)
	_ArenaProps.split_cover_cluster(root, Vector3(-27.5, 0.0, -75.0), 4.2, 1.2, 1.16, 0.45, "citadel", true)
	_ArenaProps.split_cover_cluster(root, Vector3(-12.5, 0.0, -75.0), 4.2, 1.2, 1.16, -0.45, "citadel", true)
	_ArenaProps.citadel_balustrade(root, Vector3(-20.0, 0.0, -78.5), 4.4, 1.15, 0.0, true)
	# Octagonal corner chamfer buttresses framing the rotunda silhouette
	var rot_stone := _TexGen.concrete_wall(Color(0.60, 0.52, 0.42))
	for c_entry in [
		[Vector3(-31.0, 3.0, -55.8), 45.0],
		[Vector3(-9.0, 3.0, -55.8), -45.0],
		[Vector3(-31.0, 3.0, -81.0), -45.0],
		[Vector3(-9.0, 3.0, -81.0), 45.0],
	]:
		var cp: Vector3 = c_entry[0]
		var rot_d: float = float(c_entry[1])
		var buttress := _arch_box(root, Vector3(3.4, 6.0, 1.2), cp, rot_stone)
		buttress.rotation_degrees.y = rot_d
		_ArenaProps.add_collision_box_rotated(root, cp, Vector3(3.4, 6.0, 1.2), deg_to_rad(rot_d))
	for bpos in [
		Vector3(-25.5, 0.0, -59.0), Vector3(-14.5, 0.0, -59.0),
		Vector3(-26.5, 0.0, -79.0), Vector3(-13.5, 0.0, -79.0),
	]:
		_ArenaProps.brazier_lantern(root, bpos, 1.05)

	_build_particles(root, Color(1.0, 0.64, 0.24, 0.68), Color(1.0, 0.84, 0.42, 0.55), Vector3(0.25, 0.55, 0.15), 340, Vector3(-8.0, 2.4, -32.0), Vector3(28.0, 2.4, 52.0))
	_dress_current_world(root, "citadel")


# ==============================================================================
# ENVIRONMENT 3: IRONWORKS CRUCIBLE (4-Chamber Molten Blast Foundry)
# Ch0: Intake Forge -> Ch1: Slag Trench Crossing -> Ch2: Crucible Hall -> Ch3: Smelter Core
# ==============================================================================
func _build_foundry(root: Node3D) -> void:
	_setup_env(
		root,
		Color(0.08, 0.05, 0.05), Color(0.24, 0.11, 0.08), Color(0.05, 0.03, 0.03), Color(0.18, 0.09, 0.06), 0.80,
		Color(0.36, 0.28, 0.26), 0.60,
		0.0095, Color(0.20, 0.11, 0.09)
	)
	_add_key_and_fill_lights(root, Vector3(-52, -38, 0), Color(0.76, 0.86, 0.98), 0.98, Vector3(-22, 142, 0), Color(1.0, 0.54, 0.26), 0.64)

	_register_chamber(
		0, "intake_forge", "INTAKE FORGE",
		-15.0, 15.0, -10.0, 18.0,
		Rect2(-14.5, -9.5, 29.0, 27.0),
		PLAYER_START_POS, -1,
		[
			Vector3(-11.5, 0.1, -6.5),
			Vector3(11.5, 0.1, -6.5),
			Vector3(0.0, 0.1, -5.5),
			Vector3(-11.5, 0.1, 2.0),
			Vector3(11.5, 0.1, 2.0),
			Vector3(-3.5, 0.1, -1.0),
			Vector3(4.0, 0.1, 1.0),
		],
		[Vector3(-8.5, 0.05, 9.5), Vector3(8.5, 0.05, 0.5)],
		"", 6.4
	)
	_register_chamber(
		1, "slag_trench", "SLAG TRENCH CROSSING",
		-12.0, 12.0, -36.0, -10.8,
		Rect2(-11.2, -35.2, 22.4, 22.4),
		Vector3(0.0, 0.1, -12.8), 0,
		[
			Vector3(-9.5, 0.1, -17.5),
			Vector3(9.5, 0.1, -29.5),
			Vector3(-3.5, 0.1, -25.5),
			Vector3(3.5, 0.1, -21.0),
			Vector3(0.0, 0.1, -32.5),
			Vector3(-8.5, 0.1, -33.5),
			Vector3(8.5, 0.1, -33.5),
		],
		[Vector3(-9.8, 0.05, -26.5), Vector3(9.8, 0.05, -19.5)],
		"breacher", 6.4
	)
	_register_chamber(
		2, "crucible_hall", "CRUCIBLE HALL",
		-24.0, 24.0, -66.0, -36.8,
		Rect2(-23.0, -65.0, 46.0, 26.2),
		Vector3(0.0, 0.1, -38.8), 1,
		[
			Vector3(-19.5, 0.1, -43.0),
			Vector3(19.5, 0.1, -43.0),
			Vector3(-19.5, 0.1, -55.0),
			Vector3(19.5, 0.1, -55.0),
			Vector3(-9.5, 0.1, -62.5),
			Vector3(12.5, 0.1, -62.5),
			Vector3(0.0, 0.1, -54.0),
			Vector3(-10.5, 0.1, -52.0),
		],
		[Vector3(-17.5, 0.05, -51.5), Vector3(17.5, 0.05, -51.5)],
		"marksman", 6.4
	)
	_register_chamber(
		3, "smelter_core", "SMELTER CORE",
		-10.0, 22.0, -94.0, -66.8,
		Rect2(-9.0, -93.0, 30.0, 24.2),
		Vector3(6.0, 0.1, -68.8), 2,
		[
			Vector3(-6.5, 0.1, -76.5),
			Vector3(18.5, 0.1, -76.5),
			Vector3(-6.5, 0.1, -86.5),
			Vector3(18.5, 0.1, -86.5),
			Vector3(0.5, 0.1, -90.5),
			Vector3(11.5, 0.1, -90.5),
			Vector3(6.0, 0.1, -73.0),
			Vector3(-1.0, 0.1, -80.5),
		],
		[Vector3(-6.5, 0.05, -81.0), Vector3(18.5, 0.05, -81.0)],
		"juggernaut", 6.4
	)

	var floor_col := Color(0.22, 0.23, 0.26)
	var seam_col := Color(0.11, 0.12, 0.14)
	var line_col := Color(0.56, 0.36, 0.14)
	var fwall := Color(0.22, 0.23, 0.26)
	var ftrim := Color(0.32, 0.17, 0.13)

	_chamber_floor(root, -15.0, 15.0, -10.0, 18.0, floor_col, seam_col, line_col)
	_chamber_floor(root, -12.0, 12.0, -36.0, -10.8, floor_col.darkened(0.06), seam_col, line_col)
	_chamber_floor(root, -24.0, 24.0, -66.0, -36.8, floor_col, seam_col, line_col)
	_chamber_floor(root, -10.0, 22.0, -94.0, -66.8, floor_col.darkened(0.08), seam_col, Color(0.72, 0.34, 0.12))

	# Airtight Foundry Perimeter & Partition Walls (wall_h = 6.4, door_h = 3.8)
	_wall_span_x(root, -15.8, 15.8, 18.4, 6.4, fwall, ftrim)
	_wall_span_z(root, -10.8, 18.8, -15.4, 6.4, fwall, ftrim)
	_wall_span_z(root, -10.8, 18.8, 15.4, 6.4, fwall, ftrim)
	# Partition 0 (Ch0 <-> Ch1 at z = -10.4, door x = 0.0, w = 6.0)
	_partition_wall_x(root, -15.8, 15.8, -10.4, 0.0, 6.0, 6.4, 3.8, fwall, ftrim)
	# Ch1 side walls
	_wall_span_z(root, -36.8, -10.0, -12.4, 6.4, fwall, ftrim)
	_wall_span_z(root, -36.8, -10.0, 12.4, 6.4, fwall, ftrim)
	# Partition 1 (Ch1 <-> Ch2 at z = -36.4, door x = 0.0, w = 6.4, spans full Ch2 [-24.8, 24.8])
	_partition_wall_x(root, -24.8, 24.8, -36.4, 0.0, 6.4, 6.4, 3.8, fwall, ftrim)
	# Ch2 side walls
	_wall_span_z(root, -66.8, -36.0, -24.4, 6.4, fwall, ftrim)
	_wall_span_z(root, -66.8, -36.0, 24.4, 6.4, fwall, ftrim)
	# Partition 2 (Ch2 <-> Ch3 at z = -66.4, door x = 6.0, w = 6.4, spans full Ch2 [-24.8, 24.8])
	_partition_wall_x(root, -24.8, 24.8, -66.4, 6.0, 6.4, 6.4, 3.8, fwall, ftrim)
	# Ch3 west, east, & north walls
	_wall_span_z(root, -94.8, -66.0, -10.4, 6.4, fwall, ftrim)
	_wall_span_z(root, -94.8, -66.0, 22.4, 6.4, fwall, ftrim)
	_wall_span_x(root, -10.8, 22.8, -94.4, 6.4, fwall, ftrim)

	# 3 Controllable Foundry Blast Gates
	_register_gate(root, 0, 0, 1, Vector3(0.0, 0.0, -10.4), 6.0, 3.8, false, "foundry")
	_register_gate(root, 1, 1, 2, Vector3(0.0, 0.0, -36.4), 6.4, 3.8, false, "foundry")
	_register_gate(root, 2, 2, 3, Vector3(6.0, 0.0, -66.4), 6.4, 3.8, false, "foundry")

	_build_foundry_multi_architecture(root)

	# High-contrast molten orange + cool industrial inspection lighting across all 4 chambers
	_pendant_light(root, Vector3(0.0, 5.1, 4.0), Color(1.0, 0.54, 0.22), 2.3, 20.0)
	_pendant_light(root, Vector3(-9.0, 4.9, -4.5), Color(0.68, 0.84, 1.0), 1.5, 17.0)
	_pendant_light(root, Vector3(9.0, 4.9, -4.5), Color(1.0, 0.50, 0.20), 1.85, 18.0)
	_pendant_light(root, Vector3(0.0, 5.1, -19.0), Color(1.0, 0.46, 0.16), 2.15, 19.0)
	_pendant_light(root, Vector3(0.0, 5.1, -29.0), Color(0.68, 0.84, 1.0), 1.65, 19.0)
	_pendant_light(root, Vector3(-13.5, 5.3, -51.5), Color(1.0, 0.50, 0.20), 2.15, 22.0)
	_pendant_light(root, Vector3(13.5, 5.3, -51.5), Color(0.68, 0.84, 1.0), 1.75, 22.0)
	_pendant_light(root, Vector3(0.0, 5.3, -51.5), Color(1.0, 0.54, 0.22), 2.3, 22.0)
	_pendant_light(root, Vector3(6.0, 5.3, -75.0), Color(1.0, 0.46, 0.16), 2.25, 21.0)
	_pendant_light(root, Vector3(6.0, 5.3, -86.5), Color(1.0, 0.44, 0.14), 2.35, 21.0)
	_fill_omni(root, Vector3(-5.0, 1.4, -80.5), Color(1.0, 0.44, 0.14), 1.6, 16.0)
	_fill_omni(root, Vector3(17.0, 1.4, -80.5), Color(1.0, 0.44, 0.14), 1.6, 16.0)

	# === CHAMBER 0 OBSTACLES: INTAKE FORGE ===
	_ArenaProps.molten_trench_strip(root, Vector3(-13.5, 0.0, 4.0), 22.0, 0.90, true)
	_ArenaProps.molten_trench_strip(root, Vector3(13.5, 0.0, 4.0), 22.0, 0.90, true)
	_ArenaProps.steel_girder_stack(root, Vector3(-8.0, 0.62, 5.8), Vector3(3.4, 1.24, 1.6), true)
	_ArenaProps.foundry_conveyor_shield(root, Vector3(8.0, 0.0, 5.5), 4.0, 1.20, 0.0, true)
	_ArenaProps.foundry_crucible_vat(root, Vector3(-7.6, 0.68, -2.6), Vector3(2.2, 1.36, 2.2), true)
	_ArenaProps.foundry_heat_baffle(root, Vector3(8.0, 0.0, -3.2), 3.4, 2.45, -0.35, true)
	_ArenaProps.angled_cover_shield(root, Vector3(-4.6, 0.0, -5.5), 3.0, 1.22, 0.85, 0.45, "foundry", true)
	_ArenaProps.angled_cover_shield(root, Vector3(4.6, 0.0, -5.5), 3.0, 1.22, 0.85, -0.45, "foundry", true)
	_ArenaProps.furnace_silo(root, Vector3(-13.2, 2.8, 16.2), 1.25, 5.6, true)
	_ArenaProps.furnace_silo(root, Vector3(13.2, 2.8, 16.2), 1.25, 5.6, true)

	# === CHAMBER 1 OBSTACLES: SLAG TRENCH CROSSING (3 Parallel Glowing Channels!) ===
	_ArenaProps.molten_trench_strip(root, Vector3(-5.6, 0.0, -23.4), 22.5, 0.95, true)
	_ArenaProps.molten_trench_strip(root, Vector3(0.0, 0.0, -23.4), 22.5, 0.95, true)
	_ArenaProps.molten_trench_strip(root, Vector3(5.6, 0.0, -23.4), 22.5, 0.95, true)
	_ArenaProps.foundry_slag_barrier(root, Vector3(-2.8, 0.0, -18.5), 3.4, 1.24, 0.0, true)
	_ArenaProps.foundry_slag_barrier(root, Vector3(2.8, 0.0, -28.0), 3.4, 1.24, 0.0, true)
	_ArenaProps.foundry_conveyor_shield(root, Vector3(-8.8, 0.0, -23.5), 4.4, 1.20, PI * 0.5, true)
	_ArenaProps.foundry_conveyor_shield(root, Vector3(8.8, 0.0, -23.5), 4.4, 1.20, PI * 0.5, true)
	_ArenaProps.l_barricade(root, Vector3(7.6, 0.0, -16.5), 2.8, 2.4, 1.18, -PI * 0.5, "foundry", true)
	_ArenaProps.l_barricade(root, Vector3(-7.6, 0.0, -30.5), 2.8, 2.4, 1.18, PI * 0.5, "foundry", true)
	_ArenaProps.split_cover_cluster(root, Vector3(0.0, 0.0, -23.2), 4.4, 1.3, 1.18, 0.0, "foundry", true)
	_ArenaProps.catwalk_overhang(root, Vector3(0.0, 0.0, -23.2), 22.4, 2.4, 3.8, false, "foundry", false)

	# === CHAMBER 2 OBSTACLES: CRUCIBLE HALL (Massive Wide Smelting Cavern) ===
	_ArenaProps.molten_trench_strip(root, Vector3(-22.0, 0.0, -51.4), 25.0, 0.95, true)
	_ArenaProps.molten_trench_strip(root, Vector3(22.0, 0.0, -51.4), 25.0, 0.95, true)
	_ArenaProps.gantry_crane_bridge(root, Vector3(0.0, 5.7, -46.0), 46.0)
	_ArenaProps.gantry_crane_bridge(root, Vector3(0.0, 5.7, -57.5), 46.0)
	_ArenaProps.foundry_crucible_vat(root, Vector3(-4.8, 0.72, -51.5), Vector3(2.4, 1.44, 2.4), true)
	_ArenaProps.foundry_crucible_vat(root, Vector3(4.8, 0.72, -51.5), Vector3(2.4, 1.44, 2.4), true)
	_ArenaProps.blast_shield_barrier(root, Vector3(0.0, 0.60, -45.5), Vector3(4.2, 1.2, 1.2), true)
	_ArenaProps.pillar_with_wings(root, Vector3(-13.5, 0.0, -47.0), 3.0, 2.0, 1.18, 0.0, "foundry", true, true)
	_ArenaProps.pillar_with_wings(root, Vector3(13.5, 0.0, -47.0), 3.0, 2.0, 1.18, 0.0, "foundry", true, true)
	_ArenaProps.foundry_heat_baffle(root, Vector3(-14.5, 0.0, -57.0), 3.4, 2.45, 0.42, true)
	_ArenaProps.foundry_heat_baffle(root, Vector3(14.5, 0.0, -57.0), 3.4, 2.45, -0.42, true)
	_ArenaProps.l_barricade(root, Vector3(-5.5, 0.0, -59.5), 3.4, 2.8, 1.20, 0.0, "foundry", true)
	_ArenaProps.split_cover_cluster(root, Vector3(6.0, 0.0, -59.0), 4.8, 1.35, 1.20, 0.0, "foundry", true)
	_ArenaProps.furnace_silo(root, Vector3(-21.8, 3.0, -63.8), 1.4, 6.0, true)
	_ArenaProps.furnace_silo(root, Vector3(21.8, 3.0, -63.8), 1.4, 6.0, true)

	# === CHAMBER 3 OBSTACLES: SMELTER CORE (360° Ring Combat Around Central Blast Reactor) ===
	_ArenaProps.furnace_silo(root, Vector3(6.0, 3.1, -80.5), 2.1, 6.2, true)
	_ArenaProps.molten_trench_strip(root, Vector3(6.0, 0.0, -76.2), 9.6, 0.90, false)
	_ArenaProps.molten_trench_strip(root, Vector3(6.0, 0.0, -84.8), 9.6, 0.90, false)
	_ArenaProps.molten_trench_strip(root, Vector3(1.5, 0.0, -80.5), 8.2, 0.90, true)
	_ArenaProps.molten_trench_strip(root, Vector3(10.5, 0.0, -80.5), 8.2, 0.90, true)
	_ArenaProps.foundry_heat_baffle(root, Vector3(1.0, 0.0, -85.5), 3.2, 2.45, -0.78, true)
	_ArenaProps.foundry_heat_baffle(root, Vector3(11.0, 0.0, -85.5), 3.2, 2.45, 0.78, true)
	_ArenaProps.angled_cover_shield(root, Vector3(1.0, 0.0, -75.5), 3.2, 1.22, 0.85, 0.78, "foundry", true)
	_ArenaProps.angled_cover_shield(root, Vector3(11.0, 0.0, -75.5), 3.2, 1.22, 0.85, -0.78, "foundry", true)
	_ArenaProps.foundry_conveyor_shield(root, Vector3(-5.2, 0.0, -80.5), 4.6, 1.20, PI * 0.5, true)
	_ArenaProps.foundry_conveyor_shield(root, Vector3(17.2, 0.0, -80.5), 4.6, 1.20, PI * 0.5, true)
	_ArenaProps.foundry_slag_barrier(root, Vector3(-3.5, 0.0, -72.0), 3.4, 1.24, 0.35, true)
	_ArenaProps.foundry_slag_barrier(root, Vector3(15.5, 0.0, -72.0), 3.4, 1.24, -0.35, true)
	_ArenaProps.split_cover_cluster(root, Vector3(6.0, 0.0, -89.8), 4.8, 1.3, 1.20, 0.0, "foundry", true)
	_ArenaProps.furnace_silo(root, Vector3(-8.2, 3.0, -92.2), 1.35, 6.0, true)
	_ArenaProps.furnace_silo(root, Vector3(20.2, 3.0, -92.2), 1.35, 6.0, true)

	_build_particles(root, Color(1.0, 0.52, 0.16, 0.75), Color(1.0, 0.78, 0.34, 0.62), Vector3(0.20, 0.68, 0.18), 380, Vector3(0.0, 2.4, -38.0), Vector3(24.0, 2.4, 56.0))
	_dress_current_world(root, "foundry")


# ==============================================================================
# ENVIRONMENT 4: MERIDIAN SKYLINE (4-Chamber High-Rise Rooftop Complex)
# Ch0: Access Penthouse Terrace -> Ch1: HVAC Conduit Alley -> Ch2: Skylight Atrium Deck -> Ch3: Helipad Extraction Crown
# ==============================================================================
func _build_rooftop(root: Node3D) -> void:
	_setup_env(
		root,
		Color(0.03, 0.05, 0.11), Color(0.16, 0.22, 0.34), Color(0.03, 0.04, 0.07), Color(0.11, 0.15, 0.24), 0.90,
		Color(0.36, 0.43, 0.56), 0.70,
		0.0042, Color(0.13, 0.17, 0.26)
	)
	_add_key_and_fill_lights(root, Vector3(-42, -34, 0), Color(0.76, 0.86, 1.0), 1.15, Vector3(-20, 146, 0), Color(0.98, 0.72, 0.44), 0.48)

	_register_chamber(
		0, "penthouse_terrace", "ACCESS PENTHOUSE TERRACE",
		-15.0, 15.0, -10.0, 18.0,
		Rect2(-14.5, -9.5, 29.0, 27.0),
		PLAYER_START_POS, -1,
		[
			Vector3(-11.5, 0.1, 2.5),
			Vector3(11.5, 0.1, 3.0),
			Vector3(-4.0, 0.1, -6.8),
			Vector3(5.5, 0.1, -6.5),
			Vector3(-11.5, 0.1, -6.8),
			Vector3(-2.5, 0.1, -0.5),
			Vector3(4.8, 0.1, 1.8),
		],
		[Vector3(-9.5, 0.05, 9.5), Vector3(8.5, 0.05, -1.8)],
		"", 4.8
	)
	_register_chamber(
		1, "hvac_alley", "HVAC CONDUIT ALLEY",
		-14.0, 6.0, -36.0, -10.8,
		Rect2(-13.2, -35.2, 18.4, 22.4),
		Vector3(-4.0, 0.1, -12.8), 0,
		[
			Vector3(-11.5, 0.1, -22.0),
			Vector3(2.5, 0.1, -15.0),
			Vector3(2.5, 0.1, -24.0),
			Vector3(-11.0, 0.1, -30.5),
			Vector3(2.8, 0.1, -33.0),
			Vector3(-4.0, 0.1, -28.0),
			Vector3(-4.5, 0.1, -15.5),
		],
		[Vector3(-11.5, 0.05, -15.0), Vector3(-0.5, 0.05, -33.5)],
		"breacher", 4.8
	)
	_register_chamber(
		2, "skylight_atrium", "SKYLIGHT ATRIUM DECK",
		6.8, 32.8, -48.0, -12.0,
		Rect2(8.6, -47.2, 23.4, 34.4),
		Vector3(8.8, 0.1, -24.0), 1,
		[
			Vector3(19.8, 0.1, -16.0),
			Vector3(29.5, 0.1, -16.5),
			Vector3(29.5, 0.1, -36.5),
			Vector3(29.5, 0.1, -44.5),
			Vector3(19.8, 0.1, -44.0),
			Vector3(10.5, 0.1, -44.5),
			Vector3(19.8, 0.1, -30.0),
			Vector3(11.5, 0.1, -34.0),
		],
		[Vector3(13.5, 0.05, -24.0), Vector3(26.5, 0.05, -35.5)],
		"marksman", 4.8
	)
	_register_chamber(
		3, "helipad_crown", "HELIPAD EXTRACTION CROWN",
		5.8, 33.8, -80.0, -48.8,
		Rect2(6.8, -79.0, 26.0, 28.4),
		Vector3(19.8, 0.1, -50.8), 2,
		[
			Vector3(13.5, 0.1, -54.5),
			Vector3(26.0, 0.1, -54.5),
			Vector3(8.5, 0.1, -60.5),
			Vector3(31.0, 0.1, -60.5),
			Vector3(13.5, 0.1, -76.5),
			Vector3(26.0, 0.1, -76.5),
			Vector3(19.8, 0.1, -69.5),
			Vector3(19.8, 0.1, -59.5),
		],
		[Vector3(13.0, 0.05, -64.5), Vector3(26.6, 0.05, -64.5)],
		"juggernaut", 4.8
	)

	var floor_col := Color(0.24, 0.26, 0.30)
	var seam_col := Color(0.11, 0.13, 0.16)
	var line_col := Color(0.56, 0.46, 0.20)
	var bulk_col := Color(0.26, 0.29, 0.34)
	var bulk_trim := Color(0.14, 0.17, 0.22)

	# Continuous rain-slick rooftop concrete decks across all 4 chambers
	_chamber_floor(root, -15.0, 15.0, -10.0, 18.0, floor_col, seam_col, line_col)
	_chamber_floor(root, -14.0, 6.0, -36.0, -10.8, floor_col.darkened(0.04), seam_col, line_col)
	_chamber_floor(root, 6.8, 32.8, -48.0, -12.0, floor_col.lightened(0.02), seam_col, Color(0.62, 0.50, 0.24))
	_chamber_floor(root, 5.8, 33.8, -80.0, -48.8, floor_col.darkened(0.03), seam_col, line_col)

	# Open-skyline low concrete parapets, tubular guardrails, invisible 5.2m safety walls & 28m facade skirts
	_build_rooftop_multi_architecture(root, bulk_col, bulk_trim)

	# 3 Controllable Skybridge Security Gates
	_register_gate(root, 0, 0, 1, Vector3(-4.0, 0.0, -10.4), 6.0, 3.6, false, "rooftop")
	_register_gate(root, 1, 1, 2, Vector3(6.4, 0.0, -24.0), 6.0, 3.6, true, "rooftop")
	_register_gate(root, 2, 2, 3, Vector3(19.8, 0.0, -48.4), 6.4, 3.6, false, "rooftop")

	# Open-air moonlight + warm rooftop flood fills across all 4 decks
	for rim_pos in [
		Vector3(0.0, 4.8, 4.0),
		Vector3(-4.0, 4.8, -23.0),
		Vector3(19.8, 4.8, -30.0),
		Vector3(19.8, 5.2, -64.5),
	]:
		_fill_omni(root, rim_pos, Color(0.64, 0.80, 1.0), 1.35, 22.0)
	_fill_omni(root, Vector3(19.8, 3.8, -64.5), Color(1.0, 0.80, 0.48), 1.55, 18.0)

	# === CHAMBER 0 OBSTACLES: ACCESS PENTHOUSE TERRACE ===
	_ArenaProps.rooftop_penthouse(root, Vector3(10.5, 1.4, -5.8), Vector3(3.6, 2.8, 2.8), true)
	_ArenaProps.rooftop_skylight(root, Vector3(-7.6, 0.56, 5.8), Vector3(3.0, 1.12, 1.8), true)
	_ArenaProps.rooftop_skylight(root, Vector3(7.6, 0.56, 5.8), Vector3(3.0, 1.12, 1.8), true)
	_ArenaProps.rooftop_generator_bank(root, Vector3(-9.8, 0.0, -2.5), 3.4, 1.6, 2.15, 0.25, true)
	_ArenaProps.rooftop_skylight_divider(root, Vector3(2.2, 0.0, -3.2), 4.0, 1.5, 1.22, -0.30, true)
	_ArenaProps.l_barricade(root, Vector3(7.8, 0.0, 0.2), 3.0, 2.4, 1.18, PI * 0.5, "rooftop", true)
	_ArenaProps.rooftop_radio_mast(root, Vector3(-13.4, 0.0, 16.2), 11.5)

	# === CHAMBER 1 OBSTACLES: HVAC CONDUIT ALLEY ===
	_ArenaProps.rooftop_hvac_unit(root, Vector3(-8.2, 0.68, -17.5), Vector3(2.8, 1.36, 1.8), true)
	_ArenaProps.rooftop_duct_elbow(root, Vector3(-0.2, 0.0, -18.0), 3.0, 2.4, 1.22, 0.0, true)
	_ArenaProps.rooftop_duct_elbow(root, Vector3(-8.5, 0.0, -26.5), 3.0, 2.4, 1.22, PI * 0.5, true)
	_ArenaProps.rooftop_generator_bank(root, Vector3(-3.2, 0.0, -24.0), 3.2, 1.55, 2.1, -0.25, true)
	_ArenaProps.rooftop_transformer(root, Vector3(-4.2, 0.64, -31.8), Vector3(3.8, 1.28, 1.4), true)
	_ArenaProps.angled_cover_shield(root, Vector3(1.8, 0.0, -29.8), 3.0, 1.20, 0.85, -0.50, "rooftop", true)
	_ArenaProps.rooftop_water_tower(root, Vector3(-11.8, 0.0, -33.6), true)

	# === CHAMBER 2 OBSTACLES: SKYLIGHT ATRIUM DECK ===
	_ArenaProps.rooftop_skylight(root, Vector3(19.8, 0.56, -24.0), Vector3(3.6, 1.12, 2.2), true)
	_ArenaProps.rooftop_skylight(root, Vector3(19.8, 0.56, -36.0), Vector3(3.6, 1.12, 2.2), true)
	_ArenaProps.rooftop_skylight_divider(root, Vector3(13.8, 0.0, -30.0), 4.2, 1.5, 1.22, 0.35, true)
	_ArenaProps.rooftop_skylight_divider(root, Vector3(25.8, 0.0, -30.0), 4.2, 1.5, 1.22, -0.35, true)
	_ArenaProps.l_barricade(root, Vector3(13.5, 0.0, -18.5), 3.2, 2.6, 1.18, 0.0, "rooftop", true)
	_ArenaProps.l_barricade(root, Vector3(26.5, 0.0, -41.0), 3.2, 2.6, 1.18, PI, "rooftop", true)
	_ArenaProps.pillar_with_wings(root, Vector3(26.2, 0.0, -19.5), 2.8, 1.8, 1.16, 0.0, "rooftop", true, true)
	_ArenaProps.split_cover_cluster(root, Vector3(13.5, 0.0, -41.5), 4.4, 1.25, 1.18, 0.0, "rooftop", true)
	_ArenaProps.rooftop_hvac_unit(root, Vector3(29.8, 0.68, -29.5), Vector3(2.0, 1.36, 3.2), true)

	# === CHAMBER 3 OBSTACLES: HELIPAD EXTRACTION CROWN ===
	_ArenaProps.rooftop_helipad(root, Vector3(19.8, 0.0, -64.5), 6.0)
	_ArenaProps.rooftop_generator_bank(root, Vector3(10.8, 0.0, -56.5), 3.4, 1.6, 2.15, 0.45, true)
	_ArenaProps.rooftop_generator_bank(root, Vector3(28.8, 0.0, -56.5), 3.4, 1.6, 2.15, -0.45, true)
	_ArenaProps.rooftop_skylight_divider(root, Vector3(10.5, 0.0, -72.0), 4.2, 1.5, 1.22, -0.48, true)
	_ArenaProps.rooftop_skylight_divider(root, Vector3(29.1, 0.0, -72.0), 4.2, 1.5, 1.22, 0.48, true)
	_ArenaProps.rooftop_duct_elbow(root, Vector3(10.2, 0.0, -64.5), 3.0, 2.4, 1.22, PI * 0.5, true)
	_ArenaProps.rooftop_duct_elbow(root, Vector3(29.4, 0.0, -64.5), 3.0, 2.4, 1.22, -PI * 0.5, true)
	_ArenaProps.rooftop_transformer(root, Vector3(19.8, 0.64, -75.5), Vector3(4.2, 1.28, 1.4), true)
	_ArenaProps.rooftop_water_tower(root, Vector3(31.6, 0.0, -77.6), true)
	_ArenaProps.rooftop_radio_mast(root, Vector3(7.8, 0.0, -77.6), 12.5)

	_build_particles(root, Color(0.72, 0.84, 0.98, 0.50), Color(0.88, 0.92, 0.98, 0.36), Vector3(0.55, -0.85, 0.25), 420, Vector3(9.5, 3.0, -31.0), Vector3(28.0, 3.0, 52.0))
	_dress_current_world(root, "rooftop")


# ==============================================================================
# ENVIRONMENT 0: AETHER TRAINING BAY (Interactive Tutorial Proving Ground — Intact!)
# ==============================================================================
func _build_tutorial(root: Node3D) -> void:
	_setup_env(
		root,
		Color(0.05, 0.09, 0.11), Color(0.14, 0.24, 0.27), Color(0.04, 0.06, 0.07), Color(0.10, 0.17, 0.19), 0.78,
		Color(0.32, 0.42, 0.44), 0.70,
		0.008, Color(0.12, 0.20, 0.22)
	)
	_add_key_and_fill_lights(root, Vector3(-48, -32, 0), Color(0.84, 0.94, 0.98), 1.12, Vector3(-24, 148, 0), Color(0.45, 0.92, 0.78), 0.48)

	_pendant_light(root, Vector3(0, 4.9, 4.0), Color(0.76, 0.98, 0.90), 2.15, 20.0)
	_pendant_light(root, Vector3(0, 4.9, -4.5), Color(0.84, 0.95, 1.0), 2.15, 20.0)
	_pendant_light(root, Vector3(-10, 4.6, -7), Color(0.54, 0.94, 0.84), 1.40, 17.0)
	_pendant_light(root, Vector3(10, 4.6, -7), Color(0.54, 0.94, 0.84), 1.40, 17.0)

	for rim_pos in [
		Vector3(0, 4.5, -15.5),
		Vector3(0, 4.5, 15.5),
		Vector3(-15.5, 4.5, 0),
		Vector3(15.5, 4.5, 0),
	]:
		_fill_omni(root, rim_pos, Color(0.50, 0.92, 0.82), 1.05, 18.0)

	_static_box(root, Vector3(0, -0.5, 0), Vector3(42, 1, 42), Color(0.30, 0.34, 0.38), true)
	_build_floor_details(root, Color(0.14, 0.17, 0.20), Color(0.24, 0.54, 0.48))
	var lane_mat := _TexGen.concrete_wall(Color(0.22, 0.56, 0.48))
	for z_mark in [9.0, 4.0, -1.0, -6.0, -11.0]:
		var strip := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(12.0, 0.014, 0.12)
		sbox.material = lane_mat
		strip.mesh = sbox
		strip.position = Vector3(0.0, 0.008, float(z_mark))
		root.add_child(strip)

	var twall := Color(0.28, 0.32, 0.36)
	var tstripe := Color(0.18, 0.44, 0.38)
	_wall(root, Vector3(0, 3.0, -19.4), Vector3(40, 6.0, 0.8), twall, tstripe)
	_wall(root, Vector3(0, 3.0, 19.4), Vector3(40, 6.0, 0.8), twall, tstripe)
	_wall(root, Vector3(-19.4, 3.0, 0), Vector3(0.8, 6.0, 40), twall, tstripe)
	_wall(root, Vector3(19.4, 3.0, 0), Vector3(0.8, 6.0, 40), twall, tstripe)
	_build_dockyard_architecture(root)

	_ArenaProps.jersey_barrier(root, Vector3(-7.4, 0.48, 4.5), Vector3(1.4, 0.96, 3.4), true)
	_ArenaProps.jersey_barrier(root, Vector3(7.4, 0.48, 4.5), Vector3(1.4, 0.96, 3.4), true)
	_ArenaProps.blast_shield_barrier(root, Vector3(-7.6, 0.60, -4.5), Vector3(2.8, 1.2, 1.2), true)
	_ArenaProps.blast_shield_barrier(root, Vector3(7.6, 0.60, -4.5), Vector3(2.8, 1.2, 1.2), true)
	_ArenaProps.crate_pallet(root, Vector3(-12.5, 0.65, -1.5), Vector3(2.4, 1.3, 2.2), true)
	_ArenaProps.crate_pallet(root, Vector3(12.5, 0.65, -1.5), Vector3(2.4, 1.3, 2.2), true)
	_ArenaProps.shipping_container(root, Vector3(-13.5, 1.1, 10.5), Vector3(2.6, 2.2, 4.4), _ArenaProps.CONTAINER_TEAL, true)
	_ArenaProps.shipping_container(root, Vector3(13.5, 1.1, 10.5), Vector3(2.6, 2.2, 4.4), _ArenaProps.CONTAINER_TEAL, true)

	_build_particles(root, Color(0.45, 0.96, 0.82, 0.36), Color(0.86, 0.94, 0.96, 0.32), Vector3(0.25, 0.14, 0.25), 140)
	_LevelDressing.dress_arena(root, "tutorial")


# ==============================================================================
# MULTI-CHAMBER ARCHITECTURE BUILDERS (Dockyard, Citadel, Foundry, Rooftop)
# ==============================================================================
func _build_dockyard_multi_architecture(root: Node3D) -> void:
	var steel_mat := _TexGen.gunmetal(Color(0.18, 0.20, 0.24), 0.76, 0.45)
	var truss_mat := _TexGen.gunmetal(Color(0.15, 0.17, 0.20), 0.76, 0.45)
	var pillar_mat := _TexGen.concrete_wall(Color(0.24, 0.26, 0.30))

	# Overhead ceiling steel trusses & cross-beams for each chamber
	for c in chambers:
		var x0 := float(c["min_x"])
		var x1 := float(c["max_x"])
		var z0 := float(c["min_z"])
		var z1 := float(c["max_z"])
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var w := x1 - x0
		var d := z1 - z0
		var z_step := 7.5
		var z_beam := z0 + 4.0
		while z_beam < z1 - 2.0:
			_arch_box(root, Vector3(w + 0.6, 0.34, 0.32), Vector3(cx, 5.65, z_beam), steel_mat)
			z_beam += z_step
		var x_beam := x0 + 5.5
		while x_beam < x1 - 3.0:
			_arch_box(root, Vector3(0.30, 0.30, d + 0.6), Vector3(x_beam, 5.95, cz), truss_mat)
			x_beam += 10.0

	# Perimeter pilasters & clerestory windows along major exterior walls
	for xp in [-12.0, -4.0, 4.0, 12.0]:
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(xp, 3.0, 17.95), pillar_mat)
		_ArenaProps.clerestory_window(root, Vector3(xp, 5.15, 17.96), 4.8, 1.18, Vector3(0, 0, -1), 4, 2)
	for zp in [-4.0, 4.0, 12.0]:
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(-15.95, 3.0, zp), pillar_mat)
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(15.95, 3.0, zp), pillar_mat)
		_ArenaProps.clerestory_window(root, Vector3(-15.96, 5.15, zp), 5.0, 1.18, Vector3(1, 0, 0), 4, 2)
		_ArenaProps.clerestory_window(root, Vector3(15.96, 5.15, zp), 5.0, 1.18, Vector3(-1, 0, 0), 4, 2)
	for zp in [-16.0, -23.5, -31.0]:
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(-9.95, 3.0, zp), pillar_mat)
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(9.95, 3.0, zp), pillar_mat)
		_ArenaProps.clerestory_window(root, Vector3(-9.96, 5.15, zp), 4.8, 1.18, Vector3(1, 0, 0), 4, 2)
		_ArenaProps.clerestory_window(root, Vector3(9.96, 5.15, zp), 4.8, 1.18, Vector3(-1, 0, 0), 4, 2)
	for zp in [-43.0, -50.5, -58.0]:
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(-21.95, 3.0, zp), pillar_mat)
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(36.75, 3.0, zp), pillar_mat)
		_ArenaProps.clerestory_window(root, Vector3(-21.96, 5.15, zp), 5.2, 1.18, Vector3(1, 0, 0), 4, 2)
		_ArenaProps.clerestory_window(root, Vector3(36.76, 5.15, zp), 5.2, 1.18, Vector3(-1, 0, 0), 4, 2)
	for xp in [-16.0, -8.0, 0.0, 8.0, 21.0, 30.0]:
		_arch_box(root, Vector3(0.62, 6.0, 0.62), Vector3(xp, 3.0, -63.95), pillar_mat)
		_ArenaProps.clerestory_window(root, Vector3(xp, 5.15, -63.96), 5.2, 1.18, Vector3(0, 0, 1), 4, 2)

	# Vent ducts & wall conduit runs
	_ArenaProps.vent_duct(root, Vector3(-15.72, 3.30, 4.0), 24.0, true)
	_ArenaProps.vent_duct(root, Vector3(15.72, 3.30, 4.0), 24.0, true)
	_ArenaProps.vent_duct(root, Vector3(-21.72, 3.30, -50.4), 24.0, true)
	_ArenaProps.vent_duct(root, Vector3(36.52, 3.30, -50.0), 24.0, true)
	_ArenaProps.wall_conduit_run(root, Vector3(-14.5, 2.65, 17.88), Vector3(14.5, 2.65, 17.88), 2)
	_ArenaProps.wall_conduit_run(root, Vector3(-20.5, 2.65, -63.88), Vector3(35.0, 2.65, -63.88), 2)
	for entry in [
		[Vector3(-7.5, 1.65, 17.52), Vector3(0, 0, -1)],
		[Vector3(9.5, 1.65, -23.5), Vector3(-1, 0, 0)],
		[Vector3(-21.52, 1.65, -50.5), Vector3(1, 0, 0)],
		[Vector3(36.32, 1.65, -50.0), Vector3(-1, 0, 0)],
	]:
		_ArenaProps.junction_box(root, entry[0], entry[1])


func _build_citadel_multi_architecture(root: Node3D) -> void:
	var stone_pilaster := _TexGen.concrete_wall(Color(0.62, 0.54, 0.44))
	var cornice_mat := _TexGen.concrete_floor(Color(0.68, 0.60, 0.49))
	var iron_mat := _TexGen.gunmetal(Color(0.16, 0.17, 0.20), 0.78, 0.45)

	# Upper stone cornice cap & gallery arch bays along outer cloister walls of every chamber
	for c in chambers:
		var x0 := float(c["min_x"])
		var x1 := float(c["max_x"])
		var z0 := float(c["min_z"])
		var z1 := float(c["max_z"])
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var w := x1 - x0
		var d := z1 - z0
		_arch_box(root, Vector3(w + 1.2, 0.34, 0.96), Vector3(cx, 5.95, z0 - 0.4), cornice_mat)
		_arch_box(root, Vector3(w + 1.2, 0.34, 0.96), Vector3(cx, 5.95, z1 + 0.4), cornice_mat)
		_arch_box(root, Vector3(0.96, 0.34, d + 1.2), Vector3(x0 - 0.4, 5.95, cz), cornice_mat)
		_arch_box(root, Vector3(0.96, 0.34, d + 1.2), Vector3(x1 + 0.4, 5.95, cz), cornice_mat)

	# Pilasters + glowing sunset gallery arch bays along long exterior facades
	for xp in [-10.0, -3.5, 3.5, 10.0]:
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(xp, 3.0, 17.92), stone_pilaster)
		_ArenaProps.courtyard_arch_bay(root, Vector3(xp, 4.85, 17.92), 4.6, 1.55, Vector3(0, 0, -1))
	for zp in [-4.0, 4.0, 12.0]:
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(-14.92, 3.0, zp), stone_pilaster)
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(14.92, 3.0, zp), stone_pilaster)
		_ArenaProps.courtyard_arch_bay(root, Vector3(-14.92, 4.85, zp), 4.8, 1.55, Vector3(1, 0, 0))
		_ArenaProps.courtyard_arch_bay(root, Vector3(14.92, 4.85, zp), 4.8, 1.55, Vector3(-1, 0, 0))
	for zp in [-17.0, -25.0, -33.0]:
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(17.92, 3.0, zp), stone_pilaster)
		_ArenaProps.courtyard_arch_bay(root, Vector3(17.92, 4.85, zp), 5.0, 1.55, Vector3(-1, 0, 0))
	for zp in [-20.0, -29.0, -38.0, -47.0]:
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(-33.92, 3.0, zp), stone_pilaster)
		_ArenaProps.courtyard_arch_bay(root, Vector3(-33.92, 4.85, zp), 5.2, 1.60, Vector3(1, 0, 0))
	for zp in [-61.0, -69.5, -77.5]:
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(-31.92, 3.0, zp), stone_pilaster)
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(-8.08, 3.0, zp), stone_pilaster)
		_ArenaProps.courtyard_arch_bay(root, Vector3(-31.92, 4.85, zp), 5.0, 1.60, Vector3(1, 0, 0))
		_ArenaProps.courtyard_arch_bay(root, Vector3(-8.08, 4.85, zp), 5.0, 1.60, Vector3(-1, 0, 0))
	for xp in [-26.0, -20.0, -14.0]:
		_arch_box(root, Vector3(0.80, 6.0, 0.80), Vector3(xp, 3.0, -81.92), stone_pilaster)
		_ArenaProps.courtyard_arch_bay(root, Vector3(xp, 4.85, -81.92), 4.6, 1.60, Vector3(0, 0, 1))
	# Upper wrought-iron balcony trim across Obelisk Courtyard west & north walls
	_arch_box(root, Vector3(1.1, 0.22, 38.0), Vector3(-33.4, 3.90, -34.0), cornice_mat)
	_arch_box(root, Vector3(0.08, 0.08, 38.0), Vector3(-32.85, 4.55, -34.0), iron_mat)


func _build_foundry_multi_architecture(root: Node3D) -> void:
	var beam_mat := _TexGen.gunmetal(Color(0.17, 0.19, 0.22), 0.76, 0.48)
	var hazard_mat := _TexGen.armor(Color(0.56, 0.40, 0.14), 0.78, 0.32)
	var pillar_mat := _TexGen.gunmetal(Color(0.24, 0.22, 0.22), 0.78, 0.44)

	# Heavy overhead steel rafters & wall pilasters for every foundry chamber
	for c in chambers:
		var x0 := float(c["min_x"])
		var x1 := float(c["max_x"])
		var z0 := float(c["min_z"])
		var z1 := float(c["max_z"])
		var cx := (x0 + x1) * 0.5
		var w := x1 - x0
		var z_b := z0 + 4.5
		while z_b < z1 - 2.5:
			_arch_box(root, Vector3(w + 0.6, 0.40, 0.38), Vector3(cx, 6.05, z_b), beam_mat)
			_arch_box(root, Vector3(0.72, 6.4, 0.72), Vector3(x0 + 0.1, 3.2, z_b), pillar_mat)
			_arch_box(root, Vector3(0.72, 6.4, 0.72), Vector3(x1 - 0.1, 3.2, z_b), pillar_mat)
			z_b += 7.5
		# High industrial catwalk rim along west & east walls
		var d := z1 - z0
		var cz := (z0 + z1) * 0.5
		_arch_box(root, Vector3(1.3, 0.20, d - 1.2), Vector3(x0 + 0.65, 4.15, cz), beam_mat)
		_arch_box(root, Vector3(0.08, 0.08, d - 1.2), Vector3(x0 + 1.25, 4.75, cz), hazard_mat)
		_arch_box(root, Vector3(1.3, 0.20, d - 1.2), Vector3(x1 - 0.65, 4.15, cz), beam_mat)
		_arch_box(root, Vector3(0.08, 0.08, d - 1.2), Vector3(x1 - 1.25, 4.75, cz), hazard_mat)

	# Heavy exhaust duct runs along major foundry bays
	_ArenaProps.vent_duct(root, Vector3(-14.6, 3.5, 4.0), 24.0, true, Vector2(0.72, 0.56))
	_ArenaProps.vent_duct(root, Vector3(14.6, 3.5, 4.0), 24.0, true, Vector2(0.72, 0.56))
	_ArenaProps.vent_duct(root, Vector3(-23.6, 3.5, -51.4), 26.0, true, Vector2(0.76, 0.58))
	_ArenaProps.vent_duct(root, Vector3(23.6, 3.5, -51.4), 26.0, true, Vector2(0.76, 0.58))
	_ArenaProps.vent_duct(root, Vector3(6.0, 3.5, -93.6), 28.0, false, Vector2(0.76, 0.58))


func _build_rooftop_multi_architecture(root: Node3D, bulk_col: Color, bulk_trim: Color) -> void:
	# 1) Exterior low concrete parapets (1.18m cover!) + guardrails + 28m facade skirts + invisible 5.2m safety barriers
	# Ch0 outer edges (S, W, E, plus NE open parapet overlooking chasm toward Ch2)
	_rooftop_parapet_x(root, -15.8, 15.8, 18.4, 1.0)
	_rooftop_parapet_z(root, -10.8, 18.8, -15.4, -1.0)
	_rooftop_parapet_z(root, -10.8, 18.8, 15.4, 1.0)
	_rooftop_parapet_x(root, 6.8, 15.8, -10.4, -1.0)
	# Ch1 outer edges (W, N)
	_rooftop_parapet_z(root, -36.8, -10.0, -14.4, -1.0)
	_rooftop_parapet_x(root, -14.8, 6.8, -36.4, -1.0)
	# Ch2 outer edges (S, E, plus NW open parapet segment z[-48.8, -36.8])
	_rooftop_parapet_x(root, 6.0, 33.6, -11.6, 1.0)
	_rooftop_parapet_z(root, -48.8, -11.2, 33.2, 1.0)
	_rooftop_parapet_z(root, -48.8, -36.8, 6.4, -1.0)
	# Ch3 outer edges (W, E, N)
	_rooftop_parapet_z(root, -80.8, -48.0, 5.4, -1.0)
	_rooftop_parapet_z(root, -80.8, -48.0, 34.2, 1.0)
	_rooftop_parapet_x(root, 5.0, 34.6, -80.4, -1.0)

	# 2) Inter-chamber skybridge security bulkheads (compact 4.2m height keeping skyline open!)
	_partition_wall_x(root, -15.8, 6.8, -10.4, -4.0, 6.0, 4.2, 3.6, bulk_col, bulk_trim)
	_partition_wall_z(root, -36.8, -10.0, 6.4, -24.0, 6.0, 4.2, 3.6, bulk_col, bulk_trim)
	_partition_wall_x(root, 5.0, 34.6, -48.4, 19.8, 6.4, 4.2, 3.6, bulk_col, bulk_trim)

	# 3) Corner steel floodlight towers illuminating every rooftop sector
	var rail_mat := _TexGen.gunmetal(Color(0.16, 0.18, 0.22), 0.76, 0.48)
	var hazard_mat := _TexGen.armor(Color(0.62, 0.46, 0.16), 0.82, 0.20)
	var flood_bulb := StandardMaterial3D.new()
	flood_bulb.albedo_color = Color(0.95, 0.96, 1.0)
	flood_bulb.roughness = 0.72
	flood_bulb.emission_enabled = true
	flood_bulb.emission = Color(0.82, 0.90, 1.0)
	flood_bulb.emission_energy_multiplier = 2.0

	for corner in [
		[Vector3(14.0, 0.0, 16.8), Vector3(-1.0, 0.0, -1.0), Color(0.76, 0.88, 1.0)],
		[Vector3(-13.8, 0.0, -8.8), Vector3(1.0, 0.0, 1.0), Color(1.0, 0.76, 0.44)],
		[Vector3(4.8, 0.0, -34.8), Vector3(-1.0, 0.0, 1.0), Color(0.76, 0.88, 1.0)],
		[Vector3(31.8, 0.0, -13.2), Vector3(-1.0, 0.0, -1.0), Color(1.0, 0.76, 0.44)],
		[Vector3(32.0, 0.0, -46.8), Vector3(-1.0, 0.0, 1.0), Color(0.76, 0.88, 1.0)],
		[Vector3(7.0, 0.0, -50.2), Vector3(1.0, 0.0, -1.0), Color(1.0, 0.76, 0.44)],
		[Vector3(32.5, 0.0, -50.2), Vector3(-1.0, 0.0, -1.0), Color(0.76, 0.88, 1.0)],
	]:
		var fp: Vector3 = corner[0]
		var aim_v: Vector3 = (corner[1] as Vector3).normalized()
		var fcol: Color = corner[2]
		_arch_box(root, Vector3(0.32, 0.45, 0.32), fp + Vector3(0.0, 0.225, 0.0), hazard_mat)
		_arch_box(root, Vector3(0.14, 5.0, 0.14), fp + Vector3(0.0, 2.5, 0.0), rail_mat)
		var head := _arch_box(root, Vector3(0.74, 0.26, 0.34), fp + Vector3(0.0, 5.05, 0.0) + aim_v * 0.20, rail_mat)
		head.rotation.y = atan2(aim_v.x, aim_v.z)
		var lens := _arch_box(root, Vector3(0.62, 0.18, 0.06), fp + Vector3(0.0, 5.02, 0.0) + aim_v * 0.38, flood_bulb)
		lens.rotation.y = atan2(aim_v.x, aim_v.z)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fill_omni(root, fp + Vector3(0.0, 4.7, 0.0) + aim_v * 1.4, fcol, 1.65, 18.0)
		var cone := _ArenaProps.light_cone(root, fp + Vector3(0.0, 4.95, 0.0) + aim_v * 0.42, fcol, 5.8, 0.28, 2.4, 0.072)
		cone.rotation_degrees = Vector3(aim_v.z * 26.0, 0.0, -aim_v.x * 26.0)
		cone.position = fp + Vector3(0.0, 4.95, 0.0) + aim_v * 0.42 + (cone.transform.basis * Vector3(0.0, -2.9, 0.0))


func _rooftop_parapet_x(root: Node3D, x0: float, x1: float, z_c: float, outward_z_sign: float) -> void:
	var span := x1 - x0
	if span < 0.2:
		return
	var cx := (x0 + x1) * 0.5
	var p_h := 1.18
	var parapet_col := Color(0.27, 0.29, 0.34)
	var facade_mat := _TexGen.concrete_wall(Color(0.18, 0.20, 0.25))
	var coping_mat := _TexGen.concrete_floor(Color(0.35, 0.37, 0.42))
	var rail_mat := _TexGen.gunmetal(Color(0.16, 0.18, 0.22), 0.76, 0.48)

	_wall(root, Vector3(cx, p_h * 0.5, z_c), Vector3(span, p_h, 0.8), parapet_col, Color(0.14, 0.16, 0.20))
	_ArenaProps.add_collision_box(root, Vector3(cx, 3.6, z_c + outward_z_sign * 0.72), Vector3(span + 0.8, 5.2, 0.5))
	_arch_box(root, Vector3(span + 0.2, 0.12, 0.96), Vector3(cx, p_h + 0.06, z_c), coping_mat)
	_arch_box(root, Vector3(span, 0.055, 0.055), Vector3(cx, p_h + 0.42, z_c + outward_z_sign * 0.06), rail_mat)
	var post_x := x0 + 2.0
	while post_x <= x1 - 1.5:
		_arch_box(root, Vector3(0.06, 0.36, 0.06), Vector3(post_x, p_h + 0.24, z_c + outward_z_sign * 0.06), rail_mat)
		post_x += 4.0
	_arch_box(root, Vector3(span + 0.6, 28.0, 0.8), Vector3(cx, -14.0, z_c + outward_z_sign * 0.35), facade_mat)


func _rooftop_parapet_z(root: Node3D, z0: float, z1: float, x_c: float, outward_x_sign: float) -> void:
	var span := z1 - z0
	if span < 0.2:
		return
	var cz := (z0 + z1) * 0.5
	var p_h := 1.18
	var parapet_col := Color(0.27, 0.29, 0.34)
	var facade_mat := _TexGen.concrete_wall(Color(0.18, 0.20, 0.25))
	var coping_mat := _TexGen.concrete_floor(Color(0.35, 0.37, 0.42))
	var rail_mat := _TexGen.gunmetal(Color(0.16, 0.18, 0.22), 0.76, 0.48)

	_wall(root, Vector3(x_c, p_h * 0.5, cz), Vector3(0.8, p_h, span), parapet_col, Color(0.14, 0.16, 0.20))
	_ArenaProps.add_collision_box(root, Vector3(x_c + outward_x_sign * 0.72, 3.6, cz), Vector3(0.5, 5.2, span + 0.8))
	_arch_box(root, Vector3(0.96, 0.12, span + 0.2), Vector3(x_c, p_h + 0.06, cz), coping_mat)
	_arch_box(root, Vector3(0.055, 0.055, span), Vector3(x_c + outward_x_sign * 0.06, p_h + 0.42, cz), rail_mat)
	var post_z := z0 + 2.0
	while post_z <= z1 - 1.5:
		_arch_box(root, Vector3(0.06, 0.36, 0.06), Vector3(x_c + outward_x_sign * 0.06, p_h + 0.24, post_z), rail_mat)
		post_z += 4.0
	_arch_box(root, Vector3(0.8, 28.0, span + 0.6), Vector3(x_c + outward_x_sign * 0.35, -14.0, cz), facade_mat)


# ==============================================================================
# SHARED CHAMBER GEOMETRY, ENVIRONMENT & ARCHITECTURE HELPERS
# ==============================================================================
func _chamber_floor(
	root: Node3D,
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float,
	floor_col: Color,
	seam_tint: Color,
	line_tint: Color
) -> void:
	var w := (max_x - min_x) + 1.8
	var d := (max_z - min_z) + 1.8
	var cx := (min_x + max_x) * 0.5
	var cz := (min_z + max_z) * 0.5
	_static_box(root, Vector3(cx, -0.5, cz), Vector3(w, 1.0, d), floor_col, true)

	var seam_mat := _TexGen.gunmetal(seam_tint, 0.86, 0.18)
	var line_mat := _TexGen.concrete_wall(line_tint)
	var inner_w := maxf(max_x - min_x - 1.2, 2.0)
	var inner_d := maxf(max_z - min_z - 1.2, 2.0)
	var gz := min_z + 6.0
	while gz < max_z - 2.0:
		_arch_box(root, Vector3(inner_w, 0.012, 0.07), Vector3(cx, 0.006, gz), seam_mat)
		gz += 7.5
	var gx := min_x + 6.0
	while gx < max_x - 2.0:
		_arch_box(root, Vector3(0.07, 0.012, inner_d), Vector3(gx, 0.006, cz), seam_mat)
		gx += 7.5
	# Subtle painted lane edge strips framing the chamber interior
	var inset_x := maxf((max_x - min_x) * 0.5 - 2.8, 2.0)
	for side: float in [-1.0, 1.0]:
		_arch_box(root, Vector3(0.13, 0.014, maxf(inner_d - 4.0, 2.0)), Vector3(cx + side * inset_x, 0.007, cz), line_mat)


func _wall_span_x(root: Node3D, x0: float, x1: float, z_c: float, h: float, wall_col: Color, stripe_col: Color, thickness: float = 0.8) -> void:
	var span := x1 - x0
	if span < 0.15:
		return
	_wall(root, Vector3((x0 + x1) * 0.5, h * 0.5, z_c), Vector3(span, h, thickness), wall_col, stripe_col)


func _wall_span_z(root: Node3D, z0: float, z1: float, x_c: float, h: float, wall_col: Color, stripe_col: Color, thickness: float = 0.8) -> void:
	var span := z1 - z0
	if span < 0.15:
		return
	_wall(root, Vector3(x_c, h * 0.5, (z0 + z1) * 0.5), Vector3(thickness, h, span), wall_col, stripe_col)


func _partition_wall_x(
	root: Node3D,
	x0: float,
	x1: float,
	z_c: float,
	door_x: float,
	door_w: float,
	wall_h: float,
	door_h: float,
	wall_col: Color,
	stripe_col: Color,
	thickness: float = 0.8
) -> void:
	var gap_l := door_x - door_w * 0.5
	var gap_r := door_x + door_w * 0.5
	if gap_l > x0 + 0.1:
		_wall_span_x(root, x0, gap_l, z_c, wall_h, wall_col, stripe_col, thickness)
	if x1 > gap_r + 0.1:
		_wall_span_x(root, gap_r, x1, z_c, wall_h, wall_col, stripe_col, thickness)
	var header_h := wall_h - door_h
	if header_h > 0.15:
		_static_box(root, Vector3(door_x, door_h + header_h * 0.5, z_c), Vector3(door_w + 0.2, header_h, thickness), wall_col, false)


func _partition_wall_z(
	root: Node3D,
	z0: float,
	z1: float,
	x_c: float,
	door_z: float,
	door_w: float,
	wall_h: float,
	door_h: float,
	wall_col: Color,
	stripe_col: Color,
	thickness: float = 0.8
) -> void:
	var gap_l := door_z - door_w * 0.5
	var gap_r := door_z + door_w * 0.5
	if gap_l > z0 + 0.1:
		_wall_span_z(root, z0, gap_l, x_c, wall_h, wall_col, stripe_col, thickness)
	if z1 > gap_r + 0.1:
		_wall_span_z(root, gap_r, z1, x_c, wall_h, wall_col, stripe_col, thickness)
	var header_h := wall_h - door_h
	if header_h > 0.15:
		_static_box(root, Vector3(x_c, door_h + header_h * 0.5, door_z), Vector3(thickness, header_h, door_w + 0.2), wall_col, false)


func _setup_env(
	root: Node3D,
	sky_top: Color,
	sky_horizon: Color,
	ground_bot: Color,
	ground_hor: Color,
	sky_energy: float,
	ambient_col: Color,
	ambient_energy: float,
	fog_density: float,
	fog_col: Color
) -> void:
	var env := WorldEnvironment.new()
	var world := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_bottom_color = ground_bot
	sky_mat.ground_horizon_color = ground_hor
	sky_mat.sky_energy_multiplier = sky_energy
	sky.sky_material = sky_mat
	world.background_mode = Environment.BG_SKY
	world.sky = sky
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = ambient_col
	world.ambient_light_energy = ambient_energy * 0.78
	world.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.tonemap_exposure = 1.1
	world.tonemap_white = 5.0
	world.adjustment_enabled = true
	world.adjustment_brightness = 1.0
	world.adjustment_contrast = 1.14
	world.adjustment_saturation = 1.12
	world.fog_enabled = true
	world.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	# Thinner haze so mid-distance forms keep their contrast.
	world.fog_density = fog_density * 0.68
	world.fog_light_color = fog_col
	world.glow_enabled = true
	world.glow_intensity = 0.38
	world.glow_strength = 0.64
	world.glow_bloom = 0.06
	world.glow_hdr_threshold = 1.1
	env.environment = world
	root.add_child(env)


func _add_key_and_fill_lights(
	root: Node3D,
	key_rot: Vector3,
	key_col: Color,
	key_energy: float,
	fill_rot: Vector3,
	fill_col: Color,
	fill_energy: float
) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = key_rot
	sun.light_color = key_col
	sun.light_energy = key_energy * 1.12
	sun.shadow_enabled = true
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.9
	sun.shadow_blur = 0.75
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	# Tighter cascades pack more shadow-map texels near the camera for crisp contact shadows.
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = true
	root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = fill_rot
	fill.light_color = fill_col
	fill.light_energy = fill_energy
	fill.shadow_enabled = false
	root.add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-16.0, key_rot.y + 158.0, 0.0)
	rim.light_color = key_col.lerp(fill_col, 0.45).lightened(0.18)
	rim.light_energy = 0.42
	rim.shadow_enabled = false
	root.add_child(rim)


func _pendant_light(root: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 0.88
	light.shadow_enabled = false
	root.add_child(light)

	var metal_mat := _TexGen.gunmetal(Color(0.20, 0.22, 0.25), 0.74, 0.48)
	var shade_mat := _TexGen.gunmetal(Color(0.13, 0.15, 0.18), 0.76, 0.44)

	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = 0.024
	rod_mesh.bottom_radius = 0.024
	rod_mesh.height = 1.6
	rod_mesh.radial_segments = 24
	rod_mesh.material = metal_mat
	var rod := MeshInstance3D.new()
	rod.mesh = rod_mesh
	rod.position = pos + Vector3(0.0, 0.95, 0.0)
	rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rod)

	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.10
	cap_mesh.bottom_radius = 0.18
	cap_mesh.height = 0.16
	cap_mesh.radial_segments = 24
	cap_mesh.material = metal_mat
	var cap := MeshInstance3D.new()
	cap.mesh = cap_mesh
	cap.position = pos + Vector3(0.0, 0.22, 0.0)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cap)

	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.18
	shade_mesh.bottom_radius = 0.42
	shade_mesh.height = 0.18
	shade_mesh.radial_segments = 24
	shade_mesh.material = shade_mat
	var shade := MeshInstance3D.new()
	shade.mesh = shade_mesh
	shade.position = pos + Vector3(0.0, 0.08, 0.0)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shade)

	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.22
	sphere.radial_segments = 32
	sphere.rings = 16
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = color.lightened(0.25)
	bmat.roughness = 0.72
	bmat.emission_enabled = true
	bmat.emission = color
	bmat.emission_energy_multiplier = 1.45
	sphere.material = bmat
	bulb.mesh = sphere
	bulb.position = pos - Vector3(0.0, 0.02, 0.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bulb)

	_ArenaProps.light_cone(root, pos - Vector3(0.0, 0.02, 0.0), color, 4.3, 0.34, 2.55, 0.095)


func _fill_omni(root: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 0.85
	light.shadow_enabled = false
	root.add_child(light)


func _build_floor_details(root: Node3D, seam_tint: Color, line_tint: Color) -> void:
	var seam_mat := _TexGen.gunmetal(seam_tint, 0.86, 0.18)
	var line_mat := _TexGen.concrete_wall(line_tint)
	for i in range(-16, 17, 8):
		var sx := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(38.0, 0.012, 0.07)
		bx.material = seam_mat
		sx.mesh = bx
		sx.position = Vector3(0, 0.006, float(i))
		root.add_child(sx)

		var sz := MeshInstance3D.new()
		var bz := BoxMesh.new()
		bz.size = Vector3(0.07, 0.012, 38.0)
		bz.material = seam_mat
		sz.mesh = bz
		sz.position = Vector3(float(i), 0.006, 0)
		root.add_child(sz)

	for side in [-1.0, 1.0]:
		var mark := MeshInstance3D.new()
		var mbox := BoxMesh.new()
		mbox.size = Vector3(0.14, 0.014, 28.0)
		mbox.material = line_mat
		mark.mesh = mbox
		mark.position = Vector3(side * 12.0, 0.007, 0.0)
		root.add_child(mark)


func _build_dockyard_architecture(root: Node3D) -> void:
	var steel_mat := _TexGen.gunmetal(Color(0.18, 0.20, 0.24), 0.76, 0.45)
	var truss_mat := _TexGen.gunmetal(Color(0.15, 0.17, 0.20), 0.76, 0.45)
	var brass_mat := _TexGen.gunmetal(Color(0.50, 0.41, 0.24), 0.74, 0.50)
	var pillar_mat := _TexGen.concrete_wall(Color(0.24, 0.26, 0.30))

	for offset in [-15.0, -7.5, 0.0, 7.5, 15.0]:
		for s in [-1.0, 1.0]:
			_arch_box(root, Vector3(0.65, 6.0, 0.65), Vector3(offset, 3.0, s * 18.85), pillar_mat)
			_arch_box(root, Vector3(0.65, 6.0, 0.65), Vector3(s * 18.85, 3.0, offset), pillar_mat)

	for s in [-1.0, 1.0]:
		_arch_box(root, Vector3(38.5, 0.18, 1.4), Vector3(0, 3.85, s * 18.3), steel_mat)
		_arch_box(root, Vector3(38.5, 0.07, 0.07), Vector3(0, 4.45, s * 17.65), brass_mat)
		_arch_box(root, Vector3(1.4, 0.18, 38.5), Vector3(s * 18.3, 3.85, 0), steel_mat)
		_arch_box(root, Vector3(0.07, 0.07, 38.5), Vector3(s * 17.65, 4.45, 0), brass_mat)
		for px in range(-15, 16, 5):
			_arch_box(root, Vector3(0.06, 0.62, 0.06), Vector3(float(px), 4.16, s * 17.65), steel_mat)
			_arch_box(root, Vector3(0.06, 0.62, 0.06), Vector3(s * 17.65, 4.16, float(px)), steel_mat)

	for z_pos in [-12.0, -4.0, 4.0, 12.0]:
		_arch_box(root, Vector3(39.0, 0.36, 0.34), Vector3(0, 5.65, z_pos), steel_mat)
	for x_pos in [-12.0, 0.0, 12.0]:
		_arch_box(root, Vector3(0.32, 0.32, 39.0), Vector3(x_pos, 5.95, 0), truss_mat)

	for offset in [-11.25, -3.75, 3.75, 11.25]:
		_ArenaProps.clerestory_window(root, Vector3(offset, 5.15, -18.96), 5.6, 1.25, Vector3(0, 0, 1), 5, 2)
		_ArenaProps.clerestory_window(root, Vector3(offset, 5.15, 18.96), 5.6, 1.25, Vector3(0, 0, -1), 5, 2)
		_ArenaProps.clerestory_window(root, Vector3(-18.96, 5.15, offset), 5.6, 1.25, Vector3(1, 0, 0), 5, 2)
		_ArenaProps.clerestory_window(root, Vector3(18.96, 5.15, offset), 5.6, 1.25, Vector3(-1, 0, 0), 5, 2)

	_ArenaProps.vent_duct(root, Vector3(0.0, 3.30, -18.72), 34.0, false)
	_ArenaProps.vent_duct(root, Vector3(-18.72, 3.30, 0.0), 34.0, true)
	_ArenaProps.vent_duct(root, Vector3(18.72, 3.30, 0.0), 34.0, true)
	_ArenaProps.wall_conduit_run(root, Vector3(-17.5, 2.65, -18.88), Vector3(17.5, 2.65, -18.88), 2)
	_ArenaProps.wall_conduit_run(root, Vector3(-17.5, 2.65, 18.88), Vector3(17.5, 2.65, 18.88), 2)
	_ArenaProps.wall_conduit_run(root, Vector3(-18.88, 2.65, -17.5), Vector3(-18.88, 2.65, 17.5), 2)
	_ArenaProps.wall_conduit_run(root, Vector3(18.88, 2.65, -17.5), Vector3(18.88, 2.65, 17.5), 2)

	for entry in [
		[Vector3(-7.5, 1.65, -18.52), Vector3(0, 0, 1)],
		[Vector3(7.5, 1.65, -18.52), Vector3(0, 0, 1)],
		[Vector3(7.5, 1.65, 18.52), Vector3(0, 0, -1)],
		[Vector3(-18.52, 1.65, -7.5), Vector3(1, 0, 0)],
		[Vector3(18.52, 1.65, 7.5), Vector3(-1, 0, 0)],
	]:
		var bp: Vector3 = entry[0]
		var bn: Vector3 = entry[1]
		_ArenaProps.junction_box(root, bp, bn)
		_ArenaProps.wall_conduit_run(root, bp + Vector3(0.0, 0.42, 0.0) + bn * 0.08, Vector3(bp.x, 3.65, bp.z) + bn * 0.08, 1)

	for s in [-1.0, 1.0]:
		_arch_box(root, Vector3(5.4, 3.6, 0.35), Vector3(0, 1.8, s * 18.9), truss_mat)
		_arch_box(root, Vector3(5.8, 0.26, 0.48), Vector3(0, 3.65, s * 18.85), brass_mat)


func _build_particles(
	root: Node3D,
	c1: Color,
	c2: Color,
	dir: Vector3,
	count: int,
	center: Vector3 = Vector3(0.0, 2.2, 0.0),
	extents: Vector3 = Vector3(16.5, 2.0, 16.5)
) -> void:
	var particles := CPUParticles3D.new()
	particles.name = "AtmosphericMotes"
	particles.position = center
	particles.amount = count
	particles.lifetime = 8.0
	particles.preprocess = 3.5
	particles.explosiveness = 0.0
	particles.randomness = 0.65
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = extents
	particles.direction = dir
	particles.spread = 150.0
	particles.gravity = Vector3(0.02, dir.y * 0.08, 0.02)
	particles.initial_velocity_min = 0.05
	particles.initial_velocity_max = 0.20
	particles.damping_min = 0.02
	particles.damping_max = 0.06
	particles.scale_amount_min = 0.75
	particles.scale_amount_max = 1.60

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	grad.colors = PackedColorArray([
		Color(c1.r, c1.g, c1.b, 0.0),
		c1,
		c2,
		Color(c2.r, c2.g, c2.b, 0.0),
	])
	particles.color_ramp = grad

	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _make_soft_mote_texture()
	quad.material = mat
	particles.mesh = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(particles)


func _make_soft_mote_texture() -> ImageTexture:
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size - 1) * 0.5
	for y in size:
		for x in size:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _arch_box(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)
	return mi


func _wall(root: Node3D, pos: Vector3, size: Vector3, wall_col: Color, stripe_col: Color) -> void:
	_static_box(root, pos, size, wall_col, false)
	var stripe_pos := pos + Vector3(0, -size.y * 0.5 + 0.21, 0)
	var stripe_size := Vector3(size.x, 0.42, size.z)
	if size.x < size.z:
		stripe_size = Vector3(size.x + 0.06, 0.42, size.z)
	else:
		stripe_size = Vector3(size.x, 0.42, size.z + 0.06)
	var stripe := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = stripe_size
	mesh.material = _TexGen.gunmetal(stripe_col, 0.84, 0.25)
	stripe.mesh = mesh
	stripe.position = stripe_pos
	root.add_child(stripe)


func _static_box(root: Node3D, pos: Vector3, size: Vector3, color: Color, floor_mesh: bool) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)
	if floor_mesh:
		var mesh_node := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(size.x, size.z)
		plane.material = _TexGen.concrete_floor(color)
		mesh_node.mesh = plane
		mesh_node.position = Vector3(pos.x, 0.0, pos.z)
		root.add_child(mesh_node)
	else:
		var mesh_node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		if size.y > 2.5 and (size.x > 10.0 or size.z > 10.0):
			mesh.material = _TexGen.concrete_wall(color)
		else:
			mesh.material = _TexGen.wood_crate(color)
		mesh_node.mesh = mesh
		mesh_node.position = pos
		root.add_child(mesh_node)
