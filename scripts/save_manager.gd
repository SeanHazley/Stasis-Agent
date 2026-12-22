class_name SaveManager
extends RefCounted

## Persistent JSON save/load for story-mission checkpoints, plus player settings.

const _RunConfig := preload("res://scripts/run_config.gd")
const DEFAULT_PATH: String = "user://stasis_agent_save.json"
const LEGACY_SAVE_PATH: String = "user://chrono_protocol_save.json"


static func _resolve_path(path: String) -> String:
	return DEFAULT_PATH if path.is_empty() else path


static func _read_path_with_fallback(target: String, default_p: String, legacy_p: String) -> String:
	if FileAccess.file_exists(target):
		return target
	if target == default_p and FileAccess.file_exists(legacy_p):
		return legacy_p
	return target


static func save_game(data: Dictionary, path: String = DEFAULT_PATH) -> bool:
	var target: String = _resolve_path(path)
	var custom_raw: Variant = data.get("customization", _RunConfig.export_customization_indices())
	var custom_dict: Dictionary = custom_raw as Dictionary if custom_raw is Dictionary else _RunConfig.export_customization_indices()
	var pos_raw: Variant = data.get("player_pos", [0.0, 0.1, 14.0])
	var pos_arr: Array = [0.0, 0.1, 14.0]
	if pos_raw is Array and (pos_raw as Array).size() >= 3:
		var src_pos := pos_raw as Array
		pos_arr = [float(src_pos[0]), float(src_pos[1]), float(src_pos[2])]
	elif pos_raw is Vector3:
		var v := pos_raw as Vector3
		pos_arr = [v.x, v.y, v.z]

	var owned_raw: Variant = data.get("owned_weapons", ["pistol"])
	var owned_arr: Array[String] = []
	if owned_raw is Array:
		for item in (owned_raw as Array):
			owned_arr.append(str(item))
	if owned_arr.is_empty():
		owned_arr.append("pistol")

	var up_raw: Variant = data.get("upgrades", {})
	var up_dict: Dictionary = {}
	if up_raw is Dictionary:
		for k in (up_raw as Dictionary).keys():
			if bool((up_raw as Dictionary)[k]):
				up_dict[str(k)] = true

	var trig_raw: Variant = data.get("story_triggered", {})
	var trig_dict: Dictionary = {}
	if trig_raw is Dictionary:
		for k in (trig_raw as Dictionary).keys():
			trig_dict[str(k)] = bool((trig_raw as Dictionary)[k])

	var mag_raw: Variant = data.get("ammo_mag", {})
	var mag_dict: Dictionary = {}
	if mag_raw is Dictionary:
		for k in (mag_raw as Dictionary).keys():
			mag_dict[str(k)] = maxi(0, int((mag_raw as Dictionary)[k]))

	var res_raw: Variant = data.get("ammo_reserve", {})
	var res_dict: Dictionary = {}
	if res_raw is Dictionary:
		for k in (res_raw as Dictionary).keys():
			res_dict[str(k)] = int((res_raw as Dictionary)[k])

	var saved_at: String = str(data.get("saved_at", ""))
	if saved_at.is_empty():
		saved_at = Time.get_datetime_string_from_system(false, true)

	var payload: Dictionary = {
		"mode": "story",
		"level_id": str(data.get("level_id", "story_penthouse")),
		"character": str(data.get("character", "vampire")),
		"customization": {
			"coat_idx": int(custom_dict.get("coat_idx", _RunConfig.coat_idx)),
			"trim_idx": int(custom_dict.get("trim_idx", _RunConfig.trim_idx)),
			"skin_idx": int(custom_dict.get("skin_idx", _RunConfig.skin_idx)),
			"hair_style_idx": int(custom_dict.get("hair_style_idx", _RunConfig.hair_style_idx)),
			"hair_color_idx": int(custom_dict.get("hair_color_idx", _RunConfig.hair_color_idx)),
			"headgear_idx": int(custom_dict.get("headgear_idx", _RunConfig.headgear_idx)),
			"outfit_idx": int(custom_dict.get("outfit_idx", _RunConfig.outfit_idx)),
		},
		"player_pos": pos_arr,
		"player_yaw": float(data.get("player_yaw", 0.0)),
		"health": float(data.get("health", 100.0)),
		"score": int(data.get("score", 0)),
		"owned_weapons": owned_arr,
		"equipped_weapon": str(data.get("equipped_weapon", owned_arr[0])),
		"ammo_mag": mag_dict,
		"ammo_reserve": res_dict,
		"upgrades": up_dict,
		"loadout": data.get("loadout", {}),
		"story_ledger_stolen": bool(data.get("story_ledger_stolen", false)),
		"story_triggered": trig_dict,
		"story_layout": int(data.get("story_layout", 1)),
		"story_complete": bool(data.get("story_complete", false)),
		"saved_at": saved_at,
	}

	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


