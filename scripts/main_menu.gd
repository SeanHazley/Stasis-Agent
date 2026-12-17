class_name MainMenu
extends Control

## Title sequence and front-end menu, drawn over the live 3D arena.
##
## Flow: cinematic intro -> "press any key" title card -> main menu.
## The main menu is page based: ROOT (new run, story, continue, tutorial, records,
## controls, quit) with DEPLOY, STORY, TUTORIAL, RECORDS and CONTROLS pages.

const _RunConfig := preload("res://scripts/run_config.gd")
const _SaveManager := preload("res://scripts/save_manager.gd")
const K := preload("res://scripts/ui_kit.gd")
const INTRO_DURATION := 4.2
const TRANSITION_DURATION := 0.60
const BUILD_TAG := "BUILD 0.9  //  STASIS AGENT"
## Wordmark: swap these two to flip the title's word order.
const TITLE_TOP := "STASIS"
const TITLE_BOTTOM := "AGENT"
const TAGLINE := "TIME STOPS.  YOU DON'T."
## Moment the intro's time-stop pulse fires (seconds into the intro).
const FREEZE_AT := 1.55

var player: Node = null
var match_node: Node = null

var page := "root" # root, deploy, story, tutorial, records, controls
var menu_stage := "intro" # "intro" -> "press_any" -> "to_menu" -> "main"
var root_index := 0
var _stage_t := 0.0
var _page_t := 1.0
var _clock_t := 0.0
var _title_sfx_played := false
var _prompt_sfx_played := false
var _click_zones: Array[Dictionary] = []
var _hover_zone := ""
var _save_summary: Dictionary = {}
var _load_notice_t: float = 0.0
var _load_notice_msg: String = ""
var _story_index := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	menu_stage = "main" if _RunConfig.intro_completed else "intro"
	refresh_save_summary()


func set_active(on: bool) -> void:
	visible = on
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	if on:
		page = "root"
		root_index = 0
		_page_t = 1.0
		menu_stage = "main" if _RunConfig.intro_completed else "intro"
		_stage_t = 0.0
		_title_sfx_played = false
		_prompt_sfx_played = false
		_load_notice_t = 0.0
		refresh_save_summary()
		if has_saved_game():
			root_index = 2
		if player == null and is_inside_tree():
			player = get_tree().get_first_node_in_group("player")
		if player:
			player.set("menu_cam_stage", menu_stage)
			player.set("menu_cam_t", _stage_t)
	else:
		_hover_zone = ""
	queue_redraw()


func refresh_save_summary(path: String = "") -> void:
	_save_summary = _SaveManager.get_save_summary(path)


func has_saved_game() -> bool:
	if _save_summary.is_empty():
		refresh_save_summary()
	return bool(_save_summary.get("exists", false))


func get_load_game_label() -> String:
	if _save_summary.is_empty():
		refresh_save_summary()
	if not bool(_save_summary.get("exists", false)):
		return "NO SAVED GAME"
	return "%s  (%s)" % [str(_save_summary.get("title", "")), str(_save_summary.get("detail", ""))]


func _play_ui_sfx(clip: String, pitch_scale: float, volume_db: float) -> void:
	if player and player.has_method("_play"):
		player.call("_play", clip, pitch_scale, volume_db)


func advance_intro(dt: float) -> void:
	_clock_t += dt
	_stage_t += dt
	_page_t = minf(1.0, _page_t + dt / 0.28)
	_load_notice_t = maxf(0.0, _load_notice_t - dt)
	if menu_stage == "intro":
		if _stage_t >= 1.25 and not _title_sfx_played:
			_title_sfx_played = true
			_play_ui_sfx("tag", 0.34, -5.5)
		if _stage_t >= INTRO_DURATION:
			menu_stage = "press_any"
			_stage_t = 0.0
			_prompt_sfx_played = true
			_play_ui_sfx("tag", 0.62, -9.0)
	elif menu_stage == "to_menu" and _stage_t >= TRANSITION_DURATION:
		menu_stage = "main"
		_stage_t = 0.0


func confirm_press_any() -> void:
	if menu_stage == "intro":
		menu_stage = "press_any"
		_stage_t = 0.0
		_title_sfx_played = true
		_prompt_sfx_played = true
		_play_ui_sfx("tag", 0.62, -9.0)
		queue_redraw()
	elif menu_stage == "press_any":
		_RunConfig.intro_completed = true
		menu_stage = "to_menu"
		_stage_t = 0.0
		_play_ui_sfx("tag", 0.85, -4.5)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_sync_world_render()


## The title and menu backdrops are opaque, so the 3D world behind them is never seen:
## stop rendering it while a menu is up (thousands of draw calls saved).
func _sync_world_render() -> void:
	var vp := get_viewport()
	if vp:
		vp.disable_3d = is_visible_in_tree()


func _process(delta: float) -> void:
	if not visible:
		return
	if not get_viewport().disable_3d:
		_sync_world_render()
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if match_node == null:
		match_node = get_tree().get_first_node_in_group("match")
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	advance_intro(real_dt)
	if player:
		player.set("menu_cam_stage", menu_stage)
		player.set("menu_cam_t", _stage_t)
	queue_redraw()


# ------------------------------------------------------------------------------
# Input
# ------------------------------------------------------------------------------
func _root_items() -> Array[Dictionary]:
	var has_save := has_saved_game()
	var cont_sub := "No run in progress"
	if has_save:
		cont_sub = "%s  ·  %s" % [str(_save_summary.get("title", "")), str(_save_summary.get("detail", ""))]
	if _load_notice_t > 0.0:
		cont_sub = _load_notice_msg
	return [
		{"id": "new", "label": "NEW RUN", "sub": "Clear all 10 waves in a theatre to earn rewards", "enabled": true},
		{"id": "story", "label": "STORY MODE", "sub": "Three missions · Penthouse · Ashen Citadel · Meridian Skyline", "enabled": true},
		{"id": "continue", "label": "CONTINUE", "sub": cont_sub, "enabled": has_save},
		{"id": "tutorial", "label": "TUTORIAL", "sub": "Six guided drills in the training bay", "enabled": true},
		{"id": "records", "label": "RECORDS", "sub": "Best waves and scores per theatre", "enabled": true},
		{"id": "controls", "label": "CONTROLS", "sub": "Keyboard and mouse reference", "enabled": true},
		{"id": "quit", "label": "QUIT", "sub": "Close the terminal", "enabled": true},
	]


func _activate_root(id: String) -> void:
	match id:
		"new":
			if _RunConfig.selected_env == "tutorial":
				_select_env("dockyard")
			_go_page("deploy")
		"story":
			_go_page("story")
		"continue":
			load_saved_game()
		"tutorial":
			_go_page("tutorial")
		"records":
			_go_page("records")
		"controls":
			_go_page("controls")
		"quit":
			if is_inside_tree():
				get_tree().quit()


func _go_page(p: String) -> void:
	if page != p:
		page = p
		_page_t = 0.0
		_hover_zone = ""
		_play_ui_sfx("tag", 1.1 if p != "root" else 0.9, -11.0)
	queue_redraw()


func _back() -> void:
	if page != "root":
		_go_page("root")


