extends Control

## In-mission interface: combat HUD, story objective, pickup prompts, the death screen
## and the Esc pause menu. Everything is drawn with UIKit.

const _MainMenu := preload("res://scripts/main_menu.gd")
const _StoryCutscene := preload("res://scripts/story_cutscene.gd")
const _LoadoutScreen := preload("res://scripts/loadout_screen.gd")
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
var _clock := 0.0
var _hit_t := 0.0
var _hit_max_t := 0.24
var _hit_kind := "body"
var _dmg_arcs: Array[Dictionary] = []

# Pause menu (ESC): holds time while it's open.
var menu_open := false
var _pause_open := false
var _pause_view := "main" # "main" or "controls"
var _pause_index := 0
var _pause_note := ""
var _pause_note_t := 0.0
var _pause_confirm := ""
var _pause_mouse_anchor := Vector2(-9999.0, -9999.0)
## Short enough for the slot chips.
const CHIP_NAMES := {"pistol": "92FS", "smg": "VX-9", "shotgun": "M590", "magnum": ".50 MAG", "rifle": "SR-25", "coilgun": "COIL"}
# The objective stays off the screen until TAB calls it up; then it fades away by itself.
const OBJECTIVE_TIME := 5.0
const OBJECTIVE_FADE := 0.9
var _obj_t := 0.0
var _obj_in := 0.0
var _click_zones: Array[Dictionary] = []
var _hover_zone := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu = _MainMenu.new()
	add_child(_main_menu)
	_cutscene = _LoadoutScreen.new()
	add_child(_cutscene)
	_cutscene.connect("cutscene_finished", _on_cutscene_finished)
	_cutscene.connect("menu_requested", _to_main_menu)
	_bind_player()


func _bind_player() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player:
		if not player.is_connected("string_finished", _on_string):
			player.connect("string_finished", _on_string)
		if player.has_signal("execute_denied") and not player.is_connected("execute_denied", _on_execute_denied):
			player.connect("execute_denied", _on_execute_denied)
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


func _on_ammo_empty(weapon_id: String) -> void:
	var spec: Dictionary = WeaponCatalog.spec(weapon_id)
	_callout("%s EMPTY  —  SWITCH GUN [1-2] OR GRAB AMMO DROPS" % str(spec.get("short_name", weapon_id)).to_upper(), 1.8, K.SIGNAL)


func show_story_callout(msg: String, duration: float = 3.2) -> void:
	_callout(msg, duration, K.CHRONO)


func _on_story_weapon_picked(weapon_id: String) -> void:
	var spec: Dictionary = WeaponCatalog.spec(weapon_id)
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


func _on_weapon_locked(weapon_id: String) -> void:
	if weapon_id.is_empty():
		_callout("EMPTY SLOT  —  PICK UP A GUN TO FILL IT", 1.4, K.SIGNAL)
		return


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


func _is_story() -> bool:
	return match_node != null and match_node.has_method("is_story") and bool(match_node.call("is_story"))


func _is_story_complete() -> bool:
	return _is_story() and match_node != null and bool(match_node.get("story_complete"))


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


## The loadout screen, with the mission briefing playing in it (briefing = false: guns only).
func start_story_cutscene(level_id: String = "story_penthouse", briefing: bool = true) -> void:
	if _cutscene == null:
		return
	menu_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_t = 0.0
	_cutscene_level = level_id
	var lines: Array = _StoryCutscene.MISSION1_DIALOGUE
	match level_id:
		"story_citadel":
			lines = _StoryCutscene.MISSION2_DIALOGUE
		"story_rooftops":
			lines = _StoryCutscene.MISSION3_DIALOGUE
		"story_tomb":
			lines = _StoryCutscene.MISSION4_DIALOGUE
	_cutscene.call("open", lines, level_id, briefing)
	queue_redraw()


func stop_story_cutscene() -> void:
	if _cutscene != null and _cutscene.has_method("is_active") and bool(_cutscene.call("is_active")):
		_cutscene.call("finish", true)
	queue_redraw()


