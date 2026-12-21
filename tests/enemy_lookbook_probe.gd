extends SceneTree

## Dev helper: per-kind close-up "lookbook" of every hostile (full body 3/4 view,
## head close-up and back view). Windowed:
##   godot --path . --resolution 1280x720 -s tests/enemy_lookbook_probe.gd -- <outdir>

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://lookbook"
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
	await _wait(3)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("SHOT ", name)


func _run() -> void:
	await _wait(30)
	_main.call("start_story_mode", "story_penthouse")
	_main.call("end_story_cutscene", true)
	var _hud_root := _main.get_node_or_null("HUD/Root")
	if _hud_root and _hud_root.has_method("stop_story_cutscene"):
		_hud_root.call("stop_story_cutscene")
	await _wait(20)
	for n in get_nodes_in_group("enemy"):
		n.queue_free()
	await _wait(2)
	var hud := _main.get_node("HUD/Root") as CanvasItem
	hud.visible = false
	var p := get_first_node_in_group("player") as Node3D
	p.visible = false
	p.set_physics_process(false)
	p.set_process(false)
	var cam := Camera3D.new()
	_main.add_child(cam)
	cam.make_current()
	var scene := load("res://scenes/enemy.tscn") as PackedScene
	var kinds := ["rifleman", "grenadier", "breacher", "marksman", "juggernaut"]
	for i in kinds.size():
		var e := scene.instantiate() as Node3D
		_main.add_child(e)
		var base := Vector3(-6.0 + float(i) * 3.0, 0.0, 1.0)
		e.global_position = base
		e.call("configure", 4, false, kinds[i])
		e.call("face_point", Vector3(base.x, 0.0, 8.0))
		e.set_physics_process(false)
		await _wait(12)
		var s: float = e.get("body_scale")
		# Full body, three-quarter front.
		cam.fov = 38.0
		cam.global_position = base + Vector3(1.25, 1.25, 3.1) * s
		cam.look_at(base + Vector3(0.0, 1.0 * s, 0.0))
		await _shot("%s_body" % kinds[i])
		# Head / chest close-up.
		cam.fov = 30.0
		cam.global_position = base + Vector3(0.45, 1.75, 1.15) * s
		cam.look_at(base + Vector3(0.0, 1.45 * s, -0.05))
		await _shot("%s_close" % kinds[i])
		# Back three-quarter.
		cam.fov = 38.0
		cam.global_position = base + Vector3(-1.4, 1.4, -2.8) * s
		cam.look_at(base + Vector3(0.0, 1.0 * s, 0.0))
		await _shot("%s_back" % kinds[i])
		e.queue_free()
		await _wait(2)
	quit(0)