func _mark_input_handled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var is_press_any_trigger := (
		(event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo)
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed)
	)
	var is_button := event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton
	if menu_stage == "intro":
		if is_press_any_trigger and _stage_t >= 0.35:
			confirm_press_any()
		if is_button:
			_mark_input_handled()
		return
	if menu_stage == "press_any":
		if is_press_any_trigger:
			confirm_press_any()
		if is_button:
			_mark_input_handled()
		return
	if menu_stage == "to_menu":
		if is_button:
			_mark_input_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if _handle_key((event as InputEventKey).keycode):
			_mark_input_handled()
			return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var found := ""
		for z in _click_zones:
			if (z["rect"] as Rect2).has_point(mm.position):
				found = str(z["id"])
				if z.get("kind", "") == "root" and bool(z.get("enabled", true)):
					root_index = int(z.get("index", root_index))
				break
		if found != _hover_zone:
			_hover_zone = found
			queue_redraw()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and page != "root":
			_back()
			_mark_input_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if not mb.pressed:
				return
			for z in _click_zones:
				if (z["rect"] as Rect2).has_point(mb.position):
					_mark_input_handled()
					_handle_zone_click(z)
					return


func _handle_key(k: Key) -> bool:
	if k == KEY_ESCAPE or k == KEY_BACKSPACE:
		if page != "root":
			_back()
			return true
		return false
	if k == KEY_L:
		load_saved_game()
		return true
	match page:
		"root":
			var items := _root_items()
			if k == KEY_UP or k == KEY_W:
				_step_root(-1, items)
				return true
			if k == KEY_DOWN or k == KEY_S:
				_step_root(1, items)
				return true
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				var it: Dictionary = items[clampi(root_index, 0, items.size() - 1)]
				if bool(it["enabled"]):
					_activate_root(str(it["id"]))
				else:
					_play_ui_sfx("deny", 0.85, -8.0)
				return true
		"story":
			if k == KEY_UP or k == KEY_W or k == KEY_DOWN or k == KEY_S:
				var step := -1 if (k == KEY_UP or k == KEY_W) else 1
				_story_index = posmod(_story_index + step, _RunConfig.STORY_ORDER.size())
				_play_ui_sfx("tag", 1.3, -14.0)
				queue_redraw()
				return true
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				start_story_mode(_RunConfig.STORY_ORDER[_story_index])
				return true
		"tutorial":
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				start_tutorial()
				return true
		"deploy":
			if k == KEY_UP or k == KEY_W or k == KEY_LEFT or k == KEY_A:
				_cycle_env(-1)
				return true
			if k == KEY_DOWN or k == KEY_S or k == KEY_RIGHT or k == KEY_D:
				_cycle_env(1)
				return true
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				start_new_game()
				return true
	return false


func _step_root(step: int, items: Array[Dictionary]) -> void:
	var n := items.size()
	for i in n:
		root_index = posmod(root_index + step, n)
		if bool(items[root_index]["enabled"]):
			break
	_play_ui_sfx("tag", 1.35, -14.0)
	queue_redraw()


func _cycle_env(step: int) -> void:
	var combat := _combat_envs()
	var idx := combat.find(_RunConfig.selected_env)
	if idx < 0:
		idx = 0
	idx = posmod(idx + step, combat.size())
	_select_env(combat[idx])


func _combat_envs() -> Array[String]:
	var out: Array[String] = []
	for e in _RunConfig.ENV_ORDER:
		if not bool(_RunConfig.get_env_spec(e).get("is_tutorial", false)):
			out.append(e)
	return out


func _select_env(env_id: String) -> void:
	if _RunConfig.selected_env == env_id and match_node and str(match_node.get("current_env")) == env_id:
		return
	_RunConfig.selected_env = env_id
	if match_node and match_node.has_method("load_environment"):
		match_node.call("load_environment", env_id)
	_play_ui_sfx("tag", 1.0, -10.0)
	queue_redraw()


func _cycle_char(step: int) -> void:
	var idx := _RunConfig.CHAR_ORDER.find(_RunConfig.selected_character)
	if idx < 0:
		idx = 0
	idx = posmod(idx + step, _RunConfig.CHAR_ORDER.size())
	_select_char(_RunConfig.CHAR_ORDER[idx])


func _select_char(char_id: String) -> void:
	if not _RunConfig.CHARACTERS.has(char_id):
		return
	_RunConfig.selected_character = char_id
	if player and player.has_method("rebuild_avatar"):
		player.call("rebuild_avatar")
	_play_ui_sfx("tag", 0.92, -8.5)
	queue_redraw()


func start_new_game() -> void:
	_RunConfig.game_mode = "wave"
	_launch_run()


func start_story_mode(level_id: String = "story_penthouse") -> void:
	_RunConfig.game_mode = "story"
	_RunConfig.selected_story_level = level_id
	_RunConfig.selected_character = "vampire"
	if match_node == null and is_inside_tree():
		match_node = get_tree().get_first_node_in_group("match")
	if match_node and match_node.has_method("start_story_mode"):
		match_node.call("start_story_mode", level_id)
	else:
		_launch_run()


func start_tutorial() -> void:
	_RunConfig.game_mode = "wave"
	_select_env("tutorial")
	_launch_run()


func load_saved_game(path: String = "") -> bool:
	if match_node == null and is_inside_tree():
		match_node = get_tree().get_first_node_in_group("match")
	if match_node and match_node.has_method("load_saved_game"):
		var ok: bool = bool(match_node.call("load_saved_game", path))
		if ok:
			_play_ui_sfx("tag", 1.05, -5.0)
			return true
	_play_ui_sfx("deny", 0.85, -8.0)
	_load_notice_msg = "NO RUN IN PROGRESS"
	_load_notice_t = 1.8
	refresh_save_summary(path)
	queue_redraw()
	return false


func _launch_run() -> void:
	if match_node == null and is_inside_tree():
		match_node = get_tree().get_first_node_in_group("match")
	if match_node and match_node.has_method("start_new_game"):
		match_node.call("start_new_game")
	elif match_node and match_node.has_method("start_run"):
		match_node.call("start_run")


func _handle_zone_click(z: Dictionary) -> void:
	var kind := str(z.get("kind", ""))
	match kind:
		"root":
			if bool(z.get("enabled", true)):
				root_index = int(z.get("index", 0))
				_activate_root(str(z.get("item", "")))
			else:
				_play_ui_sfx("deny", 0.85, -8.0)
		"back":
			_back()
		"env_card":
			_select_env(str(z.get("env_id", "dockyard")))
		"char_card":
			_select_char(str(z.get("char_id", "vampire")))
		"char_step":
			_cycle_char(int(z.get("step", 1)))
		"new_game", "start_run":
			start_new_game()
		"start_story":
			start_story_mode(_RunConfig.STORY_ORDER[_story_index])
		"pick_story":
			_story_index = int(z.get("index", 0))
			queue_redraw()
		"start_tutorial":
			start_tutorial()
		"load_game":
			load_saved_game()
		"setting_step":
			_step_setting(str(z.get("key", "")), float(z.get("delta", 0.0)))
	queue_redraw()


func _step_setting(key: String, delta_v: float) -> void:
	var s := _SaveManager.get_settings()
	match key:
		"mouse_sens":
			s["mouse_sens"] = snappedf(clampf(float(s.get("mouse_sens", 1.0)) + delta_v, 0.40, 2.20), 0.05)
		"master_volume":
			s["master_volume"] = snappedf(clampf(float(s.get("master_volume", 0.85)) + delta_v, 0.0, 1.0), 0.05)
		"base_fov":
			s["base_fov"] = clampf(float(s.get("base_fov", 70.0)) + delta_v, 60.0, 90.0)
		"invert_y":
			s["invert_y"] = not bool(s.get("invert_y", false))
	s = _SaveManager.save_settings(s)
	if player and player.has_method("apply_player_settings"):
		player.call("apply_player_settings", s)
	else:
		AudioFx.apply_master_volume(float(s.get("master_volume", 0.85)))
	_play_ui_sfx("tag", 1.05, -8.0)


