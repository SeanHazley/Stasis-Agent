extends SceneTree

## Dev helper: Nocturne steps in and strikes a guard with each melee style, captured
## from a side camera through wind-up, contact and the knock-down. Windowed:
##   godot --path . --resolution 1280x720 -s tests/melee_probe.gd -- <outdir>

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://melee_shots"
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
		var pl := get_first_node_in_group("player")
		if pl:
			pl.set("health", 100.0)


func _shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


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
	var cam := Camera3D.new()
	_main.add_child(cam)
	cam.fov = 50.0
	var results: Array[String] = []
	var styles := ["whip", "backhand", "hook", "butt"]
	for si in styles.size():
		var style: String = styles[si]
		if style == "butt":
			var ow: Array[String] = ["pistol", "rifle"]
			p.set("owned_weapons", ow)
			p.call("equip_weapon", "rifle")
		var foes: Array = []
		for n in get_nodes_in_group("enemy"):
			if not bool(n.get("dead")):
				foes.append(n)
		var base := Vector3(0.0, 0.1, 4.0)
		p.global_position = base
		p.set("_prev_phys_pos", base)
		p.set("_curr_phys_pos", base)
		p.set("yaw", 0.0)
		p.set("pitch", 0.0)
		var e := foes[0] as Node3D
		e.set_physics_process(true)
		for i in range(1, foes.size()):
			# Parked off-stage and frozen (off the map they would fall and die).
			(foes[i] as Node3D).global_position = Vector3(40.0 + float(i) * 2.0, 0.0, 40.0)
			(foes[i] as Node).set_physics_process(false)
			(foes[i] as Node).call("brace_for_melee", 60.0)
		e.global_position = base + Vector3(0.0, 0.0, -1.7)
		e.call("face_point", base)
		e.call("brace_for_melee", 3.0)
		cam.global_position = base + Vector3(3.6, 1.5, -0.9)
		cam.look_at(base + Vector3(0.0, 1.1, -0.9))
		cam.make_current()
		await _wait(20)
		p.set("_last_melee_style", "")
		var ok: bool = p.call("try_takedown")
		p.set("_melee_style", style)
		var stamps := [0.07, 0.15, 0.2, 0.235, 0.33, 0.55]
		for st in stamps:
			while float(p.get("_melee_t")) >= 0.0 and float(p.get("_melee_t")) < st:
				await process_frame
			await _shot("m%d_%s_%03d" % [si, style, int(st * 1000.0)])
		await _wait(50)
		await _shot("m%d_%s_down" % [si, style])
		results.append("%s ok=%s dead=%s dist=%.2f" % [style, str(ok), str(e.get("dead")), p.global_position.distance_to(e.global_position)])
		await _wait(10)
	# Shoulder swap.
	cam.clear_current()
	var before := float(p.get("_cam_shoulder_x"))
	var ev := InputEventAction.new()
	ev.action = "swap_shoulder"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(40)
	var after := float(p.get("_cam_shoulder_x"))
	await _shot("shoulder_left")
	var leaping := bool(p.call("is_leaping"))
	print("MELEE_PROBE ", JSON.stringify({"results": results, "shoulder_before": before, "shoulder_after": after, "mmb_leap": leaping}))
	quit()
