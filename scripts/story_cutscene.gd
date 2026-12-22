class_name StoryCutscene
extends Control

## Skippable pre-mission dialogue cutscene with dual side-by-side character portraits
## (Agent Nocturne on the left, Director Sand on the right), typewriter dialogue reveal,
## live voice-link waveform bars, and keyboard + clickable skip/advance controls.

signal cutscene_finished(skipped: bool)

const K := preload("res://scripts/ui_kit.gd")

const PORTRAIT_PATHS := {
	"nocturne": "res://assets/portraits/agent_nocturne.png",
	"sand": "res://assets/portraits/director_sand.png",
}

const SPEAKER_META := {
	"nocturne": {
		"name": "AGENT NOCTURNE",
		"role": "FIELD OPERATIVE · 01",
		"accent": Color(0.46, 0.90, 1.00),
		"side": "left",
	},
	"sand": {
		"name": "DIRECTOR SAND",
		"role": "MISSION DIRECTOR",
		"accent": Color(0.92, 0.72, 0.36),
		"side": "right",
	},
}

const MISSION4_DIALOGUE: Array[Dictionary] = [
	{
		"speaker": "sand",
		"line": "Syndicate dig crews have been working under an old burial ground for a month. Three nights ago they stopped answering their radios.",
		"voice": "m4_01",
	},
	{
		"speaker": "nocturne",
		"line": "There's one mausoleum in the middle of an empty field. Subtle.",
		"voice": "m4_02",
	},
	{
		"speaker": "sand",
		"line": "The stair is inside it. Some of the crew are still down there with rifles. The rest are still walking, and that is the problem.",
		"voice": "m4_03",
	},
	{
		"speaker": "nocturne",
		"line": "So aim for the head. And whatever woke them up?",
		"voice": "m4_04",
	},
	{
		"speaker": "sand",
		"line": "At the bottom. Put it back to sleep.",
		"voice": "m4_05",
	},
]

const MISSION3_DIALOGUE: Array[Dictionary] = [
	{
		"speaker": "sand",
		"line": "They've locked down the streets. Your ride is on the Meridian tower helipad — go over the top.",
		"voice": "m3_01",
	},
	{
		"speaker": "nocturne",
		"line": "Rooftops it is. Mind the gaps.",
		"voice": "m3_02",
	},
]

## Mission 02 briefing: short on purpose, this one is about the sneaking.
const MISSION2_DIALOGUE: Array[Dictionary] = [
	{
		"speaker": "sand",
		"line": "The ledger's encrypted. The cipher is in the archive vault under the Ashen Citadel — a monastery the Syndicate uses as a bank.",
		"voice": "m2_01",
	},
	{
		"speaker": "nocturne",
		"line": "Monks with rifles. Lovely.",
		"voice": "m2_02",
	},
	{
		"speaker": "sand",
		"line": "If they see you, they ring the bells and the whole citadel locks down. Stay in the shadows and you walk out with it.",
		"voice": "m2_03",
	},
]

## Placeholder Mission 01 opening dialogue — edit lines freely here.
const MISSION1_DIALOGUE: Array[Dictionary] = [
	{
		"speaker": "sand",
		"line": "You're in the back alley behind the tower, Nocturne. The Sovereign Gala is at the very top, and it's already underway.",
		"voice": "m1_01",
	},
	{
		"speaker": "nocturne",
		"line": "Syndicate guards in the loading yard. Doesn't look like a charity fundraiser.",
		"voice": "m1_02",
	},
	{
		"speaker": "sand",
		"line": "It isn't. There's a freight lift on the tower's south face that runs straight up to the sky dock. Get to it quietly.",
		"voice": "m1_03",
	},
	{
		"speaker": "sand",
		"line": "The Host keeps the Syndicate's black-budget Vault Ledger in his private study at the north end of the penthouse.",
		"voice": "m1_04",
	},
	{
		"speaker": "nocturne",
		"line": "Up the lift, through the ballroom, across the velvet gallery, claim the ledger. And extraction?",
		"voice": "m1_05",
	},
	{
		"speaker": "sand",
		"line": "The moment you lift that ledger, the penthouse lockdown trips. Our VTOL will hold on the Skybridge Helipad — cut through whoever gets in your way.",
		"voice": "m1_06",
	},
	{
		"speaker": "nocturne",
		"line": "Stasis link is green. Consider the ledger already ours, Director.",
		"voice": "m1_07",
	},
]

