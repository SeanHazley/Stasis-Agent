extends SceneTree

## Dev helper: frame-time survey. Visits stations along each
## story mission with vsync off, pans the camera, and prints avg FPS, 1% low, worst
## frame, CPU/GPU render time and draw calls per station. Run windowed:
##   godot --path . --resolution 1920x1080 -s tests/perf_probe.gd [-- <station filter>]

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"
const SAMPLE_SECS := 3.0

var _main: Node
var _m: Node
var _save_backup := ""
var _filter := ""
var _rows: Array[String] = []


func _initialize() -> void:
	RunCfg.intro_completed = true
	if FileAccess.file_exists(SAVE):
		_save_backup = FileAccess.get_file_as_string(SAVE)
	var args := OS.get_cmdline_user_args()
	_filter = args[0] if args.size() > 0 else ""
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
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


func _player() -> Node3D:
	return get_first_node_in_group("player") as Node3D


func _tp(pos: Vector3, yaw: float = 0.0) -> void:
	var p := _player()
	p.global_position = pos
	p.set("velocity", Vector3.ZERO)
	p.set("_prev_phys_pos", pos)
	p.set("_curr_phys_pos", pos)
	p.set("yaw", yaw)
	p.set("pitch", -0.05)


func _sample(label: String) -> void:
	if not _filter.is_empty() and label.find(_filter) < 0:
		return
	await _wait(20)
	var p := _player()
	var vp_rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	var deltas: Array[float] = []
	var cpu_sum := 0.0
	var gpu_sum := 0.0
	var draws_max := 0
	var prims_max := 0
	var proc_sum := 0.0
	var phys_sum := 0.0
	var n := 0
	var yaw0 := float(p.get("yaw")) if p else 0.0
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < int(SAMPLE_SECS * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append(float(now - last) / 1000.0)
		last = now
		if p:
			p.set("health", 100.0)
			p.set("_grace", 1.0)
			p.set("yaw", yaw0 + TAU * float(now - start) / (SAMPLE_SECS * 1000000.0))
		cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
		gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		draws_max = maxi(draws_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims_max = maxi(prims_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		n += 1
	if deltas.size() > 2:
		deltas.remove_at(0)
	var total := 0.0
	for d in deltas:
		total += d
	var avg_ms := total / float(deltas.size())
	var sorted := deltas.duplicate()
	sorted.sort()
	var p99: float = sorted[int(float(sorted.size() - 1) * 0.99)]
	var worst: float = sorted[sorted.size() - 1]
	var enemies := 0
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			enemies += 1
	var row := "PERF %-26s fps %6.1f  1%%low %6.1f  worst %6.1fms  cpu %5.2fms gpu %5.2fms  proc %5.2fms phys %5.2fms  draws %5d  tris %7dk  nodes %5d  enemies %2d" % [
		label, 1000.0 / avg_ms, 1000.0 / p99, worst, cpu_sum / n, gpu_sum / n, proc_sum / n, phys_sum / n,
		draws_max, prims_max / 1000, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), enemies]
	print(row)
	_rows.append(row)


func _run() -> void:
	await _wait(30)
	_m = get_first_node_in_group("match")
	# Title screen.
	await _sample("title")
	if OS.get_environment("PERF_ABLATE") == "title":
		var mm := root.find_children("*", "Control", true, false).filter(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("main_menu.gd"))
		print("PERF menus found ", mm.size())
		for n in mm:
			n.set("_bullets_off", true)
		await _sample("title+no_bullets")
		for n in mm:
			(n as CanvasItem).visible = false
		await _sample("title+no_menu")
		await _ablate("title")
	# Story missions.
	var stations := {
		"story_penthouse": [
			["pent_alley", Vector3(-2.0, -84.9, 200.0)],
			["pent_yard", Vector3(6.0, -84.9, 150.0)],
			["pent_dock", Vector3(0.0, 0.1, 66.0)],
			["pent_ballroom", Vector3(0.0, 0.1, 36.0)],
			["pent_staircase", Vector3(0.0, 2.35, -10.0)],
			["pent_gallery", Vector3(0.0, 4.6, -21.0)],
			["pent_conservatory", Vector3(0.0, 9.1, -76.0)],
			["pent_mezzanine", Vector3(16.6, 14.0, -62.0)],
			["pent_study", Vector3(0.0, 14.05, -131.0)],
			["pent_skybridge", Vector3(0.0, 14.05, -162.0)],
		],
		"story_citadel": [],
		"story_rooftops": [],
		"story_tomb": [
			["tomb_field", Vector3(0.0, 0.1, 220.0)],
			["tomb_graveyard", Vector3(0.0, 0.1, 150.0)],
			["tomb_ossuary", Vector3(0.0, -16.4, 98.0)],
			["tomb_crypt", Vector3(0.0, -16.4, 45.0)],
			["tomb_kings", Vector3(0.0, -31.4, -46.0)],
			["tomb_pit", Vector3(0.0, -38.9, -152.0)],
		],
	}
	for level in stations:
		var any := false
		for st in stations[level]:
			if _filter.is_empty() or str(st[0]).find(_filter) >= 0:
				any = true
		var tag := str(level).replace("story_", "")
		if (stations[level] as Array).is_empty() and (_filter.is_empty() or tag.find(_filter) >= 0):
			any = true
		if not any:
			continue
		_m.call("start_story_mode", level)
		await _wait(5)
		var hud_root := _m.get_node_or_null("HUD/Root")
		if hud_root and hud_root.has_method("stop_story_cutscene"):
			hud_root.call("stop_story_cutscene")
		_m.call("end_story_cutscene", true)
		await _wait(60)
		if (stations[level] as Array).is_empty():
			var p := _player()
			var start_pos := p.global_position
			await _sample(tag + "_start")
			var st: Dictionary = _m.call("get_story_status")
			var goal: Vector3 = st.get("goal_pos", start_pos)
			var ledger: Vector3 = st.get("ledger_pos", goal)
			for k in [0.25, 0.5, 0.75]:
				var probe := start_pos.lerp(ledger, k)
				var hit := _ground(probe)
				if hit != Vector3.INF:
					_tp(hit + Vector3(0.0, 0.15, 0.0))
					await _sample("%s_%d%%" % [tag, int(k * 100.0)])
			var lg := _ground(ledger + Vector3(0.0, 0.0, 2.5))
			if lg != Vector3.INF:
				_tp(lg + Vector3(0.0, 0.15, 0.0))
				await _sample(tag + "_objective")
		else:
			for st in stations[level]:
				_tp(st[1] as Vector3)
				await _sample(str(st[0]))
				if OS.get_environment("PERF_ABLATE") == str(st[0]):
					await _ablate(str(st[0]))
	print("PERF_DONE")
	for r in _rows:
		print(r)
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
	quit(0)


func _ground(at: Vector3) -> Vector3:
	var space := (_player() as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 30.0, 0.0), at + Vector3(0.0, -40.0, 0.0))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return Vector3.INF
	return hit["position"]


## Turn subsystems off one at a time to see what each costs at this station.
func _ablate(tag: String) -> void:
	var enemies: Array[Node] = []
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			enemies.append(e)
	var E = load("res://scripts/enemy.gd")
	if "prof" in E:
		E.prof.clear()
		var t0 := Time.get_ticks_usec()
		await _wait(180)
		var span := float(Time.get_ticks_usec() - t0)
		var keys: Array = E.prof.keys()
		keys.sort_custom(func(a, b): return int(E.prof[a][0]) > int(E.prof[b][0]))
		for k in keys:
			print("PROF %-22s %7.2f ms/frame  calls/frame %6.1f  us/call %6.1f" % [k, float(E.prof[k][0]) / 180.0 / 1000.0, float(E.prof[k][1]) / 180.0, float(E.prof[k][0]) / maxf(1.0, float(E.prof[k][1]))])
		print("PROF span %.1f ms/frame" % (span / 180.0 / 1000.0))
	for e in enemies:
		e.set_physics_process(false)
	await _sample(tag + "+no_enemy_ai")
	for e in enemies:
		(e as Node3D).visible = false
	await _sample(tag + "+no_enemies")
	var hud := _m.get_node_or_null("HUD")
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = false
	await _sample(tag + "+no_hud")
	for l in root.find_children("*", "Light3D", true, false):
		(l as Light3D).shadow_enabled = false
	await _sample(tag + "+no_shadows")
	var we := root.find_children("*", "WorldEnvironment", true, false)
	for w in we:
		var env := (w as WorldEnvironment).environment
		if env:
			env.glow_enabled = false
			env.ssao_enabled = false
	await _sample(tag + "+no_glow")
	var grade := root.find_children("*", "ColorRect", true, false)
	for g in grade:
		(g as CanvasItem).visible = false
	await _sample(tag + "+no_colorrects")
