extends SceneTree

## Visual verification probe: captures full-window 1280x720 PNG screenshots for:
## - Overcoat standing (front, 3/4, back) + mid-sprint (behind gameplay cam, side profile)
## - Smooth cover (low crouch, low aim peek, high-cover edge lean)
## - All 4 multi-chamber maps (Dockyard combat + open gate advance HUD + Ch2 warehouse,
##   Citadel, Foundry, Rooftop)
##
## Run windowed:
##   godot --path . --resolution 1280x720 -s tests/verify_visuals_probe.gd -- <out_dir>

const RunCfg := preload("res://scripts/run_config.gd")

var _main: Node
var _out := "user://verify_shots"
var _mode := "all"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_mode = args[1]
	DirAccess.make_dir_recursive_absolute(_out)
	RunCfg.intro_completed = true
	RunCfg.selected_env = "dockyard"
	RunCfg.selected_character = "vampire"
	RunCfg.reset_character()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for _i in frames:
		await process_frame


func _wait_phys(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _shot(name: String) -> void:
	await _wait(3)
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())


func _player() -> CharacterBody3D:
	return get_first_node_in_group("player") as CharacterBody3D


func _alive_enemies() -> Array:
	var out: Array = []
	for n in get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not bool(n.get("dead")):
			out.append(n)
	return out


func _release_inputs() -> void:
	for act in ["move_forward", "move_back", "move_left", "move_right", "sprint", "aim", "cover", "crouch"]:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func _start_env(env_id: String) -> void:
	_release_inputs()
	RunCfg.selected_env = env_id
	_main.call("start_run")
	await _wait_phys(15)
	await _wait(12)
	_main = current_scene
	var p := _player()
	if p:
		p.set("_grace", 999.0)
		p.set("health", 100.0)


func _run() -> void:
	await _wait(25)

	if _mode == "high_cover_only":
		await _start_env("dockyard")
		await _capture_high_cover_lean_shot()
		_release_inputs()
		print("VERIFY_VISUALS_DONE")
		quit(0)
		return

	# 1. OVERCOAT SHOTS (Citadel bright sunlit daylight so dark coat fabric & open front silhouette read with maximum clarity!)
	await _start_env("citadel")
	await _capture_overcoat_views()

	# 2. DOCKYARD: Ch0 live combat + smooth cover/peek/high-lean + gate unlock advance HUD + Ch2 warehouse
	await _start_env("dockyard")
	await _capture_dockyard_and_cover()

	# 3. CITADEL: Multi-chamber architectural vista + combat HUD
	await _start_env("citadel")
	await _capture_map_chamber_tour("citadel", 1, 2)

	# 4. FOUNDRY: Multi-chamber architectural vista + combat HUD
	await _start_env("foundry")
	await _capture_map_chamber_tour("foundry", 1, 2)

	# 5. ROOFTOP: Multi-chamber architectural vista + combat HUD
	await _start_env("rooftop")
	await _capture_map_chamber_tour("rooftop", 2, 3)

	_release_inputs()
	print("VERIFY_VISUALS_DONE")
	quit(0)


