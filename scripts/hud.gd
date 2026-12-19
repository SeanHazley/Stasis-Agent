extends Control

## In-run interface: combat HUD, wave banners, the between-wave augment draft,
## the run summary on death, and the pause terminal (briefing, powers, armory,
## suit augments and field manual). Everything is drawn with UIKit.

const _MainMenu := preload("res://scripts/main_menu.gd")
const _StoryCutscene := preload("res://scripts/story_cutscene.gd")
const _RunConfig := preload("res://scripts/run_config.gd")
const _SaveManager := preload("res://scripts/save_manager.gd")
const K := preload("res://scripts/ui_kit.gd")

var player: Node = null
var match_node: Node = null

var _main_menu: Control
var _cutscene: Control
var _cutscene_level := "story_penthouse"

var _intro := 0.0
var _callout_text := ""
var _callout_t := 0.0
var _callout_col := K.BONE
var _seen_wave := -1
var _seen_chamber_idx := -1
var _seen_chamber_state := ""
var _chamber_info: Dictionary = {}
var _banner_t := 0.0
var _banner_title := ""
var _banner_sub := ""
var _threats: Array = []
var _threat_t := 0.0
var _gel_pop_t := 0.0
var _gel_last_delta := 0
var _status_msg := ""
var _status_t := 0.0
var _save_banner_msg := ""
var _save_banner_t := 0.0
var _last_hud_usec := 0
var _fx_bar_h := 0.0
var _exec_a := 0.0
var _fx_tint_a := 0.0
var _fx_tint_col := Color(0.08, 0.26, 0.38)
var _fx_ring_r := 0.44
var _fx_ring_a := 0.0
var _fx_windup_a := 0.0
var _fx_charge := 0.0
var _ads_t := 0.0
var _dead_t := 0.0
var _victory_t := 0.0
var _draft_t := 0.0
var _clock := 0.0
var _hit_t := 0.0
var _hit_max_t := 0.24
var _hit_kind := "body"
var _dmg_arcs: Array[Dictionary] = []
var _settings_cache: Dictionary = {}

# Pause terminal state
var menu_open := false
# Pause menu (ESC): shares menu_open's time hold, draws its own panel instead of the terminal.
var _pause_open := false
var _pause_view := "main" # "main" or "controls"
var _pause_index := 0
var _pause_note := ""
var _pause_note_t := 0.0
var _pause_confirm := ""
var _pause_mouse_anchor := Vector2(-9999.0, -9999.0)
var active_tab := 1 # 0=BRIEFING, 1=POWERS, 2=ARMORY, 3=AUGMENTS, 4=MANUAL
var selected_category := "power" # "power", "weapon", "enhancement"
var selected_id := "chrono_leap"
var selected_tree_idx := 0 # 0 = base / overview node
var _click_zones: Array[Dictionary] = []
var _hover_zone := ""

const TAB_NAMES: Array[String] = [
	"BRIEFING",
	"POWERS",
	"ARMORY",
	"AUGMENTS",
	"MANUAL"
]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu = _MainMenu.new()
	add_child(_main_menu)
	_cutscene = _StoryCutscene.new()
	add_child(_cutscene)
	_cutscene.connect("cutscene_finished", _on_cutscene_finished)
	_bind_player()


func _bind_player() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player:
		if not player.is_connected("string_finished", _on_string):
			player.connect("string_finished", _on_string)
		if player.has_signal("execute_denied") and not player.is_connected("execute_denied", _on_execute_denied):
			player.connect("execute_denied", _on_execute_denied)
		if player.has_signal("gel_changed") and not player.is_connected("gel_changed", _on_gel_changed):
			player.connect("gel_changed", _on_gel_changed)
		if player.has_signal("weapon_locked") and not player.is_connected("weapon_locked", _on_weapon_locked):
			player.connect("weapon_locked", _on_weapon_locked)
		if player.has_signal("hit_confirmed") and not player.is_connected("hit_confirmed", _on_hit_confirmed):
			player.connect("hit_confirmed", _on_hit_confirmed)
		if player.has_signal("damage_taken") and not player.is_connected("damage_taken", _on_damage_taken):
			player.connect("damage_taken", _on_damage_taken)
		if player.has_signal("story_weapon_picked") and not player.is_connected("story_weapon_picked", _on_story_weapon_picked):
			player.connect("story_weapon_picked", _on_story_weapon_picked)
		if player.has_signal("ammo_empty") and not player.is_connected("ammo_empty", _on_ammo_empty):
			player.connect("ammo_empty", _on_ammo_empty)
	_settings_cache = _SaveManager.get_settings()


func _on_ammo_empty(weapon_id: String) -> void:
	var spec: Dictionary = WeaponCatalog.WEAPONS.get(weapon_id, {})
	_callout("%s EMPTY  —  SWITCH GUN [1-2] OR GRAB AMMO DROPS" % str(spec.get("short_name", weapon_id)).to_upper(), 1.8, K.SIGNAL)


func show_story_callout(msg: String, duration: float = 3.2) -> void:
	_callout(msg, duration, K.CHRONO)


func _on_story_weapon_picked(weapon_id: String) -> void:
	var spec: Dictionary = WeaponCatalog.WEAPONS.get(weapon_id, {})
	_callout("%s SCAVENGED  —  [1-2] SWITCH" % str(spec.get("name", weapon_id)).to_upper(), 3.2, K.BRASS)


func _callout(msg: String, t: float, col := K.BONE) -> void:
	_callout_text = msg
	_callout_t = t
	_callout_col = col


func _on_execute_denied(reason: String) -> void:
	if menu_open:
		return
	if reason == "not_charged":
		var pct := int(round(float(player.get("execute_gauge")) * 100.0)) if player else 0
		_callout("EXECUTE %d%%  —  KILL OR TAKEDOWN [E] TO CHARGE" % pct, 1.4, K.DIM)
	elif reason == "no_marks":
		_callout("MARK TARGETS WITH [ALT] FIRST", 1.4, K.DIM)
	else:
		_callout("NO MARK IN RANGE  —  MOVE CLOSER OR CLEAR THE SIGHTLINE", 1.4, K.DIM)


func _on_gel_changed(_new_total: int, delta_amount: int) -> void:
	_gel_last_delta = delta_amount
	_gel_pop_t = 1.0


func _on_weapon_locked(weapon_id: String) -> void:
	if weapon_id.is_empty():
		_callout("EMPTY SLOT  —  PICK UP A GUN TO FILL IT", 1.4, K.SIGNAL)
		return
	var spec: Dictionary = WeaponCatalog.WEAPONS.get(weapon_id, {})
	_callout("%s LOCKED  —  BUY IT IN THE ARMORY [TAB]" % str(spec.get("short_name", weapon_id)), 1.6, K.SIGNAL)


func _on_string(count: int) -> void:
	var words := ["", "HEADSHOT", "DOUBLE EXECUTE", "TRIPLE EXECUTE", "QUAD EXECUTE"]
	_callout(words[mini(count, 4)], 1.35, K.SIGNAL if count >= 2 else K.BONE)


func _on_hit_confirmed(kind: String) -> void:
	_hit_kind = kind
	_hit_max_t = 0.34 if kind in ["head", "kill", "armor"] else 0.22
	_hit_t = _hit_max_t


func _on_damage_taken(from_world: Vector3, _amount: float) -> void:
	if from_world == Vector3.ZERO:
		return
	_dmg_arcs.append({"from": from_world, "t": 1.15, "max_t": 1.15})
	while _dmg_arcs.size() > 6:
		_dmg_arcs.pop_front()


func _in_main_menu() -> bool:
	return bool(match_node.get("in_main_menu")) if match_node else false


func _is_tutorial() -> bool:
	return match_node != null and match_node.has_method("is_tutorial") and bool(match_node.call("is_tutorial"))


func _is_story() -> bool:
	return match_node != null and match_node.has_method("is_story") and bool(match_node.call("is_story"))


func _is_story_complete() -> bool:
	return _is_story() and match_node != null and bool(match_node.get("story_complete"))


func _awaiting_augment() -> bool:
	return match_node != null and bool(match_node.get("awaiting_augment"))


func _is_intermission() -> bool:
	return match_node != null and match_node.has_method("is_intermission") and bool(match_node.call("is_intermission"))


func _fetch_chamber_info() -> Dictionary:
	if match_node == null or _is_tutorial() or _is_story():
		return {"multi_chamber": false}
	if match_node.has_method("get_chamber_hud_info"):
		var raw: Variant = match_node.call("get_chamber_hud_info")
		if raw is Dictionary:
			return raw as Dictionary
	return {"multi_chamber": false}


func _is_multi_chamber() -> bool:
	return bool(_chamber_info.get("multi_chamber", false))


func _is_advancing_chamber() -> bool:
	return _is_multi_chamber() and str(_chamber_info.get("state", "")) == "advance"


func _p_bool(prop: String, fallback: bool = false) -> bool:
	if player == null:
		return fallback
	if prop in player:
		return bool(player.get(prop))
	return fallback


func _p_float(prop: String, fallback: float = 0.0) -> float:
	if player == null:
		return fallback
	if prop in player:
		return float(player.get(prop))
	return fallback


func _is_cutscene_active() -> bool:
	if _cutscene != null and _cutscene.has_method("is_active") and bool(_cutscene.call("is_active")):
		return true
	return match_node != null and bool(match_node.get("cutscene_active"))


func start_story_cutscene(level_id: String = "story_penthouse") -> void:
	if _cutscene == null:
		return
	menu_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutscene_level = level_id
	if level_id == "story_citadel":
		_cutscene.call("start", _StoryCutscene.MISSION2_DIALOGUE, "MISSION 02 // ASHEN CITADEL")
	elif level_id == "story_rooftops":
		_cutscene.call("start", _StoryCutscene.MISSION3_DIALOGUE, "MISSION 03 // MERIDIAN SKYLINE")
	else:
		_cutscene.call("start", _StoryCutscene.MISSION1_DIALOGUE, "MISSION 01 // PENTHOUSE")
	queue_redraw()


func stop_story_cutscene() -> void:
	if _cutscene != null and _cutscene.has_method("is_active") and bool(_cutscene.call("is_active")):
		_cutscene.call("finish", true)
	queue_redraw()


func _on_cutscene_finished(_skipped: bool) -> void:
	if match_node and match_node.has_method("end_story_cutscene"):
		match_node.call("end_story_cutscene", _skipped)
	if _cutscene_level == "story_citadel":
		_callout("MISSION 02 LIVE  —  STAY UNSEEN", 2.8, K.BRASS)
	elif _cutscene_level == "story_rooftops":
		_callout("MISSION 03 LIVE  —  MIND THE GAPS", 2.8, K.BRASS)
	else:
		_callout("MISSION 01 LIVE  —  BREACH THE GRAND BALLROOM", 2.8, K.BRASS)
	queue_redraw()


func set_menu_open(open: bool, tab_index: int = -1) -> void:
	if open and (_awaiting_augment() or _is_cutscene_active()):
		return
	menu_open = open
	if not open:
		_pause_open = false
		_set_world_paused(false)
	_hover_zone = ""
	if tab_index >= 0 and tab_index < TAB_NAMES.size():
		active_tab = tab_index
		_select_default_for_tab(true)
	if player:
		# A pending augment draft keeps time held even after the terminal closes.
		player.set("menu_open", menu_open or _awaiting_augment())
	if menu_open:
		mouse_filter = Control.MOUSE_FILTER_STOP
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if player and not bool(player.get("dead")) and not _awaiting_augment():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			Engine.time_scale = 1.0
	queue_redraw()


func _select_default_for_tab(force: bool) -> void:
	if active_tab == 2:
		selected_category = "weapon"
		if force or not WeaponCatalog.WEAPONS.has(selected_id):
			selected_id = str(player.get("equipped_weapon")) if player else "pistol"
	elif active_tab == 1:
		selected_category = "power"
		if force or not WeaponCatalog.POWERS.has(selected_id):
			selected_id = "chrono_leap"
	elif active_tab == 3:
		selected_category = "enhancement"
		if force or not WeaponCatalog.ENHANCEMENTS.has(selected_id):
			selected_id = "enh_armor"
	selected_tree_idx = 0


