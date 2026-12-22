extends SceneTree

## Dev helper: the loadout screen, gun parts and the TAB objective. Pick a part:
##   screen     briefing, choosing guns and parts, deploy, save and load
##   retry      dying: straight back with the same guns, or via the loadout screen
##   objective  hidden until TAB, fades out by itself
##   stats      every part changes what it says it does; shots use the fitted stats
##   guns       pictures of every gun with every part
##   missions   pictures of the screen for all four missions
## godot --path . --resolution 1280x720 -s tests/loadout_probe.gd -- <shot_dir> <part>

const RunCfg = preload("res://scripts/run_config.gd")
const Loadout = preload("res://scripts/loadout.gd")
const SAVE := "user://stasis_agent_save.json"

var _m: Node
var _out := ""
## The player's own files, put back at the end.
var _kept := {}
var _fails: Array[String] = []


func _initialize() -> void:
	RunCfg.intro_completed = true
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	for f in [SAVE, Loadout.PATH]:
		if FileAccess.file_exists(f):
			_kept[f] = FileAccess.get_file_as_string(f)
			DirAccess.remove_absolute(f)
	change_scene_to_file("res://scenes/main.tscn")
	call_deferred("_run", args[1] if args.size() > 1 else "screen")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print("LOADOUT CHECK %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _shot(n: String) -> void:
	if _out.is_empty():
		return
	await _wait(3)
	root.get_texture().get_image().save_png(_out.path_join(n + ".png"))


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(2)


func _click(p: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = p
		e.global_position = p
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(2)


func _hud() -> Node:
	return current_scene.get_node("HUD/Root")


func _scr() -> Control:
	return _hud().get("_cutscene") as Control


func _player() -> Node:
	return get_first_node_in_group("player")


func _zone(id: String) -> Vector2:
	for z in _scr().get("_click_zones"):
		if str(z["id"]) == id:
			return _scr().get_viewport().get_final_transform() * (z["rect"] as Rect2).get_center()
	_check(false, "button '%s' is on the screen" % id)
	return Vector2.ZERO


func _start(level: String) -> void:
	_m.call("start_story_mode", level)
	await _wait(12)


func _run(part: String) -> void:
	await _wait(10)
	_m = current_scene
	await call("_part_" + part)
	for f in [SAVE, Loadout.PATH]:
		if _kept.has(f):
			var w := FileAccess.open(f, FileAccess.WRITE)
			w.store_string(str(_kept[f]))
			w.close()
		elif FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	print("LOADOUT PROBE [%s] %s %s" % [part, "PASS" if _fails.is_empty() else "FAIL", _fails])
	quit(0 if _fails.is_empty() else 1)


func _part_screen() -> void:
	await _start("story_rooftops")
	var s := _scr()
	_check(bool(s.call("is_active")) and bool(_m.get("cutscene_active")), "the loadout screen opens before the mission")
	_check(not FileAccess.file_exists(SAVE), "nothing is saved until he deploys")
	await _secs(0.8)
	await _shot("screen_1_briefing")
	_check(not str(s.call("get_current_speaker")).is_empty() and bool((s.get("_vo") as AudioStreamPlayer).playing), "the briefing plays with voices")
	await _key(KEY_SPACE)
	await _key(KEY_SPACE)
	_check(int(s.call("get_line_index")) == 1, "SPACE moves the briefing on")
	await _click(_zone("sidearm_next"))
	_check(Loadout.sidearm == "magnum", "arrow changes the sidearm")
	await _click(_zone("longarm_gun"))
	_check(Loadout.longarm == "shotgun", "clicking the name changes the longarm")
	await _click(_zone("longarm_muzzle"))
	_check(WeaponCatalog.part_in("shotgun", "muzzle", Loadout.fit_of("shotgun")) == "choke", "click fits a part")
	await _click(_zone("longarm_finish"), MOUSE_BUTTON_RIGHT)
	_check(WeaponCatalog.part_in("shotgun", "finish", Loadout.fit_of("shotgun")) == "crimson", "right click goes backwards")
	await _key(KEY_LEFT)
	_check(WeaponCatalog.part_in("shotgun", "finish", Loadout.fit_of("shotgun")) == "bone", "arrow keys change the selected part")
	await _click(_zone("longarm_mag"))
	_check(bool(s.call("is_active")) and int(s.call("get_line_index")) == 1, "changing guns leaves the briefing alone")
	await _shot("screen_2_changed")
	await _key(KEY_TAB)
	_check(bool(s.get("briefing_done")) and bool(s.call("is_active")), "TAB skips only the briefing")
	await _shot("screen_3_brief_done")
	await _key(KEY_ENTER)
	await _wait(4)
	var p := _player()
	_check(not bool(s.call("is_active")) and not bool(_m.get("cutscene_active")) and not bool(p.get("menu_open")), "ENTER deploys")
	_check(str(p.get("owned_weapons")) == str(["magnum", "shotgun"]) and str(p.get("equipped_weapon")) == "magnum", "he carries the chosen guns %s" % str(p.get("owned_weapons")))
	_check(int(p.call("get_mag_size", "shotgun")) == 9 and int(p.call("get_ammo_in_mag", "shotgun")) == 9, "extended tube holds 9 and starts full")
	_check(FileAccess.file_exists(SAVE), "the start of the mission is saved")
	p.call("equip_weapon", "shotgun")
	await _secs(0.6)
	await _shot("screen_4_in_play")
	(p.get("ammo_mag") as Dictionary)["shotgun"] = 8
	_m.call("save_current_game")
	Loadout.clear_active()
	_check(bool(_m.call("load_saved_game")), "save loads")
	await _wait(4)
	p = _player()
	_check(int(p.call("get_mag_size", "shotgun")) == 9 and int(p.call("get_ammo_in_mag", "shotgun")) == 8, "parts and ammo come back from the save")
	_check(not bool(_scr().call("is_active")), "continuing a save skips the screen")
	# Remembered next time, from disk.
	Loadout.sidearm = "pistol"
	Loadout.builds = {}
	Loadout._loaded = false
	Loadout.load_choice()
	_check(Loadout.sidearm == "magnum" and WeaponCatalog.part_in("shotgun", "muzzle", Loadout.fit_of("shotgun")) == "choke", "the choice is remembered")
	# Empty longarm slot, then back out to the menu.
	var before := FileAccess.get_file_as_string(SAVE)
	await _start("story_citadel")
	Loadout.longarm = "coilgun"
	await _click(_zone("longarm_next"))
	_check(Loadout.longarm.is_empty(), "the longarm slot can be left empty")
	await _shot("screen_5_empty")
	await _key(KEY_ESCAPE)
	await _wait(20)
	_m = current_scene
	_check(bool(_m.get("in_main_menu")), "ESC goes back to the main menu")
	_check(FileAccess.get_file_as_string(SAVE) == before, "backing out leaves the old save alone")


func _part_retry() -> void:
	await _start("story_rooftops")
	Loadout.sidearm = "magnum"
	Loadout.longarm = "rifle"
	Loadout.set_part("rifle", "sight", "scope")
	await _key(KEY_ENTER)
	await _wait(5)
	_check((_player().get("owned_weapons") as Array).has("rifle"), "deployed with the rifle")
	for with_screen in [false, true]:
		var p := _player()
		p.set("_grace", 0.0)
		p.set("health", 1.0)
		for i in 40:
			if bool(p.get("dead")):
				break
			p.call("hurt", 60.0, (p as Node3D).global_position + Vector3(0, 1, 4))
			await _secs(0.1)
		_check(bool(p.get("dead")), "he dies")
		await _secs(1.3)
		await _shot("retry_dead")
		await _key(KEY_L if with_screen else KEY_R)
		await _wait(25)
		_m = current_scene
		p = _player()
		_check(not bool(p.get("dead")) and not bool(_m.get("in_main_menu")), "back in the mission")
		_check(bool(_scr().call("is_active")) == with_screen, "loadout screen %s" % ("opens on L" if with_screen else "stays away on R"))
		if with_screen:
			_check(bool(_scr().get("briefing_done")), "without playing the briefing again")
			await _key(KEY_ENTER)
			await _wait(4)
		_check(str(p.get("owned_weapons")) == str(["magnum", "rifle"]), "same guns %s" % str(p.get("owned_weapons")))
		_check(float(WeaponCatalog.spec("rifle")["zoom"]) > 10.0, "same parts")


func _part_objective() -> void:
	await _start("story_tomb")
	await _key(KEY_TAB)
	await _key(KEY_ENTER)
	await _secs(4.0)
	var hud := _hud()
	_check(float(hud.call("objective_alpha")) <= 0.0, "no objective on the screen by default")
	await _shot("objective_1_hidden")
	await _key(KEY_TAB)
	await _secs(0.5)
	_check(float(hud.call("objective_alpha")) > 0.98, "TAB brings it up")
	await _shot("objective_2_shown")
	await _secs(5.2)
	_check(float(hud.call("objective_alpha")) <= 0.0, "it fades away by itself")
	await _key(KEY_TAB)
	await _secs(0.5)
	await _key(KEY_TAB)
	await _secs(0.8)
	_check(float(hud.call("objective_alpha")) <= 0.0, "TAB again sends it away early")
	hud.call("set_pause_open", true)
	hud.set("_pause_view", "controls")
	await _wait(4)
	await _shot("objective_3_controls")
	hud.call("set_pause_open", false)


func _part_stats() -> void:
	for wid: String in WeaponCatalog.WEAPON_ORDER:
		var stock := WeaponCatalog.spec_with(wid, {})
		for k in ["damage", "cooldown", "mag_size", "reserve_max", "reload_time", "spread", "recoil", "range"]:
			if not is_equal_approx(float(stock[k]), float((WeaponCatalog.WEAPONS[wid] as Dictionary)[k])):
				_check(false, "%s stock %s unchanged" % [wid, k])
		for slot in WeaponCatalog.SLOTS:
			var opts: Array = (WeaponCatalog.OPTIONS[wid] as Dictionary)[slot]
			for i in range(1, opts.size()):
				var sp := WeaponCatalog.spec_with(wid, {slot: opts[i]})
				var same := true
				for k in stock:
					if str(sp[k]) != str(stock[k]):
						same = false
				_check(same == (slot == "finish"), "%s %s %s %s" % [wid, slot, opts[i], "is looks only" if slot == "finish" else "changes the gun"])
	_check(not bool(WeaponCatalog.spec_with("pistol", {"muzzle": "comp"})["suppressed"]), "a compensator takes the pistol's suppressor off")
	await _start("story_citadel")
	Loadout.sidearm = "pistol"
	Loadout.longarm = "smg"
	Loadout.builds = {"smg": {"muzzle": "supp", "mag": "ext"}, "pistol": {"muzzle": "open"}}
	await _key(KEY_ENTER)
	await _wait(5)
	var p := _player()
	_check(not bool(p.call("is_weapon_suppressed", "pistol")), "open-barrel pistol is loud")
	_check(bool(p.call("is_weapon_suppressed", "smg")), "suppressed SMG is quiet")
	_check(int(p.call("get_ammo_in_mag", "smg")) == 45, "extended SMG magazine holds 45")
	p.call("equip_weapon", "smg")
	await _wait(5)
	p.set("_shot_cd", 0.0)
	p.call("_shoot")
	_check(int(p.call("get_ammo_in_mag", "smg")) == 44, "it fires")
	_check(is_equal_approx(float(p.get("_shot_cd")), 0.085), "at its own rate")


func _part_guns() -> void:
	await _start("story_rooftops")
	await _key(KEY_TAB)
	var s := _scr()
	for wid: String in WeaponCatalog.WEAPON_ORDER:
		var which := "sidearm" if WeaponCatalog.SIDEARMS.has(wid) else "longarm"
		if which == "sidearm":
			Loadout.sidearm = wid
		else:
			Loadout.longarm = wid
		for n in 4:
			var fit := {}
			for slot in WeaponCatalog.SLOTS:
				var opts: Array = (WeaponCatalog.OPTIONS[wid] as Dictionary)[slot]
				fit[slot] = opts[mini(n, opts.size() - 1)]
			Loadout.builds[wid] = fit
			s.call("_rebuild_gun", which)
			await _secs(0.4)
			var img: Image = ((s.get("_views") as Dictionary)[which]["vp"] as SubViewport).get_texture().get_image()
			var bg := Image.create_empty(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
			bg.fill(Color(0.07, 0.078, 0.094))
			img.convert(Image.FORMAT_RGBA8)
			bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
			bg.save_png(_out.path_join("gun_%s_%d.png" % [wid, n]))


func _part_missions() -> void:
	for lv in RunCfg.STORY_ORDER:
		await _start(lv)
		await _secs(3.0)
		await _shot("mission_" + lv)
		await _key(KEY_TAB)
		await _shot("mission_" + lv + "_job")
		_hud().call("stop_story_cutscene")
		await _wait(5)
		_check(not bool(_m.get("cutscene_active")), "%s: closing it from code still works" % lv)