func _draw() -> void:
	if not visible:
		return
	_click_zones.clear()
	var w := size.x
	var h := size.y
	var env_spec := _RunConfig.get_env_spec(_RunConfig.selected_env)
	var accent: Color = env_spec.get("accent", K.CHRONO)

	if menu_stage == "intro" or menu_stage == "press_any":
		_draw_title_card(w, h, accent, 1.0)
		return

	var slide := 1.0
	if menu_stage == "to_menu":
		var u := clampf(_stage_t / TRANSITION_DURATION, 0.0, 1.0)
		slide = 1.0 - pow(1.0 - u, 3.0)

	# Same deep-blue field as the title; the dial sits off to the right of the list.
	_draw_title_backdrop(w, h, 1.0, 1.0, Vector2(w * 0.70, h * 0.48))
	var mc := Vector2(w * 0.70, h * 0.48)
	var mr := h * 0.33
	_draw_slow_bullets(w, h, mc, mr, 0.75 * slide, w * 0.42)
	_draw_stasis_dial(mc, mr, 0.75 * slide, 1.0)
	_draw_menu_dial_core(mc, mr, slide)
	if menu_stage == "to_menu" and slide < 0.97:
		_draw_title_card(w, h, accent, 1.0 - slide)

	# Left-side ink wash keeps text readable.
	var wash_w := w * (0.62 if page == "root" else 0.56)
	K.h_gradient(self, Rect2(0, 0, wash_w, h), K.alpha(Color(0.004, 0.010, 0.026), 0.55 * slide), K.alpha(Color(0.004, 0.010, 0.026), 0.0), 28)
	K.v_gradient(self, Rect2(0, h - 90.0, w, 90.0), K.alpha(K.INK, 0.0), K.alpha(K.INK, 0.45 * slide), 10)

	var ox := lerpf(-460.0, 0.0, slide)
	var pe := _ease(_page_t)
	var px := 64.0 + ox + lerpf(-24.0, 0.0, pe)
	var pa := slide * pe
	match page:
		"deploy":
			_draw_deploy_page(px, w, h, pa)
		"story":
			_draw_story_page(px, w, h, pa)
		"records":
			_draw_records_page(px, w, h, pa)
		"tutorial":
			_draw_tutorial_page(px, w, h, pa)
		"controls":
			_draw_controls_page(px, w, h, pa)
		_:
			_draw_root_page(px, w, h, pa)

	if slide > 0.4:
		draw_string(K.mono(), Vector2(0.0, h - 10.0), BUILD_TAG, HORIZONTAL_ALIGNMENT_CENTER, w, 8, K.alpha(K.FAINT, 0.8 * slide))


func _ease(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


func _draw_logo(pos: Vector2, scale_f: float, a: float, _accent: Color) -> void:
	_draw_wordmark(pos, scale_f, a, 1.0, false)


## The original STASIS / AGENT logo: solid top word, outlined bottom word,
## ruler and diamond beneath. Returns the y just below it.
func _draw_wordmark(pos: Vector2, scale_f: float, a: float, settle: float, tagline: bool) -> float:
	var big := int(round(58.0 * scale_f))
	# Slides up a touch while the intro settles.
	var y1 := pos.y + 44.0 * scale_f + (1.0 - settle) * 14.0
	K.text_shadow(self, K.display(), Vector2(pos.x, y1), TITLE_TOP, big, K.alpha(K.BONE, a))
	var y2 := y1 + 50.0 * scale_f
	var outline_col := K.CHRONO.lerp(K.BONE, 0.35)
	draw_string_outline(K.display(), Vector2(pos.x, y2), TITLE_BOTTOM, HORIZONTAL_ALIGNMENT_LEFT, -1, big, maxi(1, int(2.0 * scale_f)), K.alpha(outline_col, a))
	var lw := maxf(K.text_w(K.display(), TITLE_TOP, big), K.text_w(K.display(), TITLE_BOTTOM, big))
	var ry := y2 + 14.0 * scale_f
	K.ruler(self, Vector2(pos.x + 12.0 * scale_f, ry), maxf(lw - 12.0 * scale_f, 40.0), 24, K.alpha(K.CHRONO, 0.42 * a), 6, 3.0)
	K.diamond(self, Vector2(pos.x + 4.0 * scale_f, ry), 3.4 * scale_f, K.alpha(K.CHRONO, 0.92 * a))
	var bottom := ry + 6.0
	if tagline:
		K.text(self, K.tracked(), Vector2(pos.x + 2.0, ry + 36.0), TAGLINE, 13, K.alpha(K.DIM.lerp(K.BONE, 0.35), a))
		bottom = ry + 42.0
	return bottom


func _draw_root_page(px: float, w: float, h: float, a: float) -> void:
	var accent: Color = K.SIGNAL
	_draw_logo(Vector2(px, 92.0), 1.0, a, accent)

	var items := _root_items()
	var y := 248.0
	# Timeline rail: each option is a marker on a stopped clock's track.
	var rail_x := px - 34.0
	var rail_top := y + 8.0
	var rail_bot := y + 16.0 + 52.0 + float(items.size() - 1) * 40.0
	draw_line(Vector2(rail_x, rail_top), Vector2(rail_x, rail_bot), K.alpha(K.CHRONO, 0.22 * a), 1.0)
	var ry := y
	for i in items.size():
		var tick_y := ry + (22.0 if i == root_index else 14.0)
		var on := i == root_index
		if on:
			K.diamond(self, Vector2(rail_x, tick_y), 5.0, K.alpha(K.SIGNAL, a))
			draw_line(Vector2(rail_x + 7.0, tick_y), Vector2(px - 22.0, tick_y), K.alpha(K.SIGNAL, 0.6 * a), 1.0)
		else:
			draw_line(Vector2(rail_x - 4.0, tick_y), Vector2(rail_x + 4.0, tick_y), K.alpha(K.CHRONO, 0.45 * a), 1.0)
		ry += (52.0 if on else 36.0) + 4.0
	for i in items.size():
		var it: Dictionary = items[i]
		var enabled: bool = bool(it["enabled"])
		var sel := (i == root_index)
		var row_h := 52.0 if sel else 36.0
		var r := Rect2(px - 18.0, y - 6.0, 420.0, row_h)
		var label_col := K.BONE if (sel and enabled) else (K.DIM if enabled else K.alpha(K.FAINT, 0.7))
		if sel:
			K.h_gradient(self, r, K.alpha(K.SIGNAL if enabled else K.FAINT, 0.20 * a), K.alpha(K.INK, 0.0), 16)
			draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), K.alpha(K.SIGNAL if enabled else K.FAINT, a))
		K.text(self, K.mono(), Vector2(px, y + 20.0), "%02d" % (i + 1), 11, K.alpha(K.BRASS if sel else K.FAINT, a))
		K.text(self, K.display(), Vector2(px + 34.0, y + 22.0), str(it["label"]), 26 if sel else 20, K.alpha(label_col, a))
		if str(it["id"]) == "tutorial" and not _SaveManager.is_tutorial_done():
			var tx := px + 34.0 + K.text_w(K.display(), str(it["label"]), 26 if sel else 20) + (30.0 if sel else 12.0)
			K.text(self, K.tracked(), Vector2(tx, y + (18.0 if sel else 19.0)), "RECOMMENDED", 9, K.alpha(K.CHRONO, a))
		if sel:
			K.text(self, K.tracked(), Vector2(px + 35.0, y + 40.0), str(it["sub"]).to_upper(), 10, K.alpha(K.DIM if enabled else K.FAINT, a))
			if enabled:
				var gx := px + 34.0 + K.text_w(K.display(), str(it["label"]), 26) + 14.0
				K.diamond(self, Vector2(gx, y + 13.0), 4.0, K.alpha(K.SIGNAL, a * (0.6 + 0.4 * sin(_clock_t * 5.0))))
		_click_zones.append({"id": "root_%s" % it["id"], "kind": "root", "item": it["id"], "index": i, "enabled": enabled, "rect": r})
		y += row_h + 4.0

	# Personal best strip under the list.
	var best := _SaveManager.get_best("")
	var by := y + 20.0
	K.section(self, Vector2(px, by), 360.0, "", "PERSONAL BEST", K.alpha(K.DIM, a))
	K.text(self, K.mono(), Vector2(px, by + 26.0), "WAVE %02d/%02d" % [int(best["wave"]), _RunConfig.MAX_WAVES], 16, K.alpha(K.BONE, a))
	K.text(self, K.mono(), Vector2(px + 144.0, by + 26.0), "SCORE %s" % K.group_digits(int(best["score"])), 16, K.alpha(K.BONE, a))

	K.key_row(self, px + 190.0, h - 28.0, [["↑↓", "SELECT"], ["ENTER", "CONFIRM"], ["L", "CONTINUE"]], K.alpha(K.BONE, a), K.alpha(K.DIM, a), 10)


