extends SceneTree

## Dev helper: Mission 04 (The Hollow Tomb). Parts can run side by side; pick one:
##   layout  nothing spawns inside walls, every floor is where it should be, screenshots
##   walk    walks the whole route on foot, checks the stairs and that the rooms wake up
##   balls   fireballs: 1-4 bounces, blast circle timing and position
##   looks   close-ups of the Warden and the dead (screenshots)
##   zombies they rise from graves, chase, claw, and die
##   lone    one zombie at a time from eight sides: each must reach him
##   road    walks the dirt road from the start to the graveyard gate
##   finite <n>  kills all of room n (1 graves .. 4 kings) and checks no more ever come
##   retry   dying in the pit restarts at the pit, not the field
##   boss    wake, health bar, damage rules, phases, death, mission complete, checkpoint
## Windowed:
##   godot --path . --resolution 1280x720 -s tests/tomb_probe.gd -- <shot_dir> <part>
## It starts missions, which overwrites the autosave; the old save is put back at the end.

const RunCfg = preload("res://scripts/run_config.gd")
const Level = preload("res://scripts/story_tomb_level.gd")
const Fireball = preload("res://scripts/bounce_fireball.gd")
const SAVE := "user://stasis_agent_save.json"

var _main: Node
var _m: Node
var _out := ""
var _part := ""
var _fails: Array[String] = []
var _save_backup := ""
var _heal := true
var args_room := 1
var _data: Dictionary = {}


func _initialize() -> void:
	RunCfg.intro_completed = true
	if FileAccess.file_exists(SAVE):
		_save_backup = FileAccess.get_file_as_string(SAVE)
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ""
	_part = args[1] if args.size() > 1 else "layout"
	args_room = int(args[2]) if args.size() > 2 else 1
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
		if p and _heal:
			p.set("health", 100.0)


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await _wait(1)


func _player() -> Node3D:
	return get_first_node_in_group("player") as Node3D


func _check(ok: bool, msg: String) -> void:
	print("TOMB CHECK %s %s" % ["ok  " if ok else "FAIL", msg])
	if not ok:
		_fails.append(msg)


func _tp(pos: Vector3, yaw: float = 0.0, pitch: float = -0.05) -> void:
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


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collision_mask = 1
	return (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)