func _mark_input_handled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _input(event: InputEvent) -> void:
	if match_node and _in_main_menu():
		return
	if _is_cutscene_active():
		return
	if player and bool(player.get("dead")):
		_input_dead(event)
		return
	if _is_victory():
		_input_victory(event)
		return
	if _is_story_complete():
		if event is InputEventKey and event.pressed and not event.echo:
			var ck := (event as InputEventKey).keycode
			if ck == KEY_R and match_node and match_node.has_method("start_story_mode"):
				match_node.call("start_story_mode", str(match_node.get("current_env")))
				_mark_input_handled()
				return
			elif ck == KEY_M:
				_to_main_menu()
				_mark_input_handled()
				return
		_input_pointer(event)
		return
	if _awaiting_augment():
		_input_draft(event)
		return
	if _pause_open:
		_input_pause(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if not menu_open and (k == KEY_ENTER or k == KEY_KP_ENTER) and (_is_intermission() or _is_advancing_chamber()):
			if match_node and match_node.has_method("skip_intermission"):
				match_node.call("skip_intermission")
			_mark_input_handled()
			return
		if k == KEY_F5:
			if match_node and match_node.has_method("quick_save"):
				var saved_ok: bool = bool(match_node.call("quick_save"))
				show_save_notification("RUN SAVED" if saved_ok else "SAVING UNAVAILABLE HERE")
			_mark_input_handled()
			return
		if k == KEY_M and match_node and (bool(match_node.get("tutorial_complete")) or bool(match_node.get("story_complete"))):
			return
		if k == KEY_TAB:
			set_menu_open(not menu_open, 2 if not menu_open else -1)
			_mark_input_handled()
			return
		elif k == KEY_B:
			if not menu_open or active_tab != 2:
				set_menu_open(true, 2)
			else:
				set_menu_open(false)
			_mark_input_handled()
			return
		elif k == KEY_ESCAPE:
			if menu_open:
				set_menu_open(false)
			else:
				set_pause_open(true)
			_mark_input_handled()
			return
		elif menu_open:
			if k == KEY_Q or k == KEY_LEFT:
				_switch_tab(-1)
				_mark_input_handled()
				return
			elif k == KEY_E or k == KEY_RIGHT:
				_switch_tab(1)
				_mark_input_handled()
				return
			elif k == KEY_UP or k == KEY_W:
				_step_item(-1)
				_mark_input_handled()
				return
			elif k == KEY_DOWN or k == KEY_S:
				_step_item(1)
				_mark_input_handled()
				return
			elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				if active_tab == 0:
					set_menu_open(false)
				else:
					_activate_selected_node()
				_mark_input_handled()
				return
			elif k == KEY_M and active_tab == 0:
				_mark_input_handled()
				_to_main_menu()
				return

	if not menu_open:
		return
	_input_pointer(event)


func _input_pointer(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = (event as InputEventMouseMotion).position
		var found := ""
		for z in _click_zones:
			if (z["rect"] as Rect2).has_point(mpos):
				found = str(z["id"])
				break
		if found != _hover_zone:
			_hover_zone = found
			queue_redraw()
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = (event as InputEventMouseButton).position
		for z in _click_zones:
			if (z["rect"] as Rect2).has_point(mpos):
				_mark_input_handled()
				_handle_zone_click(z)
				return


func _is_victory() -> bool:
	return match_node != null and bool(match_node.get("run_victory"))


func _input_dead(event: InputEvent) -> void:
	# R / M keys are handled by the player; this adds clickable buttons.
	if _dead_t < 0.6:
		return
	_input_pointer(event)


func _input_victory(event: InputEvent) -> void:
	if _victory_t < 0.5:
		return
	_input_pointer(event)


func _input_draft(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		var idx := -1
		if k == KEY_1 or k == KEY_KP_1:
			idx = 0
		elif k == KEY_2 or k == KEY_KP_2:
			idx = 1
		elif k == KEY_3 or k == KEY_KP_3:
			idx = 2
		if idx >= 0 and _draft_t > 0.5:
			_pick_augment(idx)
		_mark_input_handled()
		return
	if _draft_t > 0.5:
		_input_pointer(event)


func _pick_augment(idx: int) -> void:
	if match_node and match_node.has_method("choose_augment"):
		var choices: Array = match_node.get("augment_choices")
		var nm := str((choices[idx] as Dictionary).get("name", "")) if idx < choices.size() else ""
		if bool(match_node.call("choose_augment", idx)):
			_callout("AUGMENT ACQUIRED  —  %s" % nm, 1.8, K.BRASS)
			if player and player.has_method("_play"):
				player.call("_play", "execute", 1.25, -5.0)
			_draft_t = 0.0
			_hover_zone = ""


func _retry() -> void:
	_set_world_paused(false)
	_RunConfig.skip_menu_on_reload = true
	Engine.time_scale = 1.0
	if is_inside_tree():
		get_tree().set_meta("executing", false)
		get_tree().reload_current_scene()


func _to_main_menu() -> void:
	set_menu_open(false)
	if match_node and match_node.has_method("return_to_main_menu"):
		match_node.call("return_to_main_menu")


func _switch_tab(delta_tab: int) -> void:
	active_tab = posmod(active_tab + delta_tab, TAB_NAMES.size())
	_select_default_for_tab(false)
	queue_redraw()


func _tab_items() -> Array:
	match active_tab:
		1:
			return WeaponCatalog.POWERS_ORDER
		2:
			return WeaponCatalog.WEAPON_ORDER
		3:
			return WeaponCatalog.ENHANCEMENTS_ORDER
	return []


func _step_item(step: int) -> void:
	var items := _tab_items()
	if items.is_empty():
		return
	var idx := items.find(selected_id)
	selected_id = str(items[posmod(idx + step, items.size())])
	selected_tree_idx = 0
	queue_redraw()


func _handle_zone_click(z: Dictionary) -> void:
	var kind := str(z.get("kind", ""))
	match kind:
		"pause_item":
			_pause_index = int(z.get("index", 0))
			_activate_pause_item()
		"pause_setting":
			_pause_step_setting(str(z.get("key", "")), float(z.get("delta", 0.0)))
		"pause_back":
			_pause_view = "main"
		"tab":
			active_tab = int(z.get("index", 1))
			_switch_tab(0)
		"tab_prev":
			_switch_tab(-1)
		"tab_next":
			_switch_tab(1)
		"medallion", "item":
			selected_category = str(z.get("cat", "power"))
			selected_id = str(z.get("item_id", "chrono_leap"))
			selected_tree_idx = 0
			if selected_category == "weapon":
				active_tab = 2
			elif selected_category == "power":
				active_tab = 1
			elif selected_category == "enhancement":
				active_tab = 3
		"tree_node":
			var t_idx := int(z.get("tree_idx", 0))
			if selected_tree_idx == t_idx:
				_activate_selected_node()
			else:
				selected_tree_idx = t_idx
		"action_buy":
			_activate_selected_node()
		"action_tutorial":
			set_menu_open(true, 2 if active_tab != 2 else 1)
		"action_exit":
			set_menu_open(false)
		"action_save":
			if match_node and match_node.has_method("quick_save"):
				var ok: bool = bool(match_node.call("quick_save"))
				show_save_notification("RUN SAVED" if ok else "SAVING UNAVAILABLE HERE")
		"action_main_menu":
			_to_main_menu()
			return
		"setting_step":
			_step_setting(str(z.get("key", "")), float(z.get("delta", 0.0)))
		"augment":
			_pick_augment(int(z.get("index", 0)))
		"dead_retry":
			_retry()
			return
		"dead_menu":
			_RunConfig.skip_menu_on_reload = false
			Engine.time_scale = 1.0
			if is_inside_tree():
				get_tree().set_meta("executing", false)
				get_tree().reload_current_scene()
			return
	if is_inside_tree():
		queue_redraw()


func _activate_selected_node() -> void:
	if player == null:
		return
	if selected_category == "weapon":
		var wspec: Dictionary = WeaponCatalog.WEAPONS.get(selected_id, {})
		if wspec.is_empty():
			return
		var owned: Array = player.get("owned_weapons")
		if selected_tree_idx == 0 or not owned.has(selected_id):
			var res := str(player.call("buy_or_equip_weapon", selected_id))
			if res == "bought":
				_set_status("PURCHASED & EQUIPPED  %s" % str(wspec.get("name", "")))
			elif res == "equipped":
				_set_status("EQUIPPED  %s" % str(wspec.get("name", "")))
			else:
				_set_status("NOT ENOUGH BIO-GEL  (NEED %d)" % int(wspec.get("cost", 0)), true)
		else:
			var ups: Array = wspec.get("upgrades", [])
			var u_i := selected_tree_idx - 1
			if u_i >= 0 and u_i < ups.size():
				_buy(ups[u_i])
	elif selected_category == "power":
		var tree: Array = (WeaponCatalog.POWERS.get(selected_id, {}) as Dictionary).get("tree", [])
		var t_i := selected_tree_idx - 1
		if t_i < 0:
			# Overview selected: buy the first node not yet owned.
			for i in tree.size():
				if not bool(player.call("has_upgrade", str(tree[i]["id"]))):
					t_i = i
					break
		if t_i >= 0 and t_i < tree.size():
			_buy(tree[t_i])
		else:
			_set_status("EVERY UPGRADE IN THIS TREE IS ACTIVE")
	elif selected_category == "enhancement":
		var espec: Dictionary = WeaponCatalog.ENHANCEMENTS.get(selected_id, {})
		if not espec.is_empty():
			_buy({"id": selected_id, "name": espec["name"], "cost": espec["cost"]})


func _buy(node: Dictionary) -> void:
	var res := str(player.call("buy_upgrade", str(node["id"]), int(node["cost"])))
	if res == "bought":
		_set_status("INSTALLED  %s" % str(node["name"]))
	elif res == "already_owned":
		_set_status("ALREADY INSTALLED")
	else:
		_set_status("NOT ENOUGH BIO-GEL  (NEED %d)" % int(node["cost"]), true)


var _status_bad := false


func _set_status(msg: String, bad := false) -> void:
	_status_msg = msg
	_status_t = 2.4
	_status_bad = bad


func show_save_notification(msg: String = "RUN SAVED") -> void:
	_save_banner_msg = msg
	_save_banner_t = 2.2
	queue_redraw()


func _process(delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_dt := clampf(float(now_usec - _last_hud_usec) * 0.000001, 0.0001, 0.05) if _last_hud_usec > 0 else clampf(delta / maxf(Engine.time_scale, 0.001), 0.0001, 0.05)
	_last_hud_usec = now_usec
	_clock += real_dt
	_pause_note_t = maxf(0.0, _pause_note_t - real_dt)
	_bind_player()
	if match_node == null:
		match_node = get_tree().get_first_node_in_group("match")
	var in_mm := _in_main_menu()
	if _main_menu and _main_menu.visible != in_mm:
		_main_menu.call("set_active", in_mm)
		if in_mm and menu_open:
			menu_open = false
	if in_mm:
		_seen_wave = -1
		_seen_chamber_idx = -1
		_seen_chamber_state = ""
		_chamber_info = {"multi_chamber": false}
		_intro = 0.0
		_update_menu_grade()
		queue_redraw()
		return
	_chamber_info = _fetch_chamber_info()
	_intro += real_dt
	_callout_t = maxf(0.0, _callout_t - real_dt)
	_banner_t = maxf(0.0, _banner_t - real_dt)
	_threat_t = maxf(0.0, _threat_t - real_dt)
	_gel_pop_t = maxf(0.0, _gel_pop_t - real_dt)
	_status_t = maxf(0.0, _status_t - real_dt)
	_save_banner_t = maxf(0.0, _save_banner_t - real_dt)
	_hit_t = maxf(0.0, _hit_t - real_dt)
	if not _dmg_arcs.is_empty():
		var live_arcs: Array[Dictionary] = []
		for arc in _dmg_arcs:
			var nt := float(arc["t"]) - real_dt
			if nt > 0.0:
				arc["t"] = nt
				live_arcs.append(arc)
		_dmg_arcs = live_arcs
	var dead := player != null and bool(player.get("dead"))
	var won := _is_victory()
	_dead_t = _dead_t + real_dt if dead else 0.0
	_victory_t = _victory_t + real_dt if won else 0.0
	_draft_t = _draft_t + real_dt if _awaiting_augment() else 0.0
	if dead or won or _awaiting_augment() or _is_story_complete():
		mouse_filter = Control.MOUSE_FILTER_STOP
	elif not menu_open:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	var target_ads := 1.0 if (player and not menu_open and bool(player.get("aiming"))) else 0.0
	_ads_t = lerpf(_ads_t, target_ads, 1.0 - exp(-14.0 * real_dt))
	_update_time_stop_fx_smooth(real_dt)
	_update_post_grade(real_dt, dead)
	_track_wave()
	queue_redraw()


func _track_wave() -> void:
	if match_node == null:
		return
	if _is_tutorial() or _is_story():
		_seen_wave = int(match_node.get("wave"))
		return
	var multi := _is_multi_chamber()
	var ch_state := str(_chamber_info.get("state", "combat")) if multi else "combat"
	var ch_idx := int(_chamber_info.get("active_index", 0)) if multi else 0
	var ch_total := maxi(int(_chamber_info.get("total", 4)), 1) if multi else 1
	var ch_name := str(_chamber_info.get("active_name", "")) if multi else ""
	if multi:
		_seen_chamber_state = ch_state
	if _is_intermission() or (multi and ch_state == "advance"):
		return
	var wv := int(match_node.get("wave"))
	var alive_n := int(match_node.get("alive"))
	var trigger_new := (wv != _seen_wave) or (multi and ch_state == "combat" and ch_idx != _seen_chamber_idx and alive_n > 0)
	if trigger_new:
		_seen_wave = wv
		_seen_chamber_idx = ch_idx
		var max_w := _RunConfig.MAX_WAVES
		if multi and not ch_name.is_empty():
			if wv >= max_w:
				_banner_title = "FINAL WAVE  //  %s" % ch_name
				_banner_sub = "CHAMBER %02d/%02d  ·  HOLD THE LINE  ·  %d HOSTILES" % [ch_idx + 1, ch_total, alive_n]
			else:
				_banner_title = ch_name
				_banner_sub = "CHAMBER %02d/%02d  ·  WAVE %02d/%02d  ·  %d HOSTILES INBOUND" % [ch_idx + 1, ch_total, wv, max_w, alive_n]
		elif wv >= max_w:
			_banner_title = "FINAL WAVE  //  %02d/%02d" % [wv, max_w]
			_banner_sub = "HOLD THE LINE  ·  %d HOSTILES INBOUND" % alive_n
		else:
			_banner_title = "WAVE %02d / %02d" % [wv, max_w]
			_banner_sub = "%d HOSTILES INBOUND" % alive_n
		var fresh: Array = match_node.get("new_threats") if match_node.get("new_threats") is Array else []
		_threats = fresh.duplicate()
		if not _threats.is_empty():
			if multi and not ch_name.is_empty():
				_banner_sub = "NEW HOSTILE TYPE  ·  CHAMBER %02d/%02d  ·  %d HOSTILES" % [ch_idx + 1, ch_total, alive_n]
			else:
				_banner_sub = "NEW HOSTILE TYPE  ·  %d HOSTILES INBOUND" % alive_n
			_threat_t = 5.5
		_banner_t = 2.6


func _update_time_stop_fx_smooth(real_dt: float) -> void:
	var target_bar := 0.0
	var target_tint_a := 0.0
	var target_tint_col := Color(0.08, 0.26, 0.38)
	var target_ring_r := 0.44
	var target_ring_a := 0.0
	var target_windup_a := 0.0
	var target_charge := 0.0

	if player and not menu_open and not _awaiting_augment():
		var executing := bool(player.get("executing"))
		var focusing := bool(player.get("focusing"))
		var shootdodge_air := bool(player.get("shootdodge_air"))
		var leap_phase := str(player.get("leap_phase"))
		var leap_t := float(player.get("_leap_phase_t"))
		var leap_flash := float(player.get("leap_flash"))
		var time_stopped := bool(player.call("is_time_stopped")) if player.has_method("is_time_stopped") else false

		if executing:
			target_bar = 72.0
			target_tint_a = 0.08
			target_tint_col = Color(0.30, 0.02, 0.02)
		elif leap_phase == "windup":
			var wp := clampf(leap_t / 0.30, 0.0, 1.0)
			var we := wp * wp * (3.0 - 2.0 * wp)
			target_bar = 44.0
			target_tint_a = 0.16
			target_ring_r = lerpf(0.43, 0.23, we)
			target_ring_a = 0.30
			target_windup_a = 0.72
			target_charge = we
		elif time_stopped:
			target_bar = 44.0
			target_tint_a = 0.14 + leap_flash * 0.08
			target_ring_r = 0.43
			target_ring_a = 0.32
		elif shootdodge_air:
			target_bar = 36.0
			target_tint_a = 0.10
			target_tint_col = Color(0.06, 0.16, 0.24)
			target_ring_r = 0.45
			target_ring_a = 0.16
		elif executing or focusing:
			target_bar = 34.0
			if focusing:
				target_tint_a = 0.07
				target_tint_col = Color(0.12, 0.30, 0.46)

	var fast := 1.0 - exp(-12.0 * real_dt)
	var mid := 1.0 - exp(-9.5 * real_dt)
	var exec_on := player != null and bool(player.get("executing")) and not menu_open
	_exec_a = lerpf(_exec_a, 1.0 if exec_on else 0.0, 1.0 - exp(-(16.0 if exec_on else 6.0) * real_dt))
	_fx_bar_h = lerpf(_fx_bar_h, target_bar, mid)
	_fx_tint_a = lerpf(_fx_tint_a, target_tint_a, mid)
	_fx_tint_col = _fx_tint_col.lerp(target_tint_col, mid)
	_fx_ring_r = lerpf(_fx_ring_r, target_ring_r, fast)
	_fx_ring_a = lerpf(_fx_ring_a, target_ring_a, mid)
	_fx_windup_a = lerpf(_fx_windup_a, target_windup_a, fast)
	_fx_charge = lerpf(_fx_charge, target_charge, fast)


var _post_mat: ShaderMaterial = null
var _collapse := 0.0


func _update_post_grade(real_dt: float, dead: bool) -> void:
	if _post_mat == null and match_node:
		var rect := match_node.get_node_or_null("PainterlyPost/PainterlyRect") as CanvasItem
		if rect:
			_post_mat = rect.material as ShaderMaterial
	if _post_mat == null:
		return
	_collapse = move_toward(_collapse, 1.0 if dead else 0.0, real_dt * (0.8 if dead else 4.0))
	_post_mat.set_shader_parameter("chrono", 0.0 if menu_open else chrono_grade_amount())
	_post_mat.set_shader_parameter("collapse", _collapse)
	_post_mat.set_shader_parameter("execute", 0.0 if menu_open else _exec_a)


## Behind the main menu, the menu chooses how much stasis grade to show.
func _update_menu_grade() -> void:
	if _post_mat == null and match_node:
		var rect := match_node.get_node_or_null("PainterlyPost/PainterlyRect") as CanvasItem
		if rect:
			_post_mat = rect.material as ShaderMaterial
	if _post_mat == null:
		return
	var amt := float(_main_menu.call("grade_amount")) if _main_menu and _main_menu.has_method("grade_amount") else 0.0
	_post_mat.set_shader_parameter("chrono", amt)
	_post_mat.set_shader_parameter("collapse", 0.0)
	_post_mat.set_shader_parameter("execute", 0.0)


## Strength of the temporal colour grade for the post-process pass (0..1).
func chrono_grade_amount() -> float:
	return clampf(_fx_tint_a / 0.16, 0.0, 1.0)


func _draw() -> void:
	if match_node and _in_main_menu():
		return
	if _is_cutscene_active():
		return
	_click_zones.clear()
	if menu_open and _pause_open:
		_draw_pause()
		return
	if menu_open:
		_draw_terminal()
		_draw_save_banner()
		return
	var center := size * 0.5
	var dead := player != null and bool(player.get("dead"))
	_draw_time_stop_fx(center)
	if _exec_a > 0.01 and not dead:
		_draw_execute_overlay()
	if dead:
		_draw_run_summary()
		return
	if _is_victory():
		_draw_run_victory()
		return
	if _awaiting_augment():
		_draw_status_cluster()
		_draw_augment_draft()
		return
	_draw_crosshair(center)
	_draw_cover_reticle_cue(center)
	_draw_damage_arcs(center)
	_draw_hostile_indicators(center)
	_draw_chamber_waypoint(center)
	_draw_status_cluster()
	_draw_weapon_cluster()
	_draw_top_cluster()
	_draw_chamber_radar()
	_draw_center_feed()
	_draw_grenade_indicators()
	if _is_tutorial():
		_draw_tutorial_hud()
	elif _is_story():
		_draw_pickup_prompts()
		_draw_story_hud()
	_draw_save_banner()


# ==============================================================================
# COMBAT HUD
# ==============================================================================
## "New hostile" cards under the wave banner: name plus how to beat it.
func _draw_threat_cards(cx: float) -> void:
	var a := clampf(_threat_t / 0.6, 0.0, 1.0) * clampf((5.5 - _threat_t) / 0.35, 0.0, 1.0)
	var info: Dictionary = {}
	if match_node and match_node.get_script():
		info = (match_node.get_script() as Script).get_script_constant_map().get("KIND_INFO", {})
	var y := size.y * 0.30 + 76.0
	for k in _threats:
		var pair: Array = info.get(str(k), [str(k).to_upper(), ""])
		var w := 520.0
		K.plate(self, Rect2(cx - w * 0.5, y - 22.0, w, 50.0), K.alpha(K.INK, 0.72 * a), K.alpha(K.SIGNAL, 0.6 * a))
		K.diamond(self, Vector2(cx - w * 0.5 + 18.0, y - 2.0), 4.0, K.alpha(K.SIGNAL, a))
		draw_string(K.wide(), Vector2(0, y), str(pair[0]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, K.alpha(K.BONE, a))
		draw_string(K.tracked(), Vector2(0, y + 18.0), str(pair[1]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, K.alpha(K.DIM.lerp(K.BONE, 0.4), a))
		y += 58.0


func _draw_save_banner() -> void:
	if _save_banner_t <= 0.0 or _save_banner_msg.is_empty():
		return
	var a := clampf(_save_banner_t / 0.40, 0.0, 1.0)
	var good := _save_banner_msg == "RUN SAVED"
	var col := K.OK if good else K.SIGNAL
	var txt := _save_banner_msg
	var tw := K.text_w(K.tracked(), txt, 12)
	var r := Rect2(size.x * 0.5 - tw * 0.5 - 30.0, 104.0, tw + 60.0, 30.0)
	K.plate(self, r, K.alpha(K.INK, 0.9 * a), K.alpha(col, a), 8.0)
	K.diamond(self, r.position + Vector2(16.0, 15.0), 4.0, K.alpha(col, a))
	K.text(self, K.tracked(), Vector2(r.position.x + 32.0, r.position.y + 20.0), txt, 12, K.alpha(K.BONE, a))


## Execute: a banner, a shot counter and converging brackets on the target.
func _draw_execute_overlay() -> void:
	var a := _exec_a
	var total := maxi(int(player.get("execute_total")), 1)
	var done := int(player.get("execute_done"))
	var cx := size.x * 0.5
	var y := 132.0
	var title := "EXECUTE"
	var big := 54
	var tw := K.text_w(K.wide(), title, big)
	K.text_shadow(self, K.wide(), Vector2(cx - tw * 0.5, y), title, big, K.alpha(K.BONE, a))
	# Red wipe under the title fills as each shot lands.
	var bar := Rect2(cx - tw * 0.5, y + 14.0, tw, 4.0)
	draw_rect(bar, K.alpha(K.INK, 0.6 * a))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(done) / float(total), bar.size.y)), K.alpha(K.SIGNAL, a))
	for i in total:
		var px := bar.position.x + bar.size.x * (float(i) + 0.5) / float(total)
		K.diamond(self, Vector2(px, y + 34.0), 5.0, K.alpha(K.SIGNAL if i < done else K.FAINT, a))
	var count := "%02d / %02d" % [done, total]
	K.text(self, K.mono(), Vector2(0.0, y + 62.0), count, 14, K.alpha(K.DIM, a), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	# Converging brackets on the current target's head.
	var target: Variant = player.get("_execute_target")
	var cam := get_viewport().get_camera_3d()
	if target is Node3D and is_instance_valid(target) and cam and (target as Node3D).has_method("head_position"):
		var hp: Vector3 = (target as Node3D).call("head_position")
		if not cam.is_position_behind(hp):
			var sp := cam.unproject_position(hp)
			var pulse := fposmod(float(Time.get_ticks_msec()) * 0.001 * 6.0, 1.0)
			var r := lerpf(46.0, 18.0, pulse)
			K.brackets(self, Rect2(sp - Vector2(r, r), Vector2(r, r) * 2.0), K.alpha(K.SIGNAL, a), 10.0, 2.5)
			draw_line(sp - Vector2(8, 8), sp + Vector2(8, 8), K.alpha(K.BONE, a), 2.0)
			draw_line(sp - Vector2(-8, 8), sp + Vector2(-8, 8), K.alpha(K.BONE, a), 2.0)


func _draw_time_stop_fx(center: Vector2) -> void:
	var hurt := 0.0
	var deny := 0.0
	if player:
		hurt = float(player.get("hurt_flash"))
		deny = float(player.get("deny_flash"))
	if _fx_tint_a > 0.004:
		draw_rect(Rect2(Vector2.ZERO, size), Color(_fx_tint_col.r, _fx_tint_col.g, _fx_tint_col.b, _fx_tint_a))
	if _fx_bar_h > 0.4:
		var bar_a := clampf(_fx_bar_h / 34.0, 0.0, 1.0) * 0.78
		draw_rect(Rect2(0, 0, size.x, _fx_bar_h), K.alpha(K.INK, bar_a))
		draw_rect(Rect2(0, size.y - _fx_bar_h, size.x, _fx_bar_h), K.alpha(K.INK, bar_a))
		var ta := clampf((_fx_bar_h - 20.0) / 20.0, 0.0, 1.0) * clampf(1.0 - _exec_a * 2.0, 0.0, 1.0)
		if ta > 0.02:
			K.ruler(self, Vector2(size.x * 0.2, _fx_bar_h - 4.0), size.x * 0.6, 60, K.alpha(K.CHRONO, 0.35 * ta), 5, 3.0)
	if _fx_ring_a > 0.005:
		var ring_r := minf(size.x, size.y) * _fx_ring_r
		draw_arc(center, ring_r, 0.0, TAU, 96, K.alpha(K.CHRONO, _fx_ring_a), 1.4, true)
		var tick_a := clampf((_fx_ring_a - 0.14) / 0.18, 0.0, 1.0) * 0.36
		if tick_a > 0.01:
			for i in 60:
				var ang := float(i) * TAU / 60.0
				var len := 8.0 if i % 5 == 0 else 3.0
				var dir := Vector2(cos(ang), sin(ang))
				draw_line(center + dir * (ring_r - len), center + dir * ring_r, K.alpha(K.CHRONO, tick_a), 1.2, true)
		if _fx_windup_a > 0.01 and _fx_charge > 0.005:
			draw_arc(center, ring_r + 6.0, -PI * 0.5, -PI * 0.5 + TAU * _fx_charge, 64, K.alpha(K.BRASS, _fx_windup_a), 2.4, true)
	if hurt > 0.01:
		# Edge-weighted damage vignette instead of a flat red screen.
		var band := 90.0
		draw_rect(Rect2(0, 0, size.x, band), Color(0.65, 0.04, 0.03, hurt * 0.22))
		draw_rect(Rect2(0, size.y - band, size.x, band), Color(0.65, 0.04, 0.03, hurt * 0.22))
		draw_rect(Rect2(0, 0, band, size.y), Color(0.65, 0.04, 0.03, hurt * 0.22))
		draw_rect(Rect2(size.x - band, 0, band, size.y), Color(0.65, 0.04, 0.03, hurt * 0.22))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.02, 0.02, hurt * 0.10))
	if deny > 0.01:
		draw_rect(Rect2(Vector2.ZERO, size), K.alpha(K.SIGNAL, deny * 0.06))


func _draw_crosshair(center: Vector2) -> void:
	var color := Color(0.94, 0.92, 0.86, 0.88)
	var gap := 4.5
	var arm := 5.2
	var weapon_id := "pistol"
	if player:
		weapon_id = str(player.get("equipped_weapon"))
		var kind := str(player.get("aim_kind"))
		if bool(player.get("executing")):
			gap = 1.6
			arm = 3.4
			color = K.SIGNAL
		elif kind == "head":
			gap = 2.2
			arm = 7.0
			color = K.SIGNAL
		elif kind == "tagged":
			color = K.BRASS
		elif kind == "body":
			color = Color(1.0, 0.78, 0.66, 0.95)
	gap = lerpf(gap, 2.0, _ads_t)
	arm = lerpf(arm, 4.0, _ads_t)
	var ring_scale := lerpf(1.0, 0.56, _ads_t)
	var is_reloading := _p_bool("reloading")
	if is_reloading and player and player.has_method("get_reload_progress"):
		var rprog := clampf(float(player.call("get_reload_progress")), 0.0, 1.0)
		draw_arc(center, 20.0, 0.0, TAU, 36, K.alpha(K.INK, 0.55), 3.6, true)
		draw_arc(center, 20.0, 0.0, TAU, 36, K.alpha(K.BONE, 0.18), 1.4, true)
		draw_arc(center, 20.0, -PI * 0.5, -PI * 0.5 + TAU * rprog, 36, K.CHRONO, 2.4, true)
		draw_circle(center, 1.8, K.alpha(K.CHRONO, 0.85))
		K.text(self, K.tracked(), Vector2(center.x - 44.0, center.y + 34.0), "RELOADING", 8, K.alpha(K.CHRONO, 0.90), HORIZONTAL_ALIGNMENT_CENTER, 88.0)
	else:
		if weapon_id == "shotgun":
			draw_arc(center, 15.0 * ring_scale, 0.0, TAU, 36, K.alpha(color, 0.5), 1.2, true)
		elif weapon_id == "rifle":
			draw_arc(center, 10.0 * ring_scale, 0.0, TAU, 32, K.alpha(color, 0.45), 1.0, true)
		var shadow := Color(0, 0, 0, 0.45)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
			draw_line(center + d * gap + Vector2(1, 1), center + d * (gap + arm) + Vector2(1, 1), shadow, 1.7)
			draw_line(center + d * gap, center + d * (gap + arm), color, 1.3, true)
		# Top arm left open: reads as a sight post rather than a generic plus.
		draw_circle(center, 1.25, color)
		if player and player.has_method("weapon_uses_ammo") and bool(player.call("weapon_uses_ammo", weapon_id)):
			var mag_n := int(player.call("get_ammo_in_mag", weapon_id))
			var res_n := int(player.call("get_ammo_reserve", weapon_id))
			if mag_n <= 0:
				var pulse_e := 0.55 + 0.45 * sin(_clock * 8.0)
				var cue_txt := "[R] RELOAD" if res_n != 0 else "NO AMMO"
				K.text(self, K.tracked(), Vector2(center.x - 54.0, center.y + 34.0), cue_txt, 9, K.alpha(K.SIGNAL, pulse_e), HORIZONTAL_ALIGNMENT_CENTER, 108.0)
	# Animated hitmarker X-ticks on confirmed hits / kills / headshots / armor cracks.
	if _hit_t > 0.001:
		var u := clampf(_hit_t / maxf(_hit_max_t, 0.01), 0.0, 1.0)
		var hcol := K.BONE
		var inner := 4.5
		var outer := 10.0
		var thick := 1.7
		if _hit_kind == "head":
			hcol = K.SIGNAL
			inner = 4.0
			outer = 12.5 + (1.0 - u) * 4.0
			thick = 2.2
		elif _hit_kind == "kill":
			hcol = K.SIGNAL.lerp(K.BRASS, 0.25)
			inner = 4.5
			outer = 11.5 + (1.0 - u) * 3.0
			thick = 2.0
		elif _hit_kind == "armor":
			hcol = K.CHRONO
			inner = 5.5
			outer = 11.5
			thick = 2.0
			K.diamond(self, center, 8.5 + (1.0 - u) * 3.0, K.alpha(K.CHRONO, u * 0.8), false)
		var hc := K.alpha(hcol, u)
		for diag in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var dn := (diag as Vector2).normalized()
			draw_line(center + dn * inner, center + dn * outer, hc, thick, true)


func _draw_damage_arcs(center: Vector2) -> void:
	if _dmg_arcs.is_empty() or player == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ppos := (player as Node3D).global_position if player is Node3D else Vector3.ZERO
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var radius := minf(size.x, size.y) * 0.145
	for arc in _dmg_arcs:
		var src: Vector3 = arc["from"]
		var to_src := src - ppos
		to_src.y = 0.0
		if to_src.length_squared() < 0.04:
			continue
		to_src = to_src.normalized()
		var rx := to_src.dot(right)
		var ry := -to_src.dot(fwd) # -1 = top of screen (ahead), +1 = bottom (behind)
		var ang := atan2(ry, rx)
		var a := clampf(float(arc["t"]) / maxf(float(arc["max_t"]), 0.01), 0.0, 1.0)
		var span := 0.34
		draw_arc(center, radius, ang - span, ang + span, 16, K.alpha(K.SIGNAL, a * 0.92), 5.0, true)
		draw_arc(center, radius + 6.0, ang - span * 0.65, ang + span * 0.65, 12, K.alpha(K.BONE, a * 0.45), 1.6, true)


func _draw_hostile_indicators(center: Vector2) -> void:
	if player == null or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var alive_n := int(match_node.get("alive")) if match_node else 0
	var track_all_remaining := (not _is_tutorial()) and (not _is_story()) and alive_n > 0 and alive_n <= 2
	var ppos := (player as Node3D).global_position if player is Node3D else Vector3.ZERO
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var margin := 48.0
	var pad_rect := Rect2(margin, margin, size.x - margin * 2.0, size.y - margin * 2.0)

	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node3D) or bool(node.get("dead")):
			continue
		var enemy := node as Node3D
		var head_pos: Vector3 = enemy.call("head_position") if enemy.has_method("head_position") else (enemy.global_position + Vector3(0.0, 1.5, 0.0))
		var dist := ppos.distance_to(enemy.global_position)
		var shooting := float(enemy.get("_windup")) > 0.0 or int(enemy.get("_burst_left")) > 0
		var behind := cam.is_position_behind(head_pos)
		var sp := cam.unproject_position(head_pos) if not behind else Vector2(-999.0, -999.0)
		var on_screen := (not behind) and pad_rect.has_point(sp)

		# Last 1-2 remaining hostiles: clean subtle tracker diamond + meters so you never hunt around cover.
		if track_all_remaining:
			if on_screen:
				var p_mark := sp + Vector2(0.0, -28.0)
				K.diamond(self, p_mark, 6.5, K.alpha(K.BRASS, 0.88), false)
				K.text(self, K.mono(), p_mark + Vector2(-24.0, -10.0), "%dm" % int(round(dist)), 9, K.alpha(K.BRASS, 0.90), HORIZONTAL_ALIGNMENT_CENTER, 48.0)
			else:
				_draw_edge_chevron(center, ppos, enemy.global_position, fwd, right, K.BRASS, "%dm" % int(round(dist)))
		elif shooting and (not on_screen) and dist < 42.0:
			# Off-screen active shooter warning chevron!
			_draw_edge_chevron(center, ppos, enemy.global_position, fwd, right, K.SIGNAL, "")


## Subtle diegetic cover shield, corner-wrap chevron, and detach progress around the crosshair.
func _draw_cover_reticle_cue(center: Vector2) -> void:
	if player == null or _p_bool("executing"):
		return
	var in_cov := _p_bool("in_cover")
	if not in_cov:
		return
	var peek_b := clampf(_p_float("_cover_peek_blend", 1.0 if _p_bool("cover_peeking") else 0.0), 0.0, 1.0)
	var low_cov := _p_bool("cover_low")
	var entering := _p_bool("cover_entering")
	var wrapping := _p_bool("cover_wrapping")
	var can_wrap := _p_bool("cover_can_wrap")
	var at_edge := _p_float("cover_at_edge", 0.0)
	var wrap_prog := clampf(_p_float("cover_wrap_progress", 0.0), 0.0, 1.0)
	var detach_prog := clampf(_p_float("cover_detach_progress", 0.0), 0.0, 1.0)
	var peek_dir := _p_float("cover_peek_dir", 0.0)

	# Bottom protection arc: solid when tucked safely, opens smoothly as you peek out.
	var shield_a := (0.55 if not entering else 0.72) * (1.0 - peek_b * 0.65)
	if shield_a > 0.06:
		var r := 24.0
		var split := lerpf(0.0, 0.34, peek_b)
		var col := K.CHRONO if not wrapping else K.BRASS
		if split < 0.03:
			draw_arc(center, r, PI * 0.28, PI * 0.72, 18, K.alpha(col, shield_a), 2.0, true)
		else:
			draw_arc(center, r, PI * 0.25, PI * 0.50 - split, 10, K.alpha(col, shield_a), 1.8, true)
			draw_arc(center, r, PI * 0.50 + split, PI * 0.75, 10, K.alpha(col, shield_a), 1.8, true)
		if low_cov and peek_b > 0.12:
			# Subtle upward rise chevron above crosshair while popping over low cover.
			var up_y := center.y - 24.0 - peek_b * 4.0
			draw_line(Vector2(center.x - 5.0, up_y + 3.0), Vector2(center.x, up_y - 2.0), K.alpha(K.CHRONO, 0.55 * peek_b), 1.5, true)
			draw_line(Vector2(center.x + 5.0, up_y + 3.0), Vector2(center.x, up_y - 2.0), K.alpha(K.CHRONO, 0.55 * peek_b), 1.5, true)
		elif (not low_cov) and absf(peek_dir) > 0.25 and peek_b > 0.12:
			var s := signf(peek_dir)
			var lx := center.x + s * (26.0 + peek_b * 5.0)
			draw_line(Vector2(lx - s * 3.0, center.y - 5.0), Vector2(lx + s * 2.0, center.y), K.alpha(K.CHRONO, 0.65 * peek_b), 1.6, true)
			draw_line(Vector2(lx - s * 3.0, center.y + 5.0), Vector2(lx + s * 2.0, center.y), K.alpha(K.CHRONO, 0.65 * peek_b), 1.6, true)

	# Directional corner-wrap chevron + hold-fill gauge on the open cover edge.
	if can_wrap and absf(at_edge) > 0.5:
		var s := signf(at_edge)
		var pulse := 0.65 + 0.35 * sin(_clock * 6.5)
		var base_x := center.x + s * 34.0
		var col_w := K.BRASS.lerp(K.CHRONO, 0.45)
		draw_line(Vector2(base_x - s * 4.0, center.y - 6.0), Vector2(base_x + s * 3.0, center.y), K.alpha(col_w, 0.78 * pulse), 1.8, true)
		draw_line(Vector2(base_x - s * 4.0, center.y + 6.0), Vector2(base_x + s * 3.0, center.y), K.alpha(col_w, 0.78 * pulse), 1.8, true)
		if wrap_prog > 0.03:
			var ang_mid := 0.0 if s > 0.0 else PI
			draw_arc(center, 31.0, ang_mid - 0.38 * wrap_prog, ang_mid + 0.38 * wrap_prog, 14, K.alpha(K.CHRONO, 0.92), 2.4, true)

	# Intentional pull-away detach threshold arc at bottom of crosshair.
	if detach_prog > 0.05:
		var span := 0.55 * detach_prog
		draw_arc(center, 29.0, PI * 0.5 - span, PI * 0.5 + span, 14, K.alpha(K.SIGNAL, 0.85), 2.4, true)


## Screen-space & off-screen directional waypoint leading to the open chamber gate.
func _draw_chamber_waypoint(center: Vector2) -> void:
	if not _is_advancing_chamber() or player == null or not is_inside_tree():
		return
	var wp_var: Variant = _chamber_info.get("waypoint", Vector3.ZERO)
	if not (wp_var is Vector3):
		return
	var wp: Vector3 = wp_var as Vector3
	if wp == Vector3.ZERO:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ppos := (player as Node3D).global_position if player is Node3D else Vector3.ZERO
	var dist_m := int(round(Vector2(wp.x - ppos.x, wp.z - ppos.z).length()))
	var next_name := str(_chamber_info.get("next_name", "NEXT CHAMBER"))
	var pulse := 0.5 + 0.5 * sin(_clock * 5.2)
	var margin_x := 64.0
	var margin_y := 66.0
	var pad_rect := Rect2(margin_x, margin_y, size.x - margin_x * 2.0, size.y - margin_y * 2.0)
	var rel := cam.global_transform.basis.inverse() * (wp - cam.global_position)
	var behind := rel.z >= -0.05
	var sp := cam.unproject_position(wp) if not behind else Vector2(-999.0, -999.0)
	var on_screen := (not behind) and pad_rect.has_point(sp)

	if on_screen:
		# Soften gently right on top of the reticle while preserving legibility against bright gates.
		var aim_fade := clampf(sp.distance_to(center) / 72.0, 0.65, 1.0)
		var col := K.CHRONO
		var r_outer := 13.0 + pulse * 3.0
		K.diamond(self, sp, 8.0, K.alpha(K.INK, 0.82 * aim_fade))
		K.diamond(self, sp, 8.0, K.alpha(col, 0.95 * aim_fade), false)
		K.diamond(self, sp, 3.2, K.alpha(K.BONE, 0.95 * aim_fade))
		K.brackets(self, Rect2(sp - Vector2(r_outer, r_outer), Vector2(r_outer, r_outer) * 2.0), K.alpha(col, (0.60 + 0.35 * pulse) * aim_fade), 5.0, 1.5)
		# Downward pointer tick underneath diamond.
		var chev_y := sp.y + 15.0 + pulse * 2.5
		draw_line(Vector2(sp.x - 5.0, chev_y), Vector2(sp.x, chev_y + 5.0), K.alpha(col, 0.92 * aim_fade), 1.6, true)
		draw_line(Vector2(sp.x + 5.0, chev_y), Vector2(sp.x, chev_y + 5.0), K.alpha(col, 0.92 * aim_fade), 1.6, true)
		# Compact label above the beacon (clamped within viewport edges).
		var tag := "%s  ·  %dm" % [next_name, dist_m]
		var tw := K.text_w(K.tracked(), tag, 9)
		var pill_w := tw + 20.0
		var pill_x := clampf(sp.x - pill_w * 0.5, 20.0, size.x - pill_w - 20.0)
		var pill_y := clampf(sp.y - 36.0, 20.0, size.y - 44.0)
		var pill := Rect2(pill_x, pill_y, pill_w, 18.0)
		K.plate(self, pill, K.alpha(K.INK, 0.88 * aim_fade), K.alpha(col, 0.78 * aim_fade), 5.0, 1.1)
		K.text(self, K.tracked(), Vector2(pill.position.x + 10.0, pill.position.y + 12.5), tag, 9, K.alpha(K.BONE, 0.98 * aim_fade))
	else:
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() < 0.001:
			return
		fwd = fwd.normalized()
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var to_t := wp - ppos
		to_t.y = 0.0
		if to_t.length_squared() < 0.04:
			return
		to_t = to_t.normalized()
		var dir2 := Vector2(to_t.dot(right), -to_t.dot(fwd)).normalized()
		var rx := (size.x * 0.5) - 56.0
		var ry := (size.y * 0.5) - 62.0
		var pos := center + Vector2(dir2.x * rx, dir2.y * ry)
		var perp := Vector2(-dir2.y, dir2.x)
		var tip := pos + dir2 * 13.0
		var left_pt := pos - dir2 * 7.0 + perp * 9.0
		var right_pt := pos - dir2 * 7.0 - perp * 9.0
		draw_colored_polygon(PackedVector2Array([tip, left_pt, right_pt]), K.alpha(K.CHRONO, 0.78 + 0.22 * pulse))
		K.diamond(self, pos - dir2 * 14.0, 4.0, K.alpha(K.BONE, 0.9))
		var dist_lbl := "GATE %dm" % dist_m
		var tw := K.text_w(K.mono(), dist_lbl, 9)
		var lbl_pos := pos - dir2 * 30.0
		lbl_pos.x = clampf(lbl_pos.x, 48.0, size.x - 48.0)
		lbl_pos.y = clampf(lbl_pos.y, 48.0, size.y - 48.0)
		var pill := Rect2(lbl_pos.x - tw * 0.5 - 7.0, lbl_pos.y - 9.0, tw + 14.0, 17.0)
		K.plate(self, pill, K.alpha(K.INK, 0.84), K.alpha(K.CHRONO, 0.75), 4.0, 1.0)
		K.text(self, K.mono(), Vector2(pill.position.x, pill.position.y + 12.0), dist_lbl, 9, K.CHRONO, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x)


## Sleek top-center bearing compass guiding the operative toward the open chamber gate.
func _draw_compass_strip(cx: float, y: float) -> void:
	if not _is_advancing_chamber() or player == null:
		return
	var wp_var: Variant = _chamber_info.get("waypoint", Vector3.ZERO)
	if not (wp_var is Vector3) or (wp_var as Vector3) == Vector3.ZERO:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ppos := (player as Node3D).global_position if player is Node3D else Vector3.ZERO
	var wp := wp_var as Vector3
	var to_wp := wp - ppos
	to_wp.y = 0.0
	if to_wp.length_squared() < 0.04:
		return
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var rel_ang := atan2(to_wp.normalized().dot(right), to_wp.normalized().dot(fwd)) # -PI..PI, 0=ahead

	var strip_w := 280.0
	var x0 := cx - strip_w * 0.5
	var r := Rect2(x0, y, strip_w, 20.0)
	K.plate(self, r, K.alpha(K.INK, 0.74), K.alpha(K.LINE, 0.9), 6.0, 1.0)
	draw_line(Vector2(cx, y + 1.0), Vector2(cx, y + 6.0), K.alpha(K.BONE, 0.6), 1.2)

	# Waypoint marker position on compass strip (computed first so cardinal letters avoid overlap).
	var pulse := 0.55 + 0.45 * sin(_clock * 6.0)
	var clamped := clampf(rel_ang / (PI * 0.46), -1.0, 1.0)
	var wx := cx + clamped * (strip_w * 0.44)

	# Subtle tactical degree ticks & cardinal bearings across a +/- 90 deg ribbon.
	var cam_yaw := atan2(fwd.x, -fwd.z) # 0 = -Z (North)
	for deg_i in range(-180, 180, 15):
		var t_ang := wrapf(deg_to_rad(float(deg_i)) - cam_yaw, -PI, PI)
		if absf(t_ang) <= PI * 0.47:
			var tx := cx + (t_ang / (PI * 0.5)) * (strip_w * 0.45)
			var major := deg_i % 45 == 0
			draw_line(Vector2(tx, y + 19.0), Vector2(tx, y + (14.5 if major else 16.5)), K.alpha(K.BONE, 0.28 if major else 0.14), 1.0)
	var cardinals := [["N", 0.0], ["E", PI * 0.5], ["S", PI], ["W", -PI * 0.5]]
	for c_item in cardinals:
		var c_ang := wrapf(float(c_item[1]) - cam_yaw, -PI, PI)
		if absf(c_ang) <= PI * 0.47:
			var px := cx + (c_ang / (PI * 0.5)) * (strip_w * 0.45)
			if absf(px - wx) > 16.0:
				K.text(self, K.mono(), Vector2(px - 6.0, y + 13.5), str(c_item[0]), 9, K.alpha(K.DIM, 0.80), HORIZONTAL_ALIGNMENT_CENTER, 12.0)

	# Waypoint marker on compass strip.
	if absf(rel_ang) > PI * 0.46:
		var s := signf(rel_ang)
		draw_colored_polygon(PackedVector2Array([
			Vector2(wx + s * 6.0, y + 10.0),
			Vector2(wx - s * 3.0, y + 5.0),
			Vector2(wx - s * 3.0, y + 15.0),
		]), K.alpha(K.CHRONO, pulse))
	else:
		K.diamond(self, Vector2(wx, y + 10.0), 5.0, K.alpha(K.CHRONO, pulse))
		K.diamond(self, Vector2(wx, y + 10.0), 2.2, K.BONE)


## Bottom-right tactical multi-chamber sector radar scaled dynamically to map_bounds.
func _draw_chamber_radar() -> void:
	if not _is_multi_chamber() or _is_tutorial() or player == null or not is_inside_tree():
		return
	var ch_list: Variant = _chamber_info.get("chambers", [])
	if not (ch_list is Array) or (ch_list as Array).is_empty():
		return
	var chambers := ch_list as Array
	var gates: Array = _chamber_info.get("gates", []) if _chamber_info.get("gates") is Array else []

	# Compute dynamic union bounds from chamber rects (falls back to map_bounds).
	var mb: Rect2 = Rect2()
	var has_b := false
	for ch in chambers:
		if ch is Dictionary and ch.get("bounds") is Rect2:
			var br: Rect2 = ch["bounds"] as Rect2
			mb = br if not has_b else mb.merge(br)
			has_b = true
	if not has_b and _chamber_info.get("map_bounds") is Rect2:
		mb = _chamber_info["map_bounds"] as Rect2
		has_b = mb.size.length_squared() > 0.1
	if not has_b or mb.size.x < 1.0 or mb.size.y < 1.0:
		return

	var map_sz := clampf(minf(size.x, size.y) * 0.22, 130.0, 172.0)
	var frame := Rect2(size.x - map_sz - 28.0, size.y - map_sz - 28.0, map_sz, map_sz)
	var active_idx := int(_chamber_info.get("active_index", 0))
	var total := maxi(int(_chamber_info.get("total", chambers.size())), 1)
	var advancing := _is_advancing_chamber()
	var pulse := 0.5 + 0.5 * sin(_clock * 5.0)

	K.plate(self, frame, K.alpha(K.INK, 0.78), K.alpha(K.CHRONO if advancing else K.LINE, 0.72 if advancing else 1.15), 10.0, 1.2)
	K.brackets(self, frame.grow(2.0), K.alpha(K.CHRONO if advancing else K.BRASS, 0.42), 7.0, 1.1)
	K.text(self, K.tracked(), frame.position + Vector2(10.0, 14.0), "SECTOR MAP", 8, K.BRASS)
	K.text(self, K.mono(), Vector2(frame.position.x, frame.position.y + 14.0), "%02d/%02d" % [active_idx + 1, total], 8, K.CHRONO if advancing else K.BONE, HORIZONTAL_ALIGNMENT_RIGHT, frame.size.x - 10.0)
	draw_line(Vector2(frame.position.x + 8.0, frame.position.y + 19.0), Vector2(frame.end.x - 8.0, frame.position.y + 19.0), K.alpha(K.LINE, 0.75), 1.0)

	var inner := Rect2(frame.position.x + 12.0, frame.position.y + 26.0, frame.size.x - 24.0, frame.size.y - 38.0)
	var scale_f := minf(inner.size.x / mb.size.x, inner.size.y / mb.size.y)
	var draw_w := mb.size.x * scale_f
	var draw_h := mb.size.y * scale_f
	var ox := inner.position.x + (inner.size.x - draw_w) * 0.5
	var oz := inner.position.y + (inner.size.y - draw_h) * 0.5
	var map_pt := func(wx: float, wz: float) -> Vector2:
		return Vector2(ox + (wx - mb.position.x) * scale_f, oz + (wz - mb.position.y) * scale_f)

	# Draw chamber rooms.
	for ch in chambers:
		if not (ch is Dictionary) or not (ch.get("bounds") is Rect2):
			continue
		var br: Rect2 = ch["bounds"] as Rect2
		var p0: Vector2 = map_pt.call(br.position.x, br.position.y)
		var p1: Vector2 = map_pt.call(br.end.x, br.end.y)
		var rr := Rect2(p0, p1 - p0)
		var is_active := bool(ch.get("active", false))
		var is_target := bool(ch.get("target", false))
		var is_cleared := bool(ch.get("cleared", false))
		var is_unlocked := bool(ch.get("unlocked", false))
		var fill := Color(1.0, 1.0, 1.0, 0.03)
		var bord := K.alpha(K.FAINT, 0.42)
		if is_target and advancing:
			fill = K.alpha(K.CHRONO, 0.14 + 0.12 * pulse)
			bord = K.alpha(K.CHRONO, 0.70 + 0.30 * pulse)
		elif is_active:
			fill = K.alpha(K.CHRONO if advancing else K.SIGNAL, 0.16)
			bord = K.alpha(K.CHRONO if advancing else K.BONE, 0.85)
		elif is_cleared:
			fill = K.alpha(K.OK, 0.10)
			bord = K.alpha(K.OK, 0.50)
		elif is_unlocked:
			fill = Color(1.0, 1.0, 1.0, 0.06)
			bord = K.alpha(K.DIM, 0.55)
		draw_rect(rr, fill)
		draw_rect(rr, bord, false, 1.2 if (is_active or (is_target and advancing)) else 1.0)
		var cnum := str(int(ch.get("index", 0)) + 1)
		if rr.size.x >= 14.0 and rr.size.y >= 12.0:
			K.text(self, K.mono(), rr.position + Vector2(3.0, 10.0), cnum, 7, bord)

	# Draw connecting gates.
	for g in gates:
		if not (g is Dictionary) or not (g.get("pos") is Vector3):
			continue
		var gp: Vector3 = g["pos"] as Vector3
		var along_z := bool(g.get("along_z", false))
		var gw := float(g.get("width", 6.0)) * scale_f * 0.55
		var gopen := bool(g.get("open", false))
		var gc: Vector2 = map_pt.call(gp.x, gp.z)
		var half_v := Vector2(0.0, maxf(gw, 3.5)) if along_z else Vector2(maxf(gw, 3.5), 0.0)
		if gopen:
			draw_line(gc - half_v, gc + half_v, K.alpha(K.CHRONO, 0.75 + 0.25 * pulse), 2.2)
		else:
			draw_line(gc - half_v, gc + half_v, K.alpha(K.SIGNAL, 0.88), 2.4)

	# Draw waypoint pulse on radar during advance.
	if advancing and _chamber_info.get("waypoint") is Vector3:
		var wp: Vector3 = _chamber_info["waypoint"] as Vector3
		if wp != Vector3.ZERO:
			var w2: Vector2 = map_pt.call(wp.x, wp.z)
			draw_arc(w2, 4.0 + pulse * 3.5, 0.0, TAU, 18, K.alpha(K.CHRONO, 0.9 - pulse * 0.4), 1.3, true)
			K.diamond(self, w2, 2.8, K.CHRONO)

	# Draw living hostiles on radar.
	var alive_n := int(match_node.get("alive")) if match_node else 0
	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node3D) or bool(node.get("dead")):
			continue
		var ep := (node as Node3D).global_position
		var e2: Vector2 = map_pt.call(ep.x, ep.z)
		var is_tagged := bool(node.get("tagged"))
		var firing := float(node.get("_windup")) > 0.0 or int(node.get("_burst_left")) > 0
		if is_tagged:
			K.diamond(self, e2, 3.4, K.BRASS)
		else:
			draw_circle(e2, 3.0 if firing else 2.3, K.SIGNAL)
		if alive_n > 0 and alive_n <= 2:
			draw_arc(e2, 5.2, 0.0, TAU, 14, K.alpha(K.BRASS, 0.75), 1.0, true)

	# Draw player position & camera view cone.
	var p3 := (player as Node3D).global_position if player is Node3D else Vector3.ZERO
	var p2: Vector2 = map_pt.call(p3.x, p3.z)
	var cam := get_viewport().get_camera_3d()
	var heading := Vector2(0.0, -1.0)
	if cam != null:
		var cf := -cam.global_transform.basis.z
		var h2 := Vector2(cf.x, cf.z)
		if h2.length_squared() > 0.001:
			heading = h2.normalized()
	var h_perp := Vector2(-heading.y, heading.x)
	# Subtle translucent sight cone.
	var cone_l := p2 + (heading * 0.88 + h_perp * 0.48) * 14.0
	var cone_r := p2 + (heading * 0.88 - h_perp * 0.48) * 14.0
	draw_colored_polygon(PackedVector2Array([p2, cone_l, cone_r]), K.alpha(K.BONE, 0.14))
	# Crisp directional operative arrow.
	draw_colored_polygon(PackedVector2Array([
		p2 + heading * 5.2,
		p2 - heading * 3.4 + h_perp * 3.4,
		p2 - heading * 1.8,
		p2 - heading * 3.4 - h_perp * 3.4,
	]), K.BONE)