func _page_header(px: float, a: float, index: String, title: String, sub: String) -> void:
	var back_r := Rect2(px - 6.0, 40.0, 92.0, 24.0)
	var hov := _hover_zone == "mm_back"
	K.text(self, K.tracked(), Vector2(px, 57.0), "◂  BACK", 11, K.alpha(K.BONE if hov else K.DIM, a))
	K.keycap(self, Vector2(px + 64.0, 58.0), "ESC", 9, K.alpha(K.DIM, a))
	_click_zones.append({"id": "mm_back", "kind": "back", "rect": back_r})
	K.text(self, K.mono(), Vector2(px, 104.0), index, 12, K.alpha(K.BRASS, a))
	K.text_shadow(self, K.display(), Vector2(px + 30.0, 106.0), title, 34, K.alpha(K.BONE, a))
	K.text(self, K.tracked(), Vector2(px + 31.0, 126.0), sub, 10, K.alpha(K.DIM, a))


func _draw_deploy_page(px: float, w: float, h: float, a: float) -> void:
	_page_header(px, a, "01", "SELECT THEATRE", "CLEAR ALL %02d WAVES TO EARN PERMANENT REWARDS" % _RunConfig.MAX_WAVES)
	var col_w := 430.0
	var y := 156.0
	var envs := _combat_envs()
	for i in envs.size():
		var eid: String = envs[i]
		var spec := _RunConfig.get_env_spec(eid)
		var sel := (_RunConfig.selected_env == eid)
		var acc: Color = spec.get("accent", K.CHRONO)
		var zid := "mm_env_%s" % eid
		var hov := _hover_zone == zid
		var desc_lines := K.wrap_text(str(spec["description"]), K.display(), 12, col_w - 40.0) if sel else PackedStringArray()
		var shown := mini(desc_lines.size(), 4)
		var row_h := 58.0 + (float(shown) * 16.0 + 34.0 if sel else 0.0)
		var r := Rect2(px - 18.0, y, col_w + 18.0, row_h)
		K.plate(self, r, K.alpha(K.INK_2 if sel else K.INK, (0.88 if sel else (0.70 if hov else 0.50)) * a), K.alpha(acc if sel else K.LINE, a), 10.0, 1.2 if sel else 1.0)
		if sel:
			draw_rect(Rect2(r.position.x, r.position.y + 10.0, 3.0, r.size.y - 10.0), K.alpha(acc, a))
		K.text(self, K.mono(), Vector2(px, y + 26.0), "%02d" % (i + 1), 11, K.alpha(K.BRASS if sel else K.FAINT, a))
		K.text(self, K.display(), Vector2(px + 30.0, y + 28.0), str(spec["name"]), 20, K.alpha(K.BONE if sel else K.DIM, a))
		K.text(self, K.tracked(), Vector2(px + 31.0, y + 46.0), str(spec["location"]), 9, K.alpha(acc if sel else K.FAINT, a))
		var best := _SaveManager.get_best(eid)
		var cleared := _SaveManager.is_theatre_cleared(eid)
		var best_txt := "CLEARED ★" if cleared else ("BEST  W%02d/%02d" % [int(best["wave"]), _RunConfig.MAX_WAVES] if int(best["wave"]) > 0 else "UNCHARTED")
		var badge_col := K.BRASS if (cleared or int(best["wave"]) > 0) else K.FAINT
		draw_string(K.mono(), Vector2(r.position.x, y + 26.0), best_txt, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0, 10, K.alpha(badge_col, a))
		if sel:
			var ly := y + 70.0
			for li in shown:
				K.text(self, K.display(), Vector2(px + 30.0, ly), desc_lines[li], 12, K.alpha(K.DIM, a))
				ly += 16.0
			K.text(self, K.mono(), Vector2(px + 30.0, ly + 10.0), "BEST SCORE  %s" % K.group_digits(int(best["score"])), 10, K.alpha(K.FAINT, a))
		_click_zones.append({"id": zid, "kind": "env_card", "env_id": eid, "rect": r})
		y += row_h + 8.0

	# Active completion reward status strip above Begin Run
	var cleared_list := _SaveManager.get_cleared_theatres()
	var start_gels := _SaveManager.get_starting_gels()
	var reward_y := maxf(y + 6.0, h - 186.0)
	if not cleared_list.is_empty():
		var perks := "CLEARS %d/%d  ·  START GELS: %d  ·  QUAD MARK ACTIVE" % [cleared_list.size(), envs.size(), start_gels]
		K.text(self, K.tracked(), Vector2(px - 14.0, reward_y), perks, 9, K.alpha(K.BRASS, a))
	else:
		K.text(self, K.tracked(), Vector2(px - 14.0, reward_y), "WAVE 10 REWARD  ·  SOVEREIGN GOLD GEAR + QUAD MARK + BONUS GELS", 9, K.alpha(K.DIM, a))

	# Begin run button.
	var br := Rect2(px - 18.0, maxf(reward_y + 12.0, h - 150.0), col_w + 18.0, 62.0)
	var bh := _hover_zone == "mm_new_game"
	var pulse := 0.5 + 0.5 * sin(_clock_t * 3.2)
	K.plate(self, br, K.alpha(K.SIGNAL.darkened(0.25 if bh else 0.45), 0.95 * a), K.alpha(K.SIGNAL, a), 12.0, 1.6)
	K.text(self, K.wide(), Vector2(br.position.x + 28.0, br.position.y + 32.0), "BEGIN RUN", 22, K.alpha(K.BONE, a))
	K.text(self, K.tracked(), Vector2(br.position.x + 29.0, br.position.y + 50.0), "DEPLOY TO %s" % str(_RunConfig.get_env_spec(_RunConfig.selected_env)["name"]), 9, K.alpha(K.BONE, 0.75 * a))
	K.keycap(self, Vector2(br.end.x - 70.0, br.position.y + 38.0), "ENTER", 10, K.alpha(K.BONE, a))
	K.diamond(self, Vector2(br.end.x - 86.0, br.position.y + 31.0), 4.0, K.alpha(K.BONE, (0.4 + 0.6 * pulse) * a))
	_click_zones.append({"id": "mm_new_game", "kind": "new_game", "rect": br})