func _blocked(pos: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.3
	q.shape = s
	q.collision_mask = 1
	for h in [0.55, 1.2]:
		q.transform = Transform3D(Basis(), pos + Vector3(0.0, float(h), 0.0))
		if not (_main as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return true
	return false


func _start() -> void:
	_m.call("start_story_mode", "story_tomb")
	await _wait(5)
	_m.get_node("HUD/Root").call("stop_story_cutscene")
	_m.call("end_story_cutscene", true)
	await _wait(10)
	_data = _m.get("_story_data")


func _clear_enemies() -> void:
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not e.has_method("is_boss"):
			e.free()


func _run() -> void:
	await _wait(5)
	_m = get_first_node_in_group("match")
	await _start()
	_check(str(_m.get("current_env")) == "story_tomb", "mission 04 loaded")
	match _part:
		"layout":
			await _layout()
		"walk":
			await _walk()
		"balls":
			await _balls()
		"boss":
			await _boss()
		"looks":
			await _looks()
		"zombies":
			await _zombies()
		"lone":
			await _lone()
		"road":
			await _road()
		"finite":
			await _finite(args_room)
		"retry":
			await _retry()
	if _save_backup.is_empty():
		if FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	else:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	print("TOMB PROBE [%s] %s %s" % [_part, "PASS" if _fails.is_empty() else "FAIL", str(_fails)])
	quit(0 if _fails.is_empty() else 1)


func _layout() -> void:
	var bounds: Rect2 = _data["bounds"]
	var spots: Array = [["spawn", _data["spawn_pos"]]]
	for e in _data["encounters"]:
		for p in e["posted"]:
			spots.append([str(e["id"]) + " posted", p["pos"]])
			for pp in p.get("patrol", []):
				spots.append([str(e["id"]) + " patrol", pp])
		for en in e["entries"]:
			spots.append([str(e["id"]) + " door", en])
		for g in e.get("graves", []):
			spots.append([str(e["id"]) + " grave", g])
	for pk in _data["pickups"]:
		spots.append(["pickup", pk["pos"]])
	for b in _data["ammo_boxes"]:
		spots.append(["ammo", b])
	for g in _data["boss_graves"]:
		spots.append(["boss grave", g])
	for pr in _data["portals"]:
		spots.append(["portal", pr["pos"]])
	var bad: Array[String] = []
	for s in spots:
		var p: Vector3 = s[1]
		if _blocked(p):
			bad.append("%s %s blocked" % [s[0], p])
		var f := _ray(p + Vector3(0.0, 1.0, 0.0), p + Vector3(0.0, -1.2, 0.0))
		if f.is_empty() or absf((f["position"] as Vector3).y - p.y) > 0.4:
			bad.append("%s %s no floor" % [s[0], p])
		if not bounds.has_point(Vector2(p.x, p.z)):
			bad.append("%s %s out of bounds" % [s[0], p])
	for b in bad:
		print("  ", b)
	_check(bad.is_empty(), "%d spawn, patrol, grave and pickup spots are clear and on a floor" % spots.size())
	var s := Level.S
	_clear_enemies()
	_m.set("_director", null)
	for v in [
		["01_start", _data["spawn_pos"], 0.0, 0.0],
		["01b_wall_gap", Vector3(Level._road_x(199.0), 0.1, Level.OZ + 199.0), 0.0, -0.02],
		["01c_bend", Vector3(Level._road_x(166.0), 0.1, Level.OZ + 166.0), 0.0, -0.05],
		["02_gate", Vector3(2.0, 0.1, Level.OZ + 122.0), 0.0, 0.03],
		["03_mausoleum", Vector3(4.0, 0.1, Level.OZ + 101.0), 0.32, 0.04],
		["04_stair", Vector3(0.0, 0.1, Level.OZ + 89.0), 0.0, -0.4],
		["05_ossuary", Vector3(0.0, Level.Y1 + 0.1, 66.0 * s), 0.0, 0.0],
		["06_ossuary_wall", Vector3(-6.0, Level.Y1 + 0.1, 50.0 * s), 1.2, 0.05],
		["07_crypt", Vector3(0.0, Level.Y1 + 0.1, 34.5 * s), 0.0, 0.0],
		["08_grand_stair", Vector3(0.0, Level.Y1 + 0.1, -5.0 * s), 0.0, -0.2],
		["09_kings", Vector3(0.0, Level.Y2 + 0.1, -29.5 * s), 0.0, 0.1],
		["10_king", Vector3(8.0, Level.Y2 + 0.1, -48.0 * s), -1.2, 0.28],
		["11_pit_stair", Vector3(0.0, Level.Y2 + 0.1, -81.0 * s), 0.0, -0.2],
		["12_pit", Vector3(0.0, Level.Y3 + 0.1, -95.0 * s), 0.0, 0.05],
	]:
		_tp(v[1], v[2], v[3])
		await _wait(12)
		await _shot(v[0])


func _walk() -> void:
	# Geometry first: sprint the route by waypoints with nobody in the way, then check that each
	# room wakes as he enters it.
	var s := Level.S
	var dir: Object = _m.get("_director")
	var way: Array[Vector2] = [Vector2(0.0, Level.OZ + 100.0), Vector2(0.0, Level.OZ + 90.0), Vector2(0.0, 66.0 * s), Vector2(0.0, 38.0 * s), Vector2(0.0, 33.0 * s),
		Vector2(0.0, 12.0 * s), Vector2(0.0, -7.0 * s), Vector2(0.0, -30.0 * s), Vector2(0.0, -55.0 * s), Vector2(0.0, -81.0 * s), Vector2(0.0, -97.0 * s)]
	_tp(Vector3(0.0, 0.1, Level.OZ + 118.0))
	await _wait(5)
	var t0 := Time.get_ticks_msec()
	var i := 0
	var best := INF
	var held := 0.0
	var side := 1.0
	var woke := false
	var max_active := 0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	while i < way.size() and Time.get_ticks_msec() - t0 < 60000:
		Engine.time_scale = 2.5
		await _wait(1)
		var p := _player()
		var to := way[i] - Vector2(p.global_position.x, p.global_position.z)
		if to.length() < 1.6:
			print("  waypoint %d at %s" % [i, p.global_position])
			i += 1
			best = INF
			held = 0.0
			continue
		# Sidestep whatever is in the way when no headway is made.
		if to.length() < best - 0.05:
			best = to.length()
			held = maxf(0.0, held - 1.0)
		else:
			held += 1.0
			if int(held) % 60 == 0:
				side = -side
				best = to.length() + 2.0
		p.set("yaw", atan2(-to.x, -to.y) + (side * 1.1 if held > 10.0 else 0.0))
		var n := 0
		for e in get_nodes_in_group("enemy"):
			if e.has_method("is_boss") or bool(e.get("dead")):
				continue
			woke = true
			if not bool(e.get("dormant")):
				n += 1
			if (e as Node3D).global_position.distance_to(p.global_position) < 5.0:
				e.call("take_body_hit", 9999.0, p.global_position)
		max_active = maxi(max_active, n)
	Engine.time_scale = 1.0
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("  reached %s in %.1fs, max active %d" % [_player().global_position, float(Time.get_ticks_msec() - t0) / 1000.0, max_active])
	print("  ", dir.call("debug_state"))
	_check(i == way.size(), "the whole route can be walked, stairs included")
	_check(_player().global_position.y < Level.Y3 + 1.0, "and it ends on the pit floor")
	_check(woke, "enemies are posted along the way")
	for st in dir.get("_st"):
		_check(bool(st["primed"]), "room '%s' woke up" % st["id"])


func _balls() -> void:
	_clear_enemies()
	_m.set("_director", null)
	var pit := Vector3(0.0, Level.Y3 + 0.1, -112.0 * Level.S)
	(_m.get("_boss") as Node).free()
	_m.set("_boss", null)
	var counts := {}
	for i in 400:
		var n := randi_range(1, 4)
		counts[n] = int(counts.get(n, 0)) + 1
	_tp(pit)
	_heal = true
	var live: Array = []
	var seen := {}
	for i in 24:
		var from := pit + Vector3(randf_range(-9.0, 9.0), 4.0, -20.0 + randf_range(-3.0, 3.0))
		var f: Node3D = Fireball.spawn(_main as Node3D, from, _player().global_position, 0 if i > 3 else i + 1)
		live.append({"f": f, "n": int(f.get("bounces_total")), "done": 0, "ring": int(f.get("ring_shown_at")), "early": false, "at": Vector3.ZERO, "blast": Vector3.ZERO})
	var t0 := Time.get_ticks_msec()
	var shot := false
	while Time.get_ticks_msec() - t0 < 14000:
		await physics_frame
		_player().set("health", 100.0)
		var any := false
		for l in live:
			if not is_instance_valid(l["f"]) or (l["f"] as Node).is_queued_for_deletion():
				continue
			any = true
			var f: Node3D = l["f"]
			l["done"] = int(f.get("bounces_done"))
			l["ring"] = int(f.get("ring_shown_at"))
			l["at"] = f.global_position
			l["blast"] = f.get("blast_point")
			if (f.get("_ring") != null) != (int(l["done"]) >= int(l["n"]) - 1):
				l["early"] = true
		if not shot and Time.get_ticks_msec() - t0 > 1500:
			shot = true
			await _shot("fireballs")
		if not any:
			break
	var ok_count := true
	var ok_ring := true
	var worst := 0.0
	for l in live:
		seen[l["n"]] = int(seen.get(l["n"], 0)) + 1
		if int(l["done"]) != int(l["n"]):
			ok_count = false
		if int(l["ring"]) != int(l["n"]) - 1 or bool(l["early"]):
			ok_ring = false
		var at: Vector3 = l["at"]
		var bl: Vector3 = l["blast"]
		worst = maxf(worst, Vector2(at.x - bl.x, at.z - bl.z).length())
	print("  bounce counts seen: ", seen, "  worst circle error %.2f m" % worst)
	_check(ok_count, "every ball bounced exactly its number of times, then exploded")
	_check(seen.size() == 4, "all of 1, 2, 3 and 4 bounces turn up")
	_check(ok_ring, "the circle appears on the bounce before the last, never sooner")
	_check(worst < 0.8, "the circle marks where it really explodes")


func _boss() -> void:
	_clear_enemies()
	_m.set("_director", null)
	var b: Node3D = _m.get("_boss")
	_check(b != null and str(b.get("state")) == "statue" and not b.is_in_group("enemy"), "the Warden starts as a statue, not a target")
	b.call("take_body_hit", 500.0, Vector3.ONE)
	_check(float(b.get("health")) == float(b.get("max_health")), "a statue can't be hurt")
	_tp(Vector3(0.0, Level.Y3 + 0.1, -123.0 * Level.S), 0.0, 0.15)
	await _shot("boss_statue")
	_tp(Vector3(0.0, Level.Y3 + 0.1, float(_data["boss_trigger_z"]) - 4.0), 0.0, 0.05)
	await _secs(1.2)
	_check(bool(_m.get("boss_active")), "walking into the pit starts the fight")
	_check((_data["boss_gate"] as Node3D).position.y < 0.05, "the gate drops behind him")
	_tp(Vector3(0.0, Level.Y3 + 0.1, -122.0 * Level.S), 0.0, 0.2)
	await _secs(0.9)
	await _shot("boss_wake")
	await _secs(1.4)
	_check(not (_m.call("get_boss_status") as Dictionary).is_empty(), "the health bar is up")
	var guard := 0
	while str(b.get("state")) in ["wake", "leap"] and guard < 600:
		guard += 1
		await _wait(1)
	await _shot("boss_stand")
	var hp := float(b.get("health"))
	b.call("take_precision_hit", _player().global_position)
	var head := hp - float(b.get("health"))
	b.call("melee_kill", _player().global_position, Vector3.ZERO)
	b.call("execute_headshot", _player().global_position, false)
	_check(head > 40.0 and head < 200.0 and not bool(b.get("dead")), "headshot, takedown and execute hurt it but don't kill it (headshot %d)" % int(head))
	# Let it fight for a while in each phase.
	for want in [1, 2, 3]:
		if want > 1:
			b.call("take_body_hit", maxf(1.0, float(b.get("health")) - float(b.get("max_health")) * (1.0 - float(want - 1) / 3.0) + 5.0), _player().global_position)
		var t0 := Time.get_ticks_msec()
		var states := {}
		var thrown := int(b.get("fireballs_thrown"))
		var snapped := {}
		_tp(Vector3(0.0, Level.Y3 + 0.1, -112.0 * Level.S), 0.0, 0.1)
		while Time.get_ticks_msec() - t0 < (9000 if int(b.get("fireballs_thrown")) > thrown else 15000):
			await _wait(1)
			var st := str(b.get("state"))
			states[st] = true
			var p := _player()
			var d := b.global_position - p.global_position
			p.set("yaw", atan2(-d.x, -d.z))
			if not snapped.has(st) and float(b.get("_t")) > 0.45:
				snapped[st] = true
				await _shot("boss_p%d_%s" % [want, st])
			var area: Rect2 = _data["boss_area"]
			if not area.grow(3.0).has_point(Vector2(b.global_position.x, b.global_position.z)) or absf(b.global_position.y - Level.Y3) > 8.0:
				_check(false, "the Warden stays in the pit (%s)" % b.global_position)
				break
		print("  phase %d states %s, fireballs %d" % [want, states.keys(), int(b.get("fireballs_thrown")) - thrown])
		_check(int(b.get("phase")) == want, "phase %d reached" % want)
		_check(int(b.get("fireballs_thrown")) > thrown, "it throws fire in phase %d" % want)
	# Close up: claws.
	var f := -b.global_transform.basis.z
	_heal = false
	_player().set("health", 100.0)
	_tp(b.global_position + Vector3(f.x, 0.05, f.z) * 3.0)
	# Checkpoint: a save made mid-fight puts him back at the pit door.
	_heal = true
	_check(bool(_m.call("save_current_game")), "mid-fight save written")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var sv: Variant = saved.get("player_pos", saved.get("data", {}).get("player_pos", [0, 0, 0]) if saved.get("data") is Dictionary else [0, 0, 0])
	_check(float(sv[2]) > float(_data["boss_trigger_z"]), "which reloads outside the trigger, before the gate drops")
	b.call("take_body_hit", 99999.0, _player().global_position)
	_check(bool(b.get("dead")), "the Warden can be killed")
	var bp := b.global_position
	_tp(Vector3(bp.x, Level.Y3 + 0.1, bp.z + 9.0) if bp.z < -118.0 * Level.S else Vector3(bp.x, Level.Y3 + 0.1, bp.z - 9.0), 0.0 if bp.z < -118.0 * Level.S else PI, 0.1)
	await _secs(1.6)
	await _shot("boss_dying")
	await _secs(5.4)
	print("  dead_t %.2f fps %d down %s menu %s" % [float(_m.get("_boss_dead_t")), int(Engine.get_frames_per_second()), _m.get("player_down"), _player().get("menu_open")])
	_check(bool(_m.get("story_complete")), "killing it completes the mission")
	await _shot("boss_complete")
	# Reload the checkpoint.
	var loaded := bool(_m.call("load_saved_game"))
	await _wait(20)
	print("  completed save reloads: %s" % loaded)
	RunCfg.retry_checkpoint = false


func _looks() -> void:
	_clear_enemies()
	_m.set("_director", null)
	var b: Node3D = _m.get("_boss")
	var cam := Camera3D.new()
	_main.add_child(cam)
	cam.fov = 45.0
	(_m.get_node("HUD") as CanvasLayer).visible = false
	_tp(Vector3(0.0, Level.Y3 + 0.1, -100.0 * Level.S + 12.0))
	var bp := b.global_position
	cam.global_position = bp + Vector3(4.5, 3.0, 9.0)
	cam.look_at(bp + Vector3(0.0, 2.0, 0.0))
	cam.current = true
	await _wait(5)
	cam.current = true
	await _shot("look_statue")
	b.set_physics_process(false)
	b.call("_apply_heat", 1.0, 10.0)
	b.global_position = Vector3(0.0, Level.Y3, -118.0 * Level.S)
	bp = b.global_position
	for v in [["stalk", 0.0], ["throw", 0.0], ["roar", 0.0], ["claw", 0.0], ["leap", 1.0]]:
		b.set("state", v[0])
		b.set("phase", 1)
		b.set("_hits_left", 1)
		b.set("_t", v[1])
		b.set("_anim_t", 1.0)
		b.call("_animate", 1.0)
		cam.global_position = bp + Vector3(4.0, 3.2, 8.5)
		cam.look_at(bp + Vector3(0.0, 2.6, 0.0))
		cam.current = true
		await _shot("look_" + str(v[0]))
	b.set("state", "stalk")
	b.call("_animate", 1.0)
	cam.global_position = (b.get("head_point") as Node3D).global_position + Vector3(1.2, 0.3, 2.6)
	cam.look_at((b.get("head_point") as Node3D).global_position)
	await _shot("look_face")
	b.visible = false
	var x := -1.6
	for k in ["zombie", "ghoul", "zombie"]:
		var z: Node3D = _m.call("spawn_story_unit", k, bp + Vector3(x, 0.1, 0.0), 3, 99, false, bp + Vector3(0.0, 0.0, 9.0), [])
		z.rotation.y = PI
		x += 1.6
		if x > 1.0:
			z.call("rise")
	cam.global_position = bp + Vector3(0.8, 1.7, 4.6)
	cam.look_at(bp + Vector3(0.0, 0.9, 0.0))
	await _secs(0.7)
	cam.current = true
	await _shot("look_dead")


func _zombies() -> void:
	_heal = false
	_tp(Vector3(0.0, 0.1, Level.OZ + 104.0))
	var kinds := {}
	var hurt := false
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - t0 < 25000:
		await _wait(1)
		frames += 1
		var p := _player()
		if float(p.get("health")) < 99.0:
			hurt = true
		p.set("health", 100.0)
		for e in get_nodes_in_group("enemy"):
			kinds[str(e.get("kind"))] = int(kinds.get(str(e.get("kind")), 0)) + 1
	print("  kinds seen %s, %.0f fps" % [kinds.keys(), float(frames) / 25.0])
	_heal = true
	await _shot("zombies_field")
	_check(not bool(_player().get("dead")), "he is still standing for the next part")
	_check(kinds.has("zombie") or kinds.has("ghoul"), "the dead rise in the graveyard")
	_check(hurt, "and something reaches or shoots him if he stands still")
	_clear_enemies()
	_m.set("_director", null)
	_heal = false
	# On its own, one zombie: walks over, claws, dies to one headshot.
	_tp(Vector3(0.0, Level.Y3 + 0.1, -94.5 * Level.S))
	await _wait(5)
	var z: Node3D = _m.call("spawn_story_unit", "zombie", _player().global_position + Vector3(6.0, 0.0, -4.0), 3, 99, false, _player().global_position, [])
	z.call("rise")
	_player().set("health", 100.0)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 14000 and float(_player().get("health")) > 99.0:
		await _wait(1)
	print("  zombie at %s, him at %s, atk %s rise %s spot %s dormant %s menu %s" % [z.global_position, _player().global_position, z.get("_atk_t"), z.get("_rise_t"), z.get("_spot_pause"), z.get("dormant"), _player().get("menu_open")])
	_check(float(_player().get("health")) < 99.0, "a lone zombie rises, walks over and claws him")
	z.call("take_precision_hit", _player().global_position)
	await _wait(5)
	_check(bool(z.get("dead")), "a headshot puts it down")
	_heal = true


func _retry() -> void:
	_tp(Vector3(0.0, Level.Y3 + 0.1, float(_data["boss_trigger_z"]) - 4.0))
	await _secs(1.0)
	_check(bool(_m.get("boss_active")), "fight started")
	_heal = false
	# He can't be hurt for a moment after a start.
	var t0 := Time.get_ticks_msec()
	while not bool(_player().get("dead")) and Time.get_ticks_msec() - t0 < 8000:
		_player().call("hurt", 500.0, Vector3.ZERO)
		await _wait(5)
	await _secs(0.5)
	_check(bool(_m.get("player_down")), "Nocturne is down")
	_check(RunCfg.retry_checkpoint, "retry is set to the checkpoint")
	RunCfg.skip_menu_on_reload = true
	RunCfg.selected_story_level = "story_tomb"
	_main.free()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(30)
	_m = get_first_node_in_group("match")
	var p := _player()
	print("  back at %s, health %s" % [p.global_position, p.get("health")])
	_check(p.global_position.y < Level.Y3 + 1.0 and p.global_position.z > float(_data["boss_trigger_z"]), "he is back at the pit door")
	_check(float(p.get("health")) >= 99.0, "with full health")
	var b: Node = _m.get("_boss")
	_check(int(_m.call("get_story_status")["guards_alive"]) == 0, "nobody respawned in the hall behind him")
	_check(b != null and str(b.get("state")) == "statue" and not bool(_m.get("boss_active")), "and the Warden is asleep again")
	_check(not RunCfg.retry_checkpoint, "the checkpoint flag is used once")
	await _shot("retry")


func _lone() -> void:
	_clear_enemies()
	_m.set("_director", null)
	_heal = false
	# He can't be hurt for a moment after a start.
	await _secs(3.0)
	var landed := 0
	for i in 8:
		var here := Vector3(0.0, Level.Y3 + 0.1, -95.5 * Level.S)
		_tp(here)
		_player().set("health", 100.0)
		var a := TAU * (float(i) + 0.5) / 8.0
		var z: Node3D = _m.call("spawn_story_unit", "zombie" if i % 3 != 2 else "ghoul", here + Vector3(cos(a) * 6.0, 0.0, sin(a) * 4.0), 3, 99, false, here, [])
		z.call("rise")
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 10000 and float(_player().get("health")) > 99.0:
			await _wait(1)
		var ok := float(_player().get("health")) < 99.0
		landed += 1 if ok else 0
		print("  side %d: %s after %.1fs, zombie %s him %s atk %s stagger %s" % [i, ok, float(Time.get_ticks_msec() - t0) / 1000.0, z.global_position, _player().global_position, z.get("_atk_t"), z.get("_stagger_time")])
		z.free()
	_check(landed == 8, "every lone zombie reached him (%d of 8)" % landed)


func _road() -> void:
	_clear_enemies()
	_m.set("_director", null)
	var p := _player()
	var sp: Vector3 = _data["spawn_pos"]
	_check(Vector2(p.global_position.x - sp.x, p.global_position.z - sp.z).length() < 1.0, "he starts on the dirt road")
	var t0 := Time.get_ticks_msec()
	Input.action_press("move_forward")
	while p.global_position.z > Level.OZ + 108.0 and Time.get_ticks_msec() - t0 < 50000:
		await _wait(1)
		var z := p.global_position.z - 3.0
		p.set("yaw", atan2(p.global_position.x - Level._road_x(z - Level.OZ), 3.0))
	Input.action_release("move_forward")
	print("  %.0f m of road walked in %.1fs" % [sp.z - p.global_position.z, float(Time.get_ticks_msec() - t0) / 1000.0])
	_check(p.global_position.z <= Level.OZ + 108.0, "the road leads through the wall and the graveyard gate with nothing in the way")


func _finite(i: int) -> void:
	var dir: Object = _m.get("_director")
	var e: Dictionary = (_data["encounters"] as Array)[i]
	var expected := (e["posted"] as Array).size()
	for w in e["waves"]:
		expected += (w["units"] as Array).size()
	# Jumping straight here would wake every earlier room at once, so call those done.
	_clear_enemies()
	for j in (dir.get("_st") as Array).size():
		if j != i:
			var o: Dictionary = (dir.get("_st") as Array)[j]
			o["primed"] = true
			o["cleared"] = true
	# Stand just inside the room, by its door.
	var y: float = [0.1, 0.1, Level.Y1 + 0.1, Level.Y1 + 0.1, Level.Y2 + 0.1][i]
	_tp(Vector3(0.0, y, float(e["room_z"]) - 2.0))
	await _wait(3)
	dir.call("raise_alarm", i)
	var seen := {}
	var counter: Array[int] = []
	var last_new := Time.get_ticks_msec()
	var t0 := last_new
	# A good while after the last one shows up, nobody else may.
	while Time.get_ticks_msec() - last_new < 22000 and Time.get_ticks_msec() - t0 < 80000:
		await _wait(1)
		var left := int(_m.call("get_story_status")["guards_alive"])
		if counter.is_empty() or counter[-1] != left:
			counter.append(left)
		for en in get_nodes_in_group("enemy"):
			if int(en.get_meta("story_enc", -1)) != i:
				continue
			if not seen.has(en.get_instance_id()):
				seen[en.get_instance_id()] = Time.get_ticks_msec()
				last_new = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - int(seen[en.get_instance_id()]) > 1500 and not bool(en.get("dead")):
				en.call("take_body_hit", 9999.0, _player().global_position)
	print("  room %s: %d in total, %d expected; counter %s" % [e["id"], seen.size(), expected, counter])
	_check(seen.size() == expected, "'%s' holds exactly its set number of enemies" % e["id"])
	_check(bool((dir.get("_st") as Array)[i]["cleared"]), "and is cleared for good once they are down")
