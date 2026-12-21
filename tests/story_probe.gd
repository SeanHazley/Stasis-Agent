extends SceneTree

## Dev helper: plays Mission 01 end to end: the alley start, the freight lift up the tower,
## then checks posted guards stay unaware, the alarm
## ripples, reinforcements trickle in through doors (not all at once), they route toward
## the player, ammo drops work, save/load mid-mission works, then exfil and completion.
## Run windowed:  godot --path . --resolution 1280x720 -s tests/story_probe.gd -- <shot_dir>

const RunCfg = preload("res://scripts/run_config.gd")
const _AmmoPickup = preload("res://scripts/ammo_pickup.gd")

var _main: Node
var _m: Node
var _out := ""
var _fails: Array[String] = []
var _max_alive := 0
var _save_backup := ""
const SAVE := "user://stasis_agent_save.json"


func _initialize() -> void:
	RunCfg.intro_completed = true
	# Keep stray keystrokes from whatever else is being typed out of the test window.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	if FileAccess.file_exists(SAVE):
		_save_backup = FileAccess.get_file_as_string(SAVE)
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
		_god()


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
		_god()


func _god() -> void:
	var p := _player()
	if p:
		p.set("health", 100.0)
	var n := _alive().size()
	_max_alive = maxi(_max_alive, n)


func _player() -> Node3D:
	return get_first_node_in_group("player") as Node3D


func _alive() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			out.append(e as Node3D)
	return out


func _dormant_count() -> int:
	var n := 0
	for e in _alive():
		if bool(e.get("dormant")):
			n += 1
	return n


func _check(ok: bool, msg: String) -> void:
	print("STORY CHECK %s %s" % ["ok  " if ok else "FAIL", msg])
	if not ok:
		_fails.append(msg)


func _tp(pos: Vector3, yaw: float = 0.0) -> void:
	var p := _player()
	p.global_position = pos
	p.set("velocity", Vector3.ZERO)
	p.set("_prev_phys_pos", pos)
	p.set("_curr_phys_pos", pos)
	p.set("yaw", yaw)
	p.set("pitch", -0.05)


func _shot(name: String) -> void:
	if _out.is_empty():
		return
	await _wait(3)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _kill_all(below_enc: int = 999) -> void:
	var p := _player()
	for e in _alive():
		if int(e.get_meta("story_enc", -1)) < below_enc:
			e.call("take_body_hit", 9999.0, p.global_position)


var _near_hits := 0


## Simulated firefight: each second, count new arrivals; every other second, drop the
## nearest awake hostile. Returns arrivals per second.
func _fight(seconds: int) -> Array[int]:
	var p := _player()
	var seen := {}
	_near_hits = 0
	for e in _alive():
		seen[e.get_instance_id()] = true
	var out: Array[int] = []
	for i in seconds:
		await _secs(1.0)
		var n := 0
		for e in _alive():
			if not seen.has(e.get_instance_id()):
				seen[e.get_instance_id()] = true
				n += 1
			if not bool(e.get("dormant")) and e.global_position.distance_to(p.global_position) < 26.0:
				_near_hits += 1
		out.append(n)
		if i % 2 == 1:
			var near: Node3D = null
			for e in _alive():
				if not bool(e.get("dormant")) and (near == null or e.global_position.distance_to(p.global_position) < near.global_position.distance_to(p.global_position)):
					near = e
			if near:
				near.call("take_body_hit", 9999.0, p.global_position)
	return out


func _state() -> void:
	var d: Variant = _m.get("_director")
	if d:
		print("STORY director ", d.call("debug_state"))


