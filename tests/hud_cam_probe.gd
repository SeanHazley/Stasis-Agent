extends SceneTree

## Dev helper: free-orbit camera (Nocturne holds his facing while idle, turns to aim) and
## screenshots of the compact bottom-left HUD. Run windowed:
##   godot --path . --resolution 1280x720 -s tests/hud_cam_probe.gd -- <shot_dir>

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"

var _main: Node
var _m: Node
var _fails: Array[String] = []
var _save_backup := ""
var _out := ""


func _initialize() -> void:
	RunCfg.intro_completed = true
	# Keep stray keystrokes from whatever else is being typed out of the test window.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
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
		var p := _player()
		if p:
			p.set("health", 100.0)


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await _wait(1)


func _player() -> Node3D:
	return get_first_node_in_group("player") as Node3D


func _check(ok: bool, msg: String) -> void:
	print("HUDCAM CHECK %s %s" % ["ok  " if ok else "FAIL", msg])
	if not ok:
		_fails.append(msg)


func _shot(name: String) -> void:
	if _out.is_empty():
		return
	await _wait(3)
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
	await _wait(30)
	var p := _player()
	for e in get_nodes_in_group("enemy"):
		e.set_physics_process(false)
	p.set("yaw", 0.0)
	await _secs(1.5)
	var body0 := float(p.get("_body_yaw_world"))
	await _shot("h01_idle")
	# Orbit the camera 120 degrees around him while idle.
	for i in 60:
		p.set("yaw", deg_to_rad(120.0) * float(i + 1) / 60.0)
		await _wait(1)
	await _secs(1.2)
	var body1 := float(p.get("_body_yaw_world"))
	_check(absf(wrapf(body1 - body0, -PI, PI)) < deg_to_rad(4.0), "idle: orbiting the camera 120 deg leaves Nocturne's facing alone (moved %.1f deg)" % rad_to_deg(wrapf(body1 - body0, -PI, PI)))
	await _shot("h02_orbit_front")
	# Crouched and idle: still holds.
	p.set("crouching", true)
	p.call("_update_collider_height")
	await _secs(0.8)
	for i in 40:
		p.set("yaw", deg_to_rad(120.0) - deg_to_rad(80.0) * float(i + 1) / 40.0)
		await _wait(1)
	await _secs(1.0)
	var body2 := float(p.get("_body_yaw_world"))
	_check(absf(wrapf(body2 - body1, -PI, PI)) < deg_to_rad(4.0), "crouched idle: orbit leaves facing alone (moved %.1f deg)" % rad_to_deg(wrapf(body2 - body1, -PI, PI)))
	await _shot("h03_crouched_hud")
	p.set("crouching", false)
	p.call("_update_collider_height")
	# Aiming squares him up to the camera.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Input.action_press("aim")
	await _secs(1.2)
	var yaw_now := float(p.get("yaw"))
	var body3 := float(p.get("_body_yaw_world"))
	Input.action_release("aim")
	_check(absf(wrapf(body3 - yaw_now, -PI, PI)) < deg_to_rad(20.0), "aiming turns him to the camera (off by %.1f deg)" % rad_to_deg(wrapf(body3 - yaw_now, -PI, PI)))
	# HUD states: second gun, execute ready, low mag + reloading.
	p.call("collect_story_weapon", "smg") if p.has_method("collect_story_weapon") else null
	p.set("execute_gauge", 1.0)
	await _secs(0.4)
	await _shot("h04_hud_two_guns_exec")
	if p.has_method("equip_weapon"):
		p.call("equip_weapon", "pistol")
	await _secs(0.5)
	await _shot("h05_hud_pistol")
	# Pause menu on ESC.
	var hud := _m.get_node_or_null("HUD/Root")
	await _key(KEY_ESCAPE)
	_check(bool(hud.get("_pause_open")) and bool(p.get("menu_open")), "ESC opens the pause menu")
	var frozen_at: Vector3 = (p as Node3D).global_position
	await _secs(0.5)
	_check(paused, "pause freezes the world (tree paused)")
	_check((p as Node3D).global_position.distance_to(frozen_at) < 0.001, "player does not drift while paused")
	await _shot("h06_pause")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(str(hud.get("_pause_note")) == "GAME SAVED", "pause menu SAVE GAME saves (%s)" % str(hud.get("_pause_note")))
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(str(hud.get("_pause_view")) == "controls", "pause menu opens CONTROLS & SETTINGS")
	await _shot("h07_pause_controls")
	await _key(KEY_ESCAPE)
	_check(str(hud.get("_pause_view")) == "main" and bool(hud.get("_pause_open")), "ESC backs out of controls to the pause list")
	await _key(KEY_ESCAPE)
	_check(not bool(hud.get("_pause_open")) and not bool(p.get("menu_open")) and not paused, "ESC again resumes and unfreezes")
	await _secs(0.3)
	await _shot("h08_resumed_hud")
	print("HUDCAM_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails}))
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
	quit(0)


func _key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(2)
	var up := InputEventKey.new()
	up.keycode = k
	up.physical_keycode = k
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(2)
