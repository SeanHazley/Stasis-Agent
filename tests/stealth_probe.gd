extends SceneTree

## Dev helper: stealth rules on Mission 03 (Meridian Skyline).
##  - crouched movement right behind an unaware guard is silent
##  - standing movement behind the same guard is heard: he turns toward the sound
##  - the suppressed 92FS-SD makes no gunfire noise, a loud gun does
##  - a guard killed with the suppressed pistol drops without waking his neighbours
## Windowed:
##  - a dropped gun is not grabbed automatically: it is outlined and taken with [E]
##   godot --path . --resolution 1280x720 -s tests/stealth_probe.gd -- [shot_dir]

const RunCfg = preload("res://scripts/run_config.gd")
const SAVE := "user://stasis_agent_save.json"

var _main: Node
var _m: Node
var _fails: Array[String] = []
var _save_backup := ""
var _out := ""


func _initialize() -> void:
	RunCfg.intro_completed = true
	if FileAccess.file_exists(SAVE):
		_save_backup = FileAccess.get_file_as_string(SAVE)
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
		var p := _player()
		if p:
			p.set("health", 100.0)


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await _wait(1)


func _player() -> Node3D:
	return get_first_node_in_group("player") as Node3D


func _check(ok: bool, msg: String) -> void:
	print("STEALTH CHECK %s %s" % ["ok  " if ok else "FAIL", msg])
	if not ok:
		_fails.append(msg)


func _guards() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			out.append(e as Node3D)
	return out


func _tp(pos: Vector3, yaw: float) -> void:
	var p := _player()
	p.global_position = pos
	p.set("velocity", Vector3.ZERO)
	p.set("_prev_phys_pos", pos)
	p.set("_curr_phys_pos", pos)
	p.set("yaw", yaw)
	p.set("pitch", -0.05)


func _asleep() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in _guards():
		if bool(c.get("dormant")) and float(c.get("_alert_delay")) <= 0.0:
			out.append(c)
	return out


func _woke(asleep: Array[Node3D]) -> int:
	var n := 0
	for c in asleep:
		if is_instance_valid(c) and not bool(c.get("dead")) and (not bool(c.get("dormant")) or float(c.get("_alert_delay")) > 0.0):
			n += 1
	return n


func _fwd(n: Node3D) -> Vector3:
	var f := -n.global_transform.basis.z
	f.y = 0.0
	return f.normalized()


func _creep_behind(g: Node3D, dist: float, crouch: bool) -> float:
	var back := -_fwd(g)
	var pos := g.global_position + back * dist + Vector3(0.0, 0.1, 0.0)
	_tp(pos, atan2(back.x, back.z))
	var p := _player()
	p.set("crouching", crouch)
	p.call("_update_collider_height")
	await _wait(6)
	var before := _fwd(g)
	var max_noise := 0.0
	Input.action_press("move_left")
	var end := Time.get_ticks_msec() + 1400
	while Time.get_ticks_msec() < end:
		await _wait(1)
		max_noise = maxf(max_noise, float(p.call("footstep_noise_radius")))
	Input.action_release("move_left")
	await _secs(0.9)
	print("  creep crouch=%s noise=%.1f suspicion=%.2f heard_t=%.2f dormant=%s turn_dot=%.2f" % [
		crouch, max_noise, float(g.get("_suspicion")), float(g.get("_heard_t")), g.get("dormant"), before.dot(_fwd(g))])
	return before.dot(_fwd(g))


