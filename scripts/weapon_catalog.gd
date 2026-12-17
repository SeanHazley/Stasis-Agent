class_name WeaponCatalog
extends RefCounted

## Complete catalog of buyable weapons, Chrono Leap powers, and suit enhancements.

const WEAPON_ORDER: Array[String] = [
	"pistol",
	"smg",
	"shotgun",
	"magnum",
	"rifle",
	"coilgun",
]

const WEAPONS: Dictionary = {
	"pistol": {
		"id": "pistol",
		"slot": 1,
		"name": "92FS-SD SUPPRESSED PISTOL",
		"short_name": "92FS-SD",
		"subtitle": "Suppressed 9mm sidearm. Shots and kills with it make no noise.",
		"suppressed": true,
		"cost": 0,
		"damage": 35.0,
		"pellets": 1,
		"spread": 0.0,
		"cooldown": 0.20,
		"auto": false,
		"range": 90.0,
		"mag_size": 15,
		"reserve_max": 60,
		"reload_time": 1.35,
		"execute_bonus": 0.0,
		"gauge_mult": 1.0,
		"tracer_color": Color(1.0, 0.90, 0.68),
		"tracer_width": 0.012,
		"pitch": 1.0,
		"recoil": 1.0,
		"tips": [
			"Fitted with a subsonic suppressor: guards never hear it fire, and a target dropped with it falls silently. Only a guard you wound and fail to kill will raise the alarm.",
			"Reliable semi-automatic sidearm issued to tactical operatives. Offers crisp sight recovery and pinpoint first-shot accuracy even while diving through the air.",
			"Aim for the head to instantly eliminate targets and refill a large chunk of your Stasis meter. Four lethal kills fill the Execute gauge.",
			"In Time Leap (Time-Stop Dive), the 92FS maintains zero spread, letting you chain sequential headshots before touching the floor."
		],
		"upgrades": [
			{"id": "pistol_hp", "name": "HOLLOW-POINT ROUNDS", "cost": 1, "desc": "Increases body damage by +25% and boosts Adrenaline gained on hit."},
			{"id": "pistol_match", "name": "MATCH-GRADE TRIGGER", "cost": 2, "desc": "Reduces firing cooldown by 25% for faster follow-up shots."}
		]
	},
	"smg": {
		"id": "smg",
		"slot": 2,
		"name": "VX-9 SMG",
		"short_name": "VX-9 SMG",
		"subtitle": "Compact full-auto submachine gun for airborne fire. Loud: shots carry.",
		"cost": 2,
		"damage": 24.0,
		"pellets": 1,
		"spread": 1.35,
		"cooldown": 0.085,
		"auto": true,
		"range": 78.0,
		"mag_size": 30,
		"reserve_max": 180,
		"reload_time": 1.65,
		"execute_bonus": 0.0,
		"gauge_mult": 1.05,
		"tracer_color": Color(1.0, 0.84, 0.48),
		"tracer_width": 0.010,
		"pitch": 1.18,
		"recoil": 0.65,
		"tips": [
			"Hold down the trigger to unleash a continuous 700-RPM stream of 9mm rounds. Integral sound suppressor reduces muzzle climb and flash.",
			"Ideal companion for the Time Leap power: launch sideways across a doorway and sweep the stream across frozen enemies.",
			"Close-to-medium range powerhouse. Short controlled bursts keep rounds tight on enemy visors."
		],
		"upgrades": [
			{"id": "smg_comp", "name": "GYRO COMPENSATOR", "cost": 2, "desc": "Eliminates bullet spread during Bullet Time and Time Leap."},
			{"id": "smg_overpressure", "name": "+P OVERPRESSURE AMMO", "cost": 3, "desc": "Increases per-bullet damage from 24 to 32."}
		]
	},
	"shotgun": {
		"id": "shotgun",
		"slot": 3,
		"name": "M590 BREACHER 12G",
		"short_name": "M590 SHOTGUN",
		"subtitle": "Heavy 12-gauge riot shotgun firing an 8-pellet blast.",
		"cost": 3,
		"damage": 22.0,
		"pellets": 8,
		"spread": 4.2,
		"cooldown": 0.62,
		"auto": false,
		"range": 52.0,
		"mag_size": 6,
		"reserve_max": 36,
		"reload_time": 1.95,
		"execute_bonus": 0.0,
		"gauge_mult": 1.25,
		"tracer_color": Color(1.0, 0.68, 0.32),
		"tracer_width": 0.009,
		"pitch": 0.72,
		"recoil": 1.85,
		"tips": [
			"Delivers devastating close-quarters stopping power. Eight 00-buckshot pellets launch simultaneously, capable of shredding armored enforcers in a single blast.",
			"Use Time Leap to dive aggressively into close range while time is frozen, then blast targets point-blank before they can react.",
			"Any pellet striking the head hitbox triggers a lethal precision kill."
		],
		"upgrades": [
			{"id": "shotgun_choke", "name": "TACTICAL RIFLED CHOKE", "cost": 2, "desc": "Tightens pellet spread by 40% for lethal mid-range grouping."},
			{"id": "shotgun_flechette", "name": "TUNGSTEN FLECHETTES", "cost": 3, "desc": "Adds +2 pellets per shell and increases pellet damage by 25%."}
		]
	},
	"magnum": {
		"id": "magnum",
		"slot": 4,
		"name": "BLACKHAWK .50 MAGNUM",
		"short_name": ".50 MAGNUM",
		"subtitle": "High-caliber .50 hand cannon. Lethal one-shot torso kill.",
		"cost": 4,
		"damage": 115.0,
		"pellets": 1,
		"spread": 0.0,
		"cooldown": 0.46,
		"auto": false,
		"range": 105.0,
		"mag_size": 6,
		"reserve_max": 36,
		"reload_time": 1.75,
		"execute_bonus": 2.0,
		"gauge_mult": 1.5,
		"tracer_color": Color(1.0, 0.95, 0.80),
		"tracer_width": 0.018,
		"pitch": 0.64,
		"recoil": 2.1,
		"tips": [
			"Chambered in .50 Action Express. Punches straight through ballistic plate carriers, guaranteeing a one-shot kill to the body or head.",
			"Each kill grants +50% bonus Execute Gauge, allowing you to charge full Mark & Execute volleys in under three kills.",
			"Pair with Time Leap to pick off three or four targets mid-dive with surgical single shots."
		],
		"upgrades": [
			{"id": "magnum_ported", "name": "PORTED BULL BARREL", "cost": 2, "desc": "Reduces recovery time between shots by 30%."},
			{"id": "magnum_explosive", "name": "KINETIC CORE ROUNDS", "cost": 3, "desc": "Kills immediately restore +15% Adrenaline and +10 Health."}
		]
	},
	"rifle": {
		"id": "rifle",
		"slot": 5,
		"name": "SR-25 VALKYRIE DMR",
		"short_name": "SR-25 RIFLE",
		"subtitle": "Accurized marksman rifle extending Mark & Execute range.",
		"cost": 5,
		"damage": 75.0,
		"pellets": 1,
		"spread": 0.0,
		"cooldown": 0.26,
		"auto": false,
		"range": 140.0,
		"mag_size": 10,
		"reserve_max": 60,
		"reload_time": 1.85,
		"execute_bonus": 8.0,
		"gauge_mult": 1.2,
		"tracer_color": Color(0.75, 0.94, 1.0),
		"tracer_width": 0.014,
		"pitch": 0.82,
		"recoil": 1.25,
		"tips": [
			"Long-barrel designated marksman rifle fitted with a variable tactical optic and free-floated rail handguard.",
			"While equipped, your Mark & Execute range increases from 16m to 24m, turning distant white marks into red executable targets across the warehouse.",
			"Two-shot body kill or instant precision headshot at any distance."
		],
		"upgrades": [
			{"id": "rifle_optic", "name": "RANGEFINDER LINK", "cost": 2, "desc": "Further extends Mark & Execute lethal range by +6 meters."},
			{"id": "rifle_bolt", "name": "LIGHTWEIGHT TITANIUM BOLT", "cost": 3, "desc": "Enables full-auto battle-rifle firing mode with faster cycle rate."}
		]
	},
	"coilgun": {
		"id": "coilgun",
		"slot": 6,
		"name": "VANTA COIL CARBINE",
		"short_name": "COIL CARBINE",
		"subtitle": "Bio-gel rail carbine firing a 3-round hypersonic burst.",
		"cost": 7,
		"damage": 48.0,
		"pellets": 3,
		"spread": 0.55,
		"cooldown": 0.22,
		"auto": true,
		"range": 120.0,
		"mag_size": 18,
		"reserve_max": 90,
		"reload_time": 2.05,
		"execute_bonus": 5.0,
		"gauge_mult": 1.4,
		"tracer_color": Color(0.35, 0.92, 1.0),
		"tracer_width": 0.016,
		"pitch": 1.32,
		"recoil": 0.8,
		"tips": [
			"Powered by pressurized Bio-Gel capacitors. Each pull of the trigger accelerates three ferromagnetic flechettes at hypersonic velocity.",
			"Extremely tight three-round grouping melts heavy targets instantaneously and leaves ionized cyan rail trails in the air.",
			"During a Time Leap, capacitor supercooling boosts damage by +35% and refills Adrenaline on every hit."
		],
		"upgrades": [
			{"id": "coil_arc", "name": "VOLTAIC OVERCHARGE", "cost": 3, "desc": "Increases burst to 4 flechettes and boosts Execute range."},
			{"id": "coil_recycler", "name": "GEL HARVEST CONDENSER", "cost": 4, "desc": "Precision kills with the Coil Carbine have a 50% chance to yield +1 bonus Gel."}
		]
	}
}