func _on_cutscene_finished(_skipped: bool) -> void:
	if match_node and match_node.has_method("end_story_cutscene"):
		match_node.call("end_story_cutscene", _skipped)
	if bool(_cutscene.get("deployed")) and match_node and match_node.has_method("deploy_loadout"):
		match_node.call("deploy_loadout")
	if _cutscene_level == "story_citadel":
		_callout("MISSION 02 LIVE  —  STAY UNSEEN  ·  [TAB] OBJECTIVE", 2.8, K.BRASS)
	elif _cutscene_level == "story_rooftops":
		_callout("MISSION 03 LIVE  —  MIND THE GAPS  ·  [TAB] OBJECTIVE", 2.8, K.BRASS)
	elif _cutscene_level == "story_tomb":
		_callout("MISSION 04 LIVE  —  FIND THE WAY DOWN  ·  [TAB] OBJECTIVE", 2.8, K.BRASS)
	else:
		_callout("MISSION 01 LIVE  —  REACH THE FREIGHT LIFT  ·  [TAB] OBJECTIVE", 2.8, K.BRASS)
	queue_redraw()


func set_menu_open(open: bool) -> void:
	if open and _is_cutscene_active():
		return
	menu_open = open
	if not open:
		_pause_open = false
		_set_world_paused(false)
	_hover_zone = ""
	if player:
		player.set("menu_open", menu_open)
	if menu_open:
		mouse_filter = Control.MOUSE_FILTER_STOP
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if player and not bool(player.get("dead")):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			Engine.time_scale = 1.0
	queue_redraw()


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
	if _pause_open:
		_input_pause(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_F5:
			if match_node and match_node.has_method("quick_save"):
				var saved_ok: bool = bool(match_node.call("quick_save"))
				show_save_notification("GAME SAVED" if saved_ok else "SAVING UNAVAILABLE HERE")
			_mark_input_handled()
			return
		if k == KEY_TAB and not menu_open and _is_story():
			toggle_objective()
			_mark_input_handled()
			return
		if k == KEY_ESCAPE:
			set_pause_open(not menu_open)
			_mark_input_handled()
			return

	if not menu_open:
		return
	_input_pointer(event)


## TAB: bring the objective up for a few seconds, or send it away again early.
func toggle_objective() -> void:
	_obj_t = OBJECTIVE_FADE * 0.5 if _obj_t > OBJECTIVE_FADE else OBJECTIVE_TIME
	queue_redraw()


func objective_alpha() -> float:
	return minf(_obj_in, clampf(_obj_t / OBJECTIVE_FADE, 0.0, 1.0))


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


func _input_dead(event: InputEvent) -> void:
	# R / M keys are handled by the player; this adds clickable buttons.
	if _dead_t < 0.6:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_L:
		_mark_input_handled()
		_retry_with_loadout()
		return
	_input_pointer(event)


## Same retry, but stops at the loadout screen first (no briefing the second time).
func _retry_with_loadout() -> void:
	_RunConfig.retry_loadout = true
	_retry()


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


func _handle_zone_click(z: Dictionary) -> void:
	var kind := str(z.get("kind", ""))
	match kind:
		"dead_loadout":
			_retry_with_loadout()
		"pause_item":
			_pause_index = int(z.get("index", 0))
			_activate_pause_item()
		"pause_setting":
			_pause_step_setting(str(z.get("key", "")), float(z.get("delta", 0.0)))
		"pause_back":
			_pause_view = "main"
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
		_intro = 0.0
		_update_menu_grade()
		queue_redraw()
		return
	_intro += real_dt
	_callout_t = maxf(0.0, _callout_t - real_dt)
	_obj_t = maxf(0.0, _obj_t - real_dt)
	_obj_in = move_toward(_obj_in, 1.0 if _obj_t > 0.0 else 0.0, real_dt * 6.0)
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
	_dead_t = _dead_t + real_dt if dead else 0.0
	if dead or _is_story_complete():
		mouse_filter = Control.MOUSE_FILTER_STOP
	elif not menu_open:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	var target_ads := 1.0 if (player and not menu_open and bool(player.get("aiming"))) else 0.0
	_ads_t = lerpf(_ads_t, target_ads, 1.0 - exp(-14.0 * real_dt))
	_update_time_stop_fx_smooth(real_dt)
	_update_post_grade(real_dt, dead)
	queue_redraw()


func _update_time_stop_fx_smooth(real_dt: float) -> void:
	var target_bar := 0.0
	var target_tint_a := 0.0
	var target_tint_col := Color(0.08, 0.26, 0.38)
	var target_ring_r := 0.44
	var target_ring_a := 0.0
	var target_windup_a := 0.0
	var target_charge := 0.0

	if player and not menu_open:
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
	var center := size * 0.5
	var dead := player != null and bool(player.get("dead"))
	_draw_time_stop_fx(center)
	if _exec_a > 0.01 and not dead:
		_draw_execute_overlay()
	if dead:
		_draw_run_summary()
		return
	_draw_crosshair(center)
	_draw_cover_reticle_cue(center)
	_draw_damage_arcs(center)
	_draw_hostile_indicators(center)
	_draw_status_cluster()
	_draw_weapon_cluster()
	_draw_center_feed()
	_draw_grenade_indicators()
	if _is_story():
		_draw_pickup_prompts()
		_draw_story_hud()
	_draw_save_banner()


# ==============================================================================
# COMBAT HUD
# ==============================================================================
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
	var track_all_remaining := (not _is_story()) and alive_n > 0 and alive_n <= 2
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
	var wspec: Dictionary = WeaponCatalog.spec(eq_id)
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
		var label := str(CHIP_NAMES.get(wid, wid)) if is_own and WeaponCatalog.WEAPONS.has(wid) else "—"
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


func _draw_center_feed() -> void:
	var cx := size.x * 0.5
	# Callout.
	if _callout_t > 0.0 and not _callout_text.is_empty():
		var ca := clampf(_callout_t / 0.35, 0.0, 1.0)
		var cy := size.y * 0.22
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


var _boss_trail := -1.0
var _boss_in := 0.0
var _boss_last_ms := 0


## Name, health and thirds, across the top. Lost health drains away behind a pale trail.
func _draw_boss_bar(boss: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf(float(now - _boss_last_ms) * 0.001, 0.0, 0.1)
	_boss_last_ms = now
	_boss_in = minf(1.0, _boss_in + dt * 0.7)
	var hp := clampf(float(boss["health"]) / maxf(1.0, float(boss["max_health"])), 0.0, 1.0)
	# Fills up as the Warden wakes.
	var shown := hp * smoothstep(0.0, 1.0, _boss_in)
	if _boss_trail < shown:
		_boss_trail = shown
	_boss_trail = move_toward(_boss_trail, shown, dt * 0.22)
	var a := clampf(_boss_in * 3.0, 0.0, 1.0)
	var ember := Color(1.0, 0.42, 0.14)
	var w := clampf(size.x - 560.0, 420.0, 820.0)
	var r := Rect2((size.x - w) * 0.5, 52.0, w, 18.0)
	K.text_shadow(self, K.wide(), Vector2(r.position.x, 42.0), str(boss["name"]), 18, K.alpha(K.BONE, a))
	K.plate(self, r.grow(4.0), K.alpha(K.INK, 0.88 * a), K.alpha(ember.darkened(0.25), a), 6.0, 1.4)
	draw_rect(r, K.alpha(Color(0.12, 0.05, 0.04), a))
	draw_rect(Rect2(r.position, Vector2(w * _boss_trail, r.size.y)), K.alpha(Color(0.95, 0.82, 0.62), 0.85 * a))
	draw_rect(Rect2(r.position, Vector2(w * shown, r.size.y)), K.alpha(ember.darkened(0.12), a))
	draw_rect(Rect2(r.position, Vector2(w * shown, r.size.y * 0.38)), K.alpha(ember.lightened(0.28), 0.8 * a))
	for i in [1, 2]:
		var x := r.position.x + w * float(i) / 3.0
		draw_line(Vector2(x, r.position.y - 3.0), Vector2(x, r.end.y + 3.0), K.alpha(K.INK, a), 3.0)
	if hp <= 0.0:
		_boss_in = 1.0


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

	# A boss fight takes over the top of the screen.
	var boss: Dictionary = match_node.call("get_boss_status")
	if not boss.is_empty() and not complete:
		_draw_boss_bar(boss)
	else:
		_boss_trail = -1.0
		_boss_in = 0.0
	var oa := objective_alpha() if not complete else 0.0

	# Mission objective card and goal marker, only while TAB has them up.
	if oa > 0.004:
		var card_w := clampf(size.x - 680.0, 380.0, 540.0)
		var cr := Rect2((size.x - card_w) * 0.5, 96.0 if not boss.is_empty() else 22.0, card_w, 86.0)
		K.plate(self, cr, K.alpha(K.INK, 0.86 * oa), K.alpha(K.CHRONO if stolen else accent, 0.76 * oa), 10.0)
		K.text(self, K.tracked(), cr.position + Vector2(16.0, 22.0), str(info.get("title", "MISSION 01 // PENTHOUSE")), 10, K.alpha(accent, oa))
		K.paragraph(self, K.display(), cr.position + Vector2(16.0, 44.0), str(info.get("objective", "")), 13, K.alpha(K.BONE, oa), card_w - 32.0, 16.0, 2)
		var stat_txt := ""
		if str(match_node.get("current_env")) == "story_rooftops":
			stat_txt = "HELIPAD: %dm   ·   HOSTILES: %d" % [dist_m, guards_alive]
		elif str(match_node.get("current_env")) == "story_tomb":
			stat_txt = "THE PIT: %dm   ·   HOSTILES: %d" % [dist_m, guards_alive]
		elif citadel:
			stat_txt = "%s: %dm   ·   %s" % [str(lb.get("item", "")), ledger_m, ("BELLS RINGING" if bool(info.get("alarm", false)) else "UNSEEN")]
		elif not stolen:
			stat_txt = "VAULT LEDGER: %dm   ·   SECURITY: %d" % [ledger_m, guards_alive]
		else:
			stat_txt = "EXFIL HELIPAD: %dm   ·   ALARM ACTIVE   ·   SECURITY: %d" % [dist_m, guards_alive]
		K.text(self, K.mono(), cr.position + Vector2(16.0, 76.0), stat_txt, 9, K.alpha(K.CHRONO if stolen else K.DIM, oa))

		# World-projected diamond waypoint (Vault Ledger before theft -> Extraction Helipad after theft)
		var cam := get_viewport().get_camera_3d()
		if cam and boss.is_empty() and not (citadel and stolen):
			var wp: Vector3 = (info.get("goal_pos", Vector3(0.0, 0.55, -98.0)) as Vector3) if stolen else (info.get("ledger_pos", Vector3(0.0, 0.45, -64.0)) as Vector3)
			var wp_world := wp + Vector3(0.0, 1.55, 0.0)
			var rel := cam.global_transform.basis.inverse() * (wp_world - cam.global_position)
			if rel.z < -0.1:
				var sp := cam.unproject_position(wp_world)
				var clamped := Vector2(clampf(sp.x, 48.0, size.x - 48.0), clampf(sp.y, 120.0, size.y - 96.0))
				var pulse := 0.55 + 0.45 * sin(_clock * 5.0)
				var wcol := K.CHRONO if stolen else accent
				K.diamond(self, clamped, 7.5, K.alpha(K.INK, 0.85 * oa))
				K.diamond(self, clamped, 7.5, K.alpha(wcol, 0.95 * oa), false)
				K.diamond(self, clamped, 3.0, K.alpha(K.BONE, pulse * oa))
				var wtag := ("%s · %dm" % [str(lb.get("goal", "EXFIL")), dist_m]) if stolen else ("%s · %dm" % [str(lb.get("item", "VAULT LEDGER")), ledger_m])
				var wtw := K.text_w(K.tracked(), wtag, 9)
				var pill := Rect2(clampf(clamped.x - wtw * 0.5 - 10.0, 20.0, size.x - wtw - 40.0), clamped.y - 30.0, wtw + 20.0, 18.0)
				K.plate(self, pill, K.alpha(K.INK, 0.86 * oa), K.alpha(wcol, 0.78 * oa), 5.0, 1.0)
				K.text(self, K.tracked(), Vector2(pill.position.x + 10.0, pill.position.y + 12.5), wtag, 9, K.alpha(K.BONE, oa))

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
		if g == null or g.get("hide_warning") == true:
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
# DEATH SCREEN
# ==============================================================================
func _draw_run_summary() -> void:
	var a := clampf((_dead_t - 0.25) / 0.6, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), K.alpha(K.INK, 0.30 + 0.45 * a))
	K.h_gradient(self, Rect2(0, 0, size.x * 0.6, size.y), K.alpha(K.INK, 0.6 * a), K.alpha(K.INK, 0.0), 20)
	if a <= 0.01:
		return
	var x := 80.0
	var y := size.y * 0.24
	K.text(self, K.tracked(), Vector2(x, y), "MISSION FAILED", 11, K.alpha(K.SIGNAL, a))
	K.text_shadow(self, K.display(), Vector2(x - 2.0, y + 58.0), "TIMELINE", 64, K.alpha(K.BONE, a))
	draw_string_outline(K.display(), Vector2(x - 2.0, y + 116.0), "COLLAPSED", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, 2, K.alpha(K.BONE, a))
	var st: Dictionary = match_node.call("get_story_status") if (match_node and match_node.has_method("get_story_status")) else {}
	K.text(self, K.tracked(), Vector2(x, y + 146.0), str(st.get("title", "STORY MODE")), 10, K.alpha(K.DIM, a))
	var score_num := int(match_node.get("score")) if match_node else 0
	var kills_n := int(match_node.get("kills")) if match_node else 0
	var t := float(match_node.get("run_time")) if match_node else 0.0
	var stats := [
		["SCORE", K.group_digits(score_num)],
		["KILLS", str(kills_n)],
		["TIME", "%02d:%02d" % [int(t) / 60, int(t) % 60]],
	]
	var sy := y + 196.0
	for i in stats.size():
		var sx := x + float(i) * 150.0
		K.text(self, K.tracked(), Vector2(sx, sy), str(stats[i][0]), 9, K.alpha(K.DIM, a))
		K.text_shadow(self, K.mono(), Vector2(sx, sy + 32.0), str(stats[i][1]), 28, K.alpha(K.BONE, a))
	K.ruler(self, Vector2(x, sy + 50.0), 420.0, 42, K.alpha(K.BONE, 0.25 * a), 7, 3.0)
	var ry := sy + 40.0
	var by := ry + 90.0
	var b1 := Rect2(x, by, 240.0, 46.0)
	var b2 := Rect2(x + 256.0, by, 200.0, 46.0)
	var h1 := _hover_zone == "dead_retry"
	var h2 := _hover_zone == "dead_menu"
	K.plate(self, b1, K.alpha(K.SIGNAL.darkened(0.2 if h1 else 0.42), 0.95 * a), K.alpha(K.SIGNAL, a), 10.0, 1.4)
	K.keycap(self, Vector2(b1.position.x + 16.0, b1.position.y + 29.0), "R", 11, K.alpha(K.BONE, a))
	K.text(self, K.wide(), Vector2(b1.position.x + 48.0, b1.position.y + 29.0), "RETRY MISSION", 15, K.alpha(K.BONE, a))
	K.plate(self, b2, K.alpha(K.INK_3 if h2 else K.INK_2, 0.95 * a), K.alpha(K.LINE, 2.0 * a), 10.0)
	K.keycap(self, Vector2(b2.position.x + 16.0, b2.position.y + 29.0), "M", 11, K.alpha(K.BONE, a))
	K.text(self, K.wide(), Vector2(b2.position.x + 48.0, b2.position.y + 29.0), "MAIN MENU", 15, K.alpha(K.DIM if not h2 else K.BONE, a))
	_click_zones.append({"id": "dead_retry", "kind": "dead_retry", "rect": b1})
	_click_zones.append({"id": "dead_menu", "kind": "dead_menu", "rect": b2})
	var b3 := Rect2(b2.end.x + 16.0, by, 240.0, 46.0)
	var h3 := _hover_zone == "dead_loadout"
	K.plate(self, b3, K.alpha(K.INK_3 if h3 else K.INK_2, 0.95 * a), K.alpha(K.LINE, 2.0 * a), 10.0)
	K.keycap(self, Vector2(b3.position.x + 16.0, b3.position.y + 29.0), "L", 11, K.alpha(K.BONE, a))
	K.text(self, K.wide(), Vector2(b3.position.x + 48.0, b3.position.y + 29.0), "CHANGE GUNS", 15, K.alpha(K.DIM if not h3 else K.BONE, a))
	_click_zones.append({"id": "dead_loadout", "kind": "dead_loadout", "rect": b3})


# ==============================================================================
# PAUSE MENU
# ==============================================================================
func set_pause_open(open: bool) -> void:
	if open and _is_cutscene_active():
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
	return [
		{"id": "resume", "label": "RESUME", "enabled": true},
		{"id": "save", "label": "SAVE GAME", "enabled": true},
		{"id": "controls", "label": "CONTROLS & SETTINGS", "enabled": true},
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
	return "STORY MODE"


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
