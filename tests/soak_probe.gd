extends SceneTree

## Dev helper: plays the real game loop hard and fast to shake out runtime
## errors. Every arena, several waves each, killing with every method, plus
## leaps, cover, grenades, damage, saves/loads, augment drafts, death, retry
## and trips back to the menu. Run windowed (physics needs a real viewport):
##   godot --path . --resolution 960x540 -s tests/soak_probe.gd
## then grep the output for "SCRIPT ERROR" / "ERROR".

const RunCfg = preload("res://scripts/run_config.gd")

var _main: Node
var _step := 0


func _initialize() -> void:
	RunCfg.intro_completed = true
	RunCfg.selected_env = "dockyard"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _log(msg: String) -> void:
	_step += 1
	print("SOAK %03d %s" % [_step, msg])


func _refresh() -> void:
	_main = current_scene


func _player() -> Node:
	return get_first_node_in_group("player")


func _alive_enemies() -> Array:
	var out: Array = []
	for n in get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not bool(n.get("dead")):
			out.append(n)
	return out


func _run() -> void:
	await _wait(30)
	await _kind_checks()
	for env in ["dockyard", "citadel", "foundry", "rooftop"]:
		await _play_env(env, 5)
	await _play_tutorial()
	await _death_and_retry()
	await _menu_round_trip()
	_log("DONE")
	quit(0)


func _check(ok: bool, msg: String) -> void:
	print("SOAK CHECK %s %s" % ["ok" if ok else "FAIL", msg])


func _kind_checks() -> void:
	await _start("dockyard")
	for wv in [1, 2, 3, 4, 6, 8, 10]:
		var roster: Array = _main.call("wave_roster", wv, mini(3 + wv, 10))
		var riflemen := roster.count("rifleman")
		_check(riflemen >= 2 and roster.size() == mini(3 + wv, 10), "wave %d roster %s" % [wv, str(roster)])
	var p := _player() as Node3D
	var scene := load("res://scenes/enemy.tscn") as PackedScene
	var made := {}
	for k in ["breacher", "marksman", "juggernaut"]:
		var e := scene.instantiate()
		_main.add_child(e)
		(e as Node3D).global_position = p.global_position + Vector3(0, 0, -9)
		e.call("configure", 4, false, k)
		made[k] = e
	await _wait(30)
	var j: Node = made["juggernaut"]
	j.call("take_precision_hit", p.global_position)
	_check(not bool(j.get("dead")) and not bool(j.get("helmet_armored")), "juggernaut survives first headshot, helmet off")
	j.call("take_precision_hit", p.global_position)
	_check(bool(j.get("dead")), "juggernaut dies to second headshot")
	var j2 := scene.instantiate()
	_main.add_child(j2)
	(j2 as Node3D).global_position = p.global_position + Vector3(2, 0, -6)
	j2.call("configure", 4, false, "juggernaut")
	await _wait(5)
	j2.call("melee_kill", p.global_position)
	_check(not bool(j2.get("dead")), "juggernaut shrugs off armoured takedown")
	j2.call("execute_headshot", p.global_position)
	_check(bool(j2.get("dead")), "execute kills juggernaut")
	_check(float((made["juggernaut"] as Node).get("body_scale")) > 1.3, "juggernaut is big")
	# Let breacher and marksman act for a few seconds, then kill them.
	p.set("_grace", 99.0)
	await _wait(200)
	for k in ["breacher", "marksman"]:
		var e: Node = made[k]
		_check(not bool(e.get("dead")), "%s alive and acting (dist %.1f)" % [k, (e as Node3D).global_position.distance_to(p.global_position)])
		e.call("take_body_hit", 500.0, p.global_position, Vector3.ZERO)
	p.set("_grace", 0.0)
	await _wait(10)


func _start(env: String) -> void:
	_refresh()
	RunCfg.selected_env = env
	_main.call("start_run")
	await _wait(20)


func _play_env(env: String, waves: int) -> void:
	_log("env %s" % env)
	await _start(env)
	for w in waves:
		var p := _player()
		p.set("health", 100.0)
		p.set("_grace", 0.0)
		await _exercise_player(w)
		await _kill_wave(w)
		# Wait for the draft, then pick.
		for i in 200:
			if bool(_main.get("awaiting_augment")):
				break
			await _wait(1)
		if bool(_main.get("awaiting_augment")):
			_main.call("choose_augment", w % 3)
			_log("%s wave %d cleared -> wave %d" % [env, w + 1, int(_main.get("wave"))])
		else:
			_log("%s wave %d: NO DRAFT (alive=%d advancing=%s)" % [env, w + 1, int(_main.get("alive")), str(_main.get("_advancing"))])
		await _wait(25)
		if bool(_main.call("is_multi_chamber")) and str(_main.get("chamber_state")) == "advance":
			var target_idx: int = int(_main.get("target_chamber_index"))
			var chambers: Array = _main.get("chambers")
			if target_idx >= 0 and target_idx < chambers.size():
				var trig: Rect2 = chambers[target_idx]["trigger"]
				var pl := _player() as Node3D
				pl.global_position = Vector3(trig.position.x + trig.size.x * 0.5, 0.1, trig.position.y + trig.size.y * 0.5)
				await _wait(25)
				_log("%s entered chamber %d (%s) -> state=%s alive=%d" % [env, target_idx, str(_main.get("active_chamber_name")), str(_main.get("chamber_state")), int(_main.get("alive"))])
		if w == 2:
			_main.call("quick_save")
			await _wait(5)
			_main.call("load_saved_game")
			await _wait(30)
			_refresh()
			_log("%s save/load ok wave=%d ch=%d state=%s" % [env, int(_main.get("wave")), int(_main.get("active_chamber_index")), str(_main.get("chamber_state"))])


