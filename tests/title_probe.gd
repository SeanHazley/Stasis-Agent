extends SceneTree

## Dev helper: title sequence and main menu frames. Windowed:
##   godot --path . --resolution 1600x900 -s tests/title_probe.gd -- <outdir>

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://title_shots"
	DirAccess.make_dir_recursive_absolute(_out)
	RunCfg.intro_completed = false
	RunCfg.selected_story_level = "story_penthouse"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	await _wait(2)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("SHOT ", name)


func _at(mm: Node, t: float, name: String) -> void:
	mm.set("_stage_t", t)
	await _shot(name)


func _run() -> void:
	var hud := _main.get_node("HUD/Root")
	await _wait(40)
	var mm: Node = hud.get("_main_menu")
	await _at(mm, 0.7, "t01_intro_trail")
	await _at(mm, 1.30, "t02_intro_settling")
	await _at(mm, 1.75, "t03_freeze_pulse")
	mm.call("advance_intro", 5.0)
	await _wait(40)
	await _shot("t04_press_any")
	mm.call("confirm_press_any")
	mm.set("_stage_t", 0.25)
	await _shot("t05_to_menu")
	mm.call("advance_intro", 1.0)
	await _wait(30)
	await _shot("t06_menu_root")
	mm.call("_go_page", "story")
	await _wait(20)
	await _shot("t07_menu_story")
	mm.set("_story_index", RunCfg.STORY_ORDER.size() - 1)
	await _wait(30)
	await _shot("t08_menu_story_last")
	mm.call("_back")
	mm.call("_go_page", "controls")
	await _wait(20)
	await _shot("t09_controls")
	quit(0)