func _capture_overcoat_views() -> void:
	var p := _player()
	var hud := _main.get_node("HUD/Root") as CanvasItem
	hud.visible = false
	for e in _alive_enemies():
		e.set_physics_process(false)
		(e as Node3D).global_position = Vector3(12.0, 0.0, -7.0)

	# Open sunlit center of Citadel Ch0
	p.global_position = Vector3(0.0, 0.05, 13.0)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	p.set("pitch", 0.0)
	await _wait_phys(35)

	var cam := Camera3D.new()
	cam.fov = 38.0
	_main.add_child(cam)
	cam.make_current()

	var base := p.global_position
	# Standing front (-Z is player forward!)
	cam.global_position = base + Vector3(0.0, 1.05, -2.85)
	cam.look_at(base + Vector3(0.0, 0.96, 0.0), Vector3.UP)
	await _shot("01_coat_standing_front")

	# Standing 3/4 front-right
	cam.global_position = base + Vector3(1.85, 1.12, -2.15)
	cam.look_at(base + Vector3(0.0, 0.96, 0.0), Vector3.UP)
	await _shot("02_coat_standing_3q")

	# Standing back (+Z is player back!)
	cam.global_position = base + Vector3(0.25, 1.08, 2.85)
	cam.look_at(base + Vector3(0.0, 0.96, 0.0), Vector3.UP)
	await _shot("03_coat_standing_back")

	# Sprint forward from behind (live 3rd-person gameplay angle!)
	p.global_position = Vector3(0.0, 0.05, 15.5)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	var player_cam := p.get_node_or_null("Camera3D") as Camera3D
	if player_cam:
		player_cam.make_current()
	hud.visible = true
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _wait_phys(34)
	await _shot("04_coat_sprint_behind_gameplay")
	var coat_tail := p.get("_coat_tail") as Node3D
	if coat_tail:
		print("SPRINT_COAT_ROT=", coat_tail.rotation_degrees)

	# Sprint side profile (crystal clear side silhouette showing backward billow + free legs!)
	hud.visible = false
	p.global_position = Vector3(0.0, 0.05, 15.5)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	cam.make_current()
	for _i in 32:
		await _wait_phys(1)
		var pp := p.global_position
		cam.global_position = pp + Vector3(2.85, 1.02, 0.25)
		cam.look_at(pp + Vector3(0.0, 0.92, -0.10), Vector3.UP)
	await _shot("05_coat_sprint_side")

	# Sprint rear 3/4 closeup
	for _i in 8:
		await _wait_phys(1)
		var pp2 := p.global_position
		cam.global_position = pp2 + Vector3(1.55, 1.15, 2.35)
		cam.look_at(pp2 + Vector3(0.0, 0.92, 0.0), Vector3.UP)
	await _shot("06_coat_sprint_rear_3q")

	_release_inputs()
	cam.queue_free()
	if player_cam:
		player_cam.make_current()
	hud.visible = true
	await _wait_phys(10)


func _capture_high_cover_lean_shot() -> void:
	var p := _player()
	await _wait(40)
	for e in _alive_enemies():
		e.set_physics_process(false)
		(e as Node3D).global_position = Vector3(4.8, 0.0, -7.0)
	var holder := Node3D.new()
	_main.add_child(holder)
	ArenaProps.dockyard_cargo_rack(holder, Vector3(4.8, 0.0, 5.2), 2.4, 1.35, 2.55, 0.0, true)
	await _wait_phys(4)
	p.global_position = Vector3(5.65, 0.08, 7.2)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	p.set("pitch", -0.04)
	await _wait_phys(2)
	p.call("try_enter_cover")
	await _wait_phys(38)
	Input.action_press("move_right")
	await _wait_phys(16)
	Input.action_release("move_right")
	Input.action_press("aim")
	await _wait_phys(28)
	await _shot("10_cover_high_edge_lean")
	Input.action_release("aim")
	p.call("exit_cover")
	holder.queue_free()


func _capture_dockyard_and_cover() -> void:
	var p := _player()
	# Let wave banner settle slightly, show live Ch0 combat with HUD + varied Dockyard props
	await _wait(80)
	p.global_position = Vector3(0.0, 0.08, 13.5)
	p.set("yaw", 0.0)
	p.set("pitch", -0.06)
	await _wait_phys(12)
	await _shot("07_dockyard_ch0_combat")

	# Pause enemies for clean cover demonstration shots on a real Dockyard L-barricade + tall pillar
	for e in _alive_enemies():
		e.set_physics_process(false)
		(e as Node3D).global_position = Vector3(0.0, 0.0, -7.0)

	var holder := Node3D.new()
	_main.add_child(holder)
	ArenaProps.l_barricade(holder, Vector3(0.0, 0.0, 5.2), 3.4, 2.4, 1.18, 0.0, "dockyard", true)
	ArenaProps.dockyard_cargo_rack(holder, Vector3(4.8, 0.0, 5.2), 2.4, 1.35, 2.55, 0.0, true)
	await _wait_phys(4)

	# Low cover glide-in & settled posture
	p.global_position = Vector3(0.2, 0.08, 7.6)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	p.set("pitch", -0.04)
	await _wait_phys(2)
	p.call("try_enter_cover")
	await _wait_phys(42)
	await _shot("08_cover_low_crouch")

	# Low cover smooth aim peek
	Input.action_press("aim")
	await _wait_phys(28)
	await _shot("09_cover_low_peek")
	Input.action_release("aim")
	await _wait_phys(12)
	p.call("exit_cover")
	await _wait_phys(10)

	# High cover edge lean around 2.55m Dockyard cargo rack
	p.global_position = Vector3(5.65, 0.08, 7.2)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	p.set("pitch", -0.04)
	await _wait_phys(2)
	p.call("try_enter_cover")
	await _wait_phys(38)
	Input.action_press("move_right")
	await _wait_phys(16)
	Input.action_release("move_right")
	Input.action_press("aim")
	await _wait_phys(28)
	await _shot("10_cover_high_edge_lean")
	Input.action_release("aim")
	p.call("exit_cover")
	holder.queue_free()
	await _wait_phys(5)

	# Clear Ch0 -> pick augment -> open Gate 0 -> capture "SECTOR CLEARED / ADVANCE TO CONTAINER CANYON" + open gate + HUD radar/waypoint!
	for e in _alive_enemies():
		e.call("execute_headshot", p.global_position)
	for _w in 220:
		if bool(_main.get("awaiting_augment")):
			break
		await _wait_phys(1)
	if bool(_main.get("awaiting_augment")):
		_main.call("choose_augment", 0)
	await _wait(50)
	# Frame open Gate 0 clearly in Dockyard Ch0 looking north (-Z) toward Container Canyon
	p.global_position = Vector3(0.0, 0.08, -2.5)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	p.set("pitch", -0.04)
	await _wait_phys(15)
	await _shot("11_dockyard_gate_open_advance_hud")

	# Walk through Gate 0 into Ch1 Container Canyon to trigger Wave 2, then clear -> unlock Ch2 Crane Warehouse
	await _advance_to_chamber(1)
	await _shot("12_dockyard_ch1_canyon_combat")
	await _clear_and_unlock_next()
	await _advance_to_chamber(2)
	await _shot("13_dockyard_ch2_warehouse_combat")