const POWERS_ORDER: Array[String] = [
	"chrono_leap",
	"mark_execute",
	"bullet_time",
	"takedown",
	"void_dash",
	"blood_focus"
]

const POWERS: Dictionary = {
	"chrono_leap": {
		"id": "chrono_leap",
		"name": "TIME LEAP",
		"subtitle": "Hurl yourself through the air while stopping time.",
		"unlocked": true,
		"cost": 0,
		"tips": [
			"Press SPACE to unleash a 3-beat Time Leap: an immediate stoppage of time, a coiled tactical wind-up, and an extended slow-motion dive.",
			"During the initial time-stop and wind-up, enemies and bullets lock completely in place; during the dive, time crawls at 24% speed while you retain unrestricted 360-degree aim and full-speed fire.",
			"Upon landing, you remain prone on the ground with unrestricted 360-degree aim until you move to stand back up."
		],
		"tree": [
			{"id": "leap_hangtime", "name": "SUSPENDED ANIMATION", "cost": 2, "desc": "Increases Time Leap launch height, glide distance, and time-stop duration by 40%."},
			{"id": "leap_shockwave", "name": "STASIS SHOCKWAVE", "cost": 2, "desc": "Landing from a Time Leap emits a kinetic shockwave that shatters enemy bullets and damages nearby foes."},
			{"id": "leap_reflex", "name": "DEAD-TIME BARRAGE", "cost": 4, "desc": "Increases weapon fire rate by +50% while airborne in a Time Leap and heals +15 HP per mid-air kill."}
		]
	},
	"mark_execute": {
		"id": "mark_execute",
		"name": "MARK & EXECUTE",
		"subtitle": "Tag multiple targets and execute them in one volley.",
		"unlocked": true,
		"cost": 0,
		"tips": [
			"Aim at an enemy and press ALT (or Right-Click) to place a tactical tracking mark over their head.",
			"Marks glow RED when the target is within lethal range and has a clear line of sight to their head, or WHITE when obstructed or out of range.",
			"Once your Execute Gauge is full, press CTRL to automatically snap-fire lethal headshots at every red-marked target."
		],
		"tree": [
			{"id": "mark_slot4", "name": "QUAD NEURAL LINK", "cost": 2, "desc": "Increases maximum simultaneous enemy marks from 3 to 4."},
			{"id": "mark_range", "name": "PREDATOR OPTICS", "cost": 3, "desc": "Increases base Mark & Execute lethal range by +6 meters."},
			{"id": "mark_refund", "name": "CHAIN EXECUTION", "cost": 4, "desc": "Each enemy killed during an Execute volley refunds 15% of the Execute Gauge."}
		]
	},
	"bullet_time": {
		"id": "bullet_time",
		"name": "DEAD-EYE FOCUS",
		"subtitle": "Dilate perception on command to outshoot syndicates.",
		"unlocked": true,
		"cost": 0,
		"tips": [
			"Hold X at any time to engage Dead-Eye Focus, slowing world time to 30% while keeping your movement and aim speed responsive.",
			"Adrenaline drains gradually while Focus is held and regenerates automatically when released or when landing shots and kills.",
			"Combine Dead-Eye Focus with cover peeking to line up effortless headshots before enemy lasers finish winding up."
		],
		"tree": [
			{"id": "bt_efficiency", "name": "SYNAPTIC RESERVOIR", "cost": 2, "desc": "Reduces Adrenaline drain rate during Dead-Eye Focus by 35%."},
			{"id": "bt_regen", "name": "COMBAT MEDITATION", "cost": 2, "desc": "Doubles passive Adrenaline regeneration speed when not focusing."},
			{"id": "bt_overclock", "name": "TEMPORAL STILLNESS", "cost": 4, "desc": "Headshots during Dead-Eye Focus briefly freeze all enemies for 1.0 second."}
		]
	},
	"takedown": {
		"id": "takedown",
		"name": "KINETIC TAKEDOWN",
		"subtitle": "Lethal CQC strike that immediately fills Execute.",
		"unlocked": true,
		"cost": 0,
		"tips": [
			"Press E when within close range of an enemy to perform an instant lethal CQC takedown.",
			"A successful Takedown immediately fills 100% of your Execute Gauge, letting you chain directly into a multi-target Execute volley.",
			"Use Time Leap or Dead-Eye Focus to close the gap safely against armed riflemen."
		],
		"tree": [
			{"id": "td_lunge", "name": "SHADOW LUNGE", "cost": 2, "desc": "Increases Kinetic Takedown reach from 2.25m to 3.8m."},
			{"id": "td_siphon", "name": "VITALITY SIPHON", "cost": 3, "desc": "Takedowns restore +35 Health and drop +1 bonus Bio-Gel."}
		]
	},
	"void_dash": {
		"id": "void_dash",
		"name": "PHANTOM STRIDE",
		"subtitle": "High-velocity tactical sprint and evasive footwork.",
		"unlocked": true,
		"cost": 0,
		"tips": [
			"Hold SHIFT to engage tactical sprint, rapidly repositioning between shipping containers and concrete barriers.",
			"Upgrading Phantom Stride increases base and sprint mobility, allowing you to collect dropped Bio-Gels across the arena under heavy fire."
		],
		"tree": [
			{"id": "dash_speed", "name": "SERVO ACTUATORS", "cost": 2, "desc": "Increases walking and sprinting speed by +20%."},
			{"id": "dash_magnet", "name": "BIO-GEL ATTRACTOR", "cost": 2, "desc": "Doubles the magnetic collection radius for dropped Bio-Gel canisters."}
		]
	},
	"blood_focus": {
		"id": "blood_focus",
		"name": "IRON NERVE",
		"subtitle": "Convert incoming trauma into heightened reflexes.",
		"unlocked": true,
		"cost": 0,
		"tips": [
			"Taking damage automatically spikes your Adrenaline meter, giving you emergency Stasis time to dive out of danger.",
			"Upgrading Iron Nerve hardens your ballistic coat and grants automatic health recovery between waves."
		],
		"tree": [
			{"id": "pain_armor", "name": "KEVLAR TRENCH LINING", "cost": 2, "desc": "Reduces all incoming bullet damage by 25%."},
			{"id": "pain_secondwind", "name": "LAST MAN STANDING", "cost": 4, "desc": "Killing an enemy while below 35 HP instantly restores +30 Health."}
		]
	}
}

