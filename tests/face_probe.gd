extends SceneTree

## Dev helper: close-up renders of the operative's head (for headgear work).
## Run windowed:  godot --path . -s tests/face_probe.gd -- <out_dir>

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	RunCfg.intro_completed = false
	RunCfg.selected_story_level = "story_penthouse"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	await _wait(60)
	var player: Node = get_first_node_in_group("player")
	var head: Node3D = player.get("_head_mesh")
	var cam := Camera3D.new()
	cam.fov = 32.0
	root.add_child(cam)
	cam.make_current()
	var views := {"face_front": Vector3(0.0, 0.02, -0.75), "face_three_quarter": Vector3(0.5, 0.06, -0.55), "face_side": Vector3(0.72, 0.03, -0.12)}
	for view_name in views:
		var hp := head.global_position + Vector3(0.0, 0.03, 0.0)
		var basis := head.global_transform.basis
		cam.global_position = hp + basis * (views[view_name] as Vector3)
		cam.look_at(hp, Vector3.UP)
		await _wait(4)
		var img := root.get_texture().get_image()
		img.save_png(_out.path_join(str(view_name) + ".png"))
		print("SHOT ", view_name)
	quit(0)
