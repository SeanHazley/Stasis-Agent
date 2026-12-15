extends SceneTree

## Dev helper: all hostile types side by side, a close-up, and the new-threat
## banner. Windowed:
##   godot --path . --resolution 1280x720 -s tests/kinds_probe.gd -- <outdir>

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://kind_shots"
	DirAccess.make_dir_recursive_absolute(_out)
	RunCfg.intro_completed = true
	RunCfg.selected_env = "dockyard"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	await _wait(2)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("SHOT ", name)


func _run() -> void:
	await _wait(30)
	_main.call("start_run")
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
	cam.fov = 50.0
	cam.global_position = Vector3(0.0, 1.8, 8.0)
	cam.look_at(Vector3(0.0, 1.1, 1.0))
	cam.make_current()
	var scene := load("res://scenes/enemy.tscn") as PackedScene
	var kinds := ["rifleman", "grenadier", "breacher", "marksman", "juggernaut"]
	var made: Array = []
	for i in kinds.size():
		var e := scene.instantiate() as Node3D
		_main.add_child(e)
		e.global_position = Vector3(-5.0 + float(i) * 2.5, 0.0, 1.0)
		e.call("configure", 4, false, kinds[i])
		e.call("face_point", Vector3(e.global_position.x, 0.0, 8.0))
		e.set_physics_process(false)
		made.append(e)
	await _wait(20)
	await _shot("k01_lineup")
	cam.global_position = Vector3(3.2, 1.9, 3.6)
	cam.look_at(Vector3(4.2, 1.5, 1.0))
	cam.fov = 40.0
	await _shot("k02_close_marks_jugg")
	cam.global_position = Vector3(-1.0, 1.7, 3.4)
	cam.look_at(Vector3(0.0, 1.4, 1.0))
	await _shot("k03_close_breacher")
	# Knock the Juggernaut's helmet off.
	(made[4] as Node).call("take_precision_hit", Vector3(5.0, 1.6, 8.0))
	await _wait(40)
	cam.global_position = Vector3(3.6, 2.0, 4.2)
	cam.look_at(Vector3(5.0, 1.2, 1.0))
	await _shot("k04_jugg_helmet_off")
	# New-threat banner over live play.
	for e in made:
		(e as Node).queue_free()
	cam.queue_free()
	p.visible = true
	p.set_physics_process(true)
	p.set_process(true)
	hud.visible = true
	_main.set("wave", 4)
	_main.set("_seen_kinds", {"breacher": true, "grenadier": true})
	_main.call("_spawn_wave")
	await _wait(70)
	await _shot("k05_threat_banner")
	quit(0)