const CHARS_PER_SEC := 54.0
## Voiced lines: res://assets/voice/<voice>.ogg, played as each line opens.
const VOICE_DIR := "res://assets/voice/"
const VOICE_DB := -1.0

var active: bool = false
var _lines: Array[Dictionary] = []
var _mission_title: String = "MISSION 01 // PENTHOUSE"
var _line_idx: int = 0
var _reveal_chars: float = 0.0
var _clock: float = 0.0
var _open_t: float = 0.0
var _left_focus: float = 0.0
var _right_focus: float = 1.0
var _portraits: Dictionary = {}
var _click_zones: Array[Dictionary] = []
var _hover_zone: String = ""
var _last_blip_char: int = 0
var _last_usec: int = 0
var _start_frame: int = -1
var _vo: AudioStreamPlayer = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_portraits()
	_vo = AudioStreamPlayer.new()
	_vo.name = "VoiceOver"
	_vo.volume_db = VOICE_DB
	_vo.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_vo)


func _exit_tree() -> void:
	if _vo:
		_vo.stop()
		_vo.stream = null


## Plays the current line's recorded voice, if it has one.
func _play_voice() -> void:
	if _vo == null:
		return
	_vo.stop()
	if _line_idx < 0 or _line_idx >= _lines.size():
		return
	var clip := str(_lines[_line_idx].get("voice", ""))
	if clip.is_empty():
		return
	var path := VOICE_DIR + clip + ".ogg"
	if not ResourceLoader.exists(path):
		return
	_vo.stream = load(path) as AudioStream
	_vo.play()


func _current_line_voiced() -> bool:
	return _vo != null and _vo.playing


func _load_portraits() -> void:
	for key in PORTRAIT_PATHS.keys():
		var res_path: String = str(PORTRAIT_PATHS[key])
		var tex: Texture2D = null
		if ResourceLoader.exists(res_path):
			var loaded: Resource = load(res_path)
			if loaded is Texture2D:
				tex = loaded as Texture2D
		if tex == null:
			var abs_path: String = ProjectSettings.globalize_path(res_path)
			if FileAccess.file_exists(abs_path):
				var img := Image.new()
				if img.load(abs_path) == OK:
					tex = ImageTexture.create_from_image(img)
		if tex != null:
			_portraits[key] = tex


func start(lines: Array = MISSION1_DIALOGUE, mission_title: String = "MISSION 01 // PENTHOUSE") -> void:
	_lines.clear()
	for entry in lines:
		if entry is Dictionary:
			_lines.append((entry as Dictionary).duplicate(true))
	if _lines.is_empty():
		finish(true)
		return
	if _portraits.size() < PORTRAIT_PATHS.size():
		_load_portraits()
	_mission_title = mission_title
	_line_idx = 0
	_reveal_chars = 0.0
	_open_t = 0.0
	_last_blip_char = 0
	_hover_zone = ""
	var first_spk := get_current_speaker()
	_left_focus = 1.0 if first_spk == "nocturne" else 0.0
	_right_focus = 1.0 if first_spk == "sand" else 0.0
	active = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_last_usec = Time.get_ticks_usec()
	_start_frame = Engine.get_process_frames()
	_play_sfx("tag", 0.96, -10.0)
	_play_voice()
	queue_redraw()


func is_active() -> bool:
	return active


func get_line_index() -> int:
	return _line_idx


func get_line_count() -> int:
	return _lines.size()


func get_current_speaker() -> String:
	if _line_idx < 0 or _line_idx >= _lines.size():
		return "sand"
	return str(_lines[_line_idx].get("speaker", "sand"))


func is_line_fully_revealed() -> bool:
	if _line_idx < 0 or _line_idx >= _lines.size():
		return true
	var full_text := str(_lines[_line_idx].get("line", ""))
	return int(_reveal_chars) >= full_text.length()


