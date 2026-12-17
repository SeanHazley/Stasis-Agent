class_name UIKit
extends RefCounted

## Shared visual language for every 2D surface in Stasis Agent.
##
## The look is a "field chronometer": ink-black instrument plates with
## chamfered corners, bone-white type, brass index numerals and tick rulers,
## and a single hot signal colour reserved for things that need action now.
## Temporal effects (focus, leap, time stop) always read in chrono cyan.

const INK := Color(0.030, 0.035, 0.045)
const INK_2 := Color(0.070, 0.078, 0.094)
const INK_3 := Color(0.115, 0.125, 0.145)
const LINE := Color(0.82, 0.80, 0.72, 0.22)
const BONE := Color(0.94, 0.91, 0.84)
const DIM := Color(0.60, 0.61, 0.60)
const FAINT := Color(0.40, 0.42, 0.43)
const BRASS := Color(0.87, 0.69, 0.38)
const SIGNAL := Color(1.00, 0.37, 0.22)
const CHRONO := Color(0.46, 0.90, 1.00)
const GEL := Color(0.42, 0.98, 0.80)
const OK := Color(0.52, 0.94, 0.66)

## Keyboard / mouse reference shared by the main menu and the pause menu.
const CONTROL_ROWS: Array = [
	["WASD", "MOVE"], ["SHIFT", "SPRINT"], ["C", "CROUCH  ·  SILENT MOVEMENT"],
	["LMB", "FIRE"], ["RMB", "AIM"], ["R", "RELOAD"], ["MMB", "SWAP SHOULDER"],
	["E", "MELEE / TAKEDOWN  ·  PICK UP GUN"], ["Q", "TAKE / LEAVE COVER"],
	["SPACE", "TIME LEAP  —  STOP TIME, THEN DIVE"], ["X", "DEAD-EYE FOCUS (HOLD)"],
	["ALT", "MARK TARGET"], ["CTRL", "EXECUTE MARKED TARGETS"],
	["1–2 / WHEEL", "SWITCH GUN"], ["TAB / B", "ARMORY & POWERS"], ["F5", "QUICK SAVE"], ["ESC", "PAUSE"],
]

const _DISPLAY_FONT_PATH := "res://assets/fonts/Oxanium-SemiBold.ttf"
const _MONO_FONT_PATH := "res://assets/fonts/ShareTechMono-Regular.ttf"

static var _display_base: Font = null
static var _display: Font = null
static var _display_tracked: Font = null
static var _display_wide: Font = null
static var _mono: Font = null


static func _system(names: PackedStringArray, weight: int) -> Font:
	var f := SystemFont.new()
	f.font_names = names
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.fallbacks = [ThemeDB.fallback_font]
	return f


static func _load_bundled(path: String, fallback: Font) -> Font:
	if ResourceLoader.exists(path):
		var loaded := load(path) as Font
		if loaded != null:
			return loaded
	return fallback


static func _variant(base: Font, spacing: int, weight: int = 0) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	if weight > 0:
		var ts := TextServerManager.get_primary_interface()
		var tag := ts.name_to_tag("wght") if ts != null else 0x77676874
		fv.variation_opentype = {tag: weight}
	return fv


static func _display_root() -> Font:
	if _display_base == null:
		var fb := _system(PackedStringArray(["Bahnschrift", "DIN Condensed", "Oswald", "Roboto Condensed", "Arial Narrow"]), 600)
		_display_base = _load_bundled(_DISPLAY_FONT_PATH, fb)
	return _display_base


## Tactical Sci-Fi Noir geometric display face (Oxanium) for names and headings.
static func display() -> Font:
	if _display == null:
		_display = _variant(_display_root(), 0, 650)
	return _display


## Same face with open letter spacing for small caps labels.
static func tracked() -> Font:
	if _display_tracked == null:
		_display_tracked = _variant(_display_root(), 2, 600)
	return _display_tracked


## Bold wide spacing for titles and banners.
static func wide() -> Font:
	if _display_wide == null:
		_display_wide = _variant(_display_root(), 4, 700)
	return _display_wide


## Tabular technical monospace (Share Tech Mono) for every number & keycap.
static func mono() -> Font:
	if _mono == null:
		var fb := _system(PackedStringArray(["Cascadia Mono", "Consolas", "JetBrains Mono", "Menlo", "DejaVu Sans Mono", "monospace"]), 600)
		_mono = _load_bundled(_MONO_FONT_PATH, fb)
	return _mono


