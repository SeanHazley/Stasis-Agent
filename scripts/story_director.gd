extends RefCounted

## Paces story-mode combat so guards flow into contact instead of all popping in at once.
##
## Each encounter "primes" a room or two ahead of the player: its posted guards appear on
## station (idling or patrolling, unaware). Nothing else happens until that encounter's alarm
## is raised: a guard spots Nocturne, gets shot, hears gunfire or finds a body nearby. Then
## reinforcement squads are released over time, one unit at a time, through service doors
## the player is not looking at, and they route through the level's doorways toward the fight.

const MAX_ACTIVE := 8
const HIDE_WAIT := 2.6
const MIN_ENTRY_DIST := 7.0
const ENC_SPAWN_GAP := 1.1 # seconds between arrivals for one encounter
const GLOBAL_SPAWN_GAP := 0.55

var _m: Node
var _encs: Array = []
var _portals: Array = []
var _lamps: Array = []
var _st: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _clock := 0.0
var _last_spawn := -99.0
## Mission 02 rule: once the bells ring, every room Nocturne walks into is already on alert.
var _global_alarm := false
## Mission 04 stacks a tomb under a field: rooms can be split by height as well as by z.
var _surface_y := NAN
var _last_grave := Vector3.INF


func setup(match_node: Node, data: Dictionary, flags: Dictionary) -> void:
	_m = match_node
	_encs = data.get("encounters", []) as Array
	_portals = data.get("portals", []) as Array
	_lamps = data.get("door_lamps", []) as Array
	_surface_y = float(data.get("surface_y", NAN))
	_queue.clear()
	_st.clear()
	_clock = 0.0
	for i in _encs.size():
		var e: Dictionary = _encs[i]
		var eid := str(e.get("id", str(i)))
		_st.append({
			"id": eid,
			"primed": false,
			"entered": false,
			"alerted": false,
			"alert_t": 0.0,
			"wave_i": 0,
			"cleared": bool(flags.get(eid + ":clear", false)),
			"members": [],
			"last_spawn": -99.0,
		})


## Restore after a load: rooms behind the player that were already fought through stay
## empty, the room the player stands in is re-staffed fresh, the next one is primed.
func restore(player_pos: Vector3) -> void:
	for i in _encs.size():
		var e: Dictionary = _encs[i]
		var s := _st[i]
		if bool(e.get("manual", false)) or bool(s["cleared"]):
			continue
		var room_z := float(e.get("room_z", 999.0))
		var prime_z := float(e.get("prime_z", 999.0))
		var next_room_z := _next_room_z(i)
		# Rooms can also be left behind vertically (Mission 01's alley is 85 m under the dock).
		var above := e.has("past_above_y") and player_pos.y > float(e["past_above_y"])
		var below := e.has("past_below_y") and player_pos.y < float(e["past_below_y"])
		var on_level := _on_level(e, player_pos.y)
		# The last room has no next room to measure by, so it can name its own far end.
		below = below or (e.has("past_z") and on_level and player_pos.z < float(e["past_z"]))
		if (player_pos.z < next_room_z - 2.0 and on_level and not e.has("past_below_y")) or above or below:
			# The player is already past this room.
			s["cleared"] = true
			s["primed"] = true
			continue
		if player_pos.z <= prime_z and on_level:
			prime(i)
			if player_pos.z <= room_z:
				s["entered"] = true


## Underground rooms ignore a player who is walking over them on the surface.
func _on_level(e: Dictionary, y: float) -> bool:
	return not e.has("below_y") or y < float(e["below_y"])


func _next_room_z(i: int) -> float:
	for j in range(i + 1, _encs.size()):
		var e: Dictionary = _encs[j]
		if not bool(e.get("manual", false)):
			return float(e.get("room_z", -9999.0))
	return -9999.0


func flags_into(flags: Dictionary) -> void:
	for s in _st:
		var eid := str(s["id"])
		if bool(s["primed"]):
			flags[eid] = true
		if bool(s["cleared"]):
			flags[eid + ":clear"] = true


func index_of(eid: String) -> int:
	for i in _st.size():
		if str(_st[i]["id"]) == eid:
			return i
	return -1


