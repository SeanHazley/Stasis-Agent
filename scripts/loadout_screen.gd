extends "res://scripts/story_cutscene.gd"

## The screen before every mission. The briefing plays on the left (portraits, voices,
## subtitles) while the player sets up a sidearm and a longarm on the right. Nothing waits
## for anything: guns can be changed mid-briefing, and DEPLOY works at any time.

signal menu_requested

const _Loadout := preload("res://scripts/loadout.gd")
const _RunCfg := preload("res://scripts/run_config.gd")

const TAGLINE := {
	"pistol": "9mm semi-auto. Sharp and controllable.",
	"magnum": "Drops most men with one round to the chest.",
	"smg": "Full-auto. Empties fast, best up close.",
	"shotgun": "Eight pellets a shell. Rules a room, fades past it.",
	"rifle": "Two to the body or one to the head, at any distance.",
	"coilgun": "Three slugs per pull. Heavy hitter, slow to reload.",
}

## Stat bars: label, and how full each bar is for a given spec (0..1).
const STATS: Array[String] = ["DAMAGE", "FIRE RATE", "ACCURACY", "CONTROL", "RANGE", "MAGAZINE", "RELOAD"]

## True once DEPLOY was pressed (false when the screen was just shut from code).
var deployed := false
var briefing_done := false

var _level := ""
var _focus := 0
var _anim := {"sidearm": 0.0, "longarm": 0.0}
var _views := {}
var _bars := {"sidearm": [], "longarm": []}


func open(lines: Array, level_id: String, briefing: bool = true) -> void:
	_Loadout.load_choice()
	_level = level_id
	deployed = false
	briefing_done = false
	_focus = 0
	start(lines, str(_RunCfg.get_story_spec(level_id).get("name", "")))
	if not active:
		return
	if not briefing:
		_end_briefing()
	for which: String in ["sidearm", "longarm"]:
		_make_view(which)
		_rebuild_gun(which)


# ------------------------------------------------------------------------------
# Briefing
# ------------------------------------------------------------------------------
func advance() -> void:
	if not active or briefing_done:
		return
	if _line_idx + 1 >= _lines.size() and is_line_fully_revealed():
		_end_briefing()
		return
	super.advance()


## Skips the rest of the briefing; the loadout stays up.
func skip() -> void:
	if active and not briefing_done:
		_end_briefing()


func _end_briefing() -> void:
	briefing_done = true
	_line_idx = _lines.size() - 1
	_reveal_chars = 99999.0
	if _vo:
		_vo.stop()
	queue_redraw()


func deploy() -> void:
	if not active:
		return
	_Loadout.deploy()
	deployed = true
	finish(false)


func finish(skipped: bool) -> void:
	if active and not deployed:
		_Loadout.save_choice()
	for which: String in _views:
		(_views[which]["vp"] as Node).queue_free()
	_views.clear()
	super.finish(skipped)


# ------------------------------------------------------------------------------
# Choosing
# ------------------------------------------------------------------------------
func gun_in(which: String) -> String:
	return _Loadout.sidearm if which == "sidearm" else _Loadout.longarm


## Everything the arrow keys can land on, top to bottom.
func _rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for which: String in ["sidearm", "longarm"]:
		out.append({"which": which, "slot": "gun"})
		if not gun_in(which).is_empty():
			for slot in WeaponCatalog.SLOTS:
				out.append({"which": which, "slot": slot})
	return out


func _focused() -> Dictionary:
	var rows := _rows()
	return rows[clampi(_focus, 0, rows.size() - 1)]


func _focus_on(which: String, slot: String) -> void:
	var rows := _rows()
	for i in rows.size():
		if rows[i]["which"] == which and rows[i]["slot"] == slot:
			_focus = i
			return