func _exercise_player(w: int) -> void:
	var p := _player()
	# Move around, crouch, cover in/out, a leap.
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _wait(25)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	p.call("toggle_crouch")
	await _wait(5)
	p.call("toggle_crouch")
	if p.call("try_enter_cover"):
		p.set("_cover_peek_t", 0.5)
		await _wait(10)
		p.call("exit_cover")
	p.call("begin_shootdodge", Vector3(1, 0, 0) if w % 2 == 0 else Vector3(0, 0, -1))
	for i in 240:
		if str(p.get("leap_phase")) == "none" and not bool(p.get("shootdodge_air")):
			break
		await _wait(1)
	if bool(p.get("prone")):
		p.call("stand_up")
	Engine.time_scale = 1.0
	# Pause/armory open-close and some damage.
	var hud := _main.get_node("HUD/Root")
	hud.call("set_menu_open", true, 2)
	await _wait(5)
	hud.call("set_menu_open", true, 1)
	await _wait(3)
	hud.call("set_menu_open", false)
	p.set("_grace", 0.0)
	p.call("hurt", 12.0)
	await _wait(5)


func _kill_wave(w: int) -> void:
	var p := _player()
	var guard := 0
	while not _alive_enemies().is_empty() and guard < 30:
		guard += 1
		var foes := _alive_enemies()
		var method := (guard + w) % 6
		match method:
			0:
				# Mark & Execute volley.
				var fwd: Vector3 = p.call("_planar_forward")
				for i in mini(3, foes.size()):
					var e: Node3D = foes[i]
					e.global_position = (p as Node3D).global_position + fwd * (5.0 + i) + Vector3(i - 1, 0, 0) * 2.0
					p.call("mark_enemy", e)
				p.set("execute_gauge", 1.0)
				await _wait(3)
				p.call("_try_execute")
				for i in 240:
					if not bool(p.get("executing")):
						break
					await _wait(1)
				Engine.time_scale = 1.0
			1:
				var e: Node = foes[0]
				e.call("take_body_hit", 40.0, (p as Node3D).global_position, (e as Node3D).global_position + Vector3(0, 1.2, 0))
				e.call("take_body_hit", 80.0, (p as Node3D).global_position, (e as Node3D).global_position + Vector3(0, 1.2, 0))
			2:
				foes[0].call("take_precision_hit", (p as Node3D).global_position)
			3:
				var e: Node3D = foes[0]
				e.global_position = (p as Node3D).global_position + (p.call("_planar_forward") as Vector3) * 1.4
				await _wait(2)
				if not p.call("try_takedown"):
					e.call("melee_kill", (p as Node3D).global_position)
			4:
				# Grenade in the middle of them.
				var e: Node3D = foes[0]
				var g := preload("res://scripts/grenade.gd")
				g.spawn(e.global_position + Vector3(0, 1.0, 0), e.global_position, e)
				await _wait(150)
				for f in _alive_enemies():
					f.call("take_body_hit", 200.0, (p as Node3D).global_position, Vector3.ZERO)
			5:
				for f in foes:
					f.call("stagger", (p as Node3D).global_position, 0.5)
				await _wait(10)
				foes[0].call("execute_headshot", (p as Node3D).global_position)
		await _wait(6)
		p.set("health", 100.0)


func _play_tutorial() -> void:
	_log("tutorial")
	await _start("tutorial")
	for step in 6:
		for e in _alive_enemies():
			e.call("take_precision_hit", (_player() as Node3D).global_position)
		await _wait(90)
		_log("tutorial step now %d" % int(_main.get("tutorial_step")))


func _death_and_retry() -> void:
	_log("death")
	await _start("dockyard")
	var p := _player()
	p.set("_grace", 0.0)
	p.call("hurt", 500.0)
	await _wait(60)
	var hud := _main.get_node("HUD/Root")
	hud.call("_retry")
	await _wait(40)
	_refresh()
	_log("retry -> in_menu=%s wave=%d" % [str(_main.get("in_main_menu")), int(_main.get("wave"))])


func _menu_round_trip() -> void:
	_log("menu round trip")
	await _start("foundry")
	await _wait(30)
	_main.call("return_to_main_menu")
	await _wait(60)
	_refresh()
	_log("back in menu=%s" % str(_main.get("in_main_menu")))
	await _start("citadel")
	await _wait(60)