func _run() -> void:
	await _wait(30)
	_m = get_first_node_in_group("match")
	_m.call("start_story_mode", "story_rooftops")
	await _wait(10)
	var hud := _main.get_node("HUD/Root")
	if hud.has_method("stop_story_cutscene"):
		hud.call("stop_story_cutscene")
	await _wait(20)
	var p := _player()
	_check(str(p.get("equipped_weapon")) == "pistol" and bool(p.call("is_weapon_suppressed")), "mission starts with the suppressed pistol")

	var guards := _guards()
	var g: Node3D = null
	for c in guards:
		if bool(c.get("dormant")):
			g = c
			break
	_check(g != null, "found an unaware guard")
	if g == null:
		_finish()
		return
	for c in guards:
		if c != g:
			c.set_physics_process(false)
	var look := g.global_position + _fwd(g) * 6.0
	g.call("set_dormant", look, [])
	await _wait(10)

	# Crouched: silent.
	var dot_c := await _creep_behind(g, 4.0, true)
	_check(bool(g.get("dormant")) and float(g.get("_suspicion")) < 0.3 and dot_c > 0.9, "crouched creeping behind a guard is silent")

	# Gunfire noise: suppressed pistol vs a loud gun.
	# Guards stay frozen so only noise (alert calls) is measured, never sight.
	g.set_physics_process(false)
	_tp(g.global_position - _fwd(g) * 6.0 + Vector3(0.0, 0.1, 0.0), 0.0)
	p.set("crouching", true)
	await _wait(5)
	var asleep := _asleep()
	var ms: Dictionary = _m.get("_shot_mag")
	ms["pistol"] = 15
	_m.call("_on_player_ammo_changed", "pistol", 14, 15, 60)
	await _secs(1.5)
	var woke := _woke(asleep)
	_check(woke == 0, "suppressed pistol shot wakes nobody (%d woke)" % woke)

	# A silent kill: neighbours stay asleep.
	var victim: Node3D = null
	for c in _guards():
		if c != g and bool(c.get("dormant")) and c.global_position.distance_to(g.global_position) < 12.0:
			victim = c
			break
	if victim == null:
		victim = g
	asleep = _asleep()
	asleep.erase(victim)
	victim.call("take_precision_hit", p.global_position)
	await _secs(2.0)
	woke = _woke(asleep)
	_check(bool(victim.get("dead")) and woke == 0, "suppressed headshot kill is silent (%d woke)" % woke)

	# Standing: heard, he turns toward the footsteps.
	g.set_physics_process(true)
	g.call("set_dormant", look, [])
	await _wait(10)
	var dot_s := await _creep_behind(g, 4.0, false)
	_check(dot_s < 0.6 or not bool(g.get("dormant")), "standing footsteps behind a guard are heard (he turns)")

	# Sanity: a loud gun still carries.
	asleep = _asleep()
	if asleep.is_empty():
		_check(false, "no unaware guards left for the loud-gun check")
		_finish()
		return
	_tp(asleep[0].global_position - _fwd(asleep[0]) * 6.0 + Vector3(0.0, 0.1, 0.0), 0.0)
	await _wait(5)
	ms["magnum"] = 6
	_m.call("_on_player_ammo_changed", "magnum", 5, 6, 12)
	await _secs(2.0)
	woke = _woke(asleep)
	_check(woke > 0, "an unsuppressed gunshot still wakes guards (%d woke)" % woke)

	# Weapon pickup: proximity outline + [E], no auto-grab.
	for c in _guards():
		c.call("take_body_hit", 9999.0, p.global_position)
	await _wait(5)
	var fwd := -(p.get_node("CameraPivot") as Node3D).global_transform.basis.z if p.has_node("CameraPivot") else Vector3(0, 0, -1)
	fwd.y = 0.0
	var pk_pos := p.global_position + fwd.normalized() * 1.3
	var pk: Node3D = load("res://scripts/weapon_pickup.gd").spawn(p, pk_pos, "smg", "VX-9 SMG")
	await _secs(0.6)
	_check(is_instance_valid(pk) and not bool(pk.get("collected")) and p.get("near_swap_pickup") == pk and bool(pk.get("highlighted")), "standing at a gun outlines it and offers [E] (no auto-grab)")
	if not _out.is_empty():
		await _wait(4)
		root.get_texture().get_image().save_png(_out.path_join("pickup_prompt.png"))
	var ev := InputEventAction.new()
	ev.action = "takedown"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(3)
	var ev_up := InputEventAction.new()
	ev_up.action = "takedown"
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await _wait(5)
	_check((p.get("owned_weapons") as Array).has("smg"), "[E] picks the gun up")
	_finish()


func _finish() -> void:
	print("STEALTH_PROBE ", JSON.stringify({"pass": _fails.is_empty(), "fails": _fails}))
	if not _save_backup.is_empty():
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	quit()