func _draw_records_page(px: float, w: float, h: float, a: float) -> void:
	_page_header(px, a, "04", "RECORDS", "CLEAR ALL %02d WAVES IN EACH THEATRE FOR FULL MASTERY" % _RunConfig.MAX_WAVES)
	var y := 168.0
	var cw := 430.0
	K.section(self, Vector2(px, y), cw, "", "THEATRE", K.alpha(K.DIM, a))
	K.text(self, K.tracked(), Vector2(px + 236.0, y), "WAVE", 10, K.alpha(K.DIM, a))
	K.text(self, K.tracked(), Vector2(px + 330.0, y), "SCORE", 10, K.alpha(K.DIM, a))
	y += 24.0
	var combat_envs := _combat_envs()
	for eid in combat_envs:
		var spec := _RunConfig.get_env_spec(eid)
		var best := _SaveManager.get_best(eid)
		var cleared := _SaveManager.is_theatre_cleared(eid)
		var clears_n := _SaveManager.get_theatre_clears(eid)
		var acc: Color = spec.get("accent", K.CHRONO)
		draw_rect(Rect2(px - 18.0, y - 2.0, 3.0, 36.0), K.alpha(K.BRASS if cleared else acc, a))
		K.text(self, K.display(), Vector2(px, y + 16.0), str(spec["name"]), 17, K.alpha(K.BONE, a))
		var loc_lbl := ("CLEARED ×%d" % clears_n) if cleared else str(spec["location"]).get_slice("//", 0).strip_edges()
		K.text(self, K.tracked(), Vector2(px, y + 30.0), loc_lbl, 9, K.alpha(K.BRASS if cleared else K.FAINT, a))
		var w_lbl := "%02d/%02d" % [int(best["wave"]), _RunConfig.MAX_WAVES]
		K.text(self, K.mono(), Vector2(px + 236.0, y + 18.0), w_lbl, 16, K.alpha(K.BRASS if cleared else (K.BONE if int(best["wave"]) > 0 else K.FAINT), a))
		K.text(self, K.mono(), Vector2(px + 330.0, y + 18.0), K.group_digits(int(best["score"])), 18, K.alpha(K.BONE if int(best["score"]) > 0 else K.FAINT, a))
		draw_line(Vector2(px, y + 40.0), Vector2(px + cw, y + 40.0), K.alpha(K.LINE, a), 1.0)
		y += 52.0
	var all := _SaveManager.get_best("")
	var cleared_n := _SaveManager.get_cleared_theatres().size()
	y += 14.0
	K.text(self, K.tracked(), Vector2(px, y), "OVERALL BEST", 11, K.alpha(K.BRASS, a))
	K.text(self, K.mono(), Vector2(px + 236.0, y), "%02d/%02d" % [int(all["wave"]), _RunConfig.MAX_WAVES], 16, K.alpha(K.BONE, a))
	K.text(self, K.mono(), Vector2(px + 330.0, y), K.group_digits(int(all["score"])), 18, K.alpha(K.BONE, a))
	y += 34.0
	var reward_lbl := "THEATRES MASTERED: %d/%d  ·  START GELS: %d  ·  %s" % [
		cleared_n,
		combat_envs.size(),
		_SaveManager.get_starting_gels(),
		"SOVEREIGN GOLD + QUAD MARK UNLOCKED" if cleared_n > 0 else "CLEAR WAVE 10 TO UNLOCK REWARDS",
	]
	K.text(self, K.tracked(), Vector2(px, y), reward_lbl, 9, K.alpha(K.BRASS if cleared_n > 0 else K.DIM, a))
	K.key_row(self, px + 190.0, h - 28.0, [["ESC", "BACK"]], K.alpha(K.BONE, a), K.alpha(K.DIM, a), 10)


func _draw_controls_page(px: float, w: float, h: float, a: float) -> void:
	_page_header(px, a, "05", "CONTROLS & SETTINGS", "LIVE SETTINGS ARE SAVED AUTOMATICALLY")
	var rows: Array = K.CONTROL_ROWS
	var y := 156.0
	for r in rows:
		var kw := K.keycap(self, Vector2(px, y), str(r[0]), 9, K.alpha(K.BONE, a))
		K.text(self, K.tracked(), Vector2(px + maxf(kw, 92.0) + 14.0, y), str(r[1]), 10, K.alpha(K.DIM, a))
		y += 19.0
	var s := _SaveManager.get_settings()
	var sy := y + 22.0
	K.section(self, Vector2(px, sy), 380.0, "", "PREFERENCES")
	var s_rows := [
		["mouse_sens", "MOUSE SENSITIVITY", "%.2fx" % float(s.get("mouse_sens", 1.0)), 0.10],
		["master_volume", "MASTER VOLUME", "%d%%" % int(round(float(s.get("master_volume", 0.85)) * 100.0)), 0.10],
		["base_fov", "FIELD OF VIEW", "%d°" % int(round(float(s.get("base_fov", 70.0)))), 5.0],
		["invert_y", "INVERT Y-AXIS", "ON" if bool(s.get("invert_y", false)) else "OFF", 1.0],
	]
	var sry := sy + 22.0
	for si in s_rows.size():
		var srow: Array = s_rows[si]
		var skey := str(srow[0])
		var slbl := str(srow[1])
		var sval := str(srow[2])
		var sstep := float(srow[3])
		K.text(self, K.tracked(), Vector2(px, sry + 16.0), slbl, 10, K.alpha(K.DIM, a))
		var rm := Rect2(px + 218.0, sry, 32.0, 24.0)
		var rp := Rect2(px + 344.0, sry, 32.0, 24.0)
		var hm := _hover_zone == "mm_set_m_%d" % si
		var hp := _hover_zone == "mm_set_p_%d" % si
		K.plate(self, rm, K.alpha(K.INK_3 if hm else K.INK_2, 0.90 * a), K.alpha(K.BONE if hm else K.LINE, a), 4.0, 1.0)
		K.plate(self, rp, K.alpha(K.INK_3 if hp else K.INK_2, 0.90 * a), K.alpha(K.BONE if hp else K.LINE, a), 4.0, 1.0)
		K.text(self, K.mono(), Vector2(rm.position.x, sry + 17.0), "-", 14, K.alpha(K.BONE, a), HORIZONTAL_ALIGNMENT_CENTER, rm.size.x)
		K.text(self, K.mono(), Vector2(rp.position.x, sry + 17.0), "+", 14, K.alpha(K.BONE, a), HORIZONTAL_ALIGNMENT_CENTER, rp.size.x)
		K.text(self, K.mono(), Vector2(px + 252.0, sry + 16.0), sval, 12, K.alpha(K.BONE, a), HORIZONTAL_ALIGNMENT_CENTER, 90.0)
		_click_zones.append({"id": "mm_set_m_%d" % si, "kind": "setting_step", "key": skey, "delta": -sstep, "rect": rm})
		_click_zones.append({"id": "mm_set_p_%d" % si, "kind": "setting_step", "key": skey, "delta": sstep, "rect": rp})
		sry += 30.0
	K.key_row(self, px + 190.0, h - 28.0, [["ESC", "BACK"]], K.alpha(K.BONE, a), K.alpha(K.DIM, a), 10)