func _advance_to_chamber(target_idx: int) -> void:
	var p := _player()
	var chambers: Array = _main.get("chambers")
	var ch: Dictionary = chambers[target_idx]
	var trig: Rect2 = ch["trigger"]
	var tc := Vector3(trig.position.x + trig.size.x * 0.5, 0.08, trig.position.y + trig.size.y * 0.5)
	p.global_position = tc
	p.velocity = Vector3.ZERO
	# Face toward chamber center
	var cen: Vector3 = ch["center"]
	var d := cen - tc
	d.y = 0.0
	if d.length() > 0.2:
		p.set("yaw", atan2(-d.x, -d.z))
	p.set("pitch", -0.06)
	await _wait_phys(25)
	await _wait(18)


func _clear_and_unlock_next() -> void:
	var p := _player()
	for e in _alive_enemies():
		e.call("execute_headshot", p.global_position)
	for _w in 220:
		if bool(_main.get("awaiting_augment")):
			break
		await _wait_phys(1)
	if bool(_main.get("awaiting_augment")):
		_main.call("choose_augment", 0)
	await _wait(45)


func _capture_map_chamber_tour(env_id: String, shot_ch_a: int, shot_ch_b: int) -> void:
	var p := _player()
	# Unlock through to shot_ch_b so we can show deep chambers + open gates + varied theme obstacles
	for step_idx in range(shot_ch_b):
		await _clear_and_unlock_next()
		await _advance_to_chamber(step_idx + 1)
		if step_idx + 1 == shot_ch_a:
			await _shot("14_%s_ch%d" % [env_id, shot_ch_a])
		if step_idx + 1 == shot_ch_b:
			await _shot("15_%s_ch%d" % [env_id, shot_ch_b])
	# Also capture an elevated wide architectural overview shot of the multi-chamber layout (HUD hidden)
	var hud := _main.get_node("HUD/Root") as CanvasItem
	hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 56.0
	_main.add_child(cam)
	cam.make_current()
	var chambers: Array = _main.get("chambers")
	var ch_b: Dictionary = chambers[shot_ch_b]
	var cen_b: Vector3 = ch_b["center"]
	var map_b: Rect2 = _main.call("get_map_bounds")
	# Position wide camera inside/above open vista depending on ceiling
	if env_id == "citadel" or env_id == "rooftop":
		var mid := Vector3(map_b.position.x + map_b.size.x * 0.5, 0.0, map_b.position.y + map_b.size.y * 0.5)
		cam.global_position = mid + Vector3(24.0, 34.0, 26.0)
		cam.look_at(mid, Vector3.UP)
	else:
		# Indoor ceiling (~6m): wide dramatic interior corner shot of deep chamber
		var cb: Rect2 = ch_b["bounds"]
		cam.global_position = Vector3(cb.position.x + 2.0, 4.6, cb.position.y + cb.size.y - 2.0)
		cam.look_at(cen_b + Vector3(0.0, 1.0, -3.0), Vector3.UP)
	await _shot("16_%s_overview" % env_id)
	cam.queue_free()
	var player_cam := p.get_node_or_null("Camera3D") as Camera3D
	if player_cam:
		player_cam.make_current()
	hud.visible = true
