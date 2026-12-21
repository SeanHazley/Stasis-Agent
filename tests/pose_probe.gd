extends SceneTree

## Dev helper: Nocturne's stances from fixed side / three-quarter cameras: idle carry and
## aim with the pistol, rifle, SMG and shotgun, crouch, and low cover (tucked and peeking) behind a
## box, with head-vs-cover heights printed. Windowed:
##   godot --path . --resolution 1280x720 -s tests/pose_probe.gd -- <outdir> [cover_height]

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := ""
var _cover_h := 1.0
var _cam: Camera3D
var _fails: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://pose_shots"
	if args.size() > 1:
		_cover_h = float(args[1])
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


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await _wait(1)


func _shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _check(ok: bool, msg: String) -> void:
	print("POSE CHECK %s %s" % ["ok  " if ok else "FAIL", msg])
	if not ok:
		_fails.append(msg)


func _head_top(p: Node3D) -> float:
	var head := p.get_node_or_null("Body/Pelvis/Torso/Head") as Node3D
	if head == null:
		head = _find(p, "Head") as Node3D
	var top := -999.0
	for mi in _meshes(head):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		top = maxf(top, ab.end.y)
	return top


func _find(n: Node, nm: String) -> Node:
	if n.name == nm:
		return n
	for c in n.get_children():
		var f := _find(c, nm)
		if f:
			return f
	return null


func _meshes(n: Node) -> Array:
	var out: Array = []
	if n == null:
		return out
	if n is MeshInstance3D and (n as MeshInstance3D).visible:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


func _views(p: Node3D, tag: String, look_h: float = 1.1) -> void:
	var base := p.global_position
	_cam.global_position = base + Vector3(3.2, look_h + 0.25, 0.0)
	_cam.look_at(base + Vector3(0.0, look_h, 0.0))
	_cam.make_current()
	await _wait(2)
	await _shot(tag + "_side")
	_cam.global_position = base + Vector3(1.9, look_h + 0.45, -2.6)
	_cam.look_at(base + Vector3(0.0, look_h, 0.0))
	await _wait(2)
	await _shot(tag + "_front34")
	_cam.clear_current()
	await _wait(2)
	await _shot(tag + "_game")


func _run() -> void:
	await _wait(30)
	_main.call("start_story_mode", "story_penthouse")
	_main.call("end_story_cutscene", true)
	var _hud_root := _main.get_node_or_null("HUD/Root")
	if _hud_root and _hud_root.has_method("stop_story_cutscene"):
		_hud_root.call("stop_story_cutscene")
	await _wait(30)
	(_main.get_node("HUD/Root") as CanvasItem).visible = false
	for e in get_nodes_in_group("enemy"):
		(e as Node3D).global_position = Vector3(60.0, 0.0, 60.0)
		(e as Node).set_physics_process(false)
		(e as Node3D).visible = false
	var p := get_first_node_in_group("player") as Node3D
	var base := Vector3(0.0, 0.1, 4.0)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_main.add_child(_cam)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var ow: Array[String] = ["pistol", "smg", "shotgun", "rifle"]
	p.set("owned_weapons", ow)
	for wid in ["pistol", "rifle", "smg", "shotgun"]:
		if wid != "pistol":
			p.call("equip_weapon", wid)
		_place(p, base)
		await _secs(1.4)
		await _views(p, "%s_idle" % wid)
		Input.action_press("aim")
		await _secs(1.0)
		await _views(p, "%s_aim" % wid, 1.3)
		Input.action_release("aim")
		await _secs(0.6)
	p.call("equip_weapon", "pistol")

	# Crouch.
	_place(p, base)
	p.call("toggle_crouch")
	await _secs(1.2)
	await _views(p, "crouch", 0.8)
	p.call("toggle_crouch")
	await _secs(0.8)

	# Low cover: a box _cover_h tall, 2.4 m wide, right in front of him.
	var box := StaticBody3D.new()
	box.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, _cover_h, 0.7)
	cs.shape = bs
	box.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.36, 0.26)
	mi.material_override = mat
	box.add_child(mi)
	_main.add_child(box)
	var floor_y := base.y - 0.1
	box.global_position = Vector3(base.x, floor_y + _cover_h * 0.5, base.z - 1.15)
	_place(p, base)
	await _wait(4)
	var ok: bool = p.call("try_enter_cover")
	_check(ok, "Q finds the %.2f m box as cover" % _cover_h)
	await _secs(1.6)
	var top := floor_y + _cover_h
	var head := _head_top(p)
	_check(head < top - 0.02, "tucked: head below the cover top (head %.2f, cover %.2f)" % [head, top])
	print("POSE tuck head_top=%.3f cover_top=%.3f feet=%.3f" % [head, top, p.global_position.y])
	await _views(p, "cover_tuck", 0.7)
	Input.action_press("aim")
	await _secs(1.0)
	var head_peek := _head_top(p)
	print("POSE peek head_top=%.3f" % head_peek)
	_check(head_peek > top + 0.08, "peeking: head rises over the cover (head %.2f)" % head_peek)
	await _views(p, "cover_peek", 1.0)
	Input.action_release("aim")
	await _secs(0.6)
	print("POSE_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails}))
	quit()


func _place(p: Node3D, at: Vector3) -> void:
	if bool(p.get("in_cover")):
		p.call("exit_cover")
	p.global_position = at
	p.set("velocity", Vector3.ZERO)
	p.set("_prev_phys_pos", at)
	p.set("_curr_phys_pos", at)
	p.set("yaw", 0.0)
	p.set("pitch", 0.0)
