extends SceneTree

## Dev helper: renders key screens to PNGs. Run windowed (not headless):
##   godot --path . -s tests/screenshot_probe.gd -- <out_dir>

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	RunCfg.intro_completed = false
	RunCfg.selected_env = "dockyard"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	await _wait(2)
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("SHOT ", name)


func _run() -> void:
	var hud := _main.get_node("HUD/Root")
	await _wait(40)
	await _shot("01_intro")
	var mm: Node = hud.get("_main_menu")
	mm.call("advance_intro", 5.0)
	await _wait(30)
	await _shot("02_press_any")
	mm.call("confirm_press_any")
	mm.call("advance_intro", 1.0)
	await _wait(30)
	await _shot("03_menu_root")
	mm.call("_activate_root", "new")
	await _wait(20)
	await _shot("04_menu_deploy")
	mm.call("_select_env", "citadel")
	await _wait(30)
	await _shot("04b_citadel")
	mm.call("_select_env", "foundry")
	await _wait(30)
	await _shot("04c_foundry")
	mm.call("_select_env", "dockyard")
	await _wait(10)
	mm.call("_go_page", "operative")
	mm.call("_switch_menu_tab", 1)
	await _wait(20)
	await _shot("05_menu_operative")
	mm.call("_switch_menu_tab", 2)
	await _wait(10)
	await _shot("06_menu_tailor")
	mm.call("_go_page", "records")
	await _wait(20)
	await _shot("07_menu_records")
	mm.call("_go_page", "root")
	mm.set("root_index", 2)
	await _wait(10)
	await _shot("07a_menu_root_tutorial")
	mm.call("_go_page", "tutorial")
	await _wait(20)
	await _shot("07b_menu_tutorial")
	_main.call("start_run")
	await _wait(20)
	await _shot("08_wave_banner")
	await _wait(200)
	await _shot("09_gameplay")
	var player: Node = get_first_node_in_group("player")
	Input.action_press("move_right")
	Input.action_press("sprint")
	await _wait(40)
	await _shot("09a_sprint_side")
	Input.action_release("sprint")
	Input.action_press("move_forward")
	await _wait(30)
	await _shot("09b_walk_diag")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	await _wait(45)
	await _shot("09c_settled")
	# Cover: drop a waist-high crate in front of the operative and duck behind it.
	var fwd: Vector3 = player.call("_planar_forward")
	var crate := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(2.4, 1.1, 0.9)
	cshape.shape = cbox
	crate.add_child(cshape)
	var cmesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = cbox.size
	cmesh.mesh = bm
	crate.add_child(cmesh)
	_main.add_child(crate)
	crate.global_position = player.global_position + fwd * 1.3 + Vector3(0, 0.55, 0)
	crate.look_at(crate.global_position + fwd, Vector3.UP)
	await _wait(3)
	player.call("try_enter_cover")
	await _wait(40)
	await _shot("09d_cover_low")
	player.set("yaw", float(player.get("yaw")) + 1.2)
	await _wait(20)
	await _shot("09e_cover_low_side")
	player.set("_cover_peek_t", 100.0)
	await _wait(25)
	await _shot("09f_cover_peek_side")
	player.set("yaw", float(player.get("yaw")) - 1.2)
	await _wait(25)
	await _shot("09g_cover_peek")
	player.set("yaw", float(player.get("yaw")) + 1.2)
	player.set("_cover_peek_t", 0.0)
	player.call("exit_cover")
	await _wait(20)
	# Execute: line three hostiles up in front of the operative, mark, fire.
	var fwd2: Vector3 = player.call("_planar_forward")
	var right2: Vector3 = player.call("_planar_right")
	var foes: Array = []
	for n in get_nodes_in_group("enemy"):
		if not bool(n.get("dead")):
			foes.append(n)
	var slots := [Vector3(-2.6, 0, 0), Vector3(0.4, 0, 0), Vector3(3.2, 0, 0)]
	for i in mini(3, foes.size()):
		var e: Node3D = foes[i]
		var off: Vector3 = slots[i]
		e.global_position = player.global_position + fwd2 * (7.0 + float(i)) + right2 * off.x
		e.call("face_point", player.global_position)
	await _wait(5)
	for i in mini(3, foes.size()):
		player.call("mark_enemy", foes[i])
	player.set("execute_gauge", 1.0)
	await _wait(10)
	await _shot("17_marked")
	player.call("_try_execute")
	await _wait(8)
	await _shot("18_execute_intro")
	await _wait(18)
	await _shot("19_execute_mid")
	await _wait(30)
	await _shot("20_execute_late")
	await _wait(90)
	await _shot("21_execute_after")
	await _wait(200)
	await _shot("22_bodies_pools")
	if foes.size() > 3:
		var last: Node3D = foes[3]
		last.global_position = player.global_position + fwd2 * 5.0 + right2 * 1.0
		await _wait(3)
		last.call("take_body_hit", 500.0, player.global_position + Vector3(0, 1.4, 0), last.global_position + Vector3(0, 1.3, 0))
		await _wait(12)
		await _shot("23_body_kill_fall")
		await _wait(60)
		await _shot("24_body_kill_down")
	player.call("exit_cover")
	crate.queue_free()
	player.set("yaw", float(player.get("yaw")) - 1.2)
	await _wait(20)
	player.set("execute_gauge", 1.0)
	player.set("health", 42.0)
	await _wait(10)
	await _shot("10_gameplay_low")
	player.call("begin_shootdodge", Vector3(1, 0, 0))
	await _wait(25)
	await _shot("10b_timestop")
	player.call("notify_shootdodge_landed")
	player.call("stand_up")
	await _wait(30)
	hud.call("set_menu_open", true, 2)
	await _wait(10)
	await _shot("11_armory")
	hud.call("set_menu_open", true, 1)
	await _wait(5)
	await _shot("12_powers")
	hud.call("set_menu_open", true, 0)
	await _wait(5)
	await _shot("13_pause")
	hud.call("set_menu_open", true, 4)
	await _wait(5)
	await _shot("14_manual")
	hud.call("set_menu_open", false)
	_main.set("augment_choices", WeaponCatalog.roll_augments({}, ["pistol"], 3))
	_main.set("awaiting_augment", true)
	player.set("menu_open", true)
	await _wait(60)
	await _shot("15_draft")
	_main.call("choose_augment", 0)
	await _wait(10)
	player.set("_grace", 0.0)
	player.call("hurt", 500.0)
	await _wait(90)
	await _shot("16_dead")
	quit(0)