func _draw_edge_chevron(center: Vector2, ppos: Vector3, target_pos: Vector3, fwd: Vector3, right: Vector3, col: Color, label: String) -> void:
	var to_t := target_pos - ppos
	to_t.y = 0.0
	if to_t.length_squared() < 0.04:
		return
	to_t = to_t.normalized()
	var dir2 := Vector2(to_t.dot(right), -to_t.dot(fwd)).normalized()
	var rx := (size.x * 0.5) - 46.0
	var ry := (size.y * 0.5) - 52.0
	var pos := center + Vector2(dir2.x * rx, dir2.y * ry)
	var perp := Vector2(-dir2.y, dir2.x)
	var tip := pos + dir2 * 10.0
	var left_pt := pos - dir2 * 6.0 + perp * 7.0
	var right_pt := pos - dir2 * 6.0 - perp * 7.0
	draw_colored_polygon(PackedVector2Array([tip, left_pt, right_pt]), K.alpha(col, 0.85))
	if not label.is_empty():
		K.text(self, K.mono(), pos - dir2 * 18.0 + Vector2(-18.0, 4.0), label, 9, K.alpha(col, 0.90), HORIZONTAL_ALIGNMENT_CENTER, 36.0)


func _hp() -> float:
	return clampf(float(player.get("health")) / 100.0, 0.0, 1.0) if player else 1.0


## Bottom-left chronometer: health, focus and execute as concentric dials.
## Bottom-left vitals dial: health (outer), focus (middle) and execute charge (inner).
const DIAL_R := 44.0


func _dial_center() -> Vector2:
	return Vector2(16.0 + DIAL_R, size.y - 16.0 - DIAL_R)


