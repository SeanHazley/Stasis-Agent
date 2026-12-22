class_name RunConfig
extends RefCounted

## Story-mission selection and Nocturne's look, kept across scene reloads (no autoload needed).

const CHAR_ORDER: Array[String] = ["vampire"]

const STORY_ORDER: Array[String] = ["story_penthouse", "story_citadel", "story_rooftops", "story_tomb"]

const STORY_LEVELS: Dictionary = {
	"story_penthouse": {
		"id": "story_penthouse",
		"mission_code": "MISSION 01",
		"name": "MISSION 01 // PENTHOUSE",
		"location": "STORY MODE // UPPER SPIRES SOVEREIGN GALA",
		"description": "Infiltrate a private gala at the top of an Upper Spires tower and climb it floor by floor: the ballroom, the grand staircase to the velvet gallery, the stairwell to the conservatory and its mezzanines, then the Host's Study. Steal the Vault Ledger and exfiltrate across the Skybridge to the helipad.",
		"accent": Color(0.92, 0.72, 0.36),
	},
	"story_citadel": {
		"id": "story_citadel",
		"mission_code": "MISSION 02",
		"name": "MISSION 02 // ASHEN CITADEL",
		"location": "STORY MODE // FORTRESS-MONASTERY AT DUSK",
		"description": "A quiet infiltration. Slip past patrols through the courtyard, chapel and scriptorium to take the Archive Cipher from the vault. Get seen and the bells ring: side gates drop and every room goes on alert.",
		"accent": Color(0.94, 0.56, 0.32),
	},
	"story_rooftops": {
		"id": "story_rooftops",
		"mission_code": "MISSION 03",
		"name": "MISSION 03 // MERIDIAN SKYLINE",
		"location": "STORY MODE // ROOFTOPS AT DAWN",
		"description": "Run the Meridian Skyline to the helipad across eleven rooftops. Time leap the gaps, climb ladders and fire escapes, cross on boards — and keep moving while squads pour out of the stairwells.",
		"accent": Color(0.46, 0.74, 0.98),
	},
	"story_tomb": {
		"id": "story_tomb",
		"mission_code": "MISSION 04",
		"name": "MISSION 04 // THE HOLLOW TOMB",
		"location": "STORY MODE // BURIAL GROUND AT MIDNIGHT",
		"description": "A lone mausoleum in an open field hides a stair down to a vast buried tomb. Fight the Syndicate's dig crews and the dead they woke, through the ossuary, the crypt and the Hall of the Buried Kings, to whatever is waiting in the pit.",
		"accent": Color(0.42, 0.90, 0.74),
	},
}

const CHARACTERS: Dictionary = {
	"vampire": {
		"id": "vampire",
		"name": "NOCTURNE",
		"role": "VAMPIRE NOIR OPERATIVE // HUMAN",
		"tagline": "Pale trenchcoat gunfighter built for precision headshots and slow-mo dives.",
		"description": "Our classic pale midnight-trenchcoat operative. Tailored storm collar, swept raven hair, and ice-cold precision under bullet time.",
		"accent": Color(0.84, 0.24, 0.26),
	},
}

const COAT_COLORS: Array[Dictionary] = [
	{"name": "Midnight Noir", "color": Color(0.19, 0.21, 0.25)},
	{"name": "Crimson Trench", "color": Color(0.36, 0.13, 0.14)},
	{"name": "Harbor Slate", "color": Color(0.22, 0.28, 0.32)},
	{"name": "Bone Ivory", "color": Color(0.64, 0.60, 0.54)},
	{"name": "Emerald Shadow", "color": Color(0.15, 0.26, 0.22)},
	{"name": "Wasteland Tan", "color": Color(0.44, 0.36, 0.27)},
	{"name": "Sovereign Gold", "color": Color(0.66, 0.52, 0.20), "requires_clear": true},
]

const TRIM_COLORS: Array[Dictionary] = [
	{"name": "Blood Crimson", "color": Color(0.48, 0.14, 0.14)},
	{"name": "Gilded Brass", "color": Color(0.62, 0.48, 0.22)},
	{"name": "Bio-Gel Cyan", "color": Color(0.18, 0.58, 0.62)},
	{"name": "Obsidian Matte", "color": Color(0.14, 0.15, 0.17)},
	{"name": "Royal Indigo", "color": Color(0.28, 0.22, 0.48)},
	{"name": "Ivory Silver", "color": Color(0.68, 0.70, 0.74)},
	{"name": "Stasis Gold", "color": Color(0.88, 0.70, 0.24), "requires_clear": true},
]

const SKIN_TONES: Array[Dictionary] = [
	{"name": "Porcelain", "color": Color(0.84, 0.70, 0.62)},
	{"name": "Warm Fair", "color": Color(0.78, 0.62, 0.52)},
	{"name": "Olive", "color": Color(0.68, 0.53, 0.42)},
	{"name": "Amber Brown", "color": Color(0.54, 0.39, 0.29)},
	{"name": "Deep Umber", "color": Color(0.38, 0.26, 0.20)},
]

const HAIR_STYLES: Array[Dictionary] = [
	{"id": "swept", "name": "Swept Noir"},
	{"id": "short", "name": "Close Crop"},
	{"id": "long", "name": "Long Layered"},
	{"id": "shaved", "name": "Shaved"},
]

const HAIR_COLORS: Array[Dictionary] = [
	{"name": "Raven Black", "color": Color(0.10, 0.11, 0.14)},
	{"name": "Chestnut", "color": Color(0.26, 0.16, 0.11)},
	{"name": "Ash Silver", "color": Color(0.56, 0.58, 0.62)},
	{"name": "Burnished Gold", "color": Color(0.58, 0.44, 0.22)},
	{"name": "Auburn Red", "color": Color(0.42, 0.16, 0.12)},
	{"name": "Frost White", "color": Color(0.78, 0.80, 0.84)},
]

