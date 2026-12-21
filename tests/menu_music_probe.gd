extends SceneTree

## Dev helper: checks the title/menu theme plays on the title screen, fades out when a
## mission starts, and comes back on the main menu.
##   godot --path . -s tests/menu_music_probe.gd

const SAVE := "user://stasis_agent_save.json"

var _save_backup := ""
var _fails: Array[String] = []


func _initialize() -> void:
	if FileAccess.file_exists(SAVE):
		_save_backup = FileAccess.get_file_as_string(SAVE)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	call_deferred("_run")


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _music() -> AudioStreamPlayer:
	for n in root.find_children("MenuMusic", "AudioStreamPlayer", true, false):
		return n as AudioStreamPlayer
	return null


func _report(tag: String) -> Dictionary:
	var mu := _music()
	var d := {"tag": tag, "found": mu != null}
	if mu:
		d["playing"] = mu.playing
		d["db"] = snappedf(mu.volume_db, 0.1)
		d["pos"] = snappedf(mu.get_playback_position(), 0.01)
	print("MENU_MUSIC ", JSON.stringify(d))
	return d


func _run() -> void:
	await _secs(3.5)
	var a := _report("title")
	if not bool(a.get("playing", false)) or float(a.get("db", -80.0)) < -20.0:
		_fails.append("not playing on title")
	var m := get_first_node_in_group("match")
	m.call("start_story_mode", "story_penthouse")
	await _secs(2.5)
	var b := _report("in_mission")
	if bool(b.get("playing", true)):
		_fails.append("still playing in mission")
	m.call("return_to_main_menu")
	await _secs(3.0)
	var c := _report("back_to_menu")
	if not bool(c.get("playing", false)):
		_fails.append("not playing back on menu")
	var mu := _music()
	if mu:
		var st := mu.stream as AudioStreamOggVorbis
		print("MENU_MUSIC loop ", st.loop, " offset ", st.loop_offset, " length ", snappedf(st.get_length(), 0.01))
	print("MENU_MUSIC_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails}))
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
