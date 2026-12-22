extends RefCounted

## Nocturne's loadout. "choice" is what the loadout screen shows and remembers between
## sessions; "active" is what he actually took into the current mission (it goes in the save).

const PATH := "user://stasis_agent_loadout.json"

static var sidearm := "pistol"
## "" leaves the second slot empty.
static var longarm := "smg"
## Parts picked for every gun, fitted or not: {weapon_id: {slot: part}}.
static var builds: Dictionary = {}
static var active_guns: Array[String] = []
static var _loaded := false


static func load_choice() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		return
	var d := parsed as Dictionary
	var s := str(d.get("sidearm", sidearm))
	if WeaponCatalog.SIDEARMS.has(s):
		sidearm = s
	var l := str(d.get("longarm", longarm))
	if l.is_empty() or WeaponCatalog.LONGARMS.has(l):
		longarm = l
	builds = _clean_builds(d.get("builds", {}))


static func save_choice() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sidearm": sidearm, "longarm": longarm, "builds": builds}, "\t"))
		f.close()


static func fit_of(weapon_id: String) -> Dictionary:
	return builds.get(weapon_id, {}) as Dictionary


static func set_part(weapon_id: String, slot: String, part: String) -> void:
	var fit := fit_of(weapon_id).duplicate()
	fit[slot] = part
	builds[weapon_id] = WeaponCatalog.clean_fit(weapon_id, fit)


## Locks the choice in for this mission.
static func deploy() -> void:
	active_guns = [sidearm]
	if not longarm.is_empty():
		active_guns.append(longarm)
	WeaponCatalog.fitted = {}
	for g in active_guns:
		WeaponCatalog.fitted[g] = fit_of(g).duplicate()
	save_choice()


static func clear_active() -> void:
	active_guns = []
	WeaponCatalog.fitted = {}


static func export_active() -> Dictionary:
	return {"guns": active_guns.duplicate(), "fitted": WeaponCatalog.fitted.duplicate(true)}


static func import_active(raw: Variant) -> void:
	clear_active()
	if not (raw is Dictionary):
		return
	var guns: Variant = (raw as Dictionary).get("guns", [])
	if guns is Array:
		for g in (guns as Array):
			if WeaponCatalog.WEAPONS.has(str(g)) and active_guns.size() < 2 and not active_guns.has(str(g)):
				active_guns.append(str(g))
	WeaponCatalog.fitted = _clean_builds((raw as Dictionary).get("fitted", {}))


static func _clean_builds(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for g in (raw as Dictionary):
			if WeaponCatalog.WEAPONS.has(str(g)):
				out[str(g)] = WeaponCatalog.clean_fit(str(g), (raw as Dictionary)[g])
	return out
