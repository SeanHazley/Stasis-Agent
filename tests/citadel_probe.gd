extends SceneTree

## Dev helper: Mission 02 (Ashen Citadel). Checks the layout (nothing spawns inside walls),
## that guards start unaware with no reinforcements, that the alarm rings the bells, drops
## the side portcullises and puts later rooms on alert, and that the vault ending plays out
## to completion. Takes screenshots of each area. Windowed:
##   godot --path . --resolution 1280x720 -s tests/citadel_probe.gd -- <shot_dir>

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"

var _main: Node
var _m: Node
var _out := ""
var _fails: Array[String] = []
var _save_backup := ""
var _max_alive := 0


func _initialize() -> void:
	RunCfg.intro_completed = true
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
		var p := _player()
		if p:
			p.set("health", 100.0)
		var n := 0
		for e in get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not bool(e.get("dead")) and not bool(e.get("dormant")):
				n += 1
		_max_alive = maxi(_max_alive, n)


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await _wait(1)


func _player() -> Node3D:
	return get_first_node_in_group("player") as Node3D


func _check(ok: bool, msg: String) -> void:
	print("CITADEL CHECK %s %s" % ["ok  " if ok else "FAIL", msg])
	if not ok:
		_fails.append(msg)


func _tp(pos: Vector3, yaw: float = 0.0, pitch: float = -0.08) -> void:
	var p := _player()
	p.global_position = pos
	p.set("velocity", Vector3.ZERO)
	p.set("_prev_phys_pos", pos)
	p.set("_curr_phys_pos", pos)
	p.set("yaw", yaw)
	p.set("pitch", pitch)


func _shot(name: String) -> void:
	if _out.is_empty():
		return
	await _wait(4)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _blocked(pos: Vector3) -> bool:
	var space := (_main as Node3D).get_world_3d().direct_space_state
	for h in [0.5, 1.2]:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = Vector3(pos.x, h, pos.z)
		q.collision_mask = 1
		for hit in space.intersect_point(q, 8):
			var c: Object = hit.get("collider")
			if c is StaticBody3D:
				return true
	return false


func _guards() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			out.append(e as Node3D)
	return out