func _draw_status_cluster() -> void:
	var c := _dial_center()
	var start := PI * 0.75
	var sweep := PI * 1.5
	var hp := _hp()
	var adr := clampf(float(player.get("adrenaline")), 0.0, 1.0) if player else 1.0
	var gauge := clampf(float(player.get("execute_gauge")), 0.0, 1.0) if player else 0.0
	var exec_ready := gauge >= 0.999
	var temporal := player != null and (bool(player.get("focusing")) or str(player.get("leap_phase")) != "none" or bool(player.get("shootdodge_air")))
	var pulse := 0.5 + 0.5 * sin(_clock * 6.0)

	draw_circle(c, DIAL_R, K.alpha(K.INK, 0.55))
	draw_arc(c, DIAL_R, 0.0, TAU, 48, K.alpha(K.LINE, 1.0), 1.0, true)
	for i in 19:
		var ang := start + sweep * float(i) / 18.0
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(c + dir * (DIAL_R - 3.0), c + dir * (DIAL_R - (5.5 if i % 6 == 0 else 4.2)), K.alpha(K.BONE, 0.25), 1.0)
	var hp_col := K.BONE.lerp(K.SIGNAL, clampf((0.5 - hp) * 2.0, 0.0, 1.0))
	if hp < 0.3:
		hp_col = K.SIGNAL.lerp(K.BONE, pulse * 0.4)
	K.arc_gauge(self, c, DIAL_R - 9.0, start, sweep, hp, hp_col, 5.0)
	K.arc_gauge(self, c, DIAL_R - 15.5, start, sweep, adr, K.CHRONO if temporal else K.alpha(K.CHRONO, 0.75), 3.0)
	var ex_col := K.SIGNAL if exec_ready else K.BRASS
	if exec_ready:
		draw_arc(c, DIAL_R - 20.5, start, start + sweep, 40, K.alpha(K.SIGNAL, 0.25 + 0.25 * pulse), 6.0, true)
	K.arc_gauge(self, c, DIAL_R - 20.5, start, sweep, gauge, ex_col, 3.0)
	K.text(self, K.mono(), Vector2(c.x - 30.0, c.y + 6.0), str(int(round(hp * 100.0))), 17, hp_col, HORIZONTAL_ALIGNMENT_CENTER, 60.0)
	K.text(self, K.tracked(), Vector2(c.x - 30.0, c.y + 30.0), "HP", 7, K.DIM, HORIZONTAL_ALIGNMENT_CENTER, 60.0)


func _draw_weapon_cluster() -> void:
	var eq_id := str(player.get("equipped_weapon")) if player else "pistol"
	var wspec: Dictionary = WeaponCatalog.WEAPONS.get(eq_id, WeaponCatalog.WEAPONS["pistol"])
	var owned: Array = player.get("owned_weapons") if player else ["pistol"]
	var uses_ammo := player != null and player.has_method("weapon_uses_ammo") and bool(player.call("weapon_uses_ammo", eq_id))
	var is_reloading := _p_bool("reloading")
	var reload_p := clampf(float(player.call("get_reload_progress")), 0.0, 1.0) if (is_reloading and player and player.has_method("get_reload_progress")) else 0.0
	var mag_now := int(player.call("get_ammo_in_mag", eq_id)) if uses_ammo else 0
	var mag_max := int(player.call("get_mag_size", eq_id)) if uses_ammo else 0
	var res_now := int(player.call("get_ammo_reserve", eq_id)) if uses_ammo else 0
	var mag_frac := float(mag_now) / float(maxi(mag_max, 1)) if uses_ammo else 1.0
	var pulse := 0.5 + 0.5 * sin(_clock * 7.5)

	# One compact plate beside the dial: name + ammo, round strip, slot chips.
	var pw := 236.0
	var ph := 60.0
	var dc := _dial_center()
	var plate := Rect2(dc.x + DIAL_R + 8.0, size.y - 16.0 - ph, pw, ph)
	var x := plate.position.x + 10.0
	var top := plate.position.y
	var edge := K.CHRONO if is_reloading else (K.SIGNAL if (uses_ammo and mag_now == 0) else K.LINE)
	K.plate(self, plate, K.alpha(K.INK, 0.66), K.alpha(edge, 0.72), 7.0, 1.0)

	# Row 1: short name (+ suppressed tag) on the left, magazine / reserve on the right.
	var name_str := str(wspec.get("short_name", wspec.get("name", "")))
	K.text_shadow(self, K.display(), Vector2(x, top + 19.0), name_str, 15, K.BONE)
	if bool(wspec.get("suppressed", false)):
		K.text(self, K.tracked(), Vector2(x + K.text_w(K.display(), name_str, 15) + 7.0, top + 18.0), "SUPPRESSED", 7, K.alpha(K.CHRONO, 0.85))
	if uses_ammo:
		var mag_col := K.BONE
		if is_reloading:
			mag_col = K.CHRONO
		elif mag_now == 0:
			mag_col = K.SIGNAL.lerp(K.BONE, pulse * 0.25)
		elif mag_frac <= 0.28:
			mag_col = K.BRASS
		var mag_str := "%02d" % mag_now
		var res_str := "/ " + ("∞" if res_now < 0 else "%03d" % res_now)
		var rw := K.text_w(K.mono(), res_str, 11)
		var right := plate.end.x - 10.0
		K.text(self, K.mono(), Vector2(right - rw, top + 19.0), res_str, 11, K.BONE.lerp(K.DIM, 0.35) if res_now != 0 else K.SIGNAL)
		var mw := K.text_w(K.mono(), mag_str, 21)
		K.text_shadow(self, K.mono(), Vector2(right - rw - 4.0 - mw, top + 20.0), mag_str, 21, mag_col)

	# Row 2: round strip (becomes the reload bar while reloading).
	var bar_y := top + 26.0
	var bar_w := pw - 20.0
	if uses_ammo and mag_max > 0:
		if is_reloading:
			draw_rect(Rect2(x, bar_y, bar_w, 4.0), K.alpha(K.INK, 0.78))
			draw_rect(Rect2(x, bar_y, bar_w * reload_p, 4.0), K.CHRONO)
		else:
			var pips := mini(mag_max, 30)
			var pip_gap := 2.0 if pips <= 18 else 1.5
			var pip_w := maxf(2.0, (bar_w - pip_gap * float(pips - 1)) / float(pips))
			var filled_pips := int(ceil(mag_frac * float(pips))) if mag_now > 0 else 0
			var pip_col := K.BONE if mag_frac > 0.28 else (K.BRASS if mag_now > 0 else K.SIGNAL)
			for pi in pips:
				var pr := Rect2(x + float(pi) * (pip_w + pip_gap), bar_y, pip_w, 4.0)
				draw_rect(pr, pip_col if pi < filled_pips else K.alpha(K.BONE, 0.14))

	# Row 3: slot chips (keys 1 / 2) and the ammo status on the right.
	var sy := top + 37.0
	for i in 2:
		var wid: String = str(owned[i]) if i < owned.size() else ""
		var r := Rect2(x + float(i) * 82.0, sy, 78.0, 15.0)
		var is_eq := not wid.is_empty() and wid == eq_id
		var is_own := not wid.is_empty()
		if is_eq:
			draw_rect(r, K.alpha(K.SIGNAL, 0.9))
		else:
			draw_rect(r, K.alpha(K.INK, 0.7))
			draw_rect(r, K.alpha(K.BONE if is_own else K.FAINT, 0.5 if is_own else 0.3), false, 1.0)
		var tc := K.INK if is_eq else (K.BONE if is_own else K.FAINT)
		K.text(self, K.mono(), Vector2(r.position.x + 5.0, r.position.y + 11.5), str(i + 1), 9, tc)
		var label := str((WeaponCatalog.WEAPONS[wid] as Dictionary).get("short_name", wid)) if is_own and WeaponCatalog.WEAPONS.has(wid) else "—"
		K.text(self, K.tracked(), Vector2(r.position.x + 16.0, r.position.y + 11.0), label, 8, tc)
	if uses_ammo:
		var status := ""
		var status_col := K.BRASS
		if is_reloading:
			status = "RELOAD %d%%" % int(round(reload_p * 100.0))
			status_col = K.CHRONO
		elif mag_now == 0:
			status = "[R] RELOAD" if res_now != 0 else "NO AMMO"
			status_col = K.alpha(K.SIGNAL, 0.65 + 0.35 * pulse)
		elif mag_frac <= 0.28:
			status = "LOW  [R]"
		if not status.is_empty():
			K.text(self, K.tracked(), Vector2(plate.end.x - 10.0 - 60.0, sy + 11.0), status, 8, status_col, HORIZONTAL_ALIGNMENT_RIGHT, 60.0)

	# Transient cues stack above the plate only while they apply.
	var cue_y := plate.position.y - 6.0
	var gauge := clampf(float(player.get("execute_gauge")), 0.0, 1.0) if player else 0.0
	if gauge >= 0.999:
		var kw := K.keycap(self, Vector2(plate.position.x, cue_y), "CTRL", 9, K.SIGNAL, 16.0)
		K.text(self, K.tracked(), Vector2(plate.position.x + kw + 6.0, cue_y - 1.0), "EXECUTE READY", 9, K.SIGNAL)
		cue_y -= 22.0
	if player:
		var state := ""
		var badge_col := K.CHRONO
		var bar_prog := 0.0
		var bar_col := K.CHRONO
		if _p_bool("in_cover"):
			var low_c := _p_bool("cover_low")
			var kind_lbl := "LOW COVER" if low_c else "HIGH COVER"
			var peek_b := clampf(_p_float("_cover_peek_blend", 0.0), 0.0, 1.0)
			var wrap_p := clampf(_p_float("cover_wrap_progress", 0.0), 0.0, 1.0)
			var detach_p := clampf(_p_float("cover_detach_progress", 0.0), 0.0, 1.0)
			var peek_dir := _p_float("cover_peek_dir", 0.0)
			var edge_dir := _p_float("cover_at_edge", 0.0)
			if _p_bool("cover_entering"):
				state = "ENTERING " + kind_lbl
				badge_col = K.CHRONO
			elif _p_bool("cover_wrapping"):
				state = "WRAPPING CORNER"
				badge_col = K.BRASS
			elif detach_p > 0.08:
				state = kind_lbl + "  ·  DETACHING"
				badge_col = K.SIGNAL
				bar_prog = detach_p
				bar_col = K.SIGNAL
			elif _p_bool("cover_peeking") or peek_b > 0.20:
				if low_c:
					state = kind_lbl + "  ·  PEEKING OVER"
				elif peek_dir < -0.25:
					state = kind_lbl + "  ·  LEANING LEFT"
				elif peek_dir > 0.25:
					state = kind_lbl + "  ·  LEANING RIGHT"
				else:
					state = kind_lbl + "  ·  PEEKING"
				bar_prog = peek_b
				bar_col = K.CHRONO
			elif _p_bool("cover_can_wrap"):
				var side_tag := "  < CORNER" if edge_dir < -0.25 else ("  CORNER >" if edge_dir > 0.25 else "  ·  CORNER")
				state = kind_lbl + side_tag
				badge_col = K.BRASS.lerp(K.CHRONO, 0.35)
				bar_prog = wrap_p
				bar_col = K.CHRONO
			else:
				state = kind_lbl + "  ·  PROTECTED"
		elif _p_bool("cover_available"):
			state = "COVER IN RANGE  [Q]"
			badge_col = K.alpha(K.CHRONO, 0.85)
		elif _p_bool("crouching") or _p_float("crouch_blend", 0.0) > 0.4:
			state = "CROUCHED  ·  SILENT" if _is_story() else "CROUCHED"
			badge_col = K.CHRONO.lerp(K.DIM, 0.35) if _is_story() else K.DIM
		elif _is_story() and player and player.has_method("footstep_noise_radius") and float(player.call("footstep_noise_radius")) > 0.0:
			var loud := float(player.call("footstep_noise_radius")) > 9.0
			state = "SPRINTING  ·  LOUD FOOTSTEPS" if loud else "FOOTSTEPS AUDIBLE  [C] CROUCH"
			badge_col = K.BRASS.lerp(Color(1.0, 0.35, 0.2), 0.6 if loud else 0.0)
		if not state.is_empty():
			var tw := K.text_w(K.tracked(), state, 8)
			var pr := Rect2(plate.position.x, cue_y - 14.0, tw + 14.0, 16.0)
			K.plate(self, pr, K.alpha(K.INK, 0.78), K.alpha(badge_col, 0.58), 4.0, 1.0)
			draw_rect(Rect2(pr.position.x, pr.position.y + 3.0, 2.0, pr.size.y - 3.0), badge_col)
			K.text(self, K.tracked(), Vector2(pr.position.x + 7.0, pr.position.y + 11.5), state, 8, badge_col)
			if bar_prog > 0.02:
				draw_rect(Rect2(pr.position.x + 3.0, pr.end.y - 2.0, (pr.size.x - 6.0) * bar_prog, 2.0), bar_col)


func _draw_top_cluster() -> void:
	var wave_num := int(match_node.get("wave")) if match_node else 1
	var score_num := int(match_node.get("score")) if match_node else 0
	var alive_n := int(match_node.get("alive")) if match_node else 0
	if _is_story():
		# Story HUD keeps the corners clear: just the Bio-Gel count, top right.
		var s_gels := int(player.get("gels")) if player else 0
		var rx := size.x - 40.0
		var snum := str(s_gels)
		var snw := K.text_w(K.mono(), snum, 26)
		K.text_shadow(self, K.mono(), Vector2(rx - snw, 66.0), snum, 26, K.GEL.lerp(K.BONE, 1.0 - _gel_pop_t) if _gel_last_delta > 0 else K.BONE)
		K.gel_icon(self, Vector2(rx - snw - 20.0, 56.0), 10.0, _gel_pop_t)
		draw_string(K.tracked(), Vector2(0, 38.0), "BIO-GEL", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 40.0, 9, K.alpha(K.GEL, 0.85))
		return
	if not _is_tutorial():
		var multi := _is_multi_chamber()
		var y_off := 0.0
		if multi:
			var ch_idx := int(_chamber_info.get("active_index", 0))
			var ch_total := maxi(int(_chamber_info.get("total", 4)), 1)
			var ch_name := str(_chamber_info.get("active_name", ""))
			var advancing := _is_advancing_chamber()
			var ch_col := K.OK if advancing else K.CHRONO
			var idx_tag := "CHAMBER %02d / %02d" % [ch_idx + 1, ch_total]
			K.text(self, K.mono(), Vector2(36.0, 32.0), idx_tag, 10, ch_col)
			var ix_w := K.text_w(K.mono(), idx_tag, 10)
			if not ch_name.is_empty():
				K.diamond(self, Vector2(36.0 + ix_w + 10.0, 28.5), 2.8, ch_col)
				K.text_shadow(self, K.tracked(), Vector2(36.0 + ix_w + 20.0, 32.0), ch_name, 11, K.BONE)
			# Segmented chamber progression bar.
			var ch_list: Array = _chamber_info.get("chambers", []) if _chamber_info.get("chambers") is Array else []
			var bar_w := 300.0
			var seg_gap := 4.0
			var seg_w := (bar_w - seg_gap * float(ch_total - 1)) / float(ch_total)
			var pulse := 0.55 + 0.45 * sin(_clock * 5.2)
			for ci in ch_total:
				var sr := Rect2(36.0 + float(ci) * (seg_w + seg_gap), 39.0, seg_w, 3.0)
				var sc := K.alpha(K.FAINT, 0.5)
				if ci < ch_list.size() and ch_list[ci] is Dictionary:
					var ce: Dictionary = ch_list[ci]
					if bool(ce.get("target", false)) and advancing:
						sc = K.alpha(K.CHRONO, pulse)
					elif bool(ce.get("active", false)):
						sc = K.CHRONO if advancing else K.SIGNAL
					elif bool(ce.get("cleared", false)):
						sc = K.OK
					elif bool(ce.get("unlocked", false)):
						sc = K.DIM
				elif ci < ch_idx:
					sc = K.OK
				elif ci == ch_idx:
					sc = K.CHRONO if advancing else K.SIGNAL
				draw_rect(sr, sc)
			y_off = 22.0

		K.text(self, K.tracked(), Vector2(36.0, 40.0 + y_off), "WAVE", 10, K.BRASS)
		K.text_shadow(self, K.mono(), Vector2(34.0, 76.0 + y_off), "%02d" % wave_num, 36 if multi else 38, K.BONE)
		K.text(self, K.mono(), Vector2(84.0, 74.0 + y_off), "/%02d" % _RunConfig.MAX_WAVES, 14, K.DIM)
		var sx := 134.0
		K.text(self, K.tracked(), Vector2(sx, 50.0 + y_off), "SCORE", 9, K.DIM)
		K.text_shadow(self, K.mono(), Vector2(sx, 70.0 + y_off), K.group_digits(score_num), 18, K.BONE)
		if multi and _is_advancing_chamber() and alive_n == 0:
			K.text(self, K.tracked(), Vector2(sx + 120.0, 50.0 + y_off), "SECTOR", 9, K.CHRONO)
			K.text_shadow(self, K.mono(), Vector2(sx + 120.0, 70.0 + y_off), "OPEN", 18, K.OK)
		else:
			K.text(self, K.tracked(), Vector2(sx + 120.0, 50.0 + y_off), "HOSTILES", 9, K.DIM)
			K.text_shadow(self, K.mono(), Vector2(sx + 120.0, 70.0 + y_off), "%d" % alive_n, 18, K.SIGNAL if alive_n > 0 else K.OK)
		K.ruler(self, Vector2(36.0, 90.0 + y_off), 300.0, 30, K.alpha(K.BONE, 0.25), 5, 3.0)
		var kills_n := int(match_node.get("kills")) if match_node else 0
		var t := float(match_node.get("run_time")) if match_node else 0.0
		K.text(self, K.mono(), Vector2(36.0, 106.0 + y_off), "%02d:%02d  ·  %d KILLS" % [int(t) / 60, int(t) % 60, kills_n], 10, K.DIM)

	# Gels top-right.
	var gels := int(player.get("gels")) if player else 0
	var pop := _gel_pop_t
	var gx := size.x - 40.0
	var num := str(gels)
	var nw := K.text_w(K.mono(), num, 30)
	K.text_shadow(self, K.mono(), Vector2(gx - nw, 72.0), num, 30, K.GEL.lerp(K.BONE, 1.0 - pop) if _gel_last_delta > 0 else K.BONE)
	K.gel_icon(self, Vector2(gx - nw - 22.0, 60.0), 11.0, pop)
	draw_string(K.tracked(), Vector2(0, 40.0), "BIO-GEL", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 40.0, 10, K.GEL)
	if pop > 0.01 and _gel_last_delta != 0:
		var sign := "+" if _gel_last_delta > 0 else ""
		draw_string(K.mono(), Vector2(0, 94.0 - (1.0 - pop) * 10.0), "%s%d" % [sign, _gel_last_delta], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 40.0, 13, K.alpha(K.GEL if _gel_last_delta > 0 else K.SIGNAL, pop))
	if _can_afford_armory_item():
		draw_string(K.tracked(), Vector2(0, 112.0), "ARMORY GEAR READY", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 40.0, 9, K.alpha(K.GEL, 0.8))


func _can_afford_armory_item() -> bool:
	if player == null:
		return false
	var g := int(player.get("gels"))
	if g <= 0:
		return false
	var owned_w: Array = player.get("owned_weapons") if player.get("owned_weapons") is Array else ["pistol"]
	for wid in WeaponCatalog.WEAPON_ORDER:
		if not owned_w.has(wid):
			var cost := int((WeaponCatalog.WEAPONS[wid] as Dictionary).get("cost", 99))
			if g >= cost:
				return true
	var ups: Dictionary = player.get("upgrades") if player.get("upgrades") is Dictionary else {}
	for eid in WeaponCatalog.ENHANCEMENTS_ORDER:
		if not bool(ups.get(eid, false)):
			var cost := int((WeaponCatalog.ENHANCEMENTS[eid] as Dictionary).get("cost", 99))
			if g >= cost:
				return true
	return false