func advance() -> void:
	if not active:
		return
	if _line_idx < 0 or _line_idx >= _lines.size():
		finish(false)
		return
	var full_text := str(_lines[_line_idx].get("line", ""))
	if int(_reveal_chars) < full_text.length():
		_reveal_chars = float(full_text.length())
		_play_sfx("tag", 1.25, -15.0)
		queue_redraw()
		return
	if _line_idx + 1 < _lines.size():
		_line_idx += 1
		_reveal_chars = 0.0
		_last_blip_char = 0
		_play_sfx("tag", 1.08 if get_current_speaker() == "nocturne" else 0.88, -11.0)
		_play_voice()
		queue_redraw()
	else:
		finish(false)


func skip() -> void:
	if not active:
		return
	finish(true)


func finish(skipped: bool) -> void:
	if not active:
		return
	active = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_zone = ""
	if _vo:
		_vo.stop()
	_play_sfx("tag", 1.32 if not skipped else 0.82, -9.0)
	queue_redraw()
	cutscene_finished.emit(skipped)


func _play_sfx(clip: String, pitch: float, db: float) -> void:
	if is_inside_tree():
		AudioFx.play_2d(self, clip, db, pitch, false)


func _process(_delta: float) -> void:
	if not active:
		return
	var now := Time.get_ticks_usec()
	var dt := 0.016
	if _last_usec > 0:
		dt = clampf(float(now - _last_usec) / 1000000.0, 0.001, 0.05)
	_last_usec = now
	_clock += dt
	_open_t = minf(_open_t + dt, 1.0)

	var spk := get_current_speaker()
	var tgt_l := 1.0 if spk == "nocturne" else 0.0
	var tgt_r := 1.0 if spk == "sand" else 0.0
	var blend := 1.0 - exp(-10.0 * dt)
	_left_focus = lerpf(_left_focus, tgt_l, blend)
	_right_focus = lerpf(_right_focus, tgt_r, blend)

	if _line_idx >= 0 and _line_idx < _lines.size():
		var full_text := str(_lines[_line_idx].get("line", ""))
		if int(_reveal_chars) < full_text.length():
			_reveal_chars = minf(float(full_text.length()), _reveal_chars + CHARS_PER_SEC * dt)
			var cur_i := int(_reveal_chars)
			if cur_i - _last_blip_char >= 6 and not _current_line_voiced():
				_last_blip_char = cur_i
				_play_sfx("tag", 1.52 if spk == "nocturne" else 1.18, -24.0)
	queue_redraw()


func _mark_input_handled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not active:
		return
	if Engine.get_process_frames() == _start_frame:
		_mark_input_handled()
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var k := ke.keycode
			if k == KEY_ESCAPE or k == KEY_TAB or k == KEY_X:
				_mark_input_handled()
				skip()
				return
			if k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_E or k == KEY_RIGHT:
				_mark_input_handled()
				advance()
				return
		# Swallow all other gameplay keys while cutscene is active
		_mark_input_handled()
		return

	if event is InputEventMouseMotion:
		var mpos := (event as InputEventMouseMotion).position
		var found := ""
		for z in _click_zones:
			if (z["rect"] as Rect2).has_point(mpos):
				found = str(z["id"])
				break
		if found != _hover_zone:
			_hover_zone = found
			queue_redraw()
		_mark_input_handled()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var mpos := mb.position
			for z in _click_zones:
				if (z["rect"] as Rect2).has_point(mpos):
					_mark_input_handled()
					var act := str(z.get("action", "advance"))
					if act == "skip":
						skip()
					else:
						advance()
					return
			_mark_input_handled()
			advance()
			return
		_mark_input_handled()