func _draw_story_page(px: float, _w: float, h: float, a: float) -> void:
	_page_header(px, a, "02", "STORY MODE", "LINEAR CAMPAIGN  ·  OPERATIVE NOCTURNE")
	var col_w := 430.0
	var order: Array[String] = _RunConfig.STORY_ORDER
	_story_index = clampi(_story_index, 0, order.size() - 1)
	var y := 154.0
	for i in order.size():
		var spec := _RunConfig.get_story_spec(order[i])
		var acc: Color = spec.get("accent", Color(0.92, 0.72, 0.36))
		var sel := i == _story_index
		var ch := 132.0 if sel else 58.0
		var cr := Rect2(px - 18.0, y, col_w + 18.0, ch)
		K.plate(self, cr, K.alpha(K.INK_2 if sel else K.INK, (0.92 if sel else 0.62) * a), K.alpha(acc if sel else K.LINE, a), 10.0, 1.3 if sel else 1.0)
		if sel:
			draw_rect(Rect2(cr.position.x, cr.position.y + 10.0, 3.0, cr.size.y - 10.0), K.alpha(acc, a))
		K.text(self, K.mono(), Vector2(px, y + 24.0), "%02d" % (i + 1), 11, K.alpha(acc if sel else K.FAINT, a))
		var name_full := str(spec.get("name", ""))
		var short_name := name_full.split("// ")[1] if name_full.contains("// ") else name_full
		K.text(self, K.display(), Vector2(px + 30.0, y + 26.0), short_name, 19 if sel else 16, K.alpha(K.BONE if sel else K.DIM, a))
		K.text(self, K.tracked(), Vector2(px + 31.0, y + 44.0), str(spec.get("location", "")), 9, K.alpha(acc if sel else K.FAINT, a))
		if sel:
			K.paragraph(self, K.display(), Vector2(px + 30.0, y + 66.0), str(spec.get("description", "")), 12, K.alpha(K.DIM, a), col_w - 42.0, 15.0, 4)
		_click_zones.append({"id": "mm_story_%d" % i, "kind": "pick_story", "index": i, "rect": cr})
		y += ch + 8.0

	var sel_spec := _RunConfig.get_story_spec(order[_story_index])
	var sacc: Color = sel_spec.get("accent", Color(0.92, 0.72, 0.36))
	var br := Rect2(px - 18.0, maxf(y + 14.0, h - 150.0), col_w + 18.0, 62.0)
	var bh := _hover_zone == "mm_start_story"
	var pulse := 0.5 + 0.5 * sin(_clock_t * 3.2)
	var code := str(sel_spec.get("mission_code", "MISSION"))
	K.plate(self, br, K.alpha(sacc.darkened(0.42 if bh else 0.58), 0.95 * a), K.alpha(sacc, a), 12.0, 1.6)
	K.text(self, K.wide(), Vector2(br.position.x + 28.0, br.position.y + 32.0), "BEGIN %s" % code, 22, K.alpha(K.BONE, a))
	K.text(self, K.tracked(), Vector2(br.position.x + 29.0, br.position.y + 50.0), "DEPLOY AS NOCTURNE  ·  AUTO-SAVE AT CHECKPOINTS", 9, K.alpha(K.BONE, 0.78 * a))
	K.keycap(self, Vector2(br.end.x - 70.0, br.position.y + 38.0), "ENTER", 10, K.alpha(K.BONE, a))
	K.diamond(self, Vector2(br.end.x - 86.0, br.position.y + 31.0), 4.0, K.alpha(K.BONE, (0.4 + 0.6 * pulse) * a))
	_click_zones.append({"id": "mm_start_story", "kind": "start_story", "rect": br})
	K.key_row(self, px + 190.0, h - 28.0, [["↑↓", "MISSION"], ["ENTER", "LAUNCH"], ["ESC", "BACK"]], K.alpha(K.BONE, a), K.alpha(K.DIM, a), 10)


const TUTORIAL_DRILLS := [
	["MOVEMENT & PRECISION", "Move, sprint and land a clean headshot on the range target."],
	["TIME LEAP", "SPACE stops time. Wind up, dive, and fire while the world hangs still."],
	["CQC TAKEDOWN", "Close the distance and press E for a silent melee takedown."],
	["MARK & EXECUTE", "Aim, MARK up to three targets with ALT, then EXECUTE them with CTRL."],
	["BIO-GELS & ARMORY", "Collect gels and spend them in the armory on a new gun or upgrade."],
	["LIVE COMBAT TEST", "Put it all together against three armed guards."],
]


func _draw_tutorial_page(px: float, w: float, h: float, a: float) -> void:
	_page_header(px, a, "03", "TUTORIAL", "THE TRAINING BAY  ·  NO RECORDS, NO PERMADEATH")
	var col_w := 430.0
	var y := 160.0
	var done := _SaveManager.is_tutorial_done()
	for i in TUTORIAL_DRILLS.size():
		var d: Array = TUTORIAL_DRILLS[i]
		var r := Rect2(px - 18.0, y, col_w + 18.0, 54.0)
		K.plate(self, r, K.alpha(K.INK, 0.62 * a), K.alpha(K.LINE, a), 8.0, 1.0)
		K.text(self, K.mono(), Vector2(px, y + 22.0), "%02d" % (i + 1), 11, K.alpha(K.BRASS, a))
		K.text(self, K.display(), Vector2(px + 30.0, y + 23.0), str(d[0]), 17, K.alpha(K.BONE, a))
		K.text(self, K.display(), Vector2(px + 30.0, y + 42.0), str(d[1]), 11, K.alpha(K.DIM, a))
		if done:
			K.diamond(self, Vector2(r.end.x - 20.0, y + 18.0), 4.0, K.alpha(K.OK, a))
		y += 60.0
	var br := Rect2(px - 18.0, maxf(y + 14.0, h - 150.0), col_w + 18.0, 62.0)
	var bh := _hover_zone == "mm_start_tutorial"
	var pulse := 0.5 + 0.5 * sin(_clock_t * 3.2)
	K.plate(self, br, K.alpha(K.CHRONO.darkened(0.45 if bh else 0.62), 0.95 * a), K.alpha(K.CHRONO, a), 12.0, 1.6)
	K.text(self, K.wide(), Vector2(br.position.x + 28.0, br.position.y + 32.0), "REPLAY TUTORIAL" if done else "START TUTORIAL", 22, K.alpha(K.BONE, a))
	K.text(self, K.tracked(), Vector2(br.position.x + 29.0, br.position.y + 50.0), "ABOUT FIVE MINUTES  ·  EXIT VIA PAUSE MENU", 9, K.alpha(K.BONE, 0.75 * a))
	K.keycap(self, Vector2(br.end.x - 70.0, br.position.y + 38.0), "ENTER", 10, K.alpha(K.BONE, a))
	K.diamond(self, Vector2(br.end.x - 86.0, br.position.y + 31.0), 4.0, K.alpha(K.BONE, (0.4 + 0.6 * pulse) * a))
	_click_zones.append({"id": "mm_start_tutorial", "kind": "start_tutorial", "rect": br})
	K.key_row(self, px + 190.0, h - 28.0, [["ENTER", "START"], ["ESC", "BACK"]], K.alpha(K.BONE, a), K.alpha(K.DIM, a), 10)


## How strongly the 3D scene gets the stasis colour grade behind the menu.
func grade_amount() -> float:
	var title := 0.62
	var menu := 0.26
	match menu_stage:
		"intro":
			return title * clampf((_stage_t - FREEZE_AT + 0.25) / 0.35, 0.0, 1.0)
		"press_any":
			return title
		"to_menu":
			return lerpf(title, menu, clampf(_stage_t / TRANSITION_DURATION, 0.0, 1.0))
	return menu