func _draw_center_feed() -> void:
	var cx := size.x * 0.5
	# Control primer for the first seconds of a run.
	var primer_a := clampf(1.0 - (_intro - 7.0) / 1.5, 0.0, 1.0) * clampf(1.0 - _fx_bar_h / 8.0, 0.0, 1.0)
	if primer_a > 0.01 and not _is_tutorial() and not _is_story() and not _is_intermission() and not _is_advancing_chamber():
		K.key_row(self, cx, 40.0, [["RMB", "AIM"], ["R", "RELOAD"], ["ALT", "MARK"], ["CTRL", "EXECUTE"], ["SPACE", "TIME LEAP"], ["MMB", "SHOULDER"], ["ESC", "PAUSE"]], K.alpha(K.BONE, primer_a), K.alpha(K.DIM, primer_a), 10)

	# Wave banner.
	if _banner_t > 0.0:
		var ba := clampf(_banner_t / 0.5, 0.0, 1.0) * clampf((2.6 - _banner_t) / 0.25, 0.0, 1.0)
		var by := size.y * 0.30
		var grow := clampf((2.6 - _banner_t) / 0.5, 0.0, 1.0)
		var hw := lerpf(40.0, 260.0, 1.0 - pow(1.0 - grow, 3.0))
		draw_line(Vector2(cx - hw, by - 44.0), Vector2(cx + hw, by - 44.0), K.alpha(K.BONE, 0.5 * ba), 1.0)
		draw_line(Vector2(cx - hw, by + 22.0), Vector2(cx + hw, by + 22.0), K.alpha(K.BONE, 0.5 * ba), 1.0)
		K.diamond(self, Vector2(cx, by - 44.0), 4.0, K.alpha(K.SIGNAL, ba))
		var title_sz := 34 if _banner_title.length() > 18 else 44
		draw_string(K.wide(), Vector2(0, by + 4.0), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, size.x, title_sz, K.alpha(K.BONE, ba))
		draw_string(K.tracked(), Vector2(0, by + 42.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, K.alpha(K.SIGNAL, ba))
	if _threat_t > 0.0 and not _threats.is_empty():
		_draw_threat_cards(cx)
	if _banner_t > 0.0:
		pass
	elif _is_intermission():
		var card_end_y := _draw_intermission_card(cx)
		if _is_advancing_chamber():
			_draw_compass_strip(cx, card_end_y + 8.0)
	elif _is_advancing_chamber():
		var adv_end_y := _draw_advance_chamber_banner(cx)
		_draw_compass_strip(cx, adv_end_y + 8.0)
	elif match_node and match_node.has_method("is_wave_clearing") and bool(match_node.call("is_wave_clearing")):
		var by2 := size.y * 0.30
		var wv_now := int(match_node.get("wave"))
		var is_final := wv_now >= _RunConfig.MAX_WAVES
		var clr_title := "FINAL WAVE CLEARED" if is_final else ("SECTOR CLEARED" if _is_multi_chamber() else "WAVE CLEARED")
		draw_string(K.wide(), Vector2(0, by2), clr_title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, K.BRASS if is_final else K.OK)
		draw_string(K.tracked(), Vector2(0, by2 + 26.0), "SECURING THEATRE  ·  CALCULATING REWARDS" if is_final else "AUGMENT DRAFT INCOMING", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, K.DIM)

	# Callout.
	if _callout_t > 0.0 and not _callout_text.is_empty():
		var ca := clampf(_callout_t / 0.35, 0.0, 1.0)
		var cy := size.y * 0.22 if _banner_t <= 0.0 else size.y * 0.16
		var tw := K.text_w(K.tracked(), _callout_text, 16)
		draw_line(Vector2(cx - tw * 0.5 - 40.0, cy - 6.0), Vector2(cx - tw * 0.5 - 12.0, cy - 6.0), K.alpha(_callout_col, ca), 1.4)
		draw_line(Vector2(cx + tw * 0.5 + 12.0, cy - 6.0), Vector2(cx + tw * 0.5 + 40.0, cy - 6.0), K.alpha(_callout_col, ca), 1.4)
		K.text_shadow(self, K.tracked(), Vector2(cx - tw * 0.5, cy), _callout_text, 16, K.alpha(_callout_col, ca))

	# Mark pips above the context row.
	var max_tags := 3
	var states: Array = []
	if player and player.has_method("mark_states"):
		states = player.mark_states()
		max_tags = int(player.get("MAX_TAGS"))
	var pw := 22.0
	var ox := cx - float(max_tags - 1) * pw * 0.5
	var py := size.y - 74.0
	for i in max_tags:
		var st := str(states[i]) if i < states.size() else "empty"
		var p := Vector2(ox + float(i) * pw, py)
		if st == "red":
			K.diamond(self, p, 7.0, K.SIGNAL)
		elif st == "white":
			K.diamond(self, p, 7.0, K.BONE)
		else:
			K.diamond(self, p, 6.0, K.alpha(K.BONE, 0.35), false)

	# Context hint row.
	var items := _context_hints()
	if not items.is_empty():
		K.key_row(self, cx, size.y - 34.0, items, K.BONE, K.DIM, 10)


func _draw_intermission_card(cx: float) -> float:
	var rem := float(match_node.get("intermission_t")) if match_node else 0.0
	var dur := 9.0
	var frac := clampf(rem / dur, 0.0, 1.0)
	var next_w := int(match_node.get("wave")) if match_node else 2
	var unlock_nm := str(match_node.get("last_unlock_name")) if match_node else ""
	var unlock_desc := str(match_node.get("last_unlock_desc")) if match_node else ""
	var advancing := _is_advancing_chamber()
	var next_ch := str(_chamber_info.get("next_name", "")) if advancing else ""
	var card_w := clampf(size.x - 540.0, 380.0, 490.0)
	var has_unlock := not unlock_nm.is_empty()
	var card_h := 112.0 if has_unlock else 84.0
	var r := Rect2(cx - card_w * 0.5, 22.0, card_w, card_h)
	K.plate(self, r, K.alpha(K.INK, 0.86), K.alpha(K.CHRONO, 0.72), 12.0, 1.3)
	draw_rect(Rect2(r.position.x + 12.0, r.position.y, (r.size.x - 12.0) * frac, 3.0), K.CHRONO)
	var hdr := ("SECTOR CLEARED  //  %s" % next_ch) if (advancing and not next_ch.is_empty()) else ("INTERMISSION  //  PREPARE FOR WAVE %02d" % next_w)
	K.text(self, K.tracked(), Vector2(r.position.x + 18.0, r.position.y + 24.0), hdr, 9 if hdr.length() > 34 else 10, K.CHRONO, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 74.0)
	draw_string(K.mono(), Vector2(r.position.x, r.position.y + 26.0), "%02ds" % int(ceil(rem)), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18.0, 18, K.BONE)
	if has_unlock:
		K.diamond(self, Vector2(r.position.x + 22.0, r.position.y + 44.0), 3.5, K.BRASS)
		K.text(self, K.display(), Vector2(r.position.x + 34.0, r.position.y + 49.0), "UNLOCKED: %s" % unlock_nm, 14, K.BRASS)
		if not unlock_desc.is_empty():
			K.paragraph(self, K.display(), Vector2(r.position.x + 34.0, r.position.y + 66.0), unlock_desc, 11, K.DIM, r.size.x - 52.0, 14.0, 2)
	var foot_y := r.end.y - 12.0
	var foot_items := [["TAB", "ARMORY"], ["ENTER", "LAUNCH NOW"]] if not advancing else [["TAB", "ARMORY"], ["ENTER", "SKIP BREACH"]]
	K.key_row(self, cx, foot_y, foot_items, K.BONE, K.DIM, 9)
	return r.end.y


## Sleek top-center callout once a chamber clears and the blast gate opens to the next sector.
func _draw_advance_chamber_banner(cx: float) -> float:
	var next_ch := str(_chamber_info.get("next_name", "NEXT CHAMBER"))
	var target_idx := int(_chamber_info.get("target_index", int(_chamber_info.get("active_index", 0)) + 1))
	var total := maxi(int(_chamber_info.get("total", 4)), 1)
	var wp_var: Variant = _chamber_info.get("waypoint", Vector3.ZERO)
	var dist_txt := ""
	if player is Node3D and wp_var is Vector3 and (wp_var as Vector3) != Vector3.ZERO:
		var p3 := (player as Node3D).global_position
		var wp := wp_var as Vector3
		dist_txt = "%dm" % int(round(Vector2(wp.x - p3.x, wp.z - p3.z).length()))
	var pulse := 0.55 + 0.45 * sin(_clock * 4.8)
	var card_w := clampf(size.x - 540.0, 380.0, 490.0)
	var card_h := 66.0
	var r := Rect2(cx - card_w * 0.5, 22.0, card_w, card_h)
	K.plate(self, r, K.alpha(K.INK, 0.86), K.alpha(K.CHRONO, 0.65 + 0.30 * pulse), 10.0, 1.3)
	draw_rect(Rect2(r.position.x + 10.0, r.position.y, r.size.x - 10.0, 2.5), K.alpha(K.CHRONO, 0.75 + 0.25 * pulse))
	K.diamond(self, Vector2(r.position.x + 18.0, r.position.y + 18.0), 3.5, K.OK)
	K.text(self, K.tracked(), Vector2(r.position.x + 28.0, r.position.y + 22.0), "SECTOR CLEARED  ·  GATE TO CHAMBER %02d/%02d OPEN" % [mini(target_idx + 1, total), total], 9, K.OK)
	if not dist_txt.is_empty():
		draw_string(K.mono(), Vector2(r.position.x, r.position.y + 46.0), dist_txt, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18.0, 18, K.CHRONO)
	var adv_line := "ADVANCE TO %s" % next_ch
	var adv_sz := 12 if adv_line.length() > 28 else 14
	K.text_shadow(self, K.wide(), Vector2(r.position.x + 18.0, r.position.y + 46.0), adv_line, adv_sz, K.BONE, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 84.0)
	K.text(self, K.tracked(), Vector2(r.position.x + 18.0, r.end.y - 6.0), "ENTER NEXT CHAMBER TO TRIGGER WAVE  ·  [TAB] ARMORY", 8, K.DIM)
	return r.end.y


func _context_hints() -> Array:
	if player == null or _p_bool("executing"):
		return []
	if _p_bool("reloading"):
		var rp := clampf(float(player.call("get_reload_progress")), 0.0, 1.0) if player.has_method("get_reload_progress") else 0.0
		return [["RELOADING", "%d%%" % int(round(rp * 100.0))]]
	var eq_id := str(player.get("equipped_weapon"))
	if player.has_method("weapon_uses_ammo") and bool(player.call("weapon_uses_ammo", eq_id)):
		var m_now := int(player.call("get_ammo_in_mag", eq_id))
		var r_now := int(player.call("get_ammo_reserve", eq_id))
		if m_now <= 0:
			return [["R", "RELOAD MAGAZINE"]] if r_now != 0 else [["1-2", "SWITCH GUN  —  NO RESERVE AMMO"]]
	if _is_story():
		if match_node and bool(match_node.get("story_near_ledger")) and not bool(match_node.get("story_ledger_stolen")):
			return [["E", "TAKE THE CIPHER" if str(match_node.get("current_env")) == "story_citadel" else "STEAL SYNDICATE LEDGER"]]
	if _is_advancing_chamber():
		var next_ch := str(_chamber_info.get("next_name", "NEXT SECTOR"))
		var adv_hints: Array = [["TAB", "ARMORY"], ["ENTER", "LAUNCH %s" % next_ch]]
		if _p_bool("cover_available") and not _p_bool("in_cover"):
			adv_hints.insert(0, ["Q", "TAKE COVER"])
		return adv_hints
	if _is_intermission():
		return [["TAB", "ARMORY"], ["ENTER", "LAUNCH WAVE NOW"]]
	var tagged := (player.get("tags") as Array).size() if player.get("tags") is Array else 0
	var gauge_ready := float(player.get("execute_gauge")) >= 0.999
	var red := 0
	if player.has_method("mark_states"):
		for st in player.mark_states():
			if str(st) == "red":
				red += 1
	var phase := str(player.get("leap_phase"))
	if phase == "freeze":
		return [["LMB", "TIME STOPPED — FIRE"], ["MOUSE", "LOCK TARGETS"]]
	if phase == "windup" or _p_bool("shootdodge_air"):
		return [["LMB", "FIRE MID-DIVE"], ["MOUSE", "AIM FREELY"]]
	if _p_bool("prone"):
		return [["SPACE", "STAND UP"], ["LMB", "FIRE FROM THE FLOOR"]]
	if _p_bool("in_cover"):
		if _p_bool("cover_entering"):
			return [["RMB", "PEEK"], ["Q", "CANCEL COVER"]]
		if _p_bool("cover_wrapping"):
			return [["RMB", "AIM"], ["LMB", "FIRE"]]
		if _p_bool("cover_can_wrap"):
			return [["Q", "WRAP CORNER"], ["RMB", "PEEK EDGE"], ["LMB", "FIRE"], ["SPACE", "LEAP OUT"]]
		if _p_bool("cover_peeking"):
			return [["LMB", "FIRE"], ["RMB", "HOLD PEEK"], ["Q", "LEAVE COVER"]]
		return [["RMB", "PEEK"], ["Q", "LEAVE COVER"], ["LMB", "FIRE"], ["SPACE", "LEAP OUT"]]
	if gauge_ready and red > 0:
		return [["CTRL", "EXECUTE %d" % red], ["ALT", "MARK MORE"]]
	if gauge_ready and tagged > 0:
		return [["ALT", "MARKED %d  —  MOVE CLOSER TO TURN THEM RED" % tagged]]
	if _p_bool("cover_available"):
		return [["Q", "TAKE COVER"]]
	if _p_bool("focusing"):
		return [["SPACE", "TIME LEAP"]]
	return []


func _draw_tutorial_hud() -> void:
	if match_node == null or not match_node.has_method("get_tutorial_status"):
		return
	var info: Dictionary = match_node.call("get_tutorial_status")
	if not bool(info.get("active", false)):
		return
	var accent := Color(0.32, 0.96, 0.72)
	var step := int(info.get("step", 0))
	var total := int(info.get("total_steps", 6))
	var complete := bool(info.get("complete", false))
	var card_w := clampf(size.x - 640.0, 380.0, 560.0)
	var cr := Rect2((size.x - card_w) * 0.5, 22.0, card_w, 96.0)
	K.plate(self, cr, K.alpha(K.INK, 0.88), K.alpha(accent, 0.7), 10.0)
	K.text(self, K.mono(), cr.position + Vector2(16, 24), "%02d/%02d" % [mini(step + 1, total), total], 10, K.BRASS)
	K.text(self, K.tracked(), cr.position + Vector2(64, 24), str(info.get("title", "")), 11, accent)
	K.paragraph(self, K.display(), cr.position + Vector2(16, 46), str(info.get("objective", "")), 13, K.BONE, card_w - 32.0, 16.0, 2)
	K.text(self, K.mono(), cr.position + Vector2(16, 82), str(info.get("progress", "")), 10, K.DIM)
	var seg_gap := 4.0
	var seg_w := (card_w - 32.0 - seg_gap * float(total - 1)) / float(maxi(total, 1))
	for si in total:
		var sr := Rect2(cr.position.x + 16.0 + float(si) * (seg_w + seg_gap), cr.end.y - 8.0, seg_w, 2.0)
		var done_seg := complete or si < step
		var cur_seg := (not complete) and si == step
		draw_rect(sr, accent if done_seg else (K.BONE if cur_seg else K.alpha(K.FAINT, 0.6)))
	if complete:
		var vr := Rect2((size.x - 480.0) * 0.5, size.y * 0.36, 480.0, 130.0)
		K.plate(self, vr, K.alpha(K.INK, 0.94), accent, 12.0, 1.6)
		draw_string(K.wide(), Vector2(vr.position.x, vr.position.y + 46.0), "TRAINING COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 24, accent)
		draw_string(K.display(), Vector2(vr.position.x, vr.position.y + 74.0), "You are cleared for live deployments.", HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 14, K.BONE)
		K.key_row(self, vr.get_center().x, vr.end.y - 22.0, [["M", "MAIN MENU"], ["R", "REPLAY DRILLS"]], K.BONE, K.DIM, 11)


func _draw_story_hud() -> void:
	if match_node == null or not match_node.has_method("get_story_status"):
		return
	var info: Dictionary = match_node.call("get_story_status")
	if not bool(info.get("active", false)):
		return
	var accent := Color(0.92, 0.72, 0.36)
	var stolen := bool(info.get("ledger_stolen", false))
	var stealing := bool(info.get("stealing_ledger", false))
	var heist_prog := float(info.get("heist_progress", 0.0))
	var near_ledger := bool(info.get("near_ledger", false))
	var complete := bool(info.get("complete", false))
	var dist_m := int(round(float(info.get("distance_m", 0.0))))
	var ledger_m := int(round(float(info.get("ledger_dist_m", 0.0))))
	var guards_alive := int(info.get("guards_alive", 0))
	var lb: Dictionary = info.get("labels", {})
	var citadel := str(match_node.get("current_env")) == "story_citadel"

	# Top-center mission objective card
	var card_w := clampf(size.x - 680.0, 380.0, 540.0)
	var cr := Rect2((size.x - card_w) * 0.5, 22.0, card_w, 86.0)
	K.plate(self, cr, K.alpha(K.INK, 0.86), K.alpha(K.CHRONO if stolen else accent, 0.76), 10.0)
	K.text(self, K.tracked(), cr.position + Vector2(16.0, 22.0), str(info.get("title", "MISSION 01 // PENTHOUSE")), 10, accent)
	K.paragraph(self, K.display(), cr.position + Vector2(16.0, 44.0), str(info.get("objective", "")), 13, K.BONE, card_w - 32.0, 16.0, 2)
	var stat_txt := ""
	if complete:
		stat_txt = str(lb.get("complete_stat", "OBJECTIVE COMPLETE"))
	elif str(match_node.get("current_env")) == "story_rooftops":
		stat_txt = "HELIPAD: %dm   ·   HOSTILES: %d" % [dist_m, guards_alive]
	elif citadel:
		stat_txt = "%s: %dm   ·   %s" % [str(lb.get("item", "")), ledger_m, ("BELLS RINGING" if bool(info.get("alarm", false)) else "UNSEEN")]
	elif not stolen:
		stat_txt = "VAULT LEDGER: %dm   ·   SECURITY: %d" % [ledger_m, guards_alive]
	else:
		stat_txt = "EXFIL HELIPAD: %dm   ·   ALARM ACTIVE   ·   SECURITY: %d" % [dist_m, guards_alive]
	K.text(self, K.mono(), cr.position + Vector2(16.0, 76.0), stat_txt, 9, K.CHRONO if stolen else K.DIM)

	# World-projected diamond waypoint (Vault Ledger before theft -> Extraction Helipad after theft)
	var cam := get_viewport().get_camera_3d()
	if cam and not complete and not (citadel and stolen):
		var wp: Vector3 = (info.get("goal_pos", Vector3(0.0, 0.55, -98.0)) as Vector3) if stolen else (info.get("ledger_pos", Vector3(0.0, 0.45, -64.0)) as Vector3)
		var wp_world := wp + Vector3(0.0, 1.55, 0.0)
		var rel := cam.global_transform.basis.inverse() * (wp_world - cam.global_position)
		if rel.z < -0.1:
			var sp := cam.unproject_position(wp_world)
			var clamped := Vector2(clampf(sp.x, 48.0, size.x - 48.0), clampf(sp.y, 120.0, size.y - 96.0))
			var pulse := 0.55 + 0.45 * sin(_clock * 5.0)
			var wcol := K.CHRONO if stolen else accent
			K.diamond(self, clamped, 7.5, K.alpha(K.INK, 0.85))
			K.diamond(self, clamped, 7.5, K.alpha(wcol, 0.95), false)
			K.diamond(self, clamped, 3.0, K.alpha(K.BONE, pulse))
			var wtag := ("%s · %dm" % [str(lb.get("goal", "EXFIL")), dist_m]) if stolen else ("%s · %dm" % [str(lb.get("item", "VAULT LEDGER")), ledger_m])
			var wtw := K.text_w(K.tracked(), wtag, 9)
			var pill := Rect2(clampf(clamped.x - wtw * 0.5 - 10.0, 20.0, size.x - wtw - 40.0), clamped.y - 30.0, wtw + 20.0, 18.0)
			K.plate(self, pill, K.alpha(K.INK, 0.86), K.alpha(wcol, 0.78), 5.0, 1.0)
			K.text(self, K.tracked(), Vector2(pill.position.x + 10.0, pill.position.y + 12.5), wtag, 9, K.BONE)

	# Interactive Ledger heist bar / prompt
	if not stolen and not complete and (near_ledger or stealing):
		var pw := 340.0
		var py := size.y * 0.62
		var pr := Rect2((size.x - pw) * 0.5, py, pw, 48.0 if stealing else 34.0)
		K.plate(self, pr, K.alpha(K.INK, 0.90), accent, 8.0, 1.3)
		if stealing:
			K.text(self, K.tracked(), Vector2(pr.position.x, pr.position.y + 19.0), "%s... %d%%" % [str(lb.get("taking", "SECURING")), int(round(heist_prog * 100.0))], 10, accent, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
			var bar := Rect2(pr.position.x + 18.0, pr.position.y + 30.0, pr.size.x - 36.0, 7.0)
			draw_rect(bar, K.alpha(K.LINE, 0.7))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(heist_prog, 0.0, 1.0), bar.size.y)), accent)
		else:
			K.key_row(self, pr.get_center().x, pr.position.y + 21.0, [["E", str(lb.get("take", "TAKE"))]], K.BONE, accent, 11)

	# Mission 01 Victory overlay
	if complete:
		var vr := Rect2((size.x - 500.0) * 0.5, size.y * 0.34, 500.0, 182.0)
		K.plate(self, vr, K.alpha(K.INK, 0.95), accent, 14.0, 1.8)
		draw_string(K.wide(), Vector2(vr.position.x, vr.position.y + 48.0), str(lb.get("complete_title", "MISSION COMPLETE")), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 26, accent)
		draw_string(K.display(), Vector2(vr.position.x, vr.position.y + 78.0), str(lb.get("complete_line", "")), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 14, K.BONE)
		var score_num := int(match_node.get("score")) if match_node else 0
		draw_string(K.mono(), Vector2(vr.position.x, vr.position.y + 104.0), "SCORE  %s" % K.group_digits(score_num), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 13, K.CHRONO)
		var bw := 204.0
		var by := vr.end.y - 52.0
		var r_rep := Rect2(vr.position.x + 36.0, by, bw, 34.0)
		var r_men := Rect2(vr.end.x - 36.0 - bw, by, bw, 34.0)
		K.plate(self, r_rep, K.alpha(K.INK_3 if _hover_zone == "story_replay" else K.INK_2, 0.95), K.alpha(accent, 0.9), 8.0)
		K.text(self, K.tracked(), Vector2(r_rep.position.x, r_rep.position.y + 21.0), "REPLAY [R]", 11, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, r_rep.size.x)
		_click_zones.append({"id": "story_replay", "kind": "dead_retry", "rect": r_rep})
		K.plate(self, r_men, K.alpha(K.INK_3 if _hover_zone == "story_menu" else K.INK_2, 0.95), K.alpha(K.LINE, 1.0), 8.0)
		K.text(self, K.tracked(), Vector2(r_men.position.x, r_men.position.y + 21.0), "MAIN MENU [M]", 11, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, r_men.size.x)
		_click_zones.append({"id": "story_menu", "kind": "action_main_menu", "rect": r_men})


## Pickup prompt for the gun Nocturne is standing at (it is outlined in 3D). Drawn low on
## the screen, never floating over the gun: [E] key, a silhouette of the gun, verb and name.
func _draw_pickup_prompts() -> void:
	if player == null or not is_inside_tree():
		return
	var pk_v: Variant = player.get("near_swap_pickup")
	if pk_v == null or not is_instance_valid(pk_v) or not (pk_v is Node3D):
		return
	var pk := pk_v as Node3D
	if bool(pk.get("collected")):
		return
	var wid := str(pk.get("weapon_id"))
	var verb := "SWAP" if (pk.has_method("would_swap") and bool(pk.call("would_swap"))) else "PICK UP"
	var wname := str(pk.get("display_name")) if pk.get("display_name") else "WEAPON"
	var pulse := 0.85 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.006)
	var icon_h := 24.0
	var icon_w := _gun_icon_width(wid) * icon_h
	var label := "%s  %s" % [verb, wname]
	var lw := K.text_w(K.tracked(), label, 10)
	var total := 18.0 + 10.0 + icon_w + 10.0 + lw
	var y := size.y - 104.0
	var x0 := size.x * 0.5 - total * 0.5
	var kw := K.keycap(self, Vector2(x0, y), "E", 10, K.alpha(K.BRASS, pulse))
	var ix := x0 + kw + 10.0
	_draw_gun_icon(Vector2(ix + 1.0, y - icon_h + 6.0), wid, icon_h, Color(0, 0, 0, 0.5))
	_draw_gun_icon(Vector2(ix, y - icon_h + 4.0), wid, icon_h, K.alpha(K.BONE, 0.95))
	K.text_shadow(self, K.tracked(), Vector2(ix + icon_w + 10.0, y), label, 10, K.BONE)


## Silhouette width in units of its height, per gun family.
func _gun_icon_width(wid: String) -> float:
	match wid:
		"pistol":
			return 1.6
		"magnum":
			return 1.9
		"smg":
			return 2.3
		"shotgun":
			return 3.6
		_:
			return 3.3


## Flat gun silhouette, muzzle to the right, drawn in a box of height h at top-left o.
func _draw_gun_icon(o: Vector2, wid: String, h: float, col: Color) -> void:
	var parts: Array = []
	match wid:
		"pistol":
			parts = [
				[[0.0, 0.0], [1.6, 0.0], [1.6, 0.3], [0.0, 0.3]],
				[[0.1, 0.3], [1.15, 0.3], [1.15, 0.42], [0.55, 0.42]],
				[[0.08, 0.3], [0.56, 0.3], [0.46, 1.0], [0.0, 1.0], [0.0, 0.42]],
				[[0.56, 0.42], [0.86, 0.42], [0.8, 0.58], [0.6, 0.58]],
			]
		"magnum":
			parts = [
				[[0.62, 0.08], [1.9, 0.08], [1.9, 0.27], [0.62, 0.27]],
				[[0.4, 0.0], [0.95, 0.0], [0.95, 0.46], [0.4, 0.46]],
				[[0.12, 0.05], [0.42, 0.05], [0.42, 0.46], [0.2, 0.46]],
				[[0.14, 0.4], [0.5, 0.42], [0.36, 1.0], [0.0, 0.96], [0.04, 0.6]],
				[[0.5, 0.46], [0.78, 0.46], [0.72, 0.62], [0.54, 0.62]],
			]
		"smg":
			parts = [
				[[0.4, 0.12], [1.7, 0.12], [1.7, 0.48], [0.4, 0.48]],
				[[1.7, 0.22], [2.3, 0.22], [2.3, 0.36], [1.7, 0.36]],
				[[0.0, 0.2], [0.4, 0.2], [0.4, 0.32], [0.0, 0.32]],
				[[0.0, 0.2], [0.09, 0.2], [0.09, 0.62], [0.0, 0.62]],
				[[0.56, 0.48], [0.82, 0.48], [0.72, 0.98], [0.46, 0.98]],
				[[1.08, 0.48], [1.32, 0.48], [1.36, 1.0], [1.12, 1.0]],
			]
		"shotgun":
			parts = [
				[[0.0, 0.3], [0.95, 0.2], [0.95, 0.5], [0.05, 0.78], [0.0, 0.7]],
				[[0.95, 0.12], [1.75, 0.12], [1.75, 0.46], [0.95, 0.46]],
				[[1.75, 0.16], [3.6, 0.16], [3.6, 0.28], [1.75, 0.28]],
				[[2.05, 0.3], [2.85, 0.3], [2.85, 0.46], [2.05, 0.46]],
				[[1.75, 0.3], [3.3, 0.3], [3.3, 0.36], [1.75, 0.36]],
				[[1.1, 0.46], [1.34, 0.46], [1.26, 0.66], [1.16, 0.66]],
			]
		_:
			# rifle / coilgun
			parts = [
				[[0.0, 0.22], [0.9, 0.24], [0.9, 0.52], [0.0, 0.76]],
				[[0.9, 0.14], [2.2, 0.14], [2.2, 0.46], [0.9, 0.46]],
				[[1.1, 0.02], [1.7, 0.02], [1.7, 0.14], [1.1, 0.14]],
				[[2.2, 0.16], [3.0, 0.16], [3.0, 0.4], [2.2, 0.4]],
				[[3.0, 0.23], [3.3, 0.23], [3.3, 0.33], [3.0, 0.33]],
				[[1.0, 0.46], [1.26, 0.46], [1.14, 0.94], [0.88, 0.94]],
				[[1.5, 0.46], [1.8, 0.46], [1.92, 1.0], [1.62, 1.0]],
			]
			if wid == "coilgun":
				for cx in [2.32, 2.58, 2.84]:
					parts.append([[cx, 0.08], [cx + 0.12, 0.08], [cx + 0.12, 0.48], [cx, 0.48]])
	for part in parts:
		var pts := PackedVector2Array()
		for q in part:
			pts.append(o + Vector2(float(q[0]), float(q[1])) * h)
		draw_colored_polygon(pts, col)