const ENHANCEMENTS_ORDER: Array[String] = [
	"enh_armor",
	"enh_gel_Magnet",
	"enh_headhunter",
	"enh_quickdraw",
	"enh_vampiric",
	"enh_overcharge"
]

const ENHANCEMENTS: Dictionary = {
	"enh_armor": {
		"id": "enh_armor",
		"name": "BALLISTIC WEAVE",
		"subtitle": "Reinforced sub-dermal and trenchcoat plating.",
		"cost": 2,
		"desc": "Reduces incoming projectile damage by 20% and dampens aim shake when struck."
	},
	"enh_gel_Magnet": {
		"id": "enh_gel_Magnet",
		"name": "CATALYST HARVESTER",
		"subtitle": "Extracts bonus Bio-Gel from precision kills.",
		"cost": 2,
		"desc": "Headshots, Takedowns, and Mid-Air Time Leap kills have a high chance to drop bonus Gel canisters."
	},
	"enh_headhunter": {
		"id": "enh_headhunter",
		"name": "CRANIAL OPTICS",
		"subtitle": "Expanded precision target acquisition.",
		"cost": 2,
		"desc": "Increases precision headshot forgiveness radius and boosts Execute Gauge gained per kill."
	},
	"enh_quickdraw": {
		"id": "enh_quickdraw",
		"name": "HAIR-TRIGGER SERVOS",
		"subtitle": "Custom sear and slide lightening across all guns.",
		"cost": 3,
		"desc": "Increases firing rate of all equipped weapons by +18%."
	},
	"enh_vampiric": {
		"id": "enh_vampiric",
		"name": "BIO-GEL TRANSFUSION",
		"subtitle": "Metabolizes collected Gel residue for repair.",
		"cost": 3,
		"desc": "Collecting any Bio-Gel canister in combat also restores +12 Health and +20% Adrenaline."
	},
	"enh_overcharge": {
		"id": "enh_overcharge",
		"name": "STASIS CAPACITOR",
		"subtitle": "Extends the stasis freeze of Time Leap.",
		"cost": 4,
		"desc": "Enemies remain frozen in time for an extra 0.85 seconds even after your Time Leap touches down."
	}
}