func _draw() -> void:
	if not active or _lines.is_empty():
		return
	_click_zones.clear()
	var w := size.x
	var h := size.y
	var a := clampf(_open_t / 0.35, 0.0, 1.0)
	a = a * a * (3.0 - 2.0 * a)

	# Atmospheric ink vignette & cinematic letterbox bars preserving the 3D Gala terrace view.
	var bar_h := clampf(h * 0.075, 52.0, 74.0)
	K.v_gradient(self, Rect2(0.0, h * 0.42, w, h * 0.58), K.alpha(K.INK, 0.0), K.alpha(K.INK, 0.88 * a), 18)
	draw_rect(Rect2(0.0, 0.0, w, bar_h), K.alpha(K.INK, 0.94 * a))
	draw_rect(Rect2(0.0, h - bar_h, w, bar_h), K.alpha(K.INK, 0.94 * a))
	draw_line(Vector2(0.0, bar_h), Vector2(w, bar_h), K.alpha(K.CHRONO, 0.28 * a), 1.0)
	draw_line(Vector2(0.0, h - bar_h), Vector2(w, h - bar_h), K.alpha(K.LINE, 1.2 * a), 1.0)

	# Top encrypted comms header + clickable SKIP button
	var pulse := 0.55 + 0.45 * sin(_clock * 5.2)
	K.diamond(self, Vector2(36.0, bar_h * 0.5), 4.0, K.alpha(K.CHRONO, (0.65 + 0.35 * pulse) * a))
	K.text(self, K.tracked(), Vector2(50.0, bar_h * 0.5 + 4.0), "STASIS COMMS LINK  //  %s" % _mission_title, 10, K.alpha(K.BONE, 0.90 * a))

	var skip_w := 178.0
	var skip_h := 32.0
	var skip_r := Rect2(w - 32.0 - skip_w, (bar_h - skip_h) * 0.5, skip_w, skip_h)
	var skip_hov := _hover_zone == "cutscene_skip_top"
	K.plate(self, skip_r, K.alpha(K.INK_3 if skip_hov else K.INK_2, 0.94 * a), K.alpha(K.BONE if skip_hov else K.BRASS, 0.88 * a), 6.0, 1.2)
	K.text(self, K.tracked(), Vector2(skip_r.position.x + 14.0, skip_r.position.y + 20.5), "SKIP CUTSCENE", 10, K.alpha(K.BONE, a))
	K.keycap(self, Vector2(skip_r.end.x - 42.0, skip_r.position.y + 20.5), "ESC", 9, K.alpha(K.BRASS, a))
	_click_zones.append({"id": "cutscene_skip_top", "action": "skip", "rect": skip_r})

	# Dialogue panel geometry (bottom center, cleanly above the bottom letterbox bar)
	var dlg_w := clampf(w - 140.0, 560.0, 960.0)
	var dlg_h := clampf(h * 0.19, 146.0, 174.0)
	var dlg_x := (w - dlg_w) * 0.5
	var dlg_y := h - bar_h - dlg_h - 18.0
	var dlg_r := Rect2(dlg_x, dlg_y, dlg_w, dlg_h)

	# Dual character portrait geometry: Left = Agent Nocturne, Right = Director Sand
	var max_ph := maxf(220.0, dlg_y - bar_h - 46.0)
	var ph := clampf(h * 0.42, 230.0, minf(390.0, max_ph))
	var pw := ph * 0.74
	var side_pad := clampf(w * 0.045, 36.0, 84.0)
	var base_py := dlg_y - ph - 14.0

	var left_rect := Rect2(side_pad, base_py - _left_focus * 8.0, pw, ph)
	var right_rect := Rect2(w - side_pad - pw, base_py - _right_focus * 8.0, pw, ph)
	_draw_portrait_card(left_rect, "nocturne", _left_focus, a)
	_draw_portrait_card(right_rect, "sand", _right_focus, a)

	# Center dialogue plate
	var spk := get_current_speaker()
	var meta: Dictionary = SPEAKER_META.get(spk, SPEAKER_META["sand"])
	var spk_name := str(meta.get("name", "DIRECTOR SAND"))
	var spk_role := str(meta.get("role", "MISSION DIRECTOR"))
	var acc: Color = meta.get("accent", K.BRASS)

	K.plate(self, dlg_r, K.alpha(K.INK, 0.92 * a), K.alpha(acc, 0.82 * a), 12.0, 1.5)
	draw_rect(Rect2(dlg_r.position.x, dlg_r.position.y + 12.0, 4.0, dlg_r.size.y - 12.0), K.alpha(acc, a))

	# Speaker badge & line progress counter
	var header_y := dlg_r.position.y + 28.0
	K.text_shadow(self, K.display(), Vector2(dlg_r.position.x + 24.0, header_y), spk_name, 19, K.alpha(acc, a))
	var nw := K.text_w(K.display(), spk_name, 19)
	K.diamond(self, Vector2(dlg_r.position.x + 24.0 + nw + 12.0, header_y - 6.0), 3.0, K.alpha(K.DIM, a))
	K.text(self, K.tracked(), Vector2(dlg_r.position.x + 24.0 + nw + 24.0, header_y - 1.0), spk_role, 9, K.alpha(K.DIM, a))

	var cnt_str := "%02d / %02d" % [_line_idx + 1, _lines.size()]
	draw_string(K.mono(), Vector2(dlg_r.position.x, header_y - 1.0), cnt_str, HORIZONTAL_ALIGNMENT_RIGHT, dlg_r.size.x - 24.0, 11, K.alpha(K.DIM, a))

	# Segmented dialogue progress bar
	var seg_x := dlg_r.position.x + 24.0
	var seg_y := dlg_r.position.y + 39.0
	var seg_total_w := dlg_r.size.x - 48.0
	var seg_gap := 4.0
	var seg_w := (seg_total_w - seg_gap * float(maxi(_lines.size() - 1, 0))) / float(maxi(_lines.size(), 1))
	for si in _lines.size():
		var sr := Rect2(seg_x + float(si) * (seg_w + seg_gap), seg_y, seg_w, 2.0)
		var sc := acc if si == _line_idx else (K.alpha(K.BONE, 0.45) if si < _line_idx else K.alpha(K.FAINT, 0.45))
		draw_rect(sr, K.alpha(sc, a))

	# Dialogue body with typewriter reveal
	var full_line := str(_lines[_line_idx].get("line", ""))
	var shown_n := clampi(int(_reveal_chars), 0, full_line.length())
	var visible_text := full_line.substr(0, shown_n)
	var typing := shown_n < full_line.length()
	var body_y := dlg_r.position.y + 68.0
	K.paragraph(self, K.display(), Vector2(dlg_r.position.x + 24.0, body_y), visible_text, 16, K.alpha(K.BONE, a), dlg_r.size.x - 48.0, 22.0, 3)

	# Bottom-right advance / next button inside dialogue box
	var is_last := (_line_idx >= _lines.size() - 1) and not typing
	var next_lbl := "BEGIN MISSION" if is_last else ("CONTINUE" if not typing else "COMPLETE LINE")
	var next_w := 196.0 if is_last else 174.0
	var next_h := 30.0
	var next_r := Rect2(dlg_r.end.x - 20.0 - next_w, dlg_r.end.y - 12.0 - next_h, next_w, next_h)
	var next_hov := _hover_zone == "cutscene_next"
	K.plate(self, next_r, K.alpha(acc.darkened(0.48 if next_hov else 0.64), 0.94 * a), K.alpha(acc, (0.75 + 0.25 * pulse) * a), 6.0, 1.2)
	K.text(self, K.tracked(), Vector2(next_r.position.x + 12.0, next_r.position.y + 19.5), next_lbl, 9, K.alpha(K.BONE, a))
	K.keycap(self, Vector2(next_r.end.x - 54.0, next_r.position.y + 19.5), "SPACE", 8, K.alpha(K.BONE, a))
	_click_zones.append({"id": "cutscene_next", "action": "advance", "rect": next_r})

	# Bottom letterbox control hints
	K.key_row(
		self,
		w * 0.5,
		h - bar_h * 0.42,
		[["SPACE / CLICK", "NEXT"], ["ESC / TAB", "SKIP CUTSCENE"]],
		K.alpha(K.BONE, a),
		K.alpha(K.DIM, a),
		10
	)