func _draw_grenade_indicators() -> void:
	var player3 := player as Node3D
	if player3 == null or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var margin := 42.0
	var max_x := maxf(margin + 1.0, size.x - margin)
	var max_y := maxf(margin + 1.0, size.y - margin)
	for node in get_tree().get_nodes_in_group("enemy_grenade"):
		if not is_instance_valid(node) or bool(node.get("detonated")):
			continue
		var g := node as Node3D
		if g == null:
			continue
		var d: float = player3.global_position.distance_to(g.global_position)
		var world_pos := g.global_position + Vector3(0.0, 0.25, 0.0)
		var rel := cam.global_transform.basis.inverse() * (world_pos - cam.global_position)
		var behind := rel.z >= -0.05
		var pos2d: Vector2
		if behind:
			var dir2 := Vector2(rel.x, -rel.y)
			if dir2.length_squared() < 0.001:
				dir2 = Vector2(0.0, 1.0)
			pos2d = size * 0.5 + dir2.normalized() * maxf(size.x, size.y)
		else:
			pos2d = cam.unproject_position(world_pos)
		var offscreen := behind or pos2d.x < margin or pos2d.x > max_x or pos2d.y < margin or pos2d.y > max_y
		if offscreen and d > 16.0:
			continue
		var p := Vector2(clampf(pos2d.x, margin, max_x), clampf(pos2d.y, margin, max_y))
		var ratio := float(g.call("fuse_ratio")) if g.has_method("fuse_ratio") else 0.5
		var blast_r := float(g.call("blast_radius")) if g.has_method("blast_radius") else 3.8
		var danger: bool = d <= blast_r + 1.4
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.018)
		var col := K.SIGNAL if danger else K.BRASS
		K.diamond(self, p, 15.0, K.alpha(K.INK, 0.85))
		K.diamond(self, p, 15.0, col, false)
		draw_arc(p, 21.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(ratio, 0.0, 1.0), 28, K.alpha(col, 0.6 + 0.4 * pulse), 2.4, true)
		draw_string(K.display(), p + Vector2(-6.0, 6.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 12, 16, K.BONE)
		if danger:
			draw_string(K.tracked(), p + Vector2(-40.0, 38.0), "GRENADE", HORIZONTAL_ALIGNMENT_CENTER, 80, 10, K.alpha(K.SIGNAL, 0.8 + 0.2 * pulse))


# ==============================================================================
# AUGMENT DRAFT (between waves)
# ==============================================================================
func _draw_augment_draft() -> void:
	var a := clampf(_draft_t / 0.35, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), K.alpha(K.INK, 0.72 * a))
	var cx := size.x * 0.5
	var wave_num := int(match_node.get("wave")) if match_node else 1
	var draft_sub := "WAVE %02d CLEARED  ·  DRAFT ONE AUGMENT" % wave_num
	if _is_multi_chamber():
		var ch_name := str(_chamber_info.get("active_name", ""))
		if not ch_name.is_empty():
			draft_sub = "%s CLEARED  ·  WAVE %02d  ·  DRAFT ONE AUGMENT" % [ch_name, wave_num]
	draw_string(K.tracked(), Vector2(0, size.y * 0.17), draft_sub, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, K.alpha(K.BRASS, a))
	draw_string(K.wide(), Vector2(0, size.y * 0.17 + 42.0), "CHOOSE AN AUGMENT", HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, K.alpha(K.BONE, a))
	var choices: Array = match_node.get("augment_choices") if match_node else []
	var n := choices.size()
	if n == 0:
		return
	var cw := 260.0
	var ch := 300.0
	var gap := 26.0
	var total := cw * float(n) + gap * float(n - 1)
	var x0 := cx - total * 0.5
	var y0 := size.y * 0.30
	for i in n:
		var aug: Dictionary = choices[i]
		var t := clampf((_draft_t - 0.12 * float(i)) / 0.35, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - t, 3.0)
		var r := Rect2(x0 + float(i) * (cw + gap), y0 + (1.0 - e) * 40.0, cw, ch)
		var zid := "aug_%d" % i
		var hov := _hover_zone == zid
		var kind := str(aug.get("kind", "upgrade"))
		var col := K.BRASS if kind == "upgrade" else K.CHRONO
		if str(aug.get("source", "")) == "SUIT AUGMENT":
			col = K.GEL
		var ca := e * a
		if hov:
			r = r.grow(6.0)
		K.plate(self, r, K.alpha(K.INK_2 if not hov else K.INK_3, 0.96 * ca), K.alpha(col if hov else K.LINE, ca * (1.0 if hov else 2.0)), 16.0, 1.6 if hov else 1.0)
		draw_rect(Rect2(r.position.x + 16.0, r.position.y, r.size.x - 16.0, 4.0), K.alpha(col, ca))
		K.keycap(self, Vector2(r.position.x + 18.0, r.position.y + 36.0), str(i + 1), 11, K.alpha(K.BONE, ca))
		K.text(self, K.tracked(), Vector2(r.position.x + 50.0, r.position.y + 34.0), str(aug.get("source", "")), 9, K.alpha(col, ca))
		# Glyph medallion.
		var gc := Vector2(r.get_center().x, r.position.y + 100.0)
		draw_circle(gc, 34.0, K.alpha(K.INK, ca))
		draw_arc(gc, 34.0, 0.0, TAU, 48, K.alpha(col, ca), 1.5, true)
		draw_arc(gc, 40.0, _clock * 0.8 + float(i), _clock * 0.8 + float(i) + PI * 0.6, 24, K.alpha(col, 0.5 * ca), 1.0, true)
		_draw_augment_glyph(gc, aug, K.alpha(K.BONE, ca))
		var ny := K.paragraph(self, K.display(), Vector2(r.position.x + 20.0, r.position.y + 168.0), str(aug.get("name", "")), 20, K.alpha(K.BONE, ca), r.size.x - 40.0, 22.0, 2)
		K.paragraph(self, K.display(), Vector2(r.position.x + 20.0, ny + 6.0), str(aug.get("desc", "")), 12, K.alpha(K.DIM, ca), r.size.x - 40.0, 16.0, 5)
		var tier := int(aug.get("tier", 0))
		if tier > 0:
			for ti in 4:
				K.diamond(self, Vector2(r.position.x + 24.0 + float(ti) * 14.0, r.end.y - 20.0), 4.0, K.alpha(col if ti < tier else K.FAINT, ca), ti < tier)
		K.text(self, K.tracked(), Vector2(r.position.x, r.end.y - 16.0), "FREE", 9, K.alpha(K.OK, ca), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18.0)
		_click_zones.append({"id": zid, "kind": "augment", "index": i, "rect": r})
	K.key_row(self, cx, y0 + ch + 56.0, [["1", ""], ["2", ""], ["3", "PICK"], ["LMB", "SELECT CARD"]], K.alpha(K.BONE, a), K.alpha(K.DIM, a), 10, 10.0)


func _draw_augment_glyph(c: Vector2, aug: Dictionary, col: Color) -> void:
	var id := str(aug.get("id", ""))
	if WeaponCatalog.ENHANCEMENTS.has(id):
		_draw_item_icon(c, id, "enhancement", col, 30.0)
		return
	for pid in WeaponCatalog.POWERS_ORDER:
		for node in (WeaponCatalog.POWERS[pid] as Dictionary).get("tree", []):
			if str(node["id"]) == id:
				_draw_item_icon(c, pid, "power", col, 30.0)
				return
	for wid in WeaponCatalog.WEAPON_ORDER:
		for up in (WeaponCatalog.WEAPONS[wid] as Dictionary).get("upgrades", []):
			if str(up["id"]) == id:
				_draw_item_icon(c, wid, "weapon", col, 30.0)
				return
	match str(aug.get("kind", "")):
		"heal":
			draw_rect(Rect2(c.x - 4.0, c.y - 14.0, 8.0, 28.0), col)
			draw_rect(Rect2(c.x - 14.0, c.y - 4.0, 28.0, 8.0), col)
		"gels":
			K.gel_icon(self, c, 14.0)
		_:
			K.diamond(self, c, 14.0, col, false)
			K.diamond(self, c, 6.0, col)


# ==============================================================================
# RUN SUMMARY (on death)
# ==============================================================================
func _draw_run_summary() -> void:
	var a := clampf((_dead_t - 0.25) / 0.6, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), K.alpha(K.INK, 0.30 + 0.45 * a))
	K.h_gradient(self, Rect2(0, 0, size.x * 0.6, size.y), K.alpha(K.INK, 0.6 * a), K.alpha(K.INK, 0.0), 20)
	if a <= 0.01:
		return
	var x := 80.0
	var y := size.y * 0.24
	K.text(self, K.tracked(), Vector2(x, y), "RUN TERMINATED", 11, K.alpha(K.SIGNAL, a))
	K.text_shadow(self, K.display(), Vector2(x - 2.0, y + 58.0), "TIMELINE", 64, K.alpha(K.BONE, a))
	draw_string_outline(K.display(), Vector2(x - 2.0, y + 116.0), "COLLAPSED", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, 2, K.alpha(K.BONE, a))
	var env_name := str(_RunConfig.get_env_spec(_RunConfig.selected_env)["name"])
	if _is_multi_chamber():
		var ch_idx := int(_chamber_info.get("active_index", 0))
		var ch_total := maxi(int(_chamber_info.get("total", 4)), 1)
		var ch_name := str(_chamber_info.get("active_name", ""))
		if not ch_name.is_empty():
			env_name += "  ·  CHAMBER %02d/%02d  %s" % [ch_idx + 1, ch_total, ch_name]
	K.text(self, K.tracked(), Vector2(x, y + 146.0), env_name, 10, K.alpha(K.DIM, a))
	var wave_num := int(match_node.get("wave")) if match_node else 1
	var score_num := int(match_node.get("score")) if match_node else 0
	var kills_n := int(match_node.get("kills")) if match_node else 0
	var t := float(match_node.get("run_time")) if match_node else 0.0
	var augs: Array = match_node.get("run_augments") if match_node else []
	var best: Dictionary = match_node.call("get_best_record") if (match_node and match_node.has_method("get_best_record")) else {"wave": 0, "score": 0}
	var stats := [
		["WAVE", "%02d" % wave_num],
		["SCORE", K.group_digits(score_num)],
		["KILLS", str(kills_n)],
		["TIME", "%02d:%02d" % [int(t) / 60, int(t) % 60]],
	]
	var sy := y + 196.0
	for i in stats.size():
		var sx := x + float(i) * 150.0
		K.text(self, K.tracked(), Vector2(sx, sy), str(stats[i][0]), 9, K.alpha(K.DIM, a))
		K.text_shadow(self, K.mono(), Vector2(sx, sy + 32.0), str(stats[i][1]), 28, K.alpha(K.BONE, a))
	K.ruler(self, Vector2(x, sy + 50.0), 560.0, 56, K.alpha(K.BONE, 0.25 * a), 7, 3.0)
	var ry := sy + 76.0
	if match_node and bool(match_node.get("run_new_record")):
		var pulse := 0.6 + 0.4 * sin(_clock * 5.0)
		K.plate(self, Rect2(x, ry - 16.0, 150.0, 24.0), K.alpha(K.BRASS, pulse * a), Color(0, 0, 0, 0), 6.0)
		K.text(self, K.tracked(), Vector2(x + 12.0, ry), "NEW PERSONAL BEST", 10, K.alpha(K.INK, a))
	else:
		K.text(self, K.mono(), Vector2(x, ry), "BEST  WAVE %02d  ·  %s" % [int(best["wave"]), K.group_digits(int(best["score"]))], 11, K.alpha(K.BRASS, a))
	var aug_txt := "NO AUGMENTS DRAFTED" if augs.is_empty() else "AUGMENTS  ·  " + " / ".join(PackedStringArray(augs))
	K.paragraph(self, K.tracked(), Vector2(x, ry + 30.0), aug_txt, 9, K.alpha(K.DIM, a), 560.0, 14.0, 3)

	var by := ry + 90.0
	var b1 := Rect2(x, by, 220.0, 46.0)
	var b2 := Rect2(x + 236.0, by, 200.0, 46.0)
	var h1 := _hover_zone == "dead_retry"
	var h2 := _hover_zone == "dead_menu"
	K.plate(self, b1, K.alpha(K.SIGNAL.darkened(0.2 if h1 else 0.42), 0.95 * a), K.alpha(K.SIGNAL, a), 10.0, 1.4)
	K.keycap(self, Vector2(b1.position.x + 16.0, b1.position.y + 29.0), "R", 11, K.alpha(K.BONE, a))
	K.text(self, K.wide(), Vector2(b1.position.x + 48.0, b1.position.y + 29.0), "NEW RUN", 15, K.alpha(K.BONE, a))
	K.plate(self, b2, K.alpha(K.INK_3 if h2 else K.INK_2, 0.95 * a), K.alpha(K.LINE, 2.0 * a), 10.0)
	K.keycap(self, Vector2(b2.position.x + 16.0, b2.position.y + 29.0), "M", 11, K.alpha(K.BONE, a))
	K.text(self, K.wide(), Vector2(b2.position.x + 48.0, b2.position.y + 29.0), "MAIN MENU", 15, K.alpha(K.DIM if not h2 else K.BONE, a))
	_click_zones.append({"id": "dead_retry", "kind": "dead_retry", "rect": b1})
	_click_zones.append({"id": "dead_menu", "kind": "dead_menu", "rect": b2})


# ==============================================================================
# VICTORY SUMMARY & REWARDS (on clearing all 10 waves)
# ==============================================================================
func _draw_run_victory() -> void:
	var a := clampf((_victory_t - 0.15) / 0.55, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), K.alpha(K.INK, 0.35 + 0.48 * a))
	K.h_gradient(self, Rect2(0, 0, size.x * 0.68, size.y), K.alpha(K.INK, 0.72 * a), K.alpha(K.INK, 0.0), 22)
	if a <= 0.01:
		return
	var x := 76.0
	var y := size.y * 0.14
	K.text(self, K.tracked(), Vector2(x, y), "OPERATION COMPLETE  //  ALL %02d WAVES CLEARED" % _RunConfig.MAX_WAVES, 11, K.alpha(K.BRASS, a))
	K.text_shadow(self, K.display(), Vector2(x - 2.0, y + 54.0), "THEATRE", 60, K.alpha(K.BONE, a))
	draw_string_outline(K.display(), Vector2(x - 2.0, y + 108.0), "SECURED", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, 2, K.alpha(K.BRASS, a))
	var env_spec := _RunConfig.get_env_spec(_RunConfig.selected_env)
	var env_acc: Color = env_spec.get("accent", K.CHRONO)
	var vic_loc := str(env_spec["name"])
	if _is_multi_chamber():
		var ch_total := maxi(int(_chamber_info.get("total", 4)), 1)
		vic_loc += "  ·  ALL %02d CHAMBERS SECURED" % ch_total
	K.text(self, K.tracked(), Vector2(x, y + 136.0), vic_loc, 11, K.alpha(env_acc, a))

	var score_num := int(match_node.get("score")) if match_node else 0
	var kills_n := int(match_node.get("kills")) if match_node else 0
	var t := float(match_node.get("run_time")) if match_node else 0.0
	var rewards: Dictionary = match_node.get("victory_rewards") if (match_node and match_node.get("victory_rewards") is Dictionary) else {}
	var bonus := int(rewards.get("score_bonus", 2500))
	var stats := [
		["WAVES", "%02d/%02d" % [_RunConfig.MAX_WAVES, _RunConfig.MAX_WAVES]],
		["SCORE", K.group_digits(score_num)],
		["KILLS", str(kills_n)],
		["TIME", "%02d:%02d" % [int(t) / 60, int(t) % 60]],
	]
	var sy := y + 178.0
	for i in stats.size():
		var sx := x + float(i) * 148.0
		K.text(self, K.tracked(), Vector2(sx, sy), str(stats[i][0]), 9, K.alpha(K.DIM, a))
		K.text_shadow(self, K.mono(), Vector2(sx, sy + 30.0), str(stats[i][1]), 26, K.alpha(K.BRASS if i == 0 else K.BONE, a))
	K.ruler(self, Vector2(x, sy + 46.0), 560.0, 56, K.alpha(K.BRASS, 0.45 * a), 7, 3.0)

	# Permanent Rewards Panel
	var rw_y := sy + 64.0
	var rw_w := 568.0
	var reward_lines: Array[Array] = []
	reward_lines.append(["+%s OPERATION CLEAR BONUS" % K.group_digits(bonus), "ADDED TO FINAL SCORE", K.BRASS])
	if bool(rewards.get("first_ever_clear", false)):
		reward_lines.append(["NEW: QUAD MARK LINK (4 MARKS FROM WAVE 1)", "ACTIVE ON ALL FUTURE RUNS", K.CHRONO])
	else:
		reward_lines.append(["STASIS AGENT PRESTIGE GEAR & QUAD MARK LINK", "ACTIVE ON ALL FUTURE RUNS", K.CHRONO])
	var start_gels := int(rewards.get("starting_gels", 6))
	var cleared_n := int(rewards.get("cleared_count", 1))
	var total_n := int(rewards.get("total_theatres", 4))
	if bool(rewards.get("first_theatre_clear", false)):
		reward_lines.append(["NEW: THEATRE MASTERED (%d / %d)" % [cleared_n, total_n], "STARTING BIO-GELS PERMANENTLY INCREASED TO %d" % start_gels, K.GEL])
	else:
		reward_lines.append(["THEATRE COMMENDATION (%d / %d MASTERED)" % [cleared_n, total_n], "STARTING BIO-GELS: %d PER RUN" % start_gels, K.GEL])
	if bool(rewards.get("all_cleared", false)):
		reward_lines.append(["GRAND MASTER COMMENDATION", "ALL %d THEATRES CONQUERED" % total_n, K.BRASS])

	var rw_h := 38.0 + float(reward_lines.size()) * 36.0
	var rw_r := Rect2(x, rw_y, rw_w, rw_h)
	K.plate(self, rw_r, K.alpha(K.INK_2, 0.92 * a), K.alpha(K.BRASS, 0.85 * a), 10.0, 1.4)
	draw_rect(Rect2(rw_r.position.x, rw_r.position.y + 10.0, 3.0, rw_r.size.y - 10.0), K.alpha(K.BRASS, a))
	K.text(self, K.tracked(), Vector2(x + 18.0, rw_y + 22.0), "COMPLETION REWARDS", 10, K.alpha(K.BRASS, a))
	var ly := rw_y + 48.0
	for line in reward_lines:
		var col: Color = line[2]
		K.diamond(self, Vector2(x + 22.0, ly - 4.0), 4.0, K.alpha(col, a))
		K.text(self, K.display(), Vector2(x + 36.0, ly), str(line[0]), 14, K.alpha(K.BONE, a))
		K.text(self, K.tracked(), Vector2(x + 36.0, ly + 15.0), str(line[1]), 9, K.alpha(col, 0.9 * a))
		ly += 36.0

	var by := rw_y + rw_h + 22.0
	var b1 := Rect2(x, by, 220.0, 46.0)
	var b2 := Rect2(x + 236.0, by, 210.0, 46.0)
	var h1 := _hover_zone == "dead_retry"
	var h2 := _hover_zone == "dead_menu"
	K.plate(self, b1, K.alpha(K.BRASS.darkened(0.28 if h1 else 0.48), 0.95 * a), K.alpha(K.BRASS, a), 10.0, 1.4)
	K.keycap(self, Vector2(b1.position.x + 16.0, b1.position.y + 29.0), "R", 11, K.alpha(K.BONE, a))
	K.text(self, K.wide(), Vector2(b1.position.x + 48.0, b1.position.y + 29.0), "PLAY AGAIN", 15, K.alpha(K.BONE, a))
	K.plate(self, b2, K.alpha(K.INK_3 if h2 else K.INK_2, 0.95 * a), K.alpha(K.LINE, 2.0 * a), 10.0)
	K.keycap(self, Vector2(b2.position.x + 16.0, b2.position.y + 29.0), "M", 11, K.alpha(K.BONE, a))
	K.text(self, K.wide(), Vector2(b2.position.x + 48.0, b2.position.y + 29.0), "MAIN MENU", 15, K.alpha(K.DIM if not h2 else K.BONE, a))
	_click_zones.append({"id": "dead_retry", "kind": "dead_retry", "rect": b1})
	_click_zones.append({"id": "dead_menu", "kind": "dead_menu", "rect": b2})


# ==============================================================================
# PAUSE TERMINAL: briefing, powers, armory, suit augments, field manual
# ==============================================================================
func _draw_terminal() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), K.alpha(K.INK, 0.93))
	var gx := 0.0
	while gx < w:
		draw_line(Vector2(gx, 0), Vector2(gx, h), Color(1, 1, 1, 0.022), 1.0)
		gx += 48.0
	var gy := 0.0
	while gy < h:
		draw_line(Vector2(0, gy), Vector2(w, gy), Color(1, 1, 1, 0.022), 1.0)
		gy += 48.0
	# Large slow dial in the background.
	var dc := Vector2(w * 0.80, h * 0.62)
	draw_arc(dc, 300.0, 0.0, TAU, 128, Color(1, 1, 1, 0.035), 1.0, true)
	draw_arc(dc, 280.0, _clock * 0.1, _clock * 0.1 + PI * 0.7, 64, K.alpha(K.BRASS, 0.08), 2.0, true)

	_draw_terminal_header(w)
	match active_tab:
		0:
			_draw_briefing(w, h)
		4:
			_draw_manual(w, h)
		_:
			_draw_catalog(w, h)
	_draw_terminal_footer(w, h)