static func load_game(path: String = DEFAULT_PATH) -> Dictionary:
	var target: String = _read_path_with_fallback(_resolve_path(path), DEFAULT_PATH, LEGACY_SAVE_PATH)
	if not FileAccess.file_exists(target):
		return {}
	var file := FileAccess.open(target, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return {}
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {}
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return {}
	return (parsed as Dictionary).duplicate(true)


static func has_save(path: String = DEFAULT_PATH) -> bool:
	var target: String = _read_path_with_fallback(_resolve_path(path), DEFAULT_PATH, LEGACY_SAVE_PATH)
	if not FileAccess.file_exists(target):
		return false
	return not load_game(target).is_empty()


static func delete_save(path: String = DEFAULT_PATH) -> void:
	var target: String = _resolve_path(path)
	if FileAccess.file_exists(target):
		var err: Error = DirAccess.remove_absolute(target)
		if err != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	if target == DEFAULT_PATH and FileAccess.file_exists(LEGACY_SAVE_PATH):
		var lerr: Error = DirAccess.remove_absolute(LEGACY_SAVE_PATH)
		if lerr != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY_SAVE_PATH))


static func get_save_summary(path: String = DEFAULT_PATH) -> Dictionary:
	var data: Dictionary = load_game(path)
	# Only story missions can be continued (old wave-mode saves are ignored).
	if data.is_empty() or str(data.get("mode", "")) != "story":
		return {
			"exists": false,
			"mode": "",
			"title": "NO SAVED GAME",
			"subtitle": "Start a mission from Story Mode",
			"detail": "",
			"saved_at": "",
		}
	var level_id: String = str(data.get("level_id", "story_penthouse"))
	var char_spec: Dictionary = _RunConfig.get_character_spec("vampire")
	var char_name: String = str(char_spec.get("name", "NOCTURNE"))
	var hp_pct: int = int(round(clampf(float(data.get("health", 100.0)), 0.0, 100.0)))
	var score_val: int = int(data.get("score", 0))
	var sspec: Dictionary = _RunConfig.get_story_spec(level_id)
	var complete: bool = bool(data.get("story_complete", false))
	var ledger_stolen: bool = bool(data.get("story_ledger_stolen", false))
	var phase_txt: String = "EXFIL TO HELIPAD" if ledger_stolen else "STEAL LEDGER"
	return {
		"exists": true,
		"mode": "story",
		"title": str(sspec.get("name", "MISSION 01 // PENTHOUSE")),
		"subtitle": "MISSION COMPLETE" if complete else ("STORY // %s" % char_name),
		"detail": "HP %d%% | %s | SCORE %d" % [hp_pct, phase_txt, score_val],
		"saved_at": str(data.get("saved_at", "")),
	}


# ------------------------------------------------------------------------------
# Persistent Player Settings (Sensitivity, Master Volume, Base FOV, Invert Y)
# ------------------------------------------------------------------------------
const SETTINGS_PATH: String = "user://stasis_agent_settings.json"
const LEGACY_SETTINGS_PATH: String = "user://chrono_protocol_settings.json"


static func default_settings() -> Dictionary:
	return {
		"mouse_sens": 1.0,
		"master_volume": 0.85,
		"base_fov": 70.0,
		"invert_y": false,
	}


static func get_settings(path: String = SETTINGS_PATH) -> Dictionary:
	var out := default_settings()
	var read_p := _read_path_with_fallback(path, SETTINGS_PATH, LEGACY_SETTINGS_PATH)
	if not FileAccess.file_exists(read_p):
		return out
	var f := FileAccess.open(read_p, FileAccess.READ)
	if f == null:
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d := parsed as Dictionary
		out["mouse_sens"] = clampf(float(d.get("mouse_sens", 1.0)), 0.35, 2.2)
		out["master_volume"] = clampf(float(d.get("master_volume", 0.85)), 0.0, 1.0)
		out["base_fov"] = clampf(float(d.get("base_fov", 70.0)), 60.0, 90.0)
		out["invert_y"] = bool(d.get("invert_y", false))
	return out


static func save_settings(data: Dictionary, path: String = SETTINGS_PATH) -> Dictionary:
	var clean := {
		"mouse_sens": clampf(float(data.get("mouse_sens", 1.0)), 0.35, 2.2),
		"master_volume": clampf(float(data.get("master_volume", 0.85)), 0.0, 1.0),
		"base_fov": clampf(float(data.get("base_fov", 70.0)), 60.0, 90.0),
		"invert_y": bool(data.get("invert_y", false)),
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(clean, "\t"))
		f.close()
	return clean