func prime(i: int) -> void:
	if i < 0 or i >= _encs.size():
		return
	var s := _st[i]
	if bool(s["primed"]):
		return
	s["primed"] = true
	var e: Dictionary = _encs[i]
	var diff := int(e.get("diff", 2))
	var loud := bool(e.get("alert_on_prime", false))
	for item in (e.get("posted", []) as Array):
		if not (item is Dictionary):
			continue
		var d := item as Dictionary
		var look: Vector3 = d.get("look", Vector3.ZERO) as Vector3
		var en: Node = _m.call("spawn_story_unit", str(d.get("kind", "rifleman")), d["pos"] as Vector3, diff, i,
			not loud, look, d.get("patrol", []) as Array)
		if en:
			(s["members"] as Array).append(en)
	if loud:
		raise_alarm(i)


func raise_alarm(i: int) -> void:
	if i < 0 or i >= _st.size():
		return
	var s := _st[i]
	if bool(s["alerted"]) or bool(s["cleared"]):
		return
	s["alerted"] = true
	s["alert_t"] = _clock
	if not _global_alarm and _m and _m.has_method("story_alarm"):
		_m.call("story_alarm", i)


func set_global_alarm() -> void:
	if _global_alarm:
		return
	_global_alarm = true
	for i in _st.size():
		var s := _st[i]
		if bool(s["primed"]) and bool(s["entered"]) and not bool(s["cleared"]):
			raise_alarm(i)


## Called when an enemy notices Nocturne (or is shot). Warn nearby guards, staggered
## by distance so the alarm ripples through the room rather than snapping on everywhere.
func on_enemy_alerted(enemy: Node3D) -> void:
	var enc := int(enemy.get_meta("story_enc", -1))
	raise_alarm(enc)
	_ripple(enemy.global_position, 20.0, 0.35)


## A loud event (gunfire, a body hitting the floor) wakes dormant guards in earshot.
func noise(pos: Vector3, radius: float) -> void:
	_ripple(pos, radius, 0.15)


func _ripple(pos: Vector3, radius: float, base_delay: float) -> void:
	for s in _st:
		for en_v in (s["members"] as Array):
			if not is_instance_valid(en_v):
				continue
			var en := en_v as Node3D
			if en == null or bool(en.get("dead")) or not bool(en.get("dormant")):
				continue
			var d := en.global_position.distance_to(pos)
			if d <= radius:
				en.call("alert", base_delay + d * 0.05 + randf_range(0.0, 0.35))


func on_enemy_died(enemy: Node3D) -> void:
	var cause := str(enemy.get("death_cause"))
	# A guard dropped by a suppressed weapon (head, body or execute volley) falls silently.
	if cause in ["head", "body", "execute"]:
		var player := enemy.get_tree().get_first_node_in_group("player")
		if player != null and player.has_method("is_weapon_suppressed") and bool(player.call("is_weapon_suppressed")):
			return
	var quiet := cause == "takedown"
	noise(enemy.global_position, 5.0 if quiet else 12.0)


func on_room_entered(i: int) -> void:
	# Pursuers from rooms the player has pushed past stop calling for more backup.
	for j in mini(i, _encs.size()):
		var e: Dictionary = _encs[j]
		if bool(e.get("manual", false)):
			continue
		_st[j]["wave_i"] = (e.get("waves", []) as Array).size()
	var keep: Array[Dictionary] = []
	for q in _queue:
		if int(q["enc"]) >= i:
			keep.append(q)
	_queue = keep


func alive_in(i: int) -> int:
	var n := 0
	var live: Array = []
	for en_v in (_st[i]["members"] as Array):
		if is_instance_valid(en_v) and not bool((en_v as Node).get("dead")):
			n += 1
			live.append(en_v)
	_st[i]["members"] = live
	return n


## Everyone still to be dealt with in the rooms woken so far, including those yet to appear.
func remaining() -> int:
	var n := _queue.size()
	for i in _st.size():
		var s := _st[i]
		if not bool(s["primed"]) or bool(s["cleared"]):
			continue
		n += alive_in(i)
		var waves := (_encs[i] as Dictionary).get("waves", []) as Array
		for w in range(int(s["wave_i"]), waves.size()):
			n += ((waves[w] as Dictionary).get("units", []) as Array).size()
	return n


