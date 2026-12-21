class_name WeaponCatalog
extends RefCounted

## Every gun Nocturne can carry: stats, ammo, handling and pickup names.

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