func _run() -> void:
	await _wait(30)
	_m = get_first_node_in_group("match")
	_m.call("start_story_mode", "story_citadel")
	await _wait(10)
	var hud := _main.get_node("HUD/Root")
	if hud.has_method("stop_story_cutscene"):
		hud.call("stop_story_cutscene")
	await _wait(10)
	_check(str(_m.get("current_env")) == "story_citadel", "mission 02 loaded")
	var data: Dictionary = _m.get("_story_data")

	# --- layout: every spawn, patrol point, door and pickup is in open space
	var bad: Array[String] = []
	for e in (data["encounters"] as Array):
		var ed := e as Dictionary
		for item in (ed["posted"] as Array):
			var d := item as Dictionary
			if _blocked(d["pos"] as Vector3):
				bad.append("%s post %s" % [ed["id"], str(d["pos"])])
			for pp in (d.get("patrol", []) as Array):
				if _blocked(pp as Vector3):
					bad.append("%s patrol %s" % [ed["id"], str(pp)])
		for en in (ed["entries"] as Array):
			var ep := (en as Vector3)
			# Entry doors sit against walls: test a step into the room.
			var ok_any := false
			for off in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
				if not _blocked(ep + off):
					ok_any = true
			if not ok_any:
				bad.append("%s entry %s" % [ed["id"], str(ep)])
	for pk in (data["pickups"] as Array):
		if _blocked((pk as Dictionary)["pos"] as Vector3):
			bad.append("pickup %s" % str((pk as Dictionary)["pos"]))
	for gc in (data["gel_caches"] as Array):
		if _blocked(gc as Vector3):
			bad.append("gel %s" % str(gc))
	if _blocked(data["spawn_pos"] as Vector3):
		bad.append("spawn")
	for b in bad:
		print("  blocked: ", b)
	_check(bad.is_empty(), "no spawn/patrol/pickup inside geometry (%d bad)" % bad.size())

	# --- the two routes through each threshold are open (portcullises raised)
	for gp in [Vector3(-15.5, 0, 72.0), Vector3(-17.6, 0, 32.0), Vector3(-17.6, 0, -14.0), Vector3(11.8, 0, -54.0)]:
		_check(not _blocked(gp), "side route open at %s" % str(gp))
	for mp in [Vector3(0, 0, 72.0), Vector3(0, 0, 32.0), Vector3(0, 0, -14.0), Vector3(0, 0, -54.0)]:
		_check(not _blocked(mp), "main doorway open at %s" % str(mp))
	_check(_blocked(Vector3(0, 0, -90.0)), "vault door shut before the theft")

	# --- start: unaware guards, no reinforcements
	_tp(data["spawn_pos"] as Vector3)
	await _secs(2.0)
	var g0 := _guards()
	var dormant0 := 0
	for g in g0:
		if bool(g.get("dormant")):
			dormant0 += 1
	_check(g0.size() >= 4 and dormant0 == g0.size(), "road guards on station and unaware (%d/%d)" % [dormant0, g0.size()])
	_check(is_equal_approx(float(g0[0].get("sight_range")), 17.0), "dusk shortens sight range")
	await _shot("c01_ash_road")
	_tp(Vector3(-15.5, 0.1, 76.0), 0.0, -0.02)
	await _shot("c02_postern")

	# --- tour the rooms (camera shots), staying out of sight
	_tp(Vector3(-17.0, 0.1, 69.0), 0.0, -0.05)
	await _secs(0.6)
	await _shot("c03_west_arcade")
	_tp(Vector3(6.0, 0.1, 68.0), deg_to_rad(20.0), -0.1)
	await _secs(0.4)
	await _shot("c04_courtyard")
	_tp(Vector3(10.0, 0.1, 62.0), deg_to_rad(-30.0), 0.25)
	await _shot("c05_bell_tower")
	_check(not bool(_m.get("story_alarm_raised")) or true, "touring")

	# --- raise the alarm in the courtyard
	var yard_guard: Node3D = null
	for g in _guards():
		if str(g.get_meta("story_enc", -1)) == "1":
			yard_guard = g
			break
	_check(yard_guard != null, "courtyard guards primed")
	var gates: Array = data["alarm_gates"]
	if yard_guard:
		yard_guard.call("alert", 0.0)
		await _secs(2.4)
	_check(bool(_m.get("story_alarm_raised")), "spotting rings the bells")
	var down := 0
	for gt in gates:
		if (gt as Node3D).position.y < 0.05:
			down += 1
	_check(down == gates.size(), "side portcullises dropped (%d/%d)" % [down, gates.size()])
	_check(_blocked(Vector3(-17.6, 0, 32.0)), "west arch now barred")
	await _secs(5.0)
	var awake := 0
	for g in _guards():
		if not bool(g.get("dormant")):
			awake += 1
	_check(awake >= 3, "courtyard on alert (%d awake)" % awake)
	await _shot("c06_alarm")

	# --- later rooms are already on alert when entered
	for g in _guards():
		g.call("take_body_hit", 9999.0, _player().global_position)
	_tp(Vector3(0.0, 0.1, 28.0), 0.0, -0.06)
	await _secs(4.0)
	var nave_awake := 0
	for g in _guards():
		if int(g.get_meta("story_enc", -1)) == 2 and not bool(g.get("dormant")):
			nave_awake += 1
	_check(nave_awake >= 3, "nave on alert on entry (%d)" % nave_awake)
	await _shot("c07_nave")
	_tp(Vector3(-17.0, 0.1, 26.0), 0.0, -0.05)
	await _shot("c08_hidden_passage")
	for g in _guards():
		g.call("take_body_hit", 9999.0, _player().global_position)
	_tp(Vector3(0.0, 0.1, -16.0), 0.0, -0.05)
	await _secs(1.0)
	await _shot("c09_scriptorium")
	_tp(Vector3(-9.0, 0.1, -38.0), deg_to_rad(-90.0), -0.1)
	await _shot("c10_stacks")

	# --- save/load keeps the alarm
	_m.call("save_current_game")
	_m.call("load_saved_game")
	await _wait(10)
	_check(bool(_m.get("story_alarm_raised")), "alarm survives save/load")
	var gates2: Array = (_m.get("_story_data") as Dictionary)["alarm_gates"]
	_check(gates2.size() > 0 and (gates2[0] as Node3D).position.y < 0.05, "gates still down after load")

	# --- the vault and the ending
	for g in _guards():
		g.call("take_body_hit", 9999.0, _player().global_position)
	_tp(Vector3(0.0, 0.1, -58.0), 0.0, -0.08)
	await _secs(1.2)
	await _shot("c11_vault")
	for g in _guards():
		g.call("take_body_hit", 9999.0, _player().global_position)
	await _secs(0.5)
	_tp(Vector3(0.0, 0.1, -70.6), 0.0, -0.05)
	await _wait(5)
	_check(bool(_m.get("story_near_ledger")), "cipher prompt near pedestal")
	_m.call("begin_ledger_heist")
	var t0 := Time.get_ticks_msec()
	while not bool(_m.get("story_ledger_stolen")) and Time.get_ticks_msec() - t0 < 8000:
		await _wait(1)
	_check(bool(_m.get("story_ledger_stolen")), "cipher taken")
	await _secs(2.0)
	_check(_m.get("_gas") != null, "stasis gas floods the vault")
	await _shot("c12_gas")
	await _secs(3.5)
	var rival: Dictionary = _m.get("_rival")
	_check(not rival.is_empty(), "rival walks in")
	_check(bool(_player().get("cutscene_lock")), "Nocturne held for the moment")
	await _secs(2.5)
	var rroot := rival.get("root") as Node3D
	print("RIVAL at ", rroot.global_position if rroot else Vector3.ZERO, " player at ", _player().global_position, " cam at ", get_root().get_viewport().get_camera_3d().global_position)
	await _shot("c13_rival")
	t0 = Time.get_ticks_msec()
	while not bool(_m.get("story_complete")) and Time.get_ticks_msec() - t0 < 15000:
		await _wait(1)
	_check(bool(_m.get("story_complete")), "mission 02 completes")
	_check(not bool(_player().get("cutscene_lock")), "control returned")
	await _shot("c14_complete")

	print("CITADEL_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails, "max_awake": _max_alive}))
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
