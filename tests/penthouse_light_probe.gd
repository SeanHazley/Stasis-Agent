extends SceneTree

## Dev helper: screenshots of Mission 01's interior rooms, for judging how dark they are.
## Guards are frozen so the shots are calm. Reports the average brightness of each frame.
##   godot --path . --resolution 1280x720 -s tests/penthouse_light_probe.gd -- <shot_dir>

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"

var _main: Node
var _m: Node
var _out := ""
var _save_backup := ""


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
		var p := get_first_node_in_group("player")
		if p:
			p.set("health", 100.0)


func _tp(pos: Vector3, yaw: float, pitch: float) -> void:
	var p := get_first_node_in_group("player") as Node3D
	p.global_position = pos
	p.set("velocity", Vector3.ZERO)
	p.set("_prev_phys_pos", pos)
	p.set("_curr_phys_pos", pos)
	p.set("yaw", yaw)
	p.set("pitch", pitch)


func _run() -> void:
	await _wait(20)
	_m = get_first_node_in_group("match")
	_m.call("start_story_mode", "story_penthouse")
	await _wait(5)
	var hud_root := _m.get_node_or_null("HUD/Root")
	if hud_root and hud_root.has_method("stop_story_cutscene"):
		hud_root.call("stop_story_cutscene")
	_m.call("end_story_cutscene", true)
	await _wait(10)
	var shots := [
		["p1_ballroom", Vector3(0.0, 0.1, 36.0), 0.0, -0.05],
		["p2_ballroom_side", Vector3(8.0, 0.1, 18.0), deg_to_rad(60.0), -0.05],
		["p3_gallery", Vector3(0.0, 4.6, -21.0), 0.0, -0.05],
		["p4_conservatory", Vector3(0.0, 9.1, -76.0), 0.0, -0.02],
		["p5_study", Vector3(0.0, 14.05, -131.0), 0.0, -0.05],
	]
	var report := {}
	for s in shots:
		for e in get_nodes_in_group("enemy"):
			(e as Node).set_physics_process(false)
			(e as Node).set_process(false)
		_tp(s[1] as Vector3, float(s[2]), float(s[3]))
		await _wait(45)
		var img := root.get_texture().get_image()
		if not _out.is_empty():
			img.save_png(_out.path_join(str(s[0]) + ".png"))
		# Mean luminance of the frame, HUD included (it's the same in every shot).
		var small := img.duplicate() as Image
		small.resize(160, 90)
		var total := 0.0
		for y in 90:
			for x in 160:
				var c := small.get_pixel(x, y)
				total += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
		report[str(s[0])] = snappedf(total / (160.0 * 90.0), 0.001)
	print("PENTHOUSE_LIGHT ", JSON.stringify(report))
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