func total_alive() -> int:
	var n := 0
	for e in _m.get_tree().get_nodes_in_group("enemy"):
		# Unaware guards on station elsewhere don't count against the pressure cap.
		if is_instance_valid(e) and not bool(e.get("dead")) and not bool(e.get("dormant")):
			n += 1
	return n


func tick(dt: float, player: Node3D) -> bool:
	_clock += dt
	var changed := false
	var pz := player.global_position.z
	for i in _encs.size():
		var e: Dictionary = _encs[i]
		var s := _st[i]
		var on_level := _on_level(e, player.global_position.y)
		if bool(s["cleared"]):
			continue
		if not bool(e.get("manual", false)):
			if not bool(s["primed"]) and on_level and pz <= float(e.get("prime_z", 999.0)):
				prime(i)
				changed = true
			if bool(s["primed"]) and not bool(s["entered"]) and on_level and pz <= float(e.get("room_z", 999.0)):
				s["entered"] = true
				on_room_entered(i)
				if _global_alarm:
					raise_alarm(i)
					_ripple(player.global_position, 60.0, 0.6)
				changed = true
		if not bool(s["primed"]):
			continue
		var waves := e.get("waves", []) as Array
		var wi := int(s["wave_i"])
		if bool(s["alerted"]) and wi < waves.size():
			var w: Dictionary = waves[wi]
			if _clock - float(s["alert_t"]) >= float(w.get("after", 0.0)) and alive_in(i) <= int(w.get("max_alive", 3)):
				var t := _clock
				for kind in (w.get("units", []) as Array):
					_queue.append({"enc": i, "kind": str(kind), "t": t, "wait": 0.0})
					t += randf_range(0.8, 1.5)
				s["wave_i"] = wi + 1
		# Cleared: nobody left on station and either the alarm never went up (stealth)
		# or every reinforcement wave has been sent and dealt with.
		var pending := false
		for q in _queue:
			if int(q["enc"]) == i:
				pending = true
				break
		if not pending and alive_in(i) == 0 and (not bool(s["alerted"]) or int(s["wave_i"]) >= waves.size()):
			s["cleared"] = true
			changed = true
	_tick_queue(dt, player)
	return changed


func _tick_queue(dt: float, player: Node3D) -> void:
	if _queue.is_empty():
		return
	var active := total_alive()
	var keep: Array[Dictionary] = []
	for q in _queue:
		if _clock < float(q["t"]):
			keep.append(q)
			continue
		var i := int(q["enc"])
		if active >= MAX_ACTIVE or _clock - _last_spawn < GLOBAL_SPAWN_GAP or _clock - float(_st[i]["last_spawn"]) < ENC_SPAWN_GAP:
			keep.append(q)
			continue
		var e: Dictionary = _encs[i]
		# The dead don't use doors: they come up through the floor.
		var dead_kind := str(q["kind"]) in ["zombie", "ghoul"]
		var entry: Variant = _pick_grave(e.get("graves", []) as Array, player) if dead_kind \
			else _pick_entry(e.get("entries", []) as Array, player, float(q["wait"]) >= HIDE_WAIT)
		if entry == null:
			q["wait"] = float(q["wait"]) + dt
			keep.append(q)
			continue
		var pos := entry as Vector3
		var en: Node = _m.call("spawn_story_unit", str(q["kind"]), pos, int(e.get("diff", 2)), i,
			false, player.global_position, [])
		if en:
			(_st[i]["members"] as Array).append(en)
			if dead_kind and en.has_method("rise"):
				en.call("rise")
			active += 1
			_last_spawn = _clock
			_st[i]["last_spawn"] = _clock
			_flash_lamp(pos)
	_queue = keep


## A grave close enough to matter, not under his feet, and not the one just used.
func _pick_grave(graves: Array, player: Node3D) -> Variant:
	var ppos := player.global_position
	var near: Array[Vector3] = []
	var best: Variant = null
	var best_d := INF
	for gv in graves:
		var g := gv as Vector3
		var d := g.distance_to(ppos)
		if d < 4.0 or absf(g.y - ppos.y) > 4.0:
			continue
		if d < best_d:
			best_d = d
			best = g
		if d < 26.0 and g != _last_grave:
			near.append(g)
	if not near.is_empty():
		best = near[randi() % near.size()]
	if best != null:
		_last_grave = best as Vector3
	return best