func _run() -> void:
	await _wait(20)
	_m = get_first_node_in_group("match")
	_m.call("start_story_mode", "story_penthouse")
	await _wait(5)
	var hud_root := _main.get_node_or_null("Match/HUD/Root")
	if hud_root == null:
		hud_root = _m.get_node_or_null("HUD/Root")
	if hud_root and hud_root.has_method("stop_story_cutscene"):
		hud_root.call("stop_story_cutscene")
	_m.call("end_story_cutscene", true)
	await _wait(10)

	# 1) Opening: a back alley at street level, the yard guards on station, nobody aware.
	var p := _player()
	var data: Dictionary = _m.get("_story_data")
	var sy := float(data.get("street_y", -85.0))
	_check(p.global_position.y < sy + 1.0 and p.global_position.z > 200.0, "player starts in the back alley at street level (%s)" % str(p.global_position.snapped(Vector3.ONE * 0.1)))
	var start_alive := _alive().size()
	_check(start_alive == 8, "only the eight street-level guards exist at start (%d)" % start_alive)
	_check(_dormant_count() == start_alive, "all starting guards are unaware")
	await _shot("s00_alley_start")
	await _secs(3.0)
	_check(_dormant_count() == _alive().size(), "guards stay unaware while Nocturne waits in the alley")
	_check(_alive().size() == start_alive, "street-level guards survive standing far below the gala floors")
	var obj := str((_m.call("get_story_status") as Dictionary).get("objective", ""))
	_check(obj.contains("alley"), "objective points down the alley (%s)" % obj)

	# 1b) The freight lift: clear the yard, step into the car, ride up the tower to the sky dock.
	_kill_all()
	await _wait(3)
	var lift := data.get("lift") as Node3D
	_check(lift != null, "Mission 01 has a freight lift")
	_tp(Vector3(lift.global_position.x, sy, lift.global_position.z + 0.3), PI)
	await _secs(1.6)
	_check(bool(lift.call("is_riding")), "stepping into the lift starts the ride")
	_check(bool(p.get("ride_lock")), "Nocturne is held on the car while it rides")
	Input.action_press("move_forward")
	await _secs(4.5)
	Input.action_release("move_forward")
	await _shot("s00b_lift_ride")
	var car_y := (lift.call("car_origin") as Vector3).y
	_check(absf(p.global_position.y - car_y) < 0.12, "stands on the car floor mid-ride (player %.2f, car %.2f)" % [p.global_position.y, car_y])
	_check(car_y > sy + 8.0 and car_y < -8.0, "the car is climbing the tower (y %.1f)" % car_y)
	var foot := Vector2(p.global_position.x - lift.global_position.x, p.global_position.z - lift.global_position.z)
	_check(foot.length() < 1.2, "walking does nothing while riding (%.2f m off centre)" % foot.length())
	var t_ride := Time.get_ticks_msec()
	while bool(lift.call("is_riding")) and Time.get_ticks_msec() - t_ride < 16000:
		await _wait(5)
	_check(not bool(lift.call("is_riding")), "the lift arrives at the top")
	_check(absf(p.global_position.y) < 0.3, "arrives level with the sky dock (y %.2f)" % p.global_position.y)
	_check(not bool(p.get("ride_lock")), "Nocturne is free to move on arrival")
	var dock := 0
	var dock_dormant := 0
	for e in _alive():
		if int(e.get_meta("story_enc", -1)) >= 1:
			dock += 1
			if bool(e.get("dormant")):
				dock_dormant += 1
	_check(dock >= 5 and dock <= 8, "garden + terrace guards are on station once the lift is boarded (%d)" % dock)
	_check(dock_dormant == dock, "dock guards are unaware of the arrival")
	await _shot("s00c_lift_top")
	# Step off north across the threshold onto the dock.
	_tp(p.global_position, 0.0)
	Input.action_press("move_forward")
	await _secs(1.6)
	Input.action_release("move_forward")
	_check(p.global_position.z < 136.0 and p.global_position.y > -0.3, "walks off the lift onto the sky dock (z %.1f)" % p.global_position.z)
	await _shot("s01_landing_dock")
	_kill_all(1)
	await _wait(3)
	_tp(Vector3(0.0, 0.1, 108.0))
	await _shot("s02_sky_garden")

	# 2) Step into view: the alarm ripples, then reinforcements trickle in.
	_tp(Vector3(-2.0, 0.1, 90.0))
	var t0 := Time.get_ticks_msec()
	var woke_at := -1.0
	while Time.get_ticks_msec() - t0 < 6000:
		await _wait(1)
		if _dormant_count() < _alive().size() and woke_at < 0.0:
			woke_at = float(Time.get_ticks_msec() - t0) / 1000.0
	_check(woke_at >= 0.0, "a guard notices Nocturne in plain view (after %.2fs)" % woke_at)
	_check(woke_at > 0.15, "noticing takes a beat, not instant")
	var before := _alive().size()
	await _shot("s03_garden_alarm")
	var arrivals: Array[int] = await _fight(16)
	print("STORY garden arrivals per second after alarm: ", arrivals)
	var total := 0
	for a in arrivals:
		total += a
	_check(total > 0, "reinforcements arrive after the alarm (%d)" % total)
	_check(arrivals.max() <= 2, "reinforcements trickle in, never a burst (max %d/s)" % arrivals.max())

	# 3) Ammo drops.
	_kill_all()
	await _wait(4)
	var ammo_n := get_nodes_in_group("ammo_pickup").size()
	_check(ammo_n > 0, "dead guards drop ammo (%d boxes)" % ammo_n)
	_check(get_nodes_in_group("gel_pickup").is_empty(), "dead guards drop no gels")
	var ammo_res: Dictionary = p.get("ammo_reserve")
	ammo_res["pistol"] = 0
	p.set("ammo_reserve", ammo_res)
	_check(bool(p.call("needs_ammo")), "player with an empty pistol reserve needs ammo")
	_AmmoPickup.spawn(_m, p.global_position + Vector3(0.6, 0.0, 0.0), 1.0)
	await _wait(10)
	var res_after := int(p.call("get_ammo_reserve", "pistol"))
	_check(res_after == 15, "ammo box gives a full pistol magazine (%d)" % res_after)
	_check(int(p.call("get_reserve_max", "pistol")) > 0, "pistol reserve is finite")

	# 4) Walk the mission. Rooms are staffed ahead; each fight escalates over time.
	var route := [
		["terrace", Vector3(0.0, 0.1, 62.0)],
		["ballroom", Vector3(0.0, 0.1, 36.0)],
		["gallery", Vector3(0.0, 4.6, -21.0)],
		["conservatory", Vector3(0.0, 9.1, -76.0)],
		["study", Vector3(0.0, 14.05, -131.0)],
	]
	for leg in route:
		var room := str(leg[0])
		var ri := int(_m.get("_director").call("index_of", room))
		_kill_all(ri)
		await _wait(3)
		_tp(leg[1] as Vector3)
		await _secs(1.0)
		var posted := _alive().size()
		await _shot("s_%s_enter" % room)
		# Force the room's alarm so the escalation gets exercised.
		var any := _alive()
		if not any.is_empty():
			any[0].call("alert", 0.0)
		var peak := posted
		var near_hits := 0
		var arr: Array[int] = await _fight(16)
		var spawned := 0
		for a in arr:
			spawned += a
		peak = maxi(peak, _max_alive)
		near_hits = _near_hits
		_check(arr.max() <= 2, "%s reinforcements trickle in (max %d/s)" % [room, arr.max()])
		print("STORY room %s posted=%d peak=%d" % [room, posted, peak])
		_state()
		_check(posted >= 1, "%s has guards on station when entered (%d)" % [room, posted])
		_check(spawned > 0, "%s gets reinforcements during the fight (%d arrived)" % [room, spawned])
		await _shot("s_%s_fight" % room)

	# 4b) Verticality: Nocturne really climbs the grand staircase and a mezzanine stair.
	_kill_all()
	await _wait(3)
	_tp(Vector3(0.0, 0.1, -1.0), 0.0)
	await _wait(5)
	Input.action_press("move_forward")
	await _secs(4.5)
	Input.action_release("move_forward")
	await _wait(5)
	var sp := _player().global_position
	_check(sp.y > 4.0 and sp.z < -16.0, "grand staircase climbs to the gallery floor (at %s)" % str(sp.snapped(Vector3.ONE * 0.1)))
	await _shot("s_grand_staircase")
	_tp(Vector3(12.9, 9.1, -111.0), PI)
	await _wait(5)
	Input.action_press("move_forward")
	await _secs(3.6)
	Input.action_release("move_forward")
	await _wait(5)
	sp = _player().global_position
	_check(sp.y > 13.5, "mezzanine stair reaches the conservatory balcony (at %s)" % str(sp.snapped(Vector3.ONE * 0.1)))
	await _shot("s_mezzanine")

	# 5) Reinforcement routing across rooms: a hostile spawned in the gallery comes down
	# the grand staircase into the ballroom instead of grinding on a wall.
	_kill_all()
	await _wait(3)
	_tp(Vector3(0.0, 0.1, 20.0))
	await _wait(5)
	var runner: Node = _m.call("spawn_story_unit", "rifleman", Vector3(-6.0, 4.6, -30.0), 2, 2, false, Vector3(0.0, 0.1, 20.0), [])
	var d0 := (runner as Node3D).global_position.distance_to(p.global_position)
	for i in 22:
		await _secs(1.0)
		if is_instance_valid(runner):
			print("STORY runner at ", (runner as Node3D).global_position.snapped(Vector3.ONE * 0.1))
	var d1 := (runner as Node3D).global_position.distance_to(p.global_position) if is_instance_valid(runner) and not bool(runner.get("dead")) else 0.0
	_check((runner as Node3D).global_position.z > -4.0 if is_instance_valid(runner) else true, "gallery runner came through the arch into the ballroom (z=%.1f)" % ((runner as Node3D).global_position.z if is_instance_valid(runner) else 0.0))
	print("STORY runner distance %.1f -> %.1f" % [d0, d1])

	# 6) Save and load mid-mission.
	_kill_all()
	await _wait(3)
	_tp(Vector3(0.0, 9.1, -84.0))
	await _wait(5)
	_check(bool(_m.call("save_current_game")), "mid-mission save")
	_check(bool(_m.call("load_saved_game")), "mid-mission load")
	await _wait(10)
	p = _player()
	_check(p.global_position.z < -74.0 and p.global_position.y > 8.0, "load restores Nocturne in the conservatory (z=%.1f)" % p.global_position.z)
	var ballroom_ghosts := 0
	for e in _alive():
		if e.global_position.z > -4.0:
			ballroom_ghosts += 1
	_check(ballroom_ghosts == 0, "rooms behind the player aren't re-staffed on load (%d)" % ballroom_ghosts)

	# 7) Steal the ledger and exfil.
	_kill_all()
	await _wait(3)
	var ledger: Vector3 = _m.get("_story_data")["ledger_pos"]
	_tp(ledger + Vector3(0.0, 0.1, 2.5))
	await _wait(5)
	await _shot("s_study_ledger")
	_m.call("_complete_ledger_heist")
	await _secs(6.0)
	_check(_alive().size() >= 3, "exfil squad responds to the alarm (%d)" % _alive().size())
	_tp(Vector3(0.0, 14.05, -162.0))
	await _secs(2.0)
	await _shot("s_skybridge_exfil")
	var goal: Vector3 = _m.get("_story_data")["goal_pos"]
	_tp(goal)
	await _wait(10)
	_check(bool(_m.get("story_complete")), "reaching the helipad completes the mission")

	# 8) Two gun slots: pistol + one; a third gun swaps out the one in hand.
	p = _player()
	_check((p.get("owned_weapons") as Array).size() <= 2, "never more than two guns carried")
	p.call("configure_story_mission1", p.global_position)
	_check(p.get("owned_weapons") == ["pistol"], "mission starts with just the pistol")
	p.call("collect_story_weapon", "smg")
	_check((p.get("owned_weapons") as Array).size() == 2, "second gun fills the free slot")
	_check(bool(p.call("gun_slots_full_for", "magnum")), "slots are full with pistol + SMG")
	var picks_before := get_nodes_in_group("story_pickup").size()
	p.call("collect_story_weapon", "magnum")
	var ow: Array = p.get("owned_weapons")
	_check(ow.size() == 2 and ow.has("magnum") and ow.has("pistol") and not ow.has("smg"), "magnum swapped out the SMG in hand (%s)" % str(ow))
	_check(get_nodes_in_group("story_pickup").size() == picks_before + 1, "swapped gun is dropped on the floor")

	_check(_max_alive <= 12, "never a flood of hostiles at once (max %d)" % _max_alive)
	if _save_backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	else:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	print("STORY_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails, "max_alive": _max_alive}))
	quit()
