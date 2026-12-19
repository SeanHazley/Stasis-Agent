extends SceneTree

## Dev helper: screenshots a story gun pickup from a few steps away and from close up
## (prompt showing), to judge how pickups read.
##   godot --path . --resolution 1280x720 -s tests/pickup_look_probe.gd -- <shot_dir>

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"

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
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
		var p := get_first_node_in_group("player")
		if p:
			p.set("health", 100.0)
		for e in get_nodes_in_group("enemy"):
			(e as Node).set_physics_process(false)
			(e as Node).set_process(false)


func _tp(pos: Vector3, yaw: float) -> void:
	var p := get_first_node_in_group("player") as Node3D
	p.global_position = pos
	p.set("velocity", Vector3.ZERO)
	p.set("_prev_phys_pos", pos)
	p.set("_curr_phys_pos", pos)
	p.set("yaw", yaw)
	p.set("pitch", -0.12)


func _shot(name: String) -> void:
	if not _out.is_empty():
		root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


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
	var p := get_first_node_in_group("player") as Node3D
	var pk: Node3D = null
	for n in get_nodes_in_group("story_pickup"):
		if n is Node3D and str(n.get("weapon_id")) != "pistol":
			pk = n
			break
	if pk == null:
		for n in get_nodes_in_group("story_pickup"):
			pk = n
			break
	print("PICKUP_LOOK ", pk.get("weapon_id") if pk else "none", " ", pk.global_position if pk else Vector3.ZERO)
	if pk:
		# Camera looks down -Z at yaw 0, so stand on +Z of the gun.
		var at := pk.global_position
		_tp(at + Vector3(0.0, 0.0, 5.5), 0.0)
		await _wait(40)
		_shot("k1_far")
		_tp(at + Vector3(0.0, 0.0, 1.3), 0.0)
		await _wait(40)
		_shot("k2_near")
		_tp(at + Vector3(1.0, 0.0, 0.9), deg_to_rad(40.0))
		await _wait(30)
		_shot("k3_near_side")
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