## Prefer the nearest door the player can't currently see (and that isn't behind them),
## so reinforcements appear to arrive rather than materialise.
func _pick_entry(entries: Array, player: Node3D, force: bool) -> Variant:
	if entries.is_empty():
		return null
	var cam := player.get_viewport().get_camera_3d() if player.is_inside_tree() else null
	var ppos := player.global_position
	var best: Variant = null
	var best_score := INF
	var far: Variant = null
	var far_d := -1.0
	for ev in entries:
		if not (ev is Vector3):
			continue
		var p := ev as Vector3
		var d := p.distance_to(ppos)
		if d > far_d:
			far_d = d
			far = p
		if d < MIN_ENTRY_DIST:
			continue
		if not _hidden_from(cam, ppos, p):
			continue
		var score := d
		if p.z > ppos.z + 8.0:
			score += 60.0 # behind the player: only if nothing ahead works
		if score < best_score:
			best_score = score
			best = p
	if best == null and force:
		return far
	return best


func _hidden_from(cam: Camera3D, ppos: Vector3, p: Vector3) -> bool:
	var eye := cam.global_position if cam else ppos + Vector3(0.0, 1.6, 0.0)
	var target := p + Vector3(0.0, 1.3, 0.0)
	if cam:
		var fwd := -cam.global_transform.basis.z
		var to := (target - eye).normalized()
		if fwd.dot(to) < 0.45:
			return true
	var space := (_m as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, target)
	q.collision_mask = 1
	return not space.intersect_ray(q).is_empty()


func _flash_lamp(pos: Vector3) -> void:
	var best: StandardMaterial3D = null
	var best_d := 3.5
	for l in _lamps:
		if not (l is Dictionary):
			continue
		var d := ((l as Dictionary)["pos"] as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			best = (l as Dictionary)["mat"] as StandardMaterial3D
	if best == null or not _m.is_inside_tree():
		return
	var tw := _m.create_tween()
	tw.tween_property(best, "emission_energy_multiplier", 4.5, 0.12)
	tw.tween_property(best, "emission_energy_multiplier", 1.2, 0.5)
	tw.tween_property(best, "emission_energy_multiplier", 4.5, 0.12)
	tw.tween_property(best, "emission_energy_multiplier", 0.35, 1.6)


func debug_state() -> Array:
	var out: Array = []
	for i in _st.size():
		var s := _st[i]
		out.append("%s p%d a%d w%d c%d n%d" % [s["id"], int(s["primed"]), int(s["alerted"]), int(s["wave_i"]), int(s["cleared"]), alive_in(i)])
	return out


## Route goal through the level's doorways when the enemy and player are in different zones.
func route_goal(from: Vector3, to: Vector3, bias: float) -> Variant:
	if _portals.is_empty():
		return null
	if not is_nan(_surface_y):
		var up_from := from.y > _surface_y
		if up_from and to.y > _surface_y:
			return null
		if up_from:
			# On the surface, he's below: through the mausoleum door and down the stair.
			var door := (_portals[0] as Dictionary)["pos"] as Vector3
			var inside := absf(from.x) < 1.6 and from.z < door.z + 1.0
			var g := door + Vector3(0.0, 0.0, -14.0 if inside else -0.4)
			g.y = from.y
			return g
	var zf := _zone(from.z)
	var zt := _zone(to.z)
	if zf == zt:
		return null
	var idx := zf - 1 if zf > zt else zf
	if idx < 0 or idx >= _portals.size():
		return null
	var p: Dictionary = _portals[idx]
	var pos: Vector3 = p["pos"] as Vector3
	var push := 2.2 if zf > zt else -2.2
	var goal := pos + Vector3(bias * float(p.get("width", 6.0)) * 0.3, 0.0, push)
	goal.y = from.y
	return goal


func _zone(z: float) -> int:
	var n := 0
	for p in _portals:
		if z < ((p as Dictionary)["pos"] as Vector3).z:
			n += 1
	return n
