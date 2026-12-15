class_name SaveManager
extends RefCounted

## Persistent JSON Save/Load manager for Story Mode checkpoints and Wave Mode runs.

const _RunConfig := preload("res://scripts/run_config.gd")
const DEFAULT_PATH: String = "user://stasis_agent_save.json"
const LEGACY_SAVE_PATH: String = "user://chrono_protocol_save.json"
const MAX_WAVES: int = 10
const CLEAR_SCORE_BONUS: int = 2500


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
		"mode": str(data.get("mode", "wave")),
		"level_id": str(data.get("level_id", "dockyard")),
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
		"wave": maxi(1, int(data.get("wave", 1))),
		"chamber_index": maxi(0, int(data.get("chamber_index", 0))),
		"target_chamber_index": maxi(0, int(data.get("target_chamber_index", int(data.get("chamber_index", 0))))),
		"unlocked_chamber_max": maxi(0, int(data.get("unlocked_chamber_max", 0))),
		"chamber_state": str(data.get("chamber_state", "combat")),
		"chamber_name": str(data.get("chamber_name", "")),
		"gels": maxi(0, int(data.get("gels", 3))),
		"owned_weapons": owned_arr,
		"equipped_weapon": str(data.get("equipped_weapon", owned_arr[0])),
		"ammo_mag": mag_dict,
		"ammo_reserve": res_dict,
		"upgrades": up_dict,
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
	if data.is_empty():
		return {
			"exists": false,
			"mode": "",
			"title": "NO SAVED GAME",
			"subtitle": "Deploy a new mission or wave run",
			"detail": "",
			"saved_at": "",
		}
	var mode: String = str(data.get("mode", "wave"))
	var level_id: String = str(data.get("level_id", "story_penthouse" if mode == "story" else "dockyard"))
	var char_id: String = "vampire"
	var char_spec: Dictionary = _RunConfig.get_character_spec(char_id)
	var char_name: String = str(char_spec.get("name", "NOCTURNE"))
	var hp_pct: int = int(round(clampf(float(data.get("health", 100.0)), 0.0, 100.0)))
	var score_val: int = int(data.get("score", 0))
	var saved_at: String = str(data.get("saved_at", ""))

	if mode == "story":
		var sspec: Dictionary = _RunConfig.get_story_spec(level_id)
		var complete: bool = bool(data.get("story_complete", false))
		var ledger_stolen: bool = bool(data.get("story_ledger_stolen", false))
		var phase_txt: String = "EXFIL TO HELIPAD" if ledger_stolen else "STEAL LEDGER"
		return {
			"exists": true,
			"mode": "story",
			"title": str(sspec.get("name", "MISSION 01 // THE PENTHOUSE JOB")),
			"subtitle": "MISSION 01 COMPLETE" if complete else ("STORY // %s" % char_name),
			"detail": "HP %d%% | %s | SCORE %d" % [hp_pct, phase_txt, score_val],
			"saved_at": saved_at,
		}

	var espec: Dictionary = _RunConfig.get_env_spec(level_id)
	var wave_num: int = maxi(1, int(data.get("wave", 1)))
	var gels_num: int = maxi(0, int(data.get("gels", 0)))
	var ch_idx: int = maxi(0, int(data.get("chamber_index", 0)))
	var ch_name: String = str(data.get("chamber_name", ""))
	var sub_txt: String = ("CH %02d %s // %s" % [ch_idx + 1, ch_name, char_name]) if not ch_name.is_empty() else ("WAVE MODE // %s" % char_name)
	return {
		"exists": true,
		"mode": "wave",
		"title": "%s — WAVE %02d/%02d" % [str(espec.get("name", "BLACKWATER DOCKYARD")), mini(wave_num, MAX_WAVES), MAX_WAVES],
		"subtitle": sub_txt,
		"detail": "HP %d%% | %d GELS | SCORE %d" % [hp_pct, gels_num, score_val],
		"saved_at": saved_at,
	}


# ------------------------------------------------------------------------------
# Personal records (best wave / best score per environment and overall)
# ------------------------------------------------------------------------------
const RECORDS_PATH: String = "user://stasis_agent_records.json"
const LEGACY_RECORDS_PATH: String = "user://chrono_protocol_records.json"