# ------------------------------------------------------------------------------
# Roguelite augment draft: every power-tree node and suit enhancement can be
# offered for free between waves. Utility boons keep the draft full late in a run.
# ------------------------------------------------------------------------------
const UTILITY_BOONS: Array[Dictionary] = [
	{"id": "boon_patch", "kind": "heal", "name": "FIELD SUTURE", "source": "UTILITY", "desc": "Restore 60 Health immediately.", "amount": 60},
	{"id": "boon_cache", "kind": "gels", "name": "GEL CACHE", "source": "UTILITY", "desc": "Receive 4 Bio-Gels to spend in the Armory.", "amount": 4},
	{"id": "boon_charge", "kind": "charge", "name": "PRIMED CHAMBER", "source": "UTILITY", "desc": "Start the next wave with a full Execute gauge and full Focus.", "amount": 1},
]


static func augment_pool(owned: Dictionary, owned_weapons: Array) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for pid in POWERS_ORDER:
		var p: Dictionary = POWERS[pid]
		for node in p.get("tree", []):
			var nid := str(node["id"])
			if not bool(owned.get(nid, false)):
				pool.append({"id": nid, "kind": "upgrade", "name": str(node["name"]), "source": str(p["name"]), "desc": str(node["desc"]), "tier": int(node["cost"])})
	for eid in ENHANCEMENTS_ORDER:
		if not bool(owned.get(eid, false)):
			var e: Dictionary = ENHANCEMENTS[eid]
			pool.append({"id": eid, "kind": "upgrade", "name": str(e["name"]), "source": "SUIT AUGMENT", "desc": str(e["desc"]), "tier": int(e["cost"])})
	for wid in WEAPON_ORDER:
		if owned_weapons.has(wid):
			for up in WEAPONS[wid].get("upgrades", []):
				var uid := str(up["id"])
				if not bool(owned.get(uid, false)):
					pool.append({"id": uid, "kind": "upgrade", "name": str(up["name"]), "source": str(WEAPONS[wid]["short_name"]), "desc": str(up["desc"]), "tier": int(up["cost"])})
	return pool


## Draws n distinct augments, topping up with utility boons when the pool runs dry.
static func roll_augments(owned: Dictionary, owned_weapons: Array, n: int = 3) -> Array[Dictionary]:
	var pool := augment_pool(owned, owned_weapons)
	pool.shuffle()
	var out: Array[Dictionary] = []
	for a in pool:
		if out.size() >= n:
			break
		out.append(a)
	var util := UTILITY_BOONS.duplicate()
	util.shuffle()
	for b in util:
		if out.size() >= n:
			break
		out.append(b)
	return out