const HEADGEAR_STYLES: Array[Dictionary] = [
	{"id": "none", "name": "Unmasked"},
	{"id": "shades", "name": "Sunglasses"},
	{"id": "mask", "name": "Tactical Mask"},
	{"id": "helmet", "name": "Visor Helmet"},
]

const OUTFIT_STYLES: Array[Dictionary] = [
	{"id": "trenchcoat", "name": "Long Trenchcoat"},
	{"id": "jacket", "name": "Field Jacket"},
	{"id": "enforcer", "name": "Armored Enforcer"},
]

static var selected_story_level: String = "story_penthouse"
static var selected_character: String = "vampire"
static var skip_menu_on_reload: bool = false
## Died to the boss: retry from the checkpoint at its door, not from the start of the mission.
static var retry_checkpoint: bool = false
## Retrying after dying: straight back in with the same guns, no briefing.
static var retry_run: bool = false
## Same, but stop at the loadout screen on the way.
static var retry_loadout: bool = false
static var intro_completed: bool = false

static var coat_idx: int = 0
static var trim_idx: int = 0
static var skin_idx: int = 1
static var hair_style_idx: int = 0
static var hair_color_idx: int = 0
static var headgear_idx: int = 1
static var outfit_idx: int = 0


static func get_story_spec(id: String = "") -> Dictionary:
	var sid := selected_story_level if id.is_empty() else id
	if STORY_LEVELS.has(sid):
		return STORY_LEVELS[sid]
	return STORY_LEVELS["story_penthouse"]


static func get_character_spec(char_id: String = "") -> Dictionary:
	var cid := selected_character if char_id.is_empty() else char_id
	if CHARACTERS.has(cid):
		return CHARACTERS[cid]
	return CHARACTERS["vampire"]


static func get_customization() -> Dictionary:
	var c_i := posmod(coat_idx, COAT_COLORS.size())
	var t_i := posmod(trim_idx, TRIM_COLORS.size())
	var s_i := posmod(skin_idx, SKIN_TONES.size())
	var hs_i := posmod(hair_style_idx, HAIR_STYLES.size())
	var hc_i := posmod(hair_color_idx, HAIR_COLORS.size())
	var hg_i := posmod(headgear_idx, HEADGEAR_STYLES.size())
	var o_i := posmod(outfit_idx, OUTFIT_STYLES.size())
	var cspec := get_character_spec()
	return {
		"character": str(cspec["id"]),
		"character_name": str(cspec["name"]),
		"character_role": str(cspec["role"]),
		"coat_idx": c_i,
		"coat_color": COAT_COLORS[c_i]["color"],
		"coat_name": str(COAT_COLORS[c_i]["name"]),
		"trim_idx": t_i,
		"trim_color": TRIM_COLORS[t_i]["color"],
		"trim_name": str(TRIM_COLORS[t_i]["name"]),
		"skin_idx": s_i,
		"skin_color": SKIN_TONES[s_i]["color"],
		"skin_name": str(SKIN_TONES[s_i]["name"]),
		"hair_style_idx": hs_i,
		"hair_style": str(HAIR_STYLES[hs_i]["id"]),
		"hair_style_name": str(HAIR_STYLES[hs_i]["name"]),
		"hair_color_idx": hc_i,
		"hair_color": HAIR_COLORS[hc_i]["color"],
		"hair_color_name": str(HAIR_COLORS[hc_i]["name"]),
		"headgear_idx": hg_i,
		"headgear": str(HEADGEAR_STYLES[hg_i]["id"]),
		"headgear_name": str(HEADGEAR_STYLES[hg_i]["name"]),
		"outfit_idx": o_i,
		"outfit_style": str(OUTFIT_STYLES[o_i]["id"]),
		"outfit_name": str(OUTFIT_STYLES[o_i]["name"]),
	}


static func export_customization_indices() -> Dictionary:
	return {
		"coat_idx": posmod(coat_idx, COAT_COLORS.size()),
		"trim_idx": posmod(trim_idx, TRIM_COLORS.size()),
		"skin_idx": posmod(skin_idx, SKIN_TONES.size()),
		"hair_style_idx": posmod(hair_style_idx, HAIR_STYLES.size()),
		"hair_color_idx": posmod(hair_color_idx, HAIR_COLORS.size()),
		"headgear_idx": posmod(headgear_idx, HEADGEAR_STYLES.size()),
		"outfit_idx": posmod(outfit_idx, OUTFIT_STYLES.size()),
	}


static func apply_customization_indices(data: Dictionary) -> void:
	if data.has("coat_idx"):
		coat_idx = posmod(int(data.get("coat_idx", 0)), COAT_COLORS.size())
	if data.has("trim_idx"):
		trim_idx = posmod(int(data.get("trim_idx", 0)), TRIM_COLORS.size())
	if data.has("skin_idx"):
		skin_idx = posmod(int(data.get("skin_idx", 1)), SKIN_TONES.size())
	if data.has("hair_style_idx"):
		hair_style_idx = posmod(int(data.get("hair_style_idx", 0)), HAIR_STYLES.size())
	if data.has("hair_color_idx"):
		hair_color_idx = posmod(int(data.get("hair_color_idx", 0)), HAIR_COLORS.size())
	if data.has("headgear_idx"):
		headgear_idx = posmod(int(data.get("headgear_idx", 0)), HEADGEAR_STYLES.size())
	if data.has("outfit_idx"):
		outfit_idx = posmod(int(data.get("outfit_idx", 0)), OUTFIT_STYLES.size())