## Cinematic intro and the "press any key" title card: a dark blue field, the stasis
## dial with the logo held at its centre, and rounds drifting through in slow motion.
func _draw_title_card(w: float, h: float, _accent: Color, vis_alpha: float) -> void:
	var a := clampf(vis_alpha, 0.0, 1.0)
	var intro := menu_stage == "intro"
	var t := _stage_t if intro else 99.0

	var reveal := 1.0
	if intro:
		reveal = clampf((t - 0.25) / 1.1, 0.0, 1.0)
		reveal = reveal * reveal * (3.0 - 2.0 * reveal)
	var frozen := t >= FREEZE_AT
	var settle := clampf((t - 0.30) / (FREEZE_AT - 0.30), 0.0, 1.0)
	settle = 1.0 - pow(1.0 - settle, 3.0)
	var ta := reveal * a

	_draw_title_backdrop(w, h, a, reveal)
	var c := Vector2(w * 0.5, h * 0.48)
	var r := h * 0.36
	if ta > 0.01:
		_draw_slow_bullets(w, h, c, r, ta)
		_draw_stasis_dial(c, r, ta, clampf((t - 0.2) / 1.3, 0.0, 1.0) if intro else 1.0)
		_draw_centered_wordmark(c, 1.45, ta, settle)

	# The time-stop pulse as the title locks.
	if intro and t >= FREEZE_AT and t < FREEZE_AT + 0.9:
		var u := (t - FREEZE_AT) / 0.9
		var pr := lerpf(r * 0.9, w * 0.75, 1.0 - pow(1.0 - u, 2.0))
		draw_arc(c, pr, 0.0, TAU, 128, K.alpha(K.CHRONO, 0.55 * (1.0 - u) * a), lerpf(6.0, 1.0, u), true)
		draw_arc(c, pr * 0.86, 0.0, TAU, 128, K.alpha(K.BONE, 0.22 * (1.0 - u) * a), 1.0, true)
		draw_rect(Rect2(0.0, 0.0, w, h), K.alpha(K.CHRONO, 0.14 * pow(1.0 - u, 3.0) * a))

	# Quiet readouts in the corners.
	var top_y := 34.0
	if ta > 0.01:
		var tc_t := minf(t, FREEZE_AT) if intro else FREEZE_AT
		var frames := int(tc_t * 24.0) % 24
		var tc := "T+ 00:00:%02d:%02d" % [int(tc_t), frames]
		draw_string(K.mono(), Vector2(0.0, top_y + 1.0), tc, HORIZONTAL_ALIGNMENT_RIGHT, w - 40.0, 14, K.alpha(K.CHRONO if frozen else K.BONE, 0.85 * ta))

	var bot_y := h - 30.0
	if intro and t >= 0.8 and a > 0.2:
		var skip_a := clampf((t - 0.8) / 0.4, 0.0, 0.72) * a
		draw_string(K.tracked(), Vector2(0.0, bot_y), "PRESS ANY KEY TO SKIP", HORIZONTAL_ALIGNMENT_RIGHT, w - 40.0, 10, K.alpha(K.DIM, skip_a))

	if menu_stage == "press_any" and a > 0.05:
		var fade_in := clampf(_stage_t / 0.45, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(_clock_t * 2.4)
		var pa := fade_in * a
		var y := minf(c.y + r + 58.0, h - 70.0)
		var cx := w * 0.5
		var txt := "PRESS ANY KEY"
		var tw := K.text_w(K.wide(), txt, 17)
		draw_string(K.wide(), Vector2(cx - tw * 0.5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, K.alpha(K.BONE, (0.55 + 0.45 * pulse) * pa))
		var sub := "TO RESUME TIME"
		draw_string(K.tracked(), Vector2(cx - K.text_w(K.tracked(), sub, 10) * 0.5, y + 22.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, K.alpha(K.CHRONO, 0.8 * pa))
		K.diamond(self, Vector2(cx - tw * 0.5 - 24.0, y - 6.0), 4.0, K.alpha(K.CHRONO, pa * (0.5 + 0.5 * pulse)), false)
		K.diamond(self, Vector2(cx + tw * 0.5 + 24.0, y - 6.0), 4.0, K.alpha(K.CHRONO, pa * (0.5 + 0.5 * pulse)), false)
		draw_string(K.mono(), Vector2(40.0, bot_y), BUILD_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, K.alpha(K.FAINT, pa))


static var _glow_tex: GradientTexture2D = null


static func _glow_texture() -> GradientTexture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		var col := Color(0.10, 0.26, 0.48)
		g.offsets = PackedFloat32Array([0.0, 0.105, 1.0])
		g.colors = PackedColorArray([Color(col, 0.27), Color(col, 0.27), Color(col, 0.0)])
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 256
		_glow_tex.height = 256
	return _glow_tex


## Opaque deep-blue field: vertical gradient, a cold glow pooled behind the dial,
## darkened edges. Covers the 3D scene entirely.
func _draw_title_backdrop(w: float, h: float, a: float, reveal: float, glow_at: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var top := Color(0.020, 0.040, 0.085)
	var bottom := Color(0.006, 0.012, 0.030)
	K.v_gradient(self, Rect2(0.0, 0.0, w, h), K.alpha(top, a), K.alpha(bottom, a), 24)
	var c := glow_at if glow_at.x >= 0.0 else Vector2(w * 0.5, h * 0.48)
	# Cold glow pooled behind the dial: one radial gradient quad (it used to be 40 stacked
	# near-full-screen translucent circles, which cost several ms of GPU fill every frame).
	var gr := h * 0.95
	draw_texture_rect(_glow_texture(), Rect2(c - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, Color(1.0, 1.0, 1.0, a * reveal))
	# Vignette on the left/right edges.
	K.h_gradient(self, Rect2(0.0, 0.0, w * 0.22, h), K.alpha(Color(0.0, 0.0, 0.01), 0.55 * a), K.alpha(Color(0.0, 0.0, 0.01), 0.0), 12)
	K.h_gradient(self, Rect2(w * 0.78, 0.0, w * 0.22, h), K.alpha(Color(0.0, 0.0, 0.01), 0.0), K.alpha(Color(0.0, 0.0, 0.01), 0.55 * a), 12)
	# Suspended dust, barely moving.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	for i in 110:
		var p := Vector2(rng.randf_range(0.0, w), rng.randf_range(0.0, h))
		p += Vector2(sin(_clock_t * 0.12 + float(i)), cos(_clock_t * 0.10 + float(i) * 1.7)) * 2.0
		var ma := rng.randf_range(0.06, 0.26) * a * reveal
		draw_circle(p, 1.6 if rng.randf() < 0.15 else 0.9, K.alpha(K.BONE.lerp(K.CHRONO, 0.5), ma))


## The stopwatch dial, drawn in as the intro plays (draw_in 0..1).
func _draw_stasis_dial(c: Vector2, r: float, a: float, draw_in: float) -> void:
	var sweep := TAU * (1.0 - pow(1.0 - draw_in, 3.0))
	var start := -PI * 0.5
	if sweep > 0.01:
		draw_arc(c, r, start, start + sweep, 180, K.alpha(K.CHRONO, 0.34 * a), 1.5, true)
		draw_arc(c, r + 12.0, start, start + sweep, 180, K.alpha(K.BONE, 0.07 * a), 1.0, true)
		draw_arc(c, r * 0.80, start, start + sweep, 180, K.alpha(K.CHRONO, 0.08 * a), 1.0, true)
	for i in 120:
		var ang := float(i) * TAU / 120.0
		if ang > sweep:
			break
		var major := i % 10 == 0
		var cardinal := i % 30 == 0
		var len := 15.0 if cardinal else (9.0 if major else 4.0)
		var dir := Vector2(cos(start + ang), sin(start + ang))
		var col := K.CHRONO if cardinal else K.BONE
		var alpha := (0.6 if cardinal else (0.28 if major else 0.10)) * a
		draw_line(c + dir * (r - len), c + dir * r, K.alpha(col, alpha), 1.3 if major else 1.0)
	# A faint orbit marker crawling round the outer ring, in deep slow motion.
	var om := start + _clock_t * 0.05
	K.diamond(self, c + Vector2(cos(om), sin(om)) * (r + 12.0), 3.0, K.alpha(K.CHRONO, 0.55 * a * draw_in))


## Inside the menu dial: a held clock face, hands stopped.
func _draw_menu_dial_core(c: Vector2, r: float, a: float) -> void:
	draw_circle(c, 4.0, K.alpha(K.CHRONO, 0.55 * a))
	draw_arc(c, 10.0, 0.0, TAU, 32, K.alpha(K.CHRONO, 0.25 * a), 1.0, true)
	var hour := -PI * 0.5 + 1.05
	var minute := -PI * 0.5 - 0.62
	draw_line(c, c + Vector2(cos(hour), sin(hour)) * r * 0.42, K.alpha(K.BONE, 0.35 * a), 2.0, true)
	draw_line(c, c + Vector2(cos(minute), sin(minute)) * r * 0.66, K.alpha(K.BONE, 0.28 * a), 1.4, true)


## STASIS / AGENT stacked and centred on a point, with the ruler and diamond beneath.
func _draw_centered_wordmark(c: Vector2, scale_f: float, a: float, settle: float) -> void:
	var big := int(round(58.0 * scale_f))
	var top_w := K.text_w(K.display(), TITLE_TOP, big)
	var bot_w := K.text_w(K.display(), TITLE_BOTTOM, big)
	var lift := (1.0 - settle) * 14.0
	var y1 := c.y - 6.0 * scale_f + lift
	K.text_shadow(self, K.display(), Vector2(c.x - top_w * 0.5, y1), TITLE_TOP, big, K.alpha(K.BONE, a))
	var y2 := y1 + 50.0 * scale_f
	var outline_col := K.CHRONO.lerp(K.BONE, 0.35)
	draw_string_outline(K.display(), Vector2(c.x - bot_w * 0.5, y2), TITLE_BOTTOM, HORIZONTAL_ALIGNMENT_LEFT, -1, big, maxi(1, int(2.0 * scale_f)), K.alpha(outline_col, a))
	var lw := maxf(top_w, bot_w) * 0.8
	var ry := y2 + 16.0 * scale_f
	K.ruler(self, Vector2(c.x - lw * 0.5 + 10.0, ry), lw - 10.0, 24, K.alpha(K.CHRONO, 0.42 * a), 6, 3.0)
	K.diamond(self, Vector2(c.x - lw * 0.5 + 2.0, ry), 3.4 * scale_f, K.alpha(K.CHRONO, 0.92 * a))


## Rounds suspended in stasis, scattered across the whole field at different depths.
## Each one materialises out of a time-ripple, drifts a short way while it decelerates,
## lingers, then dissolves and reappears somewhere new. Cycles are staggered so there is
## always a slow, overlapping procession: some blooming in, some at rest, some fading.
func _draw_slow_bullets(w: float, h: float, c: Vector2, r: float, a: float, min_x: float = 0.0) -> void:
	var count := 9 if min_x > 0.0 else 15
	# One shared, gently wandering flow so the field reads as a single frozen moment.
	var flow := Vector2.from_angle(-0.32 + sin(_clock_t * 0.021) * 0.25)
	var items: Array = []
	for j in count:
		var period := 13.0 + float(j % 4) * 2.7
		var clock := _clock_t + float(j) * period * 0.618034 * 1.7
		var cycle := int(floor(clock / period))
		var u := clock / period - float(cycle)
		var rng := RandomNumberGenerator.new()
		rng.seed = 90001 + j * 7919 + cycle * 104729
		var depth := rng.randf() # 0 = far, 1 = near
		var start := Vector2.ZERO
		var ok := false
		for attempt in 8:
			if min_x > 0.0:
				start = Vector2(rng.randf_range(min_x, w * 0.97), rng.randf_range(h * 0.08, h * 0.92))
			else:
				start = Vector2(rng.randf_range(w * 0.03, w * 0.97), rng.randf_range(h * 0.07, h * 0.93))
			# Keep the dial / wordmark clear.
			if start.distance_to(c) > r * 1.25:
				ok = true
				break
		if not ok:
			continue
		var dir := flow.rotated(rng.randf_range(-0.55, 0.55))
		if rng.randf() < 0.5:
			dir = -dir
		var sc := lerpf(0.42, 1.30, depth)
		# Near rounds drift further (parallax); motion eases out as the round settles.
		var travel := lerpf(18.0, 70.0, depth) * rng.randf_range(0.8, 1.2)
		var ease_u := 1.0 - pow(1.0 - u, 2.2)
		var p := start + dir * travel * ease_u
		if p.distance_to(c) < r * 0.95:
			continue
		# Long, soft fade in and out with a held middle.
		var fin := clampf(u / 0.32, 0.0, 1.0)
		var fout := clampf((1.0 - u) / 0.34, 0.0, 1.0)
		fin = fin * fin * (3.0 - 2.0 * fin)
		fout = fout * fout * (3.0 - 2.0 * fout)
		var fade := fin * fout * lerpf(0.45, 1.0, depth)
		if fade <= 0.004:
			continue
		items.append([depth, p, sc, dir, a * fade, fin, fout])
	# Far rounds first so near ones layer over them.
	items.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	for it in items:
		var p2: Vector2 = it[1]
		var dir2: Vector2 = it[3]
		_draw_frozen_bullet(p2, float(it[2]), p2 + dir2 * 1000.0, float(it[4]), float(it[5]), float(it[6]))


## emerge: 0..1 as the round materialises (trail grows, a ripple blooms outward);
## settle: 1..0 as it dissolves (trail recedes first).
func _draw_frozen_bullet(p: Vector2, s: float, target: Vector2, a: float, emerge: float = 1.0, settle: float = 1.0) -> void:
	var dir := (target - p).normalized()
	var ang := dir.angle()
	# Vapour trail behind it, fading back along the path; it unspools as the round emerges.
	var trail := 170.0 * lerpf(0.25, 1.0, emerge) * lerpf(0.55, 1.0, settle)
	for i in 14:
		var f0 := float(i) / 14.0
		var f1 := float(i + 1) / 14.0
		var p0 := p - dir * (8.0 + f0 * trail) * s
		var p1 := p - dir * (8.0 + f1 * trail) * s
		draw_line(p0, p1, K.alpha(K.BONE, 0.30 * (1.0 - f0) * (1.0 - f0 * 0.3) * a), maxf(1.0, 2.2 * s * (1.0 - f0)), true)
	# Materialise bloom: a single ring that expands and thins as the round arrives.
	if emerge < 0.999:
		var bloom := 1.0 - emerge
		draw_arc(p, (10.0 + 46.0 * emerge) * s, 0.0, TAU, 56, K.alpha(K.CHRONO, 0.55 * bloom * minf(a * 3.0, 1.0)), maxf(1.0, 2.4 * bloom * s), true)
	# Ripple rings (drawn squashed, facing the flight direction).
	draw_set_transform(p, ang, Vector2(0.38, 1.0))
	for k in 3:
		var rr := (16.0 + float(k) * 11.0 + sin(_clock_t * 1.6 + float(k)) * 1.2) * s
		draw_arc(Vector2.ZERO, rr, 0.0, TAU, 48, K.alpha(K.CHRONO, (0.50 - float(k) * 0.14) * a), 1.2, true)
	draw_set_transform(p, ang, Vector2.ONE)
	# The round itself: brass case, copper tip pointing along the path.
	var bl := 15.0 * s
	var bw := 5.0 * s
	draw_rect(Rect2(-bl * 0.5, -bw * 0.5, bl * 0.7, bw), K.alpha(K.BRASS, a))
	draw_circle(Vector2(bl * 0.2, 0.0), bw * 0.5, K.alpha(Color(0.80, 0.48, 0.30), a))
	draw_line(Vector2(-bl * 0.5, -bw * 0.5), Vector2(bl * 0.2, -bw * 0.5), K.alpha(K.BONE, 0.6 * a), 1.0)
	# A slow glint travelling along the case while it rests.
	var g := 0.5 + 0.5 * sin(_clock_t * 0.9 + p.x * 0.013 + p.y * 0.007)
	draw_line(Vector2(lerpf(-bl * 0.45, bl * 0.1, g), -bw * 0.35), Vector2(lerpf(-bl * 0.45, bl * 0.1, g) + bl * 0.12, -bw * 0.35), K.alpha(Color(1.0, 0.96, 0.84), 0.75 * a * settle * emerge), maxf(1.0, 1.3 * s), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
