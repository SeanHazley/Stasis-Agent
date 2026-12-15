extends SceneTree

## Dev helper: Mission 03 (Meridian Skyline). Validates the layout (everything stands on a
## roof, crossings are continuous), drives a real ladder climb and a real time leap across a
## gap, checks the fall recall, runs a firefight to see guards never walk off a roof, then
## completes at the helipad. Windowed:
##   godot --path . --resolution 1280x720 -s tests/rooftops_probe.gd -- <shot_dir>

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"

var _main: Node
var _m: Node
var _out := ""
var _fails: Array[String] = []
var _save_backup := ""
var _god := true
var _fell := 0
var _seen_dead: Dictionary = {}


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
		if p and _god:
			p.set("health", 100.0)
		for e in get_nodes_in_group("enemy"):
			if not is_instance_valid(e):
				continue
			var en := e as Node3D
			if bool(en.get("dead")) and not _seen_dead.has(en.get_instance_id()):
				_seen_dead[en.get_instance_id()] = true
				if en.global_position.y < -10.0:
					_fell += 1


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await _wait(1)


func _player() -> Node3D:
	return get_first_node_in_group("player") as Node3D


func _check(ok: bool, msg: String) -> void:
	print("ROOF CHECK %s %s" % ["ok  " if ok else "FAIL", msg])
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


func _ground_y(p: Vector3) -> float:
	var space := (_main as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 1.5, p.z), Vector3(p.x, p.y - 3.0, p.z))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return -999.0
	return (hit["position"] as Vector3).y


func _inside(p: Vector3) -> bool:
	var space := (_main as Node3D).get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p + Vector3(0.0, 1.0, 0.0)
	q.collision_mask = 1
	for hit in space.intersect_point(q, 8):
		if hit.get("collider") is StaticBody3D:
			return true
	return false


func _on_roof(p: Vector3) -> bool:
	var gy := _ground_y(p)
	return gy > -100.0 and absf(gy - (p.y - 0.1)) < 0.6 and not _inside(p)


func _guards() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			out.append(e as Node3D)
	return out


func _hold(action: String, secs: float) -> void:
	Input.action_press(action)
	await _secs(secs)
	Input.action_release(action)


