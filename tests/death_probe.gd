extends SceneTree

## Dev helper: lines four enemies up in front of a fixed camera, kills them
## four different ways at once (headshot, chest shot, side shot, takedown) and
## captures frames through the fall. Windowed:
##   godot --path . --resolution 1280x720 -s tests/death_probe.gd -- <outdir>

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://death_shots"
	DirAccess.make_dir_recursive_absolute(_out)
	RunCfg.intro_completed = true
	RunCfg.selected_story_level = "story_penthouse"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("SHOT ", name)


func _run() -> void:
	await _wait(30)
	_main.call("start_story_mode", "story_penthouse")
	_main.call("end_story_cutscene", true)
	var _hud_root := _main.get_node_or_null("HUD/Root")
	if _hud_root and _hud_root.has_method("stop_story_cutscene"):
		_hud_root.call("stop_story_cutscene")
	await _wait(30)
	var hud := _main.get_node("HUD/Root") as CanvasItem
	hud.visible = false
	var p := get_first_node_in_group("player") as Node3D
	p.visible = false
	p.set_physics_process(false)
	p.set_process(false)
	var cam := Camera3D.new()
	_main.add_child(cam)
	cam.global_position = Vector3(0.0, 1.7, 8.5)
	cam.fov = 55.0
	cam.look_at(Vector3(0.0, 0.9, 1.0))
	cam.make_current()
	var foes: Array = []
	for n in get_nodes_in_group("enemy"):
		if not bool(n.get("dead")):
			foes.append(n)
	for i in foes.size():
		var e := foes[i] as Node3D
		e.set_physics_process(false)
		if i < 4:
			e.global_position = Vector3(-4.5 + float(i) * 3.0, 0.0, 1.0)
			e.call("face_point", Vector3(e.global_position.x, 0.0, 8.0))
		else:
			e.global_position = Vector3(30.0 + float(i), 0.0, 30.0)
	await _wait(10)
	await _shot("d00_standing")
	var src := Vector3(0.0, 1.5, 8.0)
	(foes[0] as Node).call("take_precision_hit", src)
	(foes[1] as Node).call("take_body_hit", 300.0, src, (foes[1] as Node3D).global_position + Vector3(0.0, 1.3, 0.0))
	var side_src := (foes[2] as Node3D).global_position + Vector3(-6.0, 1.3, 0.0)
	(foes[2] as Node).call("take_body_hit", 300.0, side_src, (foes[2] as Node3D).global_position + Vector3(-0.2, 1.3, 0.0))
	(foes[3] as Node).call("melee_kill", (foes[3] as Node3D).global_position + Vector3(0.0, 0.0, 1.2))
	for stamp in [0.12, 0.25, 0.4, 0.55, 0.75, 1.0, 1.4, 2.5]:
		# Shoot on the sim's own clock (PNG saves stall real frames).
		while true:
			var d0: Dictionary = (foes[1] as Node).get("_ds")
			if d0.is_empty() or float(d0.get("t", 0.0)) >= stamp:
				break
			await process_frame
		await _shot("d%03d" % int(stamp * 100.0))
		for k in 4:
			var ds: Dictionary = (foes[k] as Node).get("_ds")
			var v := (foes[k] as Node).get_node("Visual") as Node3D
			print("DBG %d t=%.2f theta=%s omega=%s rotx=%.2f proc=%s ts=%.2f" % [k, stamp, str(ds.get("theta")), str(ds.get("omega")), v.rotation.x, str((foes[k] as Node).is_processing()), Engine.time_scale])
	# Low angle on the settled bodies.
	cam.global_position = Vector3(-6.5, 1.1, 4.5)
	cam.look_at(Vector3(0.0, 0.2, 1.2))
	await _wait(3)
	await _shot("d_settled_low")
	quit(0)
