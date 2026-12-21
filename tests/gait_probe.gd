extends SceneTree

## Dev helper: side-view filmstrips of Nocturne standing, walking and sprinting, for
## judging his stance and gait. Guards are frozen and the HUD hidden.
##   godot --path . --resolution 1280x720 -s tests/gait_probe.gd -- <shot_dir>

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"

var _out := ""
var _save_backup := ""
var _cam: Camera3D
var _p: Node3D
var _cam_off := Vector3(3.4, 1.0, 0.0)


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


func _frame() -> void:
	await process_frame
	if _p:
		_p.set("health", 100.0)
		if _cam:
			_cam.global_position = _p.global_position + _cam_off
			_cam.look_at(_p.global_position + Vector3(0.0, 0.95, 0.0), Vector3.UP)
			_cam.make_current()
	for e in get_nodes_in_group("enemy"):
		(e as Node).set_physics_process(false)
		(e as Node).set_process(false)


func _wait(n: int) -> void:
	for i in n:
		await _frame()


func _shot(name: String) -> void:
	if not _out.is_empty():
		root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _tp(pos: Vector3, yaw: float) -> void:
	_p.global_position = pos
	_p.set("velocity", Vector3.ZERO)
	_p.set("_prev_phys_pos", pos)
	_p.set("_curr_phys_pos", pos)
	_p.set("yaw", yaw)
	_p.set("pitch", -0.05)


func _strip(prefix: String, sprint: bool) -> void:
	_tp(Vector3(2.0, 0.1, 44.0), 0.0) # face -Z, run down the ballroom
	await _wait(10)
	if sprint:
		Input.action_press("sprint")
	Input.action_press("move_forward")
	await _wait(55)
	# 12 frames spaced ~1/40 s apart cover a full stride or more.
	for i in 12:
		_shot("%s_%02d" % [prefix, i])
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 33:
			await _frame()
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(30)


func _run() -> void:
	await process_frame
	var m := get_first_node_in_group("match")
	m.call("start_story_mode", "story_penthouse")
	await process_frame
	var hud_root := m.get_node_or_null("HUD/Root")
	if hud_root and hud_root.has_method("stop_story_cutscene"):
		hud_root.call("stop_story_cutscene")
	m.call("end_story_cutscene", true)
	_p = get_first_node_in_group("player") as Node3D
	var hud := m.get_node_or_null("HUD")
	if hud is CanvasItem:
		(hud as CanvasItem).visible = false
	elif hud is CanvasLayer:
		(hud as CanvasLayer).visible = false
	_cam = Camera3D.new()
	_cam.fov = 40.0
	root.add_child(_cam)
	await _wait(20)
	_tp(Vector3(0.0, 0.1, 40.0), 0.0)
	_cam_off = Vector3(3.4, 1.0, 0.0)
	await _wait(80)
	_shot("idle_side")
	for k in ["_left_leg", "_right_leg", "_left_shin", "_right_shin", "_torso", "_pelvis"]:
		var n := _p.get(k) as Node3D
		print("GAIT_POSE ", k, " ", n.rotation_degrees if n else Vector3.ZERO)
	print("GAIT_POSE aiming ", _p.get("aiming"), " carry ", _p.get("_carry"), " crouch ", _p.get("crouch_blend"), " mv ", _p.get("_move_blend"), " in_cover ", _p.get("in_cover"))
	_cam_off = Vector3(2.0, 1.0, -2.6)
	await _wait(10)
	_shot("idle_front34")
	_cam_off = Vector3(0.0, 1.0, -3.6)
	await _wait(10)
	_shot("idle_front")
	_cam_off = Vector3(3.6, 1.0, 0.0)
	await _wait(10)
	await _strip("walk", false)
	await _strip("sprint", true)
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