func _draw_terminal_header(w: float) -> void:
	K.text(self, K.tracked(), Vector2(48.0, 42.0), "STASIS AGENT  //  TIME HELD", 10, K.BRASS)
	var gels := int(player.get("gels")) if player else 0
	var num := str(gels)
	var nw := K.text_w(K.mono(), num, 26)
	K.text(self, K.mono(), Vector2(w - 48.0 - nw, 52.0), num, 26, K.BONE)
	K.gel_icon(self, Vector2(w - 48.0 - nw - 20.0, 42.0), 10.0, _gel_pop_t)
	draw_string(K.tracked(), Vector2(0, 30.0), "BIO-GEL", HORIZONTAL_ALIGNMENT_RIGHT, w - 48.0, 9, K.GEL)

	var x := 48.0
	var ty := 84.0
	var qw := K.keycap(self, Vector2(x, ty), "Q", 10, K.BONE)
	_click_zones.append({"id": "tab_prev", "kind": "tab_prev", "rect": Rect2(x, ty - 16.0, qw, 20.0)})
	x += qw + 18.0
	for i in TAB_NAMES.size():
		var label := TAB_NAMES[i]
		var on := i == active_tab
		var hov := _hover_zone == "tab_%d" % i
		var idx_s := "%02d" % (i + 1)
		var lw := K.text_w(K.mono(), idx_s, 10) + 8.0 + K.text_w(K.tracked(), label, 13)
		K.text(self, K.mono(), Vector2(x, ty), idx_s, 10, K.BRASS if on else K.FAINT)
		K.text(self, K.tracked(), Vector2(x + K.text_w(K.mono(), idx_s, 10) + 8.0, ty), label, 13, K.BONE if on else (K.BONE.darkened(0.2) if hov else K.DIM))
		if on:
			draw_rect(Rect2(x, ty + 9.0, lw, 2.0), K.SIGNAL)
		_click_zones.append({"id": "tab_%d" % i, "kind": "tab", "index": i, "rect": Rect2(x - 6.0, ty - 20.0, lw + 12.0, 34.0)})
		x += lw + 30.0
	var ew := K.keycap(self, Vector2(x, ty), "E", 10, K.BONE)
	_click_zones.append({"id": "tab_next", "kind": "tab_next", "rect": Rect2(x, ty - 16.0, ew, 20.0)})
	draw_line(Vector2(48.0, ty + 22.0), Vector2(w - 48.0, ty + 22.0), K.LINE, 1.0)


func _draw_terminal_footer(w: float, h: float) -> void:
	var fy := h - 30.0
	draw_line(Vector2(48.0, fy - 26.0), Vector2(w - 48.0, fy - 26.0), K.LINE, 1.0)
	if _status_t > 0.0 and not _status_msg.is_empty():
		var sa := clampf(_status_t / 0.4, 0.0, 1.0)
		K.diamond(self, Vector2(54.0, fy - 5.0), 4.0, K.alpha(K.SIGNAL if _status_bad else K.OK, sa))
		K.text(self, K.tracked(), Vector2(68.0, fy), _status_msg, 11, K.alpha(K.SIGNAL if _status_bad else K.OK, sa))
	var items: Array = []
	if active_tab in [1, 2, 3]:
		items.append(["ENTER", _action_label()])
		items.append(["↑↓", "SELECT"])
	items.append(["Q/E", "SECTION"])
	items.append(["ESC", "RESUME"])
	var total := 0.0
	for it in items:
		total += K.key_hint_width(str(it[0]), str(it[1]), 10) + 22.0
	var x := w - 48.0 - total + 22.0
	for it in items:
		x += K.key_hint(self, Vector2(x, fy), str(it[0]), str(it[1]), K.BONE, K.DIM, 10) + 22.0


func _action_label() -> String:
	if selected_category == "weapon":
		var owned_w: Array = player.get("owned_weapons") if player else ["pistol"]
		if selected_tree_idx == 0 or not owned_w.has(selected_id):
			if not owned_w.has(selected_id):
				return "BUY"
			return "EQUIP"
		return "INSTALL"
	if selected_category == "enhancement":
		return "BIND"
	return "INSTALL"


func _draw_briefing(w: float, h: float) -> void:
	var x := 48.0
	var y := 160.0
	var env := _RunConfig.get_env_spec(_RunConfig.selected_env)
	var loc_line := str(env["location"])
	if _is_multi_chamber():
		var ch_idx := int(_chamber_info.get("active_index", 0))
		var ch_total := maxi(int(_chamber_info.get("total", 4)), 1)
		var ch_name := str(_chamber_info.get("active_name", ""))
		if not ch_name.is_empty():
			loc_line = "CHAMBER %02d / %02d  //  %s" % [ch_idx + 1, ch_total, ch_name]
	K.text(self, K.tracked(), Vector2(x, y - 20.0), loc_line, 10, env.get("accent", K.CHRONO))
	K.text_shadow(self, K.display(), Vector2(x, y + 20.0), str(env["name"]), 38, K.BONE)
	var wave_num := int(match_node.get("wave")) if match_node else 1
	var t := float(match_node.get("run_time")) if match_node else 0.0
	var best: Dictionary = match_node.call("get_best_record") if (match_node and match_node.has_method("get_best_record")) else {"wave": 0, "score": 0}
	var stats := [
		["WAVE", "%02d/%02d" % [wave_num, _RunConfig.MAX_WAVES]],
		["HOSTILES", str(int(match_node.get("alive")) if match_node else 0)],
		["SCORE", K.group_digits(int(match_node.get("score")) if match_node else 0)],
		["KILLS", str(int(match_node.get("kills")) if match_node else 0)],
		["TIME", "%02d:%02d" % [int(t) / 60, int(t) % 60]],
		["BEST WAVE", "%02d/%02d" % [int(best["wave"]), _RunConfig.MAX_WAVES]],
	]
	var sy := y + 74.0
	for i in stats.size():
		var sx := x + float(i % 3) * 170.0
		var row_y := sy + float(i / 3) * 70.0
		K.text(self, K.tracked(), Vector2(sx, row_y), str(stats[i][0]), 9, K.DIM)
		K.text(self, K.mono(), Vector2(sx, row_y + 32.0), str(stats[i][1]), 28, K.BONE)
	var ay := sy + 160.0
	K.section(self, Vector2(x, ay), 500.0, "", "AUGMENTS THIS RUN")
	var augs: Array = match_node.get("run_augments") if match_node else []
	if augs.is_empty():
		K.text(self, K.display(), Vector2(x, ay + 24.0), "None yet. Clear a wave to draft one for free.", 13, K.FAINT)
	else:
		var ly := ay + 24.0
		for i in mini(augs.size(), 6):
			K.diamond(self, Vector2(x + 4.0, ly - 5.0), 3.0, K.BRASS)
			K.text(self, K.display(), Vector2(x + 16.0, ly), str(augs[i]), 14, K.BONE)
			ly += 20.0
		if augs.size() > 6:
			K.text(self, K.tracked(), Vector2(x + 16.0, ly), "+%d MORE" % (augs.size() - 6), 9, K.DIM)

	# Action stack on the right.
	var bx := w - 48.0 - 320.0
	var by := 160.0
	var actions := [
		["action_exit", "RESUME", "ESC", K.SIGNAL],
		["action_tutorial", "OPEN ARMORY", "B", K.BRASS],
		["action_save", "SAVE RUN", "F5", K.BONE],
		["action_main_menu", "SAVE & QUIT TO MENU", "M", K.DIM],
	]
	for i in actions.size():
		var r := Rect2(bx, by + float(i) * 58.0, 320.0, 48.0)
		var id := str(actions[i][0])
		var hov := _hover_zone == "brief_%d" % i
		var col: Color = actions[i][3]
		var primary := i == 0
		K.plate(self, r, K.alpha(col.darkened(0.3) if primary else (K.INK_3 if hov else K.INK_2), 0.92 if primary or hov else 0.8), K.alpha(col if (primary or hov) else K.LINE, 1.0 if (primary or hov) else 2.0), 10.0, 1.3)
		K.text(self, K.tracked(), Vector2(r.position.x + 22.0, r.position.y + 30.0), str(actions[i][1]), 15, K.BONE)
		var kw := K.text_w(K.mono(), str(actions[i][2]), 10) + 10.0
		K.keycap(self, Vector2(r.end.x - 18.0 - maxf(18.0, kw), r.position.y + 31.0), str(actions[i][2]), 10, K.BONE)
		_click_zones.append({"id": "brief_%d" % i, "kind": id, "rect": r})
	var note_y := by + 4.0 * 58.0 + 18.0
	K.paragraph(self, K.display(), Vector2(bx, note_y), "Time is held while this terminal is open. Falling in combat ends the run and erases its save; records are kept.", 12, K.FAINT, 320.0, 16.0, 4)

	# Quick Settings panel below action buttons (applied live & saved persistently).
	var set_y := note_y + 66.0
	K.section(self, Vector2(bx, set_y), 320.0, "", "SETTINGS")
	if _settings_cache.is_empty():
		_settings_cache = _SaveManager.get_settings()
	var s_rows := [
		["mouse_sens", "MOUSE SENS", "%.2fx" % float(_settings_cache.get("mouse_sens", 1.0)), 0.10],
		["master_volume", "VOLUME", "%d%%" % int(round(float(_settings_cache.get("master_volume", 0.85)) * 100.0)), 0.10],
		["base_fov", "FIELD OF VIEW", "%d°" % int(round(float(_settings_cache.get("base_fov", 70.0)))), 5.0],
		["invert_y", "INVERT Y", "ON" if bool(_settings_cache.get("invert_y", false)) else "OFF", 1.0],
	]
	var ry := set_y + 26.0
	for si in s_rows.size():
		var row: Array = s_rows[si]
		var skey := str(row[0])
		var slbl := str(row[1])
		var sval := str(row[2])
		var sstep := float(row[3])
		K.text(self, K.tracked(), Vector2(bx, ry + 16.0), slbl, 10, K.DIM)
		var r_minus := Rect2(bx + 172.0, ry, 30.0, 24.0)
		var r_plus := Rect2(bx + 290.0, ry, 30.0, 24.0)
		var hm := _hover_zone == "set_m_%d" % si
		var hp := _hover_zone == "set_p_%d" % si
		K.plate(self, r_minus, K.alpha(K.INK_3 if hm else K.INK_2, 0.92), K.alpha(K.BONE if hm else K.LINE, 1.0), 4.0, 1.0)
		K.plate(self, r_plus, K.alpha(K.INK_3 if hp else K.INK_2, 0.92), K.alpha(K.BONE if hp else K.LINE, 1.0), 4.0, 1.0)
		K.text(self, K.mono(), Vector2(r_minus.position.x, ry + 17.0), "-", 14, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, r_minus.size.x)
		K.text(self, K.mono(), Vector2(r_plus.position.x, ry + 17.0), "+", 14, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, r_plus.size.x)
		K.text(self, K.mono(), Vector2(bx + 204.0, ry + 16.0), sval, 12, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, 84.0)
		_click_zones.append({"id": "set_m_%d" % si, "kind": "setting_step", "key": skey, "delta": -sstep, "rect": r_minus})
		_click_zones.append({"id": "set_p_%d" % si, "kind": "setting_step", "key": skey, "delta": sstep, "rect": r_plus})
		ry += 34.0


func _step_setting(key: String, delta_v: float) -> void:
	if _settings_cache.is_empty():
		_settings_cache = _SaveManager.get_settings()
	match key:
		"mouse_sens":
			_settings_cache["mouse_sens"] = snappedf(clampf(float(_settings_cache.get("mouse_sens", 1.0)) + delta_v, 0.40, 2.20), 0.05)
		"master_volume":
			_settings_cache["master_volume"] = snappedf(clampf(float(_settings_cache.get("master_volume", 0.85)) + delta_v, 0.0, 1.0), 0.05)
		"base_fov":
			_settings_cache["base_fov"] = clampf(float(_settings_cache.get("base_fov", 70.0)) + delta_v, 60.0, 90.0)
		"invert_y":
			_settings_cache["invert_y"] = not bool(_settings_cache.get("invert_y", false))
	_settings_cache = _SaveManager.save_settings(_settings_cache)
	if player and player.has_method("apply_player_settings"):
		player.call("apply_player_settings", _settings_cache)
	else:
		AudioFx.apply_master_volume(float(_settings_cache.get("master_volume", 0.85)))
	_set_status("SETTINGS SAVED")


func _draw_manual(w: float, h: float) -> void:
	var x := 48.0
	var y := 156.0
	K.section(self, Vector2(x, y), 520.0, "01", "CONTROLS")
	var rows := [
		["WASD", "Move"], ["SHIFT", "Sprint"], ["LMB", "Fire (hold for automatic weapons)"], ["RMB", "Aim down sights"],
		["R", "Reload magazine (Bio-Gels & takedowns resupply reserve)"],
		["SPACE", "Time Leap: stop time, wind up, slow-motion dive"], ["X", "Dead-Eye Focus (hold) — slows the world"],
		["ALT", "Mark a target (up to 3)"], ["CTRL", "Execute every red mark in one volley"], ["E", "Close-quarters takedown"],
		["Q", "Take or leave cover"], ["C", "Crouch"], ["1–2", "Switch between your two guns"], ["TAB / B", "Armory"], ["F5", "Save run"],
	]
	var ry := y + 28.0
	for r in rows:
		var kw := K.keycap(self, Vector2(x, ry), str(r[0]), 10, K.BONE)
		K.text(self, K.display(), Vector2(x + maxf(kw, 70.0) + 14.0, ry), str(r[1]), 13, K.DIM)
		ry += 26.0
	var tx := maxf(w * 0.52, 640.0)
	var tw := w - 48.0 - tx
	K.section(self, Vector2(tx, y), tw, "02", "AGENT BRIEFING")
	var notes := [
		"Every wave you clear lets you draft one free augment. Augments stack for the rest of the run.",
		"Bio-Gel drops from fallen hostiles; headshots, takedowns and executes drop double. Spend it in the Armory on weapons and upgrades.",
		"The Execute gauge fills with kills (four) or a single takedown. Marks turn red when a target is in range with a clear line of sight.",
		"Time Leap freezes enemies and their bullets. Use the frozen beat to line up headshots, then dive.",
		"Grenadiers arrive from wave 3. Watch for the diamond warning marker and leave the blast ring.",
		"A fallen operative ends the run. Only your records survive.",
	]
	var ny := y + 30.0
	for n in notes:
		K.diamond(self, Vector2(tx + 4.0, ny - 5.0), 3.0, K.BRASS)
		ny = K.paragraph(self, K.display(), Vector2(tx + 18.0, ny), str(n), 13, K.DIM, tw - 18.0, 18.0, 4) + 10.0


func _draw_catalog(w: float, h: float) -> void:
	var items := _tab_items()
	var cat := "power"
	if active_tab == 2:
		cat = "weapon"
	elif active_tab == 3:
		cat = "enhancement"
	if selected_category != cat:
		_select_default_for_tab(true)
	var lx := 48.0
	var ly := 136.0
	var lw := 330.0
	var row_h := clampf((h - ly - 90.0) / float(maxi(items.size(), 1)), 50.0, 66.0)
	for i in items.size():
		var item_id := str(items[i])
		var r := Rect2(lx, ly + float(i) * row_h, lw, row_h - 6.0)
		var sel := item_id == selected_id
		var zid := "item_%s" % item_id
		var hov := _hover_zone == zid
		var info := _item_info(cat, item_id)
		if sel:
			K.h_gradient(self, r, K.alpha(K.SIGNAL, 0.16), K.alpha(K.INK, 0.0), 14)
			draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), K.SIGNAL)
		elif hov:
			draw_rect(r, Color(1, 1, 1, 0.03))
		var ib := Rect2(r.position.x + 14.0, r.position.y + (r.size.y - 40.0) * 0.5, 40.0, 40.0)
		K.plate(self, ib, K.alpha(K.INK_3 if sel else K.INK_2, 0.95), K.alpha(K.BONE if sel else K.LINE, 1.0 if sel else 2.0), 6.0)
		_draw_item_icon(ib.get_center(), item_id, cat, K.BONE if (sel or bool(info["owned"])) else K.FAINT, 15.0)
		K.text(self, K.display(), Vector2(ib.end.x + 14.0, r.position.y + r.size.y * 0.5 + 1.0), str(info["name"]), 15, K.BONE if sel else K.DIM)
		K.text(self, K.tracked(), Vector2(ib.end.x + 14.0, r.position.y + r.size.y * 0.5 + 16.0), str(info["status"]), 8, info["status_col"])
		_click_zones.append({"id": zid, "kind": "item", "cat": cat, "item_id": item_id, "rect": r})
	_draw_detail(cat, lx + lw + 40.0, 136.0, w - 48.0 - (lx + lw + 40.0), h)


func _item_info(cat: String, item_id: String) -> Dictionary:
	var out := {"name": item_id, "owned": false, "status": "", "status_col": K.DIM}
	if cat == "weapon":
		var spec: Dictionary = WeaponCatalog.WEAPONS[item_id]
		var owned: Array = player.get("owned_weapons") if player else ["pistol"]
		out["name"] = str(spec.get("short_name", item_id))
		out["owned"] = owned.has(item_id)
		if player and str(player.get("equipped_weapon")) == item_id:
			out["status"] = "EQUIPPED  ·  SLOT %d" % int(spec.get("slot", 1))
			out["status_col"] = K.SIGNAL
		elif owned.has(item_id):
			out["status"] = "OWNED  ·  SLOT %d" % int(spec.get("slot", 1))
			out["status_col"] = K.OK
		else:
			out["status"] = "%d GEL" % int(spec.get("cost", 0))
			out["status_col"] = K.GEL
	elif cat == "power":
		var p: Dictionary = WeaponCatalog.POWERS[item_id]
		var tree: Array = p.get("tree", [])
		var have := 0
		for n in tree:
			if player and bool(player.call("has_upgrade", str(n["id"]))):
				have += 1
		out["name"] = str(p.get("name", item_id))
		out["owned"] = true
		out["status"] = "UPGRADES  %d / %d" % [have, tree.size()]
		out["status_col"] = K.OK if have == tree.size() else K.DIM
	else:
		var e: Dictionary = WeaponCatalog.ENHANCEMENTS[item_id]
		var bound := player != null and bool(player.call("has_upgrade", item_id))
		out["name"] = str(e.get("name", item_id))
		out["owned"] = bound
		out["status"] = "BOUND" if bound else "%d GEL" % int(e.get("cost", 0))
		out["status_col"] = K.OK if bound else K.GEL
	return out


func _draw_detail(cat: String, x: float, y: float, dw: float, h: float) -> void:
	var title := ""
	var subtitle := ""
	var tips: Array = []
	var nodes: Array[Dictionary] = []
	var gels := int(player.get("gels")) if player else 0
	if cat == "weapon":
		var spec: Dictionary = WeaponCatalog.WEAPONS.get(selected_id, WeaponCatalog.WEAPONS["pistol"])
		var owned: Array = player.get("owned_weapons") if player else ["pistol"]
		var is_owned := owned.has(selected_id)
		var is_eq := player != null and str(player.get("equipped_weapon")) == selected_id
		title = str(spec.get("name", ""))
		subtitle = str(spec.get("subtitle", ""))
		tips = spec.get("tips", [])
		nodes.append({"idx": 0, "name": "EQUIPPED" if is_eq else ("EQUIP" if is_owned else "PURCHASE"), "desc": "Slot %d. %s" % [int(spec.get("slot", 1)), "Currently in hand." if is_eq else ("Owned — switch to it." if is_owned else ("Unlocks the weapon and equips it." if owned.size() < 2 else "Two gun slots: replaces the gun in your hands."))], "cost": int(spec.get("cost", 0)), "owned": is_owned, "locked": false})
		for i in (spec.get("upgrades", []) as Array).size():
			var up: Dictionary = spec["upgrades"][i]
			nodes.append({"idx": i + 1, "name": str(up["name"]), "desc": str(up["desc"]), "cost": int(up["cost"]), "owned": player != null and bool(player.call("has_upgrade", str(up["id"]))), "locked": not is_owned})
	elif cat == "power":
		var p: Dictionary = WeaponCatalog.POWERS.get(selected_id, WeaponCatalog.POWERS["chrono_leap"])
		title = str(p.get("name", ""))
		subtitle = str(p.get("subtitle", ""))
		tips = p.get("tips", [])
		var tree: Array = p.get("tree", [])
		for i in tree.size():
			nodes.append({"idx": i + 1, "name": str(tree[i]["name"]), "desc": str(tree[i]["desc"]), "cost": int(tree[i]["cost"]), "owned": player != null and bool(player.call("has_upgrade", str(tree[i]["id"]))), "locked": false})
	else:
		var e: Dictionary = WeaponCatalog.ENHANCEMENTS.get(selected_id, WeaponCatalog.ENHANCEMENTS["enh_armor"])
		title = str(e.get("name", ""))
		subtitle = str(e.get("subtitle", ""))
		tips = ["Suit augments are passive and stay bound for the rest of the run. They can also turn up for free in the between-wave draft."]
		nodes.append({"idx": 0, "name": "BIND AUGMENT", "desc": str(e.get("desc", "")), "cost": int(e.get("cost", 2)), "owned": player != null and bool(player.call("has_upgrade", selected_id)), "locked": false})

	# Title block with a large icon plate.
	var ib := Rect2(x, y, 96.0, 96.0)
	K.plate(self, ib, K.alpha(K.INK_2, 0.95), K.alpha(K.BONE, 0.5), 12.0)
	K.brackets(self, ib.grow(6.0), K.alpha(K.BRASS, 0.8), 8.0, 1.2)
	_draw_item_icon(ib.get_center(), selected_id, cat, K.BONE, 34.0)
	K.text(self, K.tracked(), Vector2(ib.end.x + 24.0, y + 22.0), {"weapon": "WEAPON", "power": "POWER", "enhancement": "SUIT AUGMENT"}[cat], 9, K.BRASS)
	K.text_shadow(self, K.display(), Vector2(ib.end.x + 24.0, y + 58.0), title, 32, K.BONE)
	K.paragraph(self, K.display(), Vector2(ib.end.x + 24.0, y + 82.0), subtitle, 13, K.DIM, dw - 120.0, 16.0, 2)

	var cy := y + 130.0
	if cat == "weapon":
		var spec2: Dictionary = WeaponCatalog.WEAPONS.get(selected_id, WeaponCatalog.WEAPONS["pistol"])
		var dmg := float(spec2.get("damage", 35.0)) * float(spec2.get("pellets", 1))
		var rate := 1.0 / maxf(float(spec2.get("cooldown", 0.2)), 0.01)
		var mag_sz := int(spec2.get("mag_size", 15))
		var res_mx := int(spec2.get("reserve_max", -1))
		var rel_t := float(spec2.get("reload_time", 1.5))
		var mag_lbl := "%d / %s" % [mag_sz, "∞" if res_mx < 0 else str(res_mx)]
		var meters := [
			["DAMAGE", clampf(dmg / 180.0, 0.05, 1.0), "%d%s" % [int(spec2.get("damage", 35)), (" ×%d" % int(spec2.get("pellets", 1))) if int(spec2.get("pellets", 1)) > 1 else ""]],
			["FIRE RATE", clampf(rate / 12.0, 0.05, 1.0), "%.1f/s%s" % [rate, " AUTO" if bool(spec2.get("auto", false)) else ""]],
			["MAGAZINE", clampf(float(mag_sz) / 30.0, 0.12, 1.0), mag_lbl],
			["RELOAD", clampf(1.0 - (rel_t - 1.0) / 1.5, 0.15, 1.0), "%.2fs" % rel_t],
		]
		var mw := (dw - 48.0) / 4.0
		for i in meters.size():
			var mx := x + float(i) * (mw + 16.0)
			K.text(self, K.tracked(), Vector2(mx, cy), str(meters[i][0]), 9, K.DIM)
			K.text(self, K.mono(), Vector2(mx, cy), str(meters[i][2]), 10, K.BONE, HORIZONTAL_ALIGNMENT_RIGHT, mw)
			draw_rect(Rect2(mx, cy + 8.0, mw, 4.0), Color(1, 1, 1, 0.08))
			draw_rect(Rect2(mx, cy + 8.0, mw * float(meters[i][1]), 4.0), K.BONE)
			for t in 11:
				draw_line(Vector2(mx + mw * float(t) / 10.0, cy + 14.0), Vector2(mx + mw * float(t) / 10.0, cy + 17.0), K.alpha(K.BONE, 0.25), 1.0)
		cy += 44.0

	K.section(self, Vector2(x, cy), dw, "", "UPGRADE PATH" if cat != "enhancement" else "BINDING")
	var n := nodes.size()
	var gap := 26.0
	var nw := minf(250.0, (dw - gap * float(n - 1)) / float(maxi(n, 1)))
	var nh := 132.0
	var ny := cy + 16.0
	for i in n:
		var nd: Dictionary = nodes[i]
		var r := Rect2(x + float(i) * (nw + gap), ny, nw, nh)
		var t_idx := int(nd["idx"])
		var sel := selected_tree_idx == t_idx or (cat == "power" and selected_tree_idx == 0 and i == _first_unowned(nodes))
		var zid := "tree_sub_%d" % i
		var hov := _hover_zone == zid
		var owned := bool(nd["owned"])
		var locked := bool(nd["locked"])
		var cost := int(nd["cost"])
		var afford := gels >= cost
		var border := K.BONE if sel else (K.OK if owned else K.LINE)
		K.plate(self, r, K.alpha(K.INK_3 if (sel or hov) else K.INK_2, 0.95), K.alpha(border, 1.0 if (sel or owned) else 2.0), 10.0, 1.6 if sel else 1.0)
		if sel:
			K.brackets(self, r.grow(5.0), K.SIGNAL, 9.0, 1.6)
		if i > 0:
			var lx0 := r.position.x - gap + 4.0
			draw_line(Vector2(lx0, r.position.y + nh * 0.5), Vector2(r.position.x - 4.0, r.position.y + nh * 0.5), K.alpha(K.BONE, 0.4), 1.2)
			K.diamond(self, Vector2(r.position.x - gap * 0.5, r.position.y + nh * 0.5), 3.0, K.alpha(K.BONE, 0.5))
		K.text(self, K.mono(), Vector2(r.position.x + 14.0, r.position.y + 22.0), "%02d" % (i + 1), 10, K.BRASS)
		var ty2 := K.paragraph(self, K.display(), Vector2(r.position.x + 14.0, r.position.y + 44.0), str(nd["name"]), 15, K.BONE if not locked else K.FAINT, nw - 28.0, 17.0, 2)
		K.paragraph(self, K.display(), Vector2(r.position.x + 14.0, ty2 + 2.0), str(nd["desc"]), 11, K.DIM if not locked else K.FAINT, nw - 28.0, 14.0, 3)
		var st := ""
		var st_col := K.DIM
		if owned and cat == "weapon" and t_idx == 0:
			var eq := player != null and str(player.get("equipped_weapon")) == selected_id
			st = "IN HAND" if eq else "OWNED"
			st_col = K.SIGNAL if eq else K.OK
		elif owned:
			st = "INSTALLED"
			st_col = K.OK
		elif locked:
			st = "BUY WEAPON FIRST"
			st_col = K.FAINT
		else:
			st = "%d GEL" % cost if cost > 0 else "FREE"
			st_col = K.GEL if afford else K.SIGNAL
		K.text(self, K.tracked(), Vector2(r.position.x + 14.0, r.end.y - 12.0), st, 9, st_col)
		_click_zones.append({"id": zid, "kind": "tree_node", "tree_idx": t_idx, "rect": r})

	var ty := ny + nh + 40.0
	K.section(self, Vector2(x, ty), dw, "", "FIELD NOTES")
	var py := ty + 24.0
	for tip in tips:
		if py > h - 90.0:
			break
		py = K.paragraph(self, K.display(), Vector2(x, py), str(tip), 12, K.DIM, dw, 16.0, 3) + 8.0