func _draw_portrait_card(rect: Rect2, speaker_id: String, focus: float, a: float) -> void:
	var meta: Dictionary = SPEAKER_META.get(speaker_id, SPEAKER_META["sand"])
	var spk_name := str(meta.get("name", speaker_id.to_upper()))
	var spk_role := str(meta.get("role", ""))
	var acc: Color = meta.get("accent", K.CHRONO)

	var bright := lerpf(0.42, 1.0, focus)
	var border_col := K.LINE.lerp(acc, focus)
	var plate_bg := K.alpha(K.INK, lerpf(0.78, 0.94, focus) * a)

	# Outer chamfered portrait housing
	K.plate(self, rect, plate_bg, K.alpha(border_col, lerpf(0.65, 0.96, focus) * a), 12.0, 1.2 + focus * 0.8)
	if focus > 0.25:
		K.brackets(self, rect.grow(4.0), K.alpha(acc, 0.65 * focus * a), 14.0, 1.6)

	# Inner portrait image area
	var footer_h := 54.0
	var img_r := Rect2(rect.position.x + 6.0, rect.position.y + 6.0, rect.size.x - 12.0, rect.size.y - footer_h - 10.0)
	draw_rect(img_r, K.alpha(K.INK_2, a))

	var tex: Texture2D = _portraits.get(speaker_id, null) as Texture2D
	if tex != null:
		var tsize := tex.get_size()
		if tsize.x > 1.0 and tsize.y > 1.0:
			# Cover-crop cleanly preserving aspect ratio, biased slightly toward head/eyes.
			var target_ratio := img_r.size.x / maxf(img_r.size.y, 1.0)
			var src_ratio := tsize.x / tsize.y
			var src_rect := Rect2(Vector2.ZERO, tsize)
			if src_ratio > target_ratio:
				var keep_w := tsize.y * target_ratio
				src_rect = Rect2((tsize.x - keep_w) * 0.5, 0.0, keep_w, tsize.y)
			else:
				var keep_h := tsize.x / target_ratio
				src_rect = Rect2(0.0, (tsize.y - keep_h) * 0.18, tsize.x, keep_h)
			draw_texture_rect_region(tex, img_r, src_rect, Color(bright, bright, bright, a))
	else:
		# Clean noir fallback emblem if portrait image is missing
		var c := img_r.get_center()
		draw_circle(c, 34.0, K.alpha(K.INK, a))
		draw_arc(c, 34.0, 0.0, TAU, 36, K.alpha(acc, bright * a), 1.8, true)
		K.text(self, K.display(), Vector2(c.x - 30.0, c.y + 10.0), spk_name.substr(0, 1), 30, K.alpha(K.BONE, bright * a), HORIZONTAL_ALIGNMENT_CENTER, 60.0)

	# Subtle gradient into nameplate + comms scanline sheen
	K.v_gradient(self, Rect2(img_r.position.x, img_r.end.y - 36.0, img_r.size.x, 36.0), K.alpha(K.INK, 0.0), K.alpha(K.INK, 0.85 * a), 8)
	if focus > 0.35:
		var scan_y := img_r.position.y + fmod(_clock * 46.0, img_r.size.y)
		draw_line(Vector2(img_r.position.x, scan_y), Vector2(img_r.end.x, scan_y), K.alpha(acc, 0.16 * focus * a), 1.5)

	# Live speaking badge + animated 8-bar comms EQ inside top corner of active portrait
	if focus > 0.30:
		var live_r := Rect2(img_r.position.x + 8.0, img_r.position.y + 8.0, 74.0, 18.0)
		K.plate(self, live_r, K.alpha(K.INK, 0.84 * focus * a), K.alpha(acc, 0.78 * focus * a), 4.0, 1.0)
		K.diamond(self, Vector2(live_r.position.x + 10.0, live_r.get_center().y), 2.8, K.alpha(acc, focus * a))
		K.text(self, K.tracked(), Vector2(live_r.position.x + 18.0, live_r.position.y + 12.5), "ACTIVE", 8, K.alpha(K.BONE, focus * a))

		var eq_x := img_r.end.x - 42.0
		var eq_base_y := img_r.end.y - 8.0
		var talking := not is_line_fully_revealed()
		for bi in 7:
			var wave := 0.35 + 0.65 * absf(sin(_clock * (11.0 + float(bi) * 1.9) + float(bi) * 0.8)) if talking else (0.18 + 0.14 * absf(sin(_clock * 3.0 + float(bi))))
			var bh := 4.0 + wave * 14.0
			draw_rect(Rect2(eq_x + float(bi) * 5.0, eq_base_y - bh, 3.0, bh), K.alpha(acc, 0.85 * focus * a))

	# Portrait footer nameplate
	var foot_y := img_r.end.y + 6.0
	draw_line(Vector2(rect.position.x + 8.0, foot_y), Vector2(rect.end.x - 8.0, foot_y), K.alpha(border_col, 0.55 * a), 1.0)
	K.text_shadow(self, K.display(), Vector2(rect.position.x + 12.0, foot_y + 21.0), spk_name, 14, K.alpha(K.BONE.lerp(acc, focus * 0.25), bright * a))
	K.text(self, K.tracked(), Vector2(rect.position.x + 12.0, foot_y + 36.0), spk_role, 8, K.alpha(acc if focus > 0.4 else K.DIM, lerpf(0.6, 0.95, focus) * a))