static func get_records(path: String = RECORDS_PATH) -> Dictionary:
	var read_p := _read_path_with_fallback(path, RECORDS_PATH, LEGACY_RECORDS_PATH)
	if not FileAccess.file_exists(read_p):
		return {}
	var f := FileAccess.open(read_p, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


## Returns {"wave": int, "score": int} for one environment ("" = best overall).
static func get_best(env_id: String = "", path: String = RECORDS_PATH) -> Dictionary:
	var recs := get_records(path)
	if env_id.is_empty():
		var bw := 0
		var bs := 0
		for k in recs.keys():
			var r: Variant = recs[k]
			if r is Dictionary:
				bw = maxi(bw, int((r as Dictionary).get("wave", 0)))
				bs = maxi(bs, int((r as Dictionary).get("score", 0)))
		return {"wave": bw, "score": bs}
	var one: Variant = recs.get(env_id, {})
	if one is Dictionary:
		return {"wave": int((one as Dictionary).get("wave", 0)), "score": int((one as Dictionary).get("score", 0))}
	return {"wave": 0, "score": 0}


## Records a run result; returns true if either value is a new best.
static func record_run(env_id: String, wave: int, score: int, path: String = RECORDS_PATH) -> bool:
	if env_id.is_empty() or env_id == "tutorial":
		return false
	var recs := get_records(path)
	var prev_raw: Variant = recs.get(env_id, {})
	var prev_dict: Dictionary = prev_raw as Dictionary if prev_raw is Dictionary else {}
	var prev := get_best(env_id, path)
	var capped_w := mini(wave, MAX_WAVES)
	var improved := capped_w > int(prev["wave"]) or score > int(prev["score"])
	if not improved:
		return false
	prev_dict["wave"] = maxi(capped_w, int(prev["wave"]))
	prev_dict["score"] = maxi(score, int(prev["score"]))
	recs[env_id] = prev_dict
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(recs))
	f.close()
	return true


## Records a full 10-wave theatre clear and returns the reward breakdown.
static func record_completion(env_id: String, score: int, path: String = RECORDS_PATH) -> Dictionary:
	if env_id.is_empty() or env_id == "tutorial":
		return {}
	var recs := get_records(path)
	var was_first_ever := get_cleared_theatres(path).is_empty()
	var prev_raw: Variant = recs.get(env_id, {})
	var prev_dict: Dictionary = (prev_raw as Dictionary).duplicate(true) if prev_raw is Dictionary else {}
	var was_first_theatre := not bool(prev_dict.get("cleared", false))
	var prev_score := int(prev_dict.get("score", 0))
	var prev_clears := int(prev_dict.get("clears", 0))
	prev_dict["wave"] = MAX_WAVES
	prev_dict["score"] = maxi(score, prev_score)
	prev_dict["cleared"] = true
	prev_dict["clears"] = prev_clears + 1
	recs[env_id] = prev_dict
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(recs))
		f.close()
	var cleared_now := get_cleared_theatres(path)
	var total_theatres := 0
	for eid in _RunConfig.ENV_ORDER:
		if not bool(_RunConfig.get_env_spec(eid).get("is_tutorial", false)):
			total_theatres += 1
	return {
		"first_ever_clear": was_first_ever,
		"first_theatre_clear": was_first_theatre,
		"new_record": score > prev_score or was_first_theatre,
		"clears_in_theatre": prev_clears + 1,
		"cleared_count": cleared_now.size(),
		"total_theatres": total_theatres,
		"all_cleared": total_theatres > 0 and cleared_now.size() >= total_theatres,
		"starting_gels": get_starting_gels(path),
		"quad_mark_unlocked": has_any_clear(path),
		"gold_gear_unlocked": has_any_clear(path),
		"score_bonus": CLEAR_SCORE_BONUS,
	}


static func is_theatre_cleared(env_id: String, path: String = RECORDS_PATH) -> bool:
	var one: Variant = get_records(path).get(env_id, {})
	return one is Dictionary and bool((one as Dictionary).get("cleared", false))


static func get_theatre_clears(env_id: String, path: String = RECORDS_PATH) -> int:
	var one: Variant = get_records(path).get(env_id, {})
	if one is Dictionary:
		return int((one as Dictionary).get("clears", 1 if bool((one as Dictionary).get("cleared", false)) else 0))
	return 0


static func get_cleared_theatres(path: String = RECORDS_PATH) -> Array[String]:
	var recs := get_records(path)
	var out: Array[String] = []
	for eid in _RunConfig.ENV_ORDER:
		if bool(_RunConfig.get_env_spec(eid).get("is_tutorial", false)):
			continue
		var one: Variant = recs.get(eid, {})
		if one is Dictionary and bool((one as Dictionary).get("cleared", false)):
			out.append(eid)
	return out


static func has_any_clear(path: String = RECORDS_PATH) -> bool:
	return not get_cleared_theatres(path).is_empty()


## Base 3 Bio-Gels + 2 Stasis Agent bonus on first clear + 1 per unique theatre cleared.
static func get_starting_gels(path: String = RECORDS_PATH) -> int:
	var cleared := get_cleared_theatres(path).size()
	if cleared <= 0:
		return 3
	return 5 + cleared


static func is_tutorial_done(path: String = RECORDS_PATH) -> bool:
	var t: Variant = get_records(path).get("_tutorial", {})
	return t is Dictionary and bool((t as Dictionary).get("done", false))


static func mark_tutorial_done(path: String = RECORDS_PATH) -> void:
	var recs := get_records(path)
	recs["_tutorial"] = {"done": true}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(recs))
	f.close()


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
