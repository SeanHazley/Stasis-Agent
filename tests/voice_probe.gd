extends SceneTree

## Dev helper: checks every briefing line has a voice clip and that the cutscene plays
## the right clip as each line opens, and stops it when the briefing closes.
##   godot --path . -s tests/voice_probe.gd

const RunCfg = preload("res://scripts/run_config.gd")
const Cut = preload("res://scripts/story_cutscene.gd")
const SAVE := "user://stasis_agent_save.json"

var _save_backup := ""
var _fails: Array[String] = []


func _initialize() -> void:
	RunCfg.intro_completed = true
	if FileAccess.file_exists(SAVE):
		_save_backup = FileAccess.get_file_as_string(SAVE)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	for set in [Cut.MISSION1_DIALOGUE, Cut.MISSION2_DIALOGUE, Cut.MISSION3_DIALOGUE]:
		for l in set:
			var v := str((l as Dictionary).get("voice", ""))
			if v.is_empty() or not ResourceLoader.exists("res://assets/voice/%s.ogg" % v):
				_fails.append("missing clip for: " + str((l as Dictionary).get("line", "")).left(30))
	await _wait(20)
	var m := get_first_node_in_group("match")
	m.call("start_story_mode", "story_penthouse")
	await _wait(30)
	var cut: Node = null
	for n in root.find_children("*", "Control", true, false):
		if n.has_method("get_line_count"):
			cut = n
	if cut == null or not bool(cut.call("is_active")):
		_fails.append("cutscene not active")
	else:
		var vo := cut.get_node("VoiceOver") as AudioStreamPlayer
		var count := int(cut.call("get_line_count"))
		for i in count:
			await _wait(10)
			var want := "m1_%02d" % (i + 1)
			var got := vo.stream.resource_path.get_file().get_basename() if vo.stream else ""
			print("VOICE line ", i, " playing=", vo.playing, " clip=", got)
			if got != want or not vo.playing:
				_fails.append("line %d: wanted %s got %s playing %s" % [i, want, got, vo.playing])
			cut.call("advance")
			cut.call("advance")
		await _wait(5)
		if vo.playing:
			_fails.append("voice still playing after briefing closed")
	print("VOICE_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails}))
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
