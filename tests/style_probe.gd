extends SceneTree

const Checks = preload("res://tests/style_checks.gd")
const RunCfg = preload("res://scripts/run_config.gd")


var _main: Node


func _initialize() -> void:
	RunCfg.selected_story_level = "story_penthouse"
	RunCfg.selected_character = "vampire"
	RunCfg.intro_completed = true
	var packed := load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate()
	root.add_child(_main)
	call_deferred("_probe")


func _probe() -> void:
	for i in 20:
		await process_frame
	_main.call("start_story_mode", "story_penthouse")
	_main.call("end_story_cutscene", true)
	for i in 30:
		await process_frame
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	var report: Dictionary = Checks.inspect(_main)
	print("STYLE_PROBE " + JSON.stringify(report))
	quit(0 if bool(report.get("pass", false)) else 1)