func change(which: String, slot: String, step: int) -> void:
	if slot == "gun":
		if which == "sidearm":
			_Loadout.sidearm = _cycled(WeaponCatalog.SIDEARMS, _Loadout.sidearm, step)
		else:
			var list: Array = WeaponCatalog.LONGARMS.duplicate()
			list.append("")
			_Loadout.longarm = _cycled(list, _Loadout.longarm, step)
		_play_sfx("reload_finish", 1.0, -9.0)
	else:
		var wid := gun_in(which)
		if wid.is_empty():
			return
		var opts: Array = (WeaponCatalog.OPTIONS[wid] as Dictionary)[slot]
		_Loadout.set_part(wid, slot, _cycled(opts, WeaponCatalog.part_in(wid, slot, _Loadout.fit_of(wid)), step))
		_play_sfx("reload_start", 1.35, -11.0)
	_focus_on(which, slot)
	_rebuild_gun(which)
	queue_redraw()


static func _cycled(list: Array, cur: String, step: int) -> String:
	return str(list[posmod(maxi(list.find(cur), 0) + step, list.size())])


# ------------------------------------------------------------------------------
# 3D previews
# ------------------------------------------------------------------------------
func _make_view(which: String) -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(960, 380)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.82)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for l: Array in [[Vector3(-38, 60, 0), Color(1.0, 0.93, 0.82), 2.3], [Vector3(-12, 128, 0), Color(0.50, 0.78, 1.0), 1.2], [Vector3(35, 90, 0), Color(0.9, 0.7, 0.5), 0.45]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		vp.add_child(d)
	var cam := Camera3D.new()
	cam.fov = 16.0
	cam.near = 0.05
	cam.far = 20.0
	vp.add_child(cam)
	cam.current = true
	var pivot := Node3D.new()
	vp.add_child(pivot)
	_views[which] = {"vp": vp, "cam": cam, "pivot": pivot}


func _rebuild_gun(which: String) -> void:
	if not _views.has(which):
		return
	_anim[which] = 1.0
	var pivot := _views[which]["pivot"] as Node3D
	for c in pivot.get_children():
		c.free()
	var wid := gun_in(which)
	if wid.is_empty():
		return
	var gun := PropUtil.build_weapon(pivot, wid, _Loadout.fit_of(wid))
	var box := AABB()
	var first := true
	for c in gun.get_children():
		if c is MeshInstance3D:
			var b := (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	gun.position = -box.get_center()
	# Seen from its right side, barrel to the right; far enough back to fit whole.
	var vp := _views[which]["vp"] as SubViewport
	var aspect := float(vp.size.x) / float(vp.size.y)
	var need := maxf(box.size.y * 1.35, box.size.z * 1.14 / aspect)
	var cam := _views[which]["cam"] as Camera3D
	cam.position = Vector3(need * 0.5 / tan(deg_to_rad(cam.fov * 0.5)) + 0.05, 0.0, 0.0)
	cam.rotation_degrees = Vector3(0.0, 90.0, 0.0)


func _process(delta: float) -> void:
	super._process(delta)
	if not active:
		return
	var dt := clampf(delta / maxf(Engine.time_scale, 0.001), 0.001, 0.05)
	for which: String in _views:
		_anim[which] = move_toward(float(_anim[which]), 0.0, dt * 3.2)
		var k := float(_anim[which])
		var pivot := _views[which]["pivot"] as Node3D
		pivot.rotation_degrees = Vector3(0.0, sin(_clock * 0.55 + (0.0 if which == "sidearm" else 1.7)) * 15.0 + k * k * 26.0, 2.0)
		var want := _bar_values(which)
		var cur: Array = _bars[which]
		if cur.size() != want.size():
			_bars[which] = want
		else:
			for i in want.size():
				cur[i] = lerpf(float(cur[i]), float(want[i]), 1.0 - exp(-12.0 * dt))


# ------------------------------------------------------------------------------
# Stats
# ------------------------------------------------------------------------------
static func _bars_of(sp: Dictionary) -> Array:
	if sp.is_empty():
		return []
	return [
		clampf(float(sp["damage"]) * float(sp["pellets"]) / 215.0, 0.04, 1.0),
		clampf(0.085 / float(sp["cooldown"]) * 0.86, 0.04, 1.0),
		clampf(1.0 - float(sp["spread"]) * 0.17 - (0.0 if float(sp["aim_spread"]) < 1.0 else 0.10), 0.04, 1.0),
		clampf(1.12 - float(sp["recoil"]) * 0.42, 0.04, 1.0),
		clampf(float(sp["range"]) / 170.0, 0.04, 1.0),
		clampf(float(sp["mag_size"]) / 46.0, 0.04, 1.0),
		clampf(1.25 - float(sp["reload_time"]) * 0.44, 0.04, 1.0),
	]


func _bar_values(which: String) -> Array:
	var wid := gun_in(which)
	return _bars_of(WeaponCatalog.spec_with(wid, _Loadout.fit_of(wid)))


static func _stat_text(i: int, sp: Dictionary) -> String:
	match i:
		0:
			var n := int(sp["pellets"])
			var d := roundi(float(sp["damage"]))
			return "%d" % d if n == 1 else "%d x%d" % [d, n]
		1:
			return "%d/MIN" % roundi(60.0 / float(sp["cooldown"]))
		4:
			return "%d M" % roundi(float(sp["range"]))
		5:
			return "%d +%d" % [int(sp["mag_size"]), int(sp["reserve_max"])]
		6:
			return "%.1f S" % float(sp["reload_time"])
	return ""


# ------------------------------------------------------------------------------
# Input
# ------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		_mark_input_handled()
		if not ke.pressed or Engine.get_process_frames() == _start_frame:
			return
		var f := _focused()
		match ke.keycode:
			KEY_LEFT, KEY_A:
				change(str(f["which"]), str(f["slot"]), -1)
			KEY_RIGHT, KEY_D:
				change(str(f["which"]), str(f["slot"]), 1)
			KEY_UP, KEY_W:
				_move_focus(-1)
			KEY_DOWN, KEY_S:
				_move_focus(1)
		if ke.echo:
			return
		match ke.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				deploy()
			KEY_SPACE, KEY_E:
				advance()
			KEY_TAB:
				skip()
			KEY_ESCAPE:
				_leave()
		return
	if event is InputEventMouseMotion:
		var z := _zone_at((event as InputEventMouseMotion).position)
		var id := str(z.get("id", ""))
		if id != _hover_zone:
			_hover_zone = id
			if z.has("which"):
				_focus_on(str(z["which"]), str(z["slot"]))
			queue_redraw()
		_mark_input_handled()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_mark_input_handled()
		if not mb.pressed or Engine.get_process_frames() == _start_frame:
			return
		var z := _zone_at(mb.position)
		if z.is_empty():
			return
		var step := 0
		match mb.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_DOWN:
				step = 1
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP:
				step = -1
		if step == 0:
			return
		if z.has("which"):
			change(str(z["which"]), str(z["slot"]), int(z.get("step", step)))
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			match str(z["id"]):
				"deploy":
					deploy()
				"skip":
					skip()
				"brief":
					advance()
				"menu":
					_leave()


func _leave() -> void:
	_play_sfx("tag", 0.8, -9.0)
	menu_requested.emit()


func _move_focus(step: int) -> void:
	_focus = posmod(clampi(_focus, 0, _rows().size() - 1) + step, _rows().size())
	_play_sfx("tag", 1.3, -18.0)
	queue_redraw()


## Later zones sit on top of earlier ones.
func _zone_at(p: Vector2) -> Dictionary:
	for i in range(_click_zones.size() - 1, -1, -1):
		if (_click_zones[i]["rect"] as Rect2).has_point(p):
			return _click_zones[i]
	return {}


# ------------------------------------------------------------------------------
# Drawing
# ------------------------------------------------------------------------------
func _draw() -> void:
	if not active or _lines.is_empty():
		return
	_click_zones.clear()
	var a := smoothstep(0.0, 0.35, _open_t)
	var w := size.x
	var h := size.y
	var spec := _RunCfg.get_story_spec(_level)
	var acc: Color = spec.get("accent", K.BRASS)
	draw_rect(Rect2(Vector2.ZERO, size), K.alpha(K.INK, 0.93 * a))
	K.v_gradient(self, Rect2(0, 0, w, h * 0.5), K.alpha(acc, 0.07 * a), K.alpha(acc, 0.0))

	var m := 32.0
	var top := 66.0
	var foot := 64.0
	# Title row
	K.diamond(self, Vector2(m + 5.0, 34.0), 4.5, K.alpha(acc, a))
	K.text_shadow(self, K.display(), Vector2(m + 20.0, 41.0), _mission_title, 20, K.alpha(K.BONE, a))
	K.text(self, K.tracked(), Vector2(w - m - 400.0, 39.0), "LOADOUT", 11, K.alpha(acc, a), HORIZONTAL_ALIGNMENT_RIGHT, 400.0)

	var left_w := clampf(w * 0.31, 360.0, 520.0)
	var body := Rect2(m, top, w - m * 2.0, h - top - foot)
	_draw_briefing(Rect2(body.position, Vector2(left_w, body.size.y)), str(spec.get("description", "")), acc, a)
	var gx := body.position.x + left_w + 18.0
	var gw := body.end.x - gx
	var gh := (body.size.y - 14.0) * 0.5
	_draw_gun_panel(Rect2(gx, top, gw, gh), "sidearm", acc, a)
	_draw_gun_panel(Rect2(gx, top + gh + 14.0, gw, gh), "longarm", acc, a)

	# Bottom row: way out on the left, DEPLOY on the right
	var by := h - foot + 13.0
	var back := Rect2(m, by, 176.0, 38.0)
	var bh := _hover_zone == "menu"
	K.plate(self, back, K.alpha(K.INK_3 if bh else K.INK_2, a), K.alpha(K.LINE, 1.4 * a), 8.0)
	K.keycap(self, back.position + Vector2(12.0, 24.0), "ESC", 9, K.alpha(K.BONE, a))
	K.text(self, K.tracked(), back.position + Vector2(56.0, 24.0), "MAIN MENU", 10, K.alpha(K.BONE if bh else K.DIM, a))
	_click_zones.append({"id": "menu", "rect": back})
	K.key_row(self, gx + (gw - 236.0) * 0.5, by + 24.0, [["W / S", "SELECT"], ["A / D", "CHANGE"]], K.alpha(K.BONE, 0.8 * a), K.alpha(K.DIM, a), 9)
	var dep := Rect2(w - m - 236.0, by - 3.0, 236.0, 44.0)
	var dh := _hover_zone == "deploy"
	K.plate(self, dep, K.alpha(acc.darkened(0.35 if dh else 0.58), a), K.alpha(acc, a), 10.0, 1.6)
	K.text(self, K.wide(), dep.position + Vector2(22.0, 29.0), "DEPLOY", 18, K.alpha(K.BONE, a))
	K.keycap(self, Vector2(dep.end.x - 66.0, dep.position.y + 28.0), "ENTER", 9, K.alpha(K.BONE, a))
	_click_zones.append({"id": "deploy", "rect": dep})


func _draw_briefing(r: Rect2, summary: String, acc: Color, a: float) -> void:
	var gap := 12.0
	var pw := (r.size.x - gap) * 0.5
	var ph := clampf(r.size.y * 0.50, 220.0, pw * 1.52)
	_draw_portrait_card(Rect2(r.position, Vector2(pw, ph)), "nocturne", _left_focus if not briefing_done else 0.25, a)
	_draw_portrait_card(Rect2(r.position + Vector2(pw + gap, 0.0), Vector2(pw, ph)), "sand", _right_focus if not briefing_done else 0.25, a)

	var d := Rect2(r.position.x, r.position.y + ph + gap, r.size.x, r.size.y - ph - gap)
	var inner := d.size.x - 40.0
	if briefing_done:
		K.plate(self, d, K.alpha(K.INK_2, 0.85 * a), K.alpha(K.LINE, a), 12.0, 1.2)
		K.text(self, K.tracked(), d.position + Vector2(20.0, 28.0), "THE JOB", 10, K.alpha(acc, a))
		K.paragraph(self, K.display(), d.position + Vector2(20.0, 54.0), summary, 15, K.alpha(K.BONE, 0.92 * a), inner, 22.0, int((d.size.y - 60.0) / 22.0))
		return
	var meta: Dictionary = SPEAKER_META.get(get_current_speaker(), SPEAKER_META["sand"])
	var col: Color = meta["accent"]
	K.plate(self, d, K.alpha(K.INK_2, 0.9 * a), K.alpha(col, 0.8 * a), 12.0, 1.4)
	_click_zones.append({"id": "brief", "rect": d})
	K.text_shadow(self, K.display(), d.position + Vector2(20.0, 30.0), str(meta["name"]), 16, K.alpha(col, a))
	K.text(self, K.mono(), Vector2(d.end.x - 90.0, d.position.y + 29.0), "%d / %d" % [_line_idx + 1, _lines.size()], 11, K.alpha(K.DIM, a), HORIZONTAL_ALIGNMENT_RIGHT, 70.0)
	var seg := (inner - 4.0 * float(_lines.size() - 1)) / float(_lines.size())
	for i in _lines.size():
		draw_rect(Rect2(d.position.x + 20.0 + float(i) * (seg + 4.0), d.position.y + 41.0, seg, 2.0), K.alpha(col if i == _line_idx else (K.BONE if i < _line_idx else K.FAINT), (1.0 if i == _line_idx else 0.45) * a))
	var line := str(_lines[_line_idx].get("line", ""))
	# Wrap the whole line first so words don't jump to the next row while it types out.
	var left := int(_reveal_chars)
	var ty := d.position.y + 70.0
	for part in K.wrap_text(line, K.display(), 17, inner):
		if left <= 0:
			break
		K.text(self, K.display(), Vector2(d.position.x + 20.0, ty), part.substr(0, left), 17, K.alpha(K.BONE, a))
		left -= part.length() + 1
		ty += 24.0
	var fy := d.end.y - 15.0
	var kx := d.position.x + 20.0
	kx += K.keycap(self, Vector2(kx, fy), "SPACE", 9, K.alpha(K.BONE, a)) + 7.0
	K.text(self, K.tracked(), Vector2(kx, fy), "NEXT", 9, K.alpha(K.DIM, a))
	var sk := Rect2(d.end.x - 176.0, d.end.y - 36.0, 164.0, 28.0)
	var sh := _hover_zone == "skip"
	var sx := sk.position.x + 10.0
	sx += K.keycap(self, Vector2(sx, fy), "TAB", 9, K.alpha(K.BONE, a)) + 7.0
	K.text(self, K.tracked(), Vector2(sx, fy), "SKIP BRIEFING", 9, K.alpha(K.BONE if sh else K.DIM, a))
	_click_zones.append({"id": "skip", "rect": sk})


func _draw_gun_panel(r: Rect2, which: String, acc: Color, a: float) -> void:
	var wid := gun_in(which)
	var fit := _Loadout.fit_of(wid)
	var f := _focused()
	var here := str(f["which"]) == which
	var on_gun := here and str(f["slot"]) == "gun"
	K.plate(self, r, K.alpha(K.INK_2, 0.86 * a), K.alpha(acc if here else K.LINE, (0.55 if here else 0.9) * a), 12.0, 1.2)

	# Header: slot, gun name between arrows, what it's for
	var x := r.position.x + 16.0
	var y := r.position.y
	K.text(self, K.tracked(), Vector2(x, y + 25.0), which.to_upper(), 10, K.alpha(acc, a))
	var ax := x + 92.0
	var name := str(WeaponCatalog.spec_with(wid, fit)["name"]) if not wid.is_empty() else "NONE"
	var nw := K.text_w(K.display(), name, 19)
	var la := Rect2(ax, y + 8.0, 26.0, 26.0)
	var ra := Rect2(ax + 34.0 + nw + 8.0, y + 8.0, 26.0, 26.0)
	# The whole name strip is clickable too.
	_click_zones.append({"id": which + "_gun", "which": which, "slot": "gun", "rect": Rect2(la.position, Vector2(ra.end.x - la.position.x, 26.0))})
	_arrow(la, -1.0, which + "_prev", on_gun, acc, a)
	_arrow(ra, 1.0, which + "_next", on_gun, acc, a)
	_click_zones.append({"id": which + "_prev", "which": which, "slot": "gun", "step": -1, "rect": la})
	_click_zones.append({"id": which + "_next", "which": which, "slot": "gun", "step": 1, "rect": ra})
	K.text_shadow(self, K.display(), Vector2(ax + 34.0, y + 28.0), name, 19, K.alpha(K.BONE, a))

	if wid.is_empty():
		var c := r.get_center()
		K.text(self, K.display(), Vector2(r.position.x, c.y), "Travel light.", 18, K.alpha(K.BONE, 0.85 * a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		K.text(self, K.display(), Vector2(r.position.x, c.y + 26.0), "The slot stays free for a gun you find on the way.", 14, K.alpha(K.DIM, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return

	var sp := WeaponCatalog.spec_with(wid, fit)
	var stock := WeaponCatalog.spec_with(wid, {})
	var quiet := bool(sp["suppressed"])
	K.text(self, K.tracked(), Vector2(r.end.x - 216.0, y + 25.0), "SILENT" if quiet else "LOUD", 10, K.alpha(K.CHRONO if quiet else K.DIM, a), HORIZONTAL_ALIGNMENT_RIGHT, 200.0)

	# One line of help: the highlighted part, otherwise the gun itself
	var help := str(TAGLINE.get(wid, ""))
	if here and not on_gun:
		var pid := WeaponCatalog.part_in(wid, str(f["slot"]), fit)
		help = str((WeaponCatalog.PARTS[pid] as Dictionary)["desc"])
	K.text(self, K.display(), Vector2(x, y + 53.0), help, 13, K.alpha(K.BONE if here else K.DIM, 0.85 * a))

	# Preview on the left, stats on the right
	var chip_h := 46.0
	var mid := Rect2(x, y + 62.0, r.size.x - 32.0, r.size.y - 62.0 - chip_h - 24.0)
	var stat_w := clampf(mid.size.x * 0.38, 250.0, 340.0)
	var pr := Rect2(mid.position, Vector2(mid.size.x - stat_w - 18.0, mid.size.y))
	if _views.has(which):
		var vp := _views[which]["vp"] as SubViewport
		var asp := float(vp.size.x) / float(vp.size.y)
		var sz := Vector2(pr.size.x, pr.size.x / asp)
		if sz.y > pr.size.y:
			sz = Vector2(pr.size.y * asp, pr.size.y)
		var k := float(_anim[which])
		draw_texture_rect(vp.get_texture(), Rect2(pr.get_center() - sz * 0.5, sz), false, Color(1, 1, 1, a * (1.0 - k * 0.7)))

	var base := _bars_of(stock)
	var cur: Array = _bars[which]
	var goal := _bars_of(sp)
	var rh := mid.size.y / float(STATS.size())
	var bx := mid.end.x - stat_w
	for i in STATS.size():
		var ry := mid.position.y + rh * (float(i) + 0.5)
		K.text(self, K.tracked(), Vector2(bx, ry + 4.0), STATS[i], 9, K.alpha(K.DIM, a))
		var br := Rect2(bx + 88.0, ry - 2.5, stat_w - 88.0 - 74.0, 5.0)
		draw_rect(br, K.alpha(K.BONE, 0.10 * a))
		var now := float(cur[i]) if i < cur.size() else float(goal[i])
		var was := float(base[i])
		var diff := float(goal[i]) - was
		draw_rect(Rect2(br.position, Vector2(br.size.x * minf(now, was), br.size.y)), K.alpha(K.BONE, 0.82 * a))
		if absf(diff) > 0.004:
			var dc := K.OK if diff > 0.0 else K.SIGNAL
			var x0 := br.size.x * minf(now, was)
			draw_rect(Rect2(br.position + Vector2(x0, 0.0), Vector2(br.size.x * maxf(now, was) - x0, br.size.y)), K.alpha(dc, (0.95 if diff > 0.0 else 0.6) * a))
		var tc := K.BONE if absf(diff) <= 0.004 else (K.OK if diff > 0.0 else K.SIGNAL)
		K.text(self, K.mono(), Vector2(mid.end.x - 70.0, ry + 4.0), _stat_text(i, sp), 11, K.alpha(tc, a), HORIZONTAL_ALIGNMENT_RIGHT, 70.0)

	# Fitted parts
	var n := WeaponCatalog.SLOTS.size()
	var cw := (r.size.x - 32.0 - 8.0 * float(n - 1)) / float(n)
	for i in n:
		var slot := WeaponCatalog.SLOTS[i]
		var cr := Rect2(x + float(i) * (cw + 8.0), r.end.y - chip_h - 12.0, cw, chip_h)
		var sel := here and str(f["slot"]) == slot
		var id := WeaponCatalog.part_in(wid, slot, fit)
		var opts: Array = (WeaponCatalog.OPTIONS[wid] as Dictionary)[slot]
		var part: Dictionary = WeaponCatalog.PARTS[id]
		K.plate(self, cr, K.alpha(K.INK_3 if sel else K.INK, 0.95 * a), K.alpha(acc if sel else K.LINE, a), 7.0, 1.5 if sel else 1.0)
		K.text(self, K.tracked(), cr.position + Vector2(11.0, 17.0), str(WeaponCatalog.SLOT_NAMES[slot]), 8, K.alpha(K.DIM, a))
		K.text(self, K.display(), cr.position + Vector2(11.0, 35.0), str(part["name"]), 13, K.alpha(K.BONE if id != str(opts[0]) or sel else K.BONE.lerp(K.DIM, 0.6), a))
		# One pip per choice
		for o in opts.size():
			var on := str(opts[o]) == id
			draw_rect(Rect2(cr.end.x - 10.0 - 7.0 * float(opts.size() - o), cr.position.y + 11.0, 4.0, 4.0), K.alpha(acc if on else K.FAINT, (1.0 if on else 0.6) * a))
		if part.has("tint"):
			draw_rect(Rect2(cr.end.x - 24.0, cr.position.y + 25.0, 12.0, 12.0), K.alpha((part["tint"] as Color).lightened(0.15), a))
		_click_zones.append({"id": which + "_" + slot, "which": which, "slot": slot, "rect": cr})


func _arrow(r: Rect2, dir: float, id: String, lit: bool, acc: Color, a: float) -> void:
	var hov := _hover_zone == id
	K.plate(self, r, K.alpha(K.INK_3 if hov else K.INK, a), K.alpha(acc if lit or hov else K.LINE, a), 5.0, 1.0)
	var c := r.get_center()
	draw_colored_polygon(PackedVector2Array([c + Vector2(dir * 5.0, 0.0), c + Vector2(-dir * 3.5, -6.0), c + Vector2(-dir * 3.5, 6.0)]), K.alpha(K.BONE, a))