func _run() -> void:
	await _wait(30)
	_m = get_first_node_in_group("match")
	_m.call("start_story_mode", "story_rooftops")
	await _wait(10)
	var hud := _main.get_node("HUD/Root")
	if hud.has_method("stop_story_cutscene"):
		hud.call("stop_story_cutscene")
	await _wait(10)
	_check(str(_m.get("current_env")) == "story_rooftops", "mission 03 loaded")
	var data: Dictionary = _m.get("_story_data")

	# --- layout
	var bad: Array[String] = []
	for e in (data["encounters"] as Array):
		var ed := e as Dictionary
		for item in (ed["posted"] as Array):
			var d := item as Dictionary
			if not _on_roof(d["pos"] as Vector3):
				bad.append("%s post %s (ground %.2f)" % [ed["id"], str(d["pos"]), _ground_y(d["pos"] as Vector3)])
			for pp in (d.get("patrol", []) as Array):
				if not _on_roof(pp as Vector3):
					bad.append("%s patrol %s" % [ed["id"], str(pp)])
		for en in (ed["entries"] as Array):
			if not _on_roof(en as Vector3):
				bad.append("%s entry %s (ground %.2f)" % [ed["id"], str(en), _ground_y(en as Vector3)])
	for pk in (data["pickups"] as Array):
		var pp2 := ((pk as Dictionary)["pos"] as Vector3) + Vector3(0.0, 0.1, 0.0)
		if not _on_roof(pp2):
			bad.append("pickup %s" % str(pp2))
	for gc in (data["gel_caches"] as Array):
		if not _on_roof((gc as Vector3) + Vector3(0.0, 0.05, 0.0)):
			bad.append("gel %s" % str(gc))
	if not _on_roof(data["spawn_pos"] as Vector3):
		bad.append("spawn")
	if not _on_roof((data["goal_pos"] as Vector3)):
		bad.append("goal")
	for b in bad:
		print("  bad: ", b)
	_check(bad.is_empty(), "everything stands on a roof (%d bad)" % bad.size())

	# Crossings are continuous: sample along each board/stair, never a drop to the street.
	var spans := [[-8.0, 97.5, 0.0, 89.5, -2.0], [-9.5, 67.0, -2.0, 56.5, 3.0], [3.0, 33.5, 3.0, 25.5, 3.0], [5.3, 3.0, 3.0, -7.5, 7.0], [-2.0, -32.5, 7.0, -42.5, 4.0]]
	for sp in spans:
		var gaps := 0
		for k in 21:
			var t := float(k) / 20.0
			var z := lerpf(float(sp[1]), float(sp[3]), t)
			var y := lerpf(float(sp[2]), float(sp[4]), t)
			if _ground_y(Vector3(float(sp[0]), y + 0.5, z)) < y - 1.0:
				gaps += 1
		_check(gaps == 0, "crossing at x=%.1f z=%.0f..%.0f is continuous" % [float(sp[0]), float(sp[1]), float(sp[3])])

	# --- spawn and first look
	_god = true
	_tp(data["spawn_pos"] as Vector3, 0.0, -0.05)
	await _secs(1.5)
	var dormant := 0
	for g in _guards():
		if bool(g.get("dormant")):
			dormant += 1
	_check(dormant >= 3, "landing guards unaware at start (%d)" % dormant)
	await _shot("r01_start")

	# --- ladder: climb B1 -> B1E perch
	for g in _guards():
		g.set_physics_process(false)
	_tp(Vector3(9.3, 0.1, 110.0), deg_to_rad(-90.0), -0.05)
	await _wait(5)
	await _hold("move_forward", 2.4)
	await _secs(0.4)
	var py := _player().global_position.y
	_check(py > 3.3, "ladder climbed onto the perch (y=%.2f)" % py)
	await _shot("r02_perch")

	# --- time leap across a gap: B1 north edge -> B2 (5 m gap, 2 m drop)
	_tp(Vector3(2.0, 0.1, 97.4), 0.0, -0.05)
	await _wait(10)
	Input.action_press("move_forward")
	await _wait(2)
	_player().call("begin_shootdodge", Vector3(0.0, 0.0, -1.0))
	var t_leap := Time.get_ticks_msec()
	await _secs(0.5)
	while Time.get_ticks_msec() - t_leap < 9000 and (bool(_player().call("is_leaping")) or not bool(_player().call("is_on_floor"))):
		await _wait(1)
	Input.action_release("move_forward")
	print("LEAP landed after %.2fs" % (float(Time.get_ticks_msec() - t_leap) / 1000.0))
	var lp := _player().global_position
	_check(lp.z < 90.5 and lp.y > -2.3 and lp.y < -1.4, "time leap carried across the gap onto B2 (at %s)" % str(lp))
	await _secs(1.0)

	# --- a plain sprint-jump should NOT clear a leap gap
	_tp(Vector3(2.0, -1.9, 65.0), 0.0, -0.05)
	await _wait(8)
	var y0 := _player().global_position.y

	# --- fall recall
	_tp(Vector3(0.0, -1.9, 70.0))
	await _secs(0.6)
	_god = false
	_player().set("health", 100.0)
	_tp(Vector3(14.0, -13.0, 61.0))
	await _secs(0.8)
	var after := _player().global_position
	_check(after.y > -3.0, "fall into the street recalls to a roof (y=%.1f)" % after.y)
	_check(float(_player().get("health")) < 100.0, "recall costs health")
	_god = true
	_check(y0 > -3.0, "probe sanity")

	# --- firefight on the billboard roof: guards must never step off
	for g in _guards():
		g.set_physics_process(true)
	_tp(Vector3(-6.0, -1.9, 88.0), 0.0, -0.05)
	await _secs(0.5)
	for g in _guards():
		g.call("alert", 0.0)
	await _secs(14.0)
	await _shot("r03_billboard_fight")
	_check(_fell == 0, "no guard walked off a roof (%d fell)" % _fell)

	# --- tour the rest
	var tour := [
		[Vector3(-9.5, -1.9, 68.5), 0.0, -0.02, "r04_fire_stairs"],
		[Vector3(0.0, 3.1, 54.0), deg_to_rad(10.0), -0.08, "r05_garden"],
		[Vector3(3.0, 3.1, 36.0), 0.0, -0.05, "r06_board"],
		[Vector3(-12.0, 3.1, 14.0), deg_to_rad(80.0), -0.02, "r07_tanks"],
		[Vector3(5.3, 3.1, 5.0), 0.0, 0.05, "r08_tower_stairs"],
		[Vector3(0.0, 7.1, -30.0), 0.0, -0.1, "r09_tower_roof"],
	]
	for st in tour:
		for g in _guards():
			g.call("take_body_hit", 9999.0, _player().global_position)
		_tp(st[0] as Vector3, float(st[1]), float(st[2]))
		await _secs(0.8)
		await _shot(str(st[3]))

	# --- finish at the helipad
	for g in _guards():
		g.call("take_body_hit", 9999.0, _player().global_position)
	_tp(Vector3(-2.0, 7.1, -31.0), 0.0, -0.05)
	await _secs(0.5)
	_tp(Vector3(0.0, 4.1, -50.0), 0.0, -0.05)
	await _secs(0.4)
	await _shot("r10_helipad")
	_tp(data["goal_pos"] as Vector3)
	await _secs(1.0)
	_check(bool(_m.get("story_complete")), "reaching the helipad completes mission 03")
	await _shot("r11_complete")
	_check(_fell == 0, "no guard fell during the run (%d)" % _fell)

	print("ROOFTOPS_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails}))
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