static func alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


static func text_w(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Draws a string with its baseline at pos.
static func text(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(font, pos, s, align, width, size, col)


## Draws a string centred on x across the given width, with a soft drop shadow.
static func text_shadow(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(font, pos + Vector2(0, 2), s, align, width, size, Color(0, 0, 0, 0.55 * col.a))
	ci.draw_string(font, pos, s, align, width, size, col)


## Rectangle with the top-left and bottom-right corners cut at 45 degrees.
static func chamfer_points(r: Rect2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(r.size.x, r.size.y) * 0.5)
	return PackedVector2Array([
		Vector2(r.position.x + c, r.position.y),
		Vector2(r.end.x, r.position.y),
		Vector2(r.end.x, r.end.y - c),
		Vector2(r.end.x - c, r.end.y),
		Vector2(r.position.x, r.end.y),
		Vector2(r.position.x, r.position.y + c),
	])


static func plate(ci: CanvasItem, r: Rect2, fill: Color, border := Color(0, 0, 0, 0), cut := 10.0, width := 1.2) -> void:
	var pts := chamfer_points(r, cut)
	ci.draw_colored_polygon(pts, fill)
	if border.a > 0.001:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, border, width, true)


## Small square brackets on each corner, used to frame a focused element.
static func brackets(ci: CanvasItem, r: Rect2, col: Color, arm := 8.0, width := 1.5) -> void:
	var p := r.position
	var e := r.end
	ci.draw_line(p, p + Vector2(arm, 0), col, width)
	ci.draw_line(p, p + Vector2(0, arm), col, width)
	ci.draw_line(Vector2(e.x, p.y), Vector2(e.x - arm, p.y), col, width)
	ci.draw_line(Vector2(e.x, p.y), Vector2(e.x, p.y + arm), col, width)
	ci.draw_line(Vector2(p.x, e.y), Vector2(p.x + arm, e.y), col, width)
	ci.draw_line(Vector2(p.x, e.y), Vector2(p.x, e.y - arm), col, width)
	ci.draw_line(e, e - Vector2(arm, 0), col, width)
	ci.draw_line(e, e - Vector2(0, arm), col, width)


## Horizontal tick ruler; every major-th tick is taller.
static func ruler(ci: CanvasItem, from: Vector2, length: float, count: int, col: Color, major := 5, tick := 4.0) -> void:
	ci.draw_line(from, from + Vector2(length, 0), col, 1.0)
	if count < 1:
		return
	for i in count + 1:
		var x := from.x + length * float(i) / float(count)
		var t := tick * (2.0 if i % major == 0 else 1.0)
		ci.draw_line(Vector2(x, from.y), Vector2(x, from.y - t), col, 1.0)


static func diamond(ci: CanvasItem, c: Vector2, r: float, col: Color, filled := true) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, col, 1.4, true)


## A key cap such as [CTRL]; returns its width so callers can lay out rows.
static func keycap(ci: CanvasItem, pos: Vector2, key: String, size := 11, col := BONE, h := 18.0) -> float:
	var f := mono()
	var tw := text_w(f, key, size)
	var w := maxf(h, tw + 10.0)
	var r := Rect2(pos.x, pos.y - h + 4.0, w, h)
	ci.draw_rect(r, alpha(INK, 0.85))
	ci.draw_rect(r, alpha(col, 0.70), false, 1.0)
	ci.draw_line(Vector2(r.position.x + 1, r.end.y - 1), Vector2(r.end.x - 1, r.end.y - 1), alpha(col, 0.9), 2.0)
	ci.draw_string(f, Vector2(r.position.x, pos.y - 1.0), key, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)
	return w


## Key cap followed by a label; returns the total width.
static func key_hint(ci: CanvasItem, pos: Vector2, key: String, label: String, col := BONE, label_col := DIM, size := 11) -> float:
	var kw := keycap(ci, pos, key, size - 1, col)
	var f := tracked()
	ci.draw_string(f, Vector2(pos.x + kw + 6.0, pos.y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, label_col)
	return kw + 6.0 + text_w(f, label, size)


static func key_hint_width(key: String, label: String, size := 11) -> float:
	return maxf(18.0, text_w(mono(), key, size - 1) + 10.0) + 6.0 + text_w(tracked(), label, size)


## Lays out several key hints centred on cx; items are [key, label] pairs.
static func key_row(ci: CanvasItem, cx: float, y: float, items: Array, col := BONE, label_col := DIM, size := 11, gap := 22.0) -> void:
	var total := 0.0
	for it in items:
		total += key_hint_width(str(it[0]), str(it[1]), size)
	total += gap * float(maxi(items.size() - 1, 0))
	var x := cx - total * 0.5
	for it in items:
		x += key_hint(ci, Vector2(x, y), str(it[0]), str(it[1]), col, label_col, size) + gap


## Arc gauge running clockwise from start_ang through sweep, filled to pct.
static func arc_gauge(ci: CanvasItem, c: Vector2, r: float, start_ang: float, sweep: float, pct: float, col: Color, width := 4.0, track := Color(1, 1, 1, 0.08)) -> void:
	ci.draw_arc(c, r, start_ang, start_ang + sweep, 48, track, width, true)
	var p := clampf(pct, 0.0, 1.0)
	if p > 0.002:
		ci.draw_arc(c, r, start_ang, start_ang + sweep * p, maxi(4, int(48.0 * p)), col, width, true)


## Soft horizontal gradient band drawn with stacked rects (no textures needed).
static func h_gradient(ci: CanvasItem, r: Rect2, col_left: Color, col_right: Color, _steps := 0) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	ci.draw_polygon(pts, PackedColorArray([col_left, col_right, col_right, col_left]))


static func v_gradient(ci: CanvasItem, r: Rect2, col_top: Color, col_bottom: Color, _steps := 0) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	ci.draw_polygon(pts, PackedColorArray([col_top, col_top, col_bottom, col_bottom]))


static func wrap_text(s: String, font: Font, size: int, max_w: float) -> PackedStringArray:
	var words := s.split(" ", false)
	var lines := PackedStringArray()
	var cur := ""
	for w in words:
		var trial := w if cur.is_empty() else cur + " " + w
		if cur.is_empty() or text_w(font, trial, size) <= max_w:
			cur = trial
		else:
			lines.append(cur)
			cur = w
	if not cur.is_empty():
		lines.append(cur)
	return lines


## Draws wrapped paragraph text; returns the y below the last line.
static func paragraph(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, max_w: float, line_h := 0.0, max_lines := 99) -> float:
	var lh := line_h if line_h > 0.0 else float(size) * 1.4
	var y := pos.y
	var lines := wrap_text(s, font, size, max_w)
	for i in mini(lines.size(), max_lines):
		var ln := lines[i]
		if i == max_lines - 1 and lines.size() > max_lines:
			ln += " …"
		ci.draw_string(font, Vector2(pos.x, y), ln, HORIZONTAL_ALIGNMENT_LEFT, max_w, size, col)
		y += lh
	return y


## Section label: brass index numeral, tracked caption and a hairline.
static func section(ci: CanvasItem, pos: Vector2, width: float, index: String, caption: String, col := DIM) -> void:
	var x := pos.x
	if not index.is_empty():
		ci.draw_string(mono(), pos, index, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, BRASS)
		x += text_w(mono(), index, 10) + 8.0
	ci.draw_string(tracked(), Vector2(x, pos.y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
	var lx := x + text_w(tracked(), caption, 10) + 10.0
	if lx < pos.x + width:
		ci.draw_line(Vector2(lx, pos.y - 4.0), Vector2(pos.x + width, pos.y - 4.0), LINE, 1.0)


## Bio-gel vial glyph.
static func gel_icon(ci: CanvasItem, c: Vector2, r: float, glow := 0.0) -> void:
	if glow > 0.01:
		ci.draw_circle(c, r * (1.6 + glow * 0.6), alpha(GEL, 0.18 * glow))
	var body := Rect2(c.x - r * 0.48, c.y - r * 0.55, r * 0.96, r * 1.35)
	ci.draw_rect(body, alpha(GEL, 0.22))
	ci.draw_rect(Rect2(body.position.x, body.position.y + body.size.y * 0.42, body.size.x, body.size.y * 0.58), GEL)
	ci.draw_rect(body, BONE, false, 1.2)
	ci.draw_rect(Rect2(c.x - r * 0.62, c.y - r * 0.85, r * 1.24, r * 0.30), BRASS)


## Thousands separator for scores.
static func group_digits(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