func _first_unowned(nodes: Array[Dictionary]) -> int:
	for i in nodes.size():
		if not bool(nodes[i]["owned"]):
			return i
	return -1


func _draw_item_icon(c: Vector2, item_id: String, cat: String, col: Color, r: float) -> void:
	if cat == "weapon":
		match item_id:
			"pistol":
				draw_rect(Rect2(c.x - r * 0.55, c.y - r * 0.22, r * 1.05, r * 0.28), col)
				draw_rect(Rect2(c.x - r * 0.45, c.y + r * 0.04, r * 0.30, r * 0.48), col)
			"smg":
				draw_rect(Rect2(c.x - r * 0.70, c.y - r * 0.20, r * 1.40, r * 0.28), col)
				draw_rect(Rect2(c.x - r * 0.40, c.y + r * 0.06, r * 0.24, r * 0.45), col)
				draw_rect(Rect2(c.x + r * 0.05, c.y + r * 0.06, r * 0.16, r * 0.55), col)
			"shotgun":
				draw_rect(Rect2(c.x - r * 0.82, c.y - r * 0.16, r * 1.64, r * 0.22), col)
				draw_rect(Rect2(c.x - r * 0.20, c.y + r * 0.06, r * 0.65, r * 0.16), col)
			"magnum":
				draw_rect(Rect2(c.x - r * 0.65, c.y - r * 0.24, r * 1.35, r * 0.26), col)
				draw_circle(c + Vector2(-r * 0.1, -r * 0.05), r * 0.22, col)
				draw_rect(Rect2(c.x - r * 0.52, c.y + r * 0.02, r * 0.28, r * 0.48), col)
			"rifle":
				draw_rect(Rect2(c.x - r * 0.88, c.y - r * 0.12, r * 1.76, r * 0.20), col)
				draw_rect(Rect2(c.x - r * 0.30, c.y - r * 0.32, r * 0.60, r * 0.14), col)
				draw_rect(Rect2(c.x - r * 0.10, c.y + r * 0.08, r * 0.22, r * 0.42), col)
			"coilgun":
				draw_rect(Rect2(c.x - r * 0.80, c.y - r * 0.18, r * 1.60, r * 0.30), col)
				draw_arc(c, r * 0.42, 0.0, TAU, 24, col, 2.0, true)
	elif cat == "power":
		match item_id:
			"chrono_leap":
				# Dynamic Far-Reach / Chrono-Leap sweeping arrows
				draw_line(c + Vector2(-r * 0.75, r * 0.15), c + Vector2(r * 0.75, 0), col, 2.8)
				draw_line(c + Vector2(r * 0.32, -r * 0.35), c + Vector2(r * 0.78, 0), col, 2.8)
				draw_line(c + Vector2(r * 0.32, r * 0.35), c + Vector2(r * 0.78, 0), col, 2.8)
				draw_arc(c + Vector2(-r * 0.15, 0), r * 0.48, -PI * 0.6, PI * 0.6, 20, col, 2.0, true)
			"mark_execute":
				# Three linked diamond targets + reticule
				draw_arc(c, r * 0.62, 0.0, TAU, 24, col, 1.8, true)
				for idx in 3:
					var ang := float(idx) * TAU / 3.0 - PI * 0.5
					var p := c + Vector2(cos(ang), sin(ang)) * (r * 0.35)
					draw_circle(p, r * 0.12, col)
			"bullet_time":
				# Dilated temporal eye / clockwork spiral
				draw_arc(c, r * 0.64, 0.0, TAU, 28, col, 1.8, true)
				draw_arc(c, r * 0.36, -PI * 0.8, PI * 0.5, 20, col, 1.8, true)
				draw_line(c, c + Vector2(0, -r * 0.48), col, 2.2)
				draw_line(c, c + Vector2(r * 0.36, r * 0.15), col, 2.2)
			"takedown":
				# Crossed combat blades
				draw_line(c + Vector2(-r * 0.55, -r * 0.55), c + Vector2(r * 0.55, r * 0.55), col, 2.6)
				draw_line(c + Vector2(-r * 0.55, r * 0.55), c + Vector2(r * 0.55, -r * 0.55), col, 2.6)
				draw_arc(c, r * 0.28, 0.0, TAU, 16, col, 1.8, true)
			"void_dash":
				# Sprinting silhouette with speed streaks
				draw_circle(c + Vector2(r * 0.22, -r * 0.35), r * 0.16, col)
				draw_line(c + Vector2(r * 0.15, -r * 0.15), c + Vector2(-r * 0.25, r * 0.35), col, 2.6)
				draw_line(c + Vector2(-r * 0.65, -r * 0.15), c + Vector2(-r * 0.10, -r * 0.15), col, 2.0)
				draw_line(c + Vector2(-r * 0.75, r * 0.15), c + Vector2(-r * 0.20, r * 0.15), col, 2.0)
			"blood_focus":
				# Radiant adrenaline crest
				var pts := PackedVector2Array([
					c + Vector2(0, -r * 0.65),
					c + Vector2(r * 0.52, 0),
					c + Vector2(0, r * 0.65),
					c + Vector2(-r * 0.52, 0)
				])
				draw_polyline(pts, col, 2.2, true)
				draw_line(pts[3], pts[0], col, 2.2)
				draw_circle(c, r * 0.20, col)
	else:
		match item_id:
			"enh_armor":
				# Ballistic shield crest
				var sh := PackedVector2Array([
					c + Vector2(-r * 0.45, -r * 0.48),
					c + Vector2(r * 0.45, -r * 0.48),
					c + Vector2(r * 0.45, r * 0.08),
					c + Vector2(0, r * 0.62),
					c + Vector2(-r * 0.45, r * 0.08),
					c + Vector2(-r * 0.45, -r * 0.48)
				])
				draw_polyline(sh, col, 2.2, true)
			"enh_gel_Magnet":
				# Bio-Gel containment orb + inward waves
				draw_circle(c, r * 0.24, col)
				draw_arc(c, r * 0.55, -PI * 0.35, PI * 0.35, 16, col, 2.0, true)
				draw_arc(c, r * 0.55, PI * 0.65, PI * 1.35, 16, col, 2.0, true)
			"enh_headhunter":
				# Cranial target reticle
				draw_arc(c, r * 0.48, 0.0, TAU, 24, col, 1.8, true)
				draw_line(c + Vector2(-r * 0.68, 0), c + Vector2(r * 0.68, 0), col, 1.8)
				draw_line(c + Vector2(0, -r * 0.68), c + Vector2(0, r * 0.68), col, 1.8)
			"enh_quickdraw":
				# Lightning reflex bolt
				var bolt := PackedVector2Array([
					c + Vector2(r * 0.15, -r * 0.62),
					c + Vector2(-r * 0.32, r * 0.04),
					c + Vector2(r * 0.08, r * 0.04),
					c + Vector2(-r * 0.18, r * 0.62)
				])
				draw_polyline(bolt, col, 2.6, true)
			"enh_vampiric":
				# Fanged jaws / vitality siphon
				draw_line(c + Vector2(-r * 0.5, -r * 0.25), c + Vector2(r * 0.5, -r * 0.25), col, 2.2)
				draw_line(c + Vector2(-r * 0.35, -r * 0.25), c + Vector2(-r * 0.20, r * 0.22), col, 2.2)
				draw_line(c + Vector2(r * 0.35, -r * 0.25), c + Vector2(r * 0.20, r * 0.22), col, 2.2)
				draw_arc(c + Vector2(0, r * 0.28), r * 0.22, 0.0, PI, 16, col, 2.0, true)
			_:
				# Chrono capacitor twin rings
				draw_arc(c + Vector2(-r * 0.18, 0), r * 0.38, 0.0, TAU, 20, col, 1.8, true)
				draw_arc(c + Vector2(r * 0.18, 0), r * 0.38, 0.0, TAU, 20, col, 1.8, true)


# ------------------------------------------------------------------------------
# Pause menu (ESC)
# ------------------------------------------------------------------------------
func set_pause_open(open: bool) -> void:
	if open and (_awaiting_augment() or _is_cutscene_active()):
		return
	_pause_view = "main"
	_pause_index = 0
	_pause_note = ""
	_pause_confirm = ""
	set_menu_open(open)
	_pause_open = open
	_set_world_paused(open)
	# The cursor reappears at screen centre over the list; don't let that pick an item.
	_pause_mouse_anchor = get_viewport().get_mouse_position() if open else Vector2(-9999.0, -9999.0)
	queue_redraw()


## A real pause: the whole scene tree stops (enemies, bullets, physics, sound);
## only this HUD keeps processing so the menu stays live.
func _set_world_paused(on: bool) -> void:
	if not is_inside_tree():
		return
	if on:
		process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true
	elif get_tree().paused:
		get_tree().paused = false
		process_mode = Node.PROCESS_MODE_INHERIT


var _ui_voice: AudioStreamPlayer


func _pause_click(pitch: float = 1.05) -> void:
	if player == null:
		return
	var streams: Variant = player.get("_streams")
	if not (streams is Dictionary) or not (streams as Dictionary).has("tag"):
		return
	if _ui_voice == null:
		_ui_voice = AudioStreamPlayer.new()
		_ui_voice.bus = "Master"
		add_child(_ui_voice)
	_ui_voice.stream = (streams as Dictionary)["tag"]
	_ui_voice.pitch_scale = pitch
	_ui_voice.volume_db = -10.0
	_ui_voice.play()


func _pause_items() -> Array:
	var can_save := not _is_tutorial()
	return [
		{"id": "resume", "label": "RESUME", "enabled": true},
		{"id": "save", "label": "SAVE GAME", "enabled": can_save},
		{"id": "controls", "label": "CONTROLS & SETTINGS", "enabled": true},
		{"id": "armory", "label": "ARMORY & POWERS", "enabled": true},
		{"id": "menu", "label": "QUIT TO MAIN MENU", "enabled": true},
		{"id": "quit", "label": "QUIT GAME", "enabled": true},
	]


func _input_pause(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		_mark_input_handled()
		if k == KEY_ESCAPE or k == KEY_BACKSPACE:
			if _pause_view != "main":
				_pause_view = "main"
			elif k == KEY_ESCAPE:
				set_pause_open(false)
			queue_redraw()
			return
		if _pause_view != "main":
			return
		var items := _pause_items()
		if k == KEY_UP or k == KEY_W:
			_pause_move(-1, items)
			_pause_click(1.3)
		elif k == KEY_DOWN or k == KEY_S:
			_pause_move(1, items)
			_pause_click(1.3)
		elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
			_activate_pause_item()
		elif k == KEY_TAB or k == KEY_B:
			_pause_open = false
			set_menu_open(true, 2)
		queue_redraw()
		return
	_input_pointer(event)
	# The selection follows the mouse only when it actually moves over an item.
	if event is InputEventMouseMotion and _pause_mouse_anchor.x > -9000.0:
		if (event as InputEventMouseMotion).position.distance_to(_pause_mouse_anchor) < 6.0:
			return
		_pause_mouse_anchor = Vector2(-9999.0, -9999.0)
	if event is InputEventMouseMotion and _hover_zone.begins_with("pause_") and _hover_zone != "pause_back":
		var hi := int(_hover_zone.trim_prefix("pause_"))
		var items := _pause_items()
		if hi >= 0 and hi < items.size() and bool((items[hi] as Dictionary).get("enabled", true)) and hi != _pause_index:
			_pause_index = hi
			_pause_confirm = ""
			queue_redraw()


func _pause_move(step: int, items: Array) -> void:
	_pause_confirm = ""
	for i in items.size():
		_pause_index = posmod(_pause_index + step, items.size())
		if bool((items[_pause_index] as Dictionary).get("enabled", true)):
			break


func _activate_pause_item() -> void:
	var items := _pause_items()
	if _pause_index < 0 or _pause_index >= items.size():
		return
	var it: Dictionary = items[_pause_index]
	if not bool(it.get("enabled", true)):
		return
	var id := str(it["id"])
	if id != _pause_confirm:
		_pause_confirm = ""
	match id:
		"resume":
			set_pause_open(false)
		"save":
			var ok := match_node != null and match_node.has_method("quick_save") and bool(match_node.call("quick_save"))
			_pause_note = "GAME SAVED" if ok else "CAN'T SAVE RIGHT NOW"
			_pause_note_t = 2.4
			if ok:
				show_save_notification("GAME SAVED")
		"controls":
			_pause_view = "controls"
		"armory":
			_pause_open = false
			set_menu_open(true, 2)
		"menu":
			_to_main_menu()
		"quit":
			if _pause_confirm != "quit":
				_pause_confirm = "quit"
			elif match_node and match_node.has_method("quit_game"):
				match_node.call("quit_game")
			else:
				get_tree().quit()
	_pause_click()
	queue_redraw()


func _pause_step_setting(key: String, delta_v: float) -> void:
	var st := _SaveManager.get_settings()
	match key:
		"mouse_sens":
			st["mouse_sens"] = snappedf(clampf(float(st.get("mouse_sens", 1.0)) + delta_v, 0.40, 2.20), 0.05)
		"master_volume":
			st["master_volume"] = snappedf(clampf(float(st.get("master_volume", 0.85)) + delta_v, 0.0, 1.0), 0.05)
		"base_fov":
			st["base_fov"] = clampf(float(st.get("base_fov", 70.0)) + delta_v, 60.0, 90.0)
		"invert_y":
			st["invert_y"] = not bool(st.get("invert_y", false))
	st = _SaveManager.save_settings(st)
	if player and player.has_method("apply_player_settings"):
		player.call("apply_player_settings", st)
	_pause_click(1.15)
	queue_redraw()


func _pause_subtitle() -> String:
	if _is_story():
		var st: Dictionary = match_node.call("get_story_status") if match_node and match_node.has_method("get_story_status") else {}
		return str(st.get("title", "STORY MODE"))
	if _is_tutorial():
		return "TRAINING BAY"
	var env_spec := _RunConfig.get_env_spec(str(match_node.get("current_env")) if match_node else "dockyard")
	return "WAVE %02d  ·  %s" % [int(match_node.get("wave")) if match_node else 1, str(env_spec.get("name", ""))]


func _draw_pause() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), K.alpha(Color(0.004, 0.010, 0.026), 0.78))
	if _pause_view == "controls":
		_draw_pause_controls(w, h)
		return
	var cx := w * 0.5
	var items := _pause_items()
	var row_h := 40.0
	var list_w := 340.0
	var top := h * 0.5 - (float(items.size()) * row_h) * 0.5 + 24.0
	var title := "PAUSED"
	K.text_shadow(self, K.display(), Vector2(cx - K.text_w(K.display(), title, 34) * 0.5, top - 64.0), title, 34, K.BONE)
	var sub := _pause_subtitle()
	K.text(self, K.tracked(), Vector2(cx - K.text_w(K.tracked(), sub, 10) * 0.5, top - 38.0), sub, 10, K.alpha(K.CHRONO, 0.85))
	for i in items.size():
		var it: Dictionary = items[i]
		var r := Rect2(cx - list_w * 0.5, top + float(i) * row_h, list_w, row_h - 6.0)
		var zid := "pause_%d" % i
		var sel := _pause_index == i
		var en := bool(it.get("enabled", true))
		var label := str(it["label"])
		if str(it["id"]) == "quit" and _pause_confirm == "quit":
			label = "QUIT GAME  ·  PRESS AGAIN"
		var col := K.BONE if en else K.FAINT
		if sel and en:
			K.plate(self, r, K.alpha(K.INK_3, 0.92), K.alpha(K.SIGNAL if str(it["id"]) == "quit" and _pause_confirm == "quit" else K.CHRONO, 0.75), 6.0, 1.0)
			draw_rect(Rect2(r.position.x, r.position.y + 6.0, 3.0, r.size.y - 12.0), K.CHRONO)
		else:
			K.plate(self, r, K.alpha(K.INK_2, 0.70), K.alpha(K.LINE, 0.6), 6.0, 1.0)
		K.text(self, K.tracked(), Vector2(r.position.x, r.position.y + 22.0), label, 12, col if not sel else K.BONE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_click_zones.append({"id": zid, "kind": "pause_item", "index": i, "rect": r})
	var by := top + float(items.size()) * row_h + 22.0
	if _pause_note_t > 0.0 and not _pause_note.is_empty():
		K.text(self, K.tracked(), Vector2(cx - 200.0, by), _pause_note, 10, K.alpha(K.OK if _pause_note == "GAME SAVED" else K.SIGNAL, clampf(_pause_note_t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	K.key_row(self, cx, h - 34.0, [["↑↓", "SELECT"], ["ENTER", "CONFIRM"], ["ESC", "RESUME"]], K.BONE, K.DIM, 10)


func _draw_pause_controls(w: float, h: float) -> void:
	var title := "CONTROLS & SETTINGS"
	var col_gap := 60.0
	var left_w := 420.0
	var right_w := 380.0
	var x0 := w * 0.5 - (left_w + col_gap + right_w) * 0.5
	var y0 := maxf(70.0, h * 0.5 - 220.0)
	K.text_shadow(self, K.display(), Vector2(x0, y0), title, 26, K.BONE)
	var y := y0 + 40.0
	for r in K.CONTROL_ROWS:
		var kw := K.keycap(self, Vector2(x0, y), str(r[0]), 9, K.BONE)
		K.text(self, K.tracked(), Vector2(x0 + maxf(kw, 92.0) + 14.0, y), str(r[1]), 10, K.DIM)
		y += 21.0
	var rx := x0 + left_w + col_gap
	K.section(self, Vector2(rx, y0 + 26.0), right_w, "", "SETTINGS")
	var st := _SaveManager.get_settings()
	var rows := [
		["mouse_sens", "MOUSE SENSITIVITY", "%.2fx" % float(st.get("mouse_sens", 1.0)), 0.10],
		["master_volume", "MASTER VOLUME", "%d%%" % int(round(float(st.get("master_volume", 0.85)) * 100.0)), 0.10],
		["base_fov", "FIELD OF VIEW", "%d°" % int(round(float(st.get("base_fov", 70.0)))), 5.0],
		["invert_y", "INVERT Y-AXIS", "ON" if bool(st.get("invert_y", false)) else "OFF", 1.0],
	]
	var sy := y0 + 48.0
	for i in rows.size():
		var row: Array = rows[i]
		K.text(self, K.tracked(), Vector2(rx, sy + 16.0), str(row[1]), 10, K.DIM)
		var rm := Rect2(rx + 218.0, sy, 32.0, 24.0)
		var rp := Rect2(rx + 344.0, sy, 32.0, 24.0)
		var hm := _hover_zone == "pset_m_%d" % i
		var hp := _hover_zone == "pset_p_%d" % i
		K.plate(self, rm, K.alpha(K.INK_3 if hm else K.INK_2, 0.92), K.alpha(K.BONE if hm else K.LINE, 1.0), 4.0, 1.0)
		K.plate(self, rp, K.alpha(K.INK_3 if hp else K.INK_2, 0.92), K.alpha(K.BONE if hp else K.LINE, 1.0), 4.0, 1.0)
		K.text(self, K.mono(), Vector2(rm.position.x, sy + 17.0), "-", 14, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, rm.size.x)
		K.text(self, K.mono(), Vector2(rp.position.x, sy + 17.0), "+", 14, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, rp.size.x)
		K.text(self, K.mono(), Vector2(rx + 252.0, sy + 16.0), str(row[2]), 12, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, 90.0)
		_click_zones.append({"id": "pset_m_%d" % i, "kind": "pause_setting", "key": str(row[0]), "delta": -float(row[3]), "rect": rm})
		_click_zones.append({"id": "pset_p_%d" % i, "kind": "pause_setting", "key": str(row[0]), "delta": float(row[3]), "rect": rp})
		sy += 32.0
	var back := Rect2(rx, sy + 24.0, 120.0, 30.0)
	var hb := _hover_zone == "pause_back"
	K.plate(self, back, K.alpha(K.INK_3 if hb else K.INK_2, 0.92), K.alpha(K.CHRONO if hb else K.LINE, 1.0), 5.0, 1.0)
	K.text(self, K.tracked(), Vector2(back.position.x, back.position.y + 19.0), "BACK", 11, K.BONE, HORIZONTAL_ALIGNMENT_CENTER, back.size.x)
	_click_zones.append({"id": "pause_back", "kind": "pause_back", "rect": back})
	K.key_row(self, w * 0.5, h - 34.0, [["ESC", "BACK"]], K.BONE, K.DIM, 10)
