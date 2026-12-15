extends SceneTree

## Comprehensive functional & physics verification probe covering:
## 1. Overcoat mesh geometry + live idle/sprint/crouch/cover billow orientation
## 2. Realistic movement (smooth accel/decel, sprint, banking, stride cadence, crouch blend, free traversal)
## 3. Smooth cover (glide-in entry, lateral slide, low peek, high edge lean, corner wrap, detach, varied ArenaProps)
## 4. Multi-chamber maps (dockyard, citadel, foundry, rooftop), gates, triggers, enemy nav, HUD, save/load, tutorial
##
## Run windowed so Jolt physics + Viewport + HUD all execute:
##   godot --path . --resolution 1280x720 -s tests/verify_features_probe.gd

const RunCfg := preload("res://scripts/run_config.gd")
const SaveMgr := preload("res://scripts/save_manager.gd")

var _main: Node
var _fails: Array[String] = []
var _notes: Array[String] = []


func _initialize() -> void:
	RunCfg.intro_completed = true
	RunCfg.selected_env = "dockyard"
	RunCfg.selected_character = "vampire"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	call_deferred("_run")


func _wait(frames: int) -> void:
	for _i in frames:
		await process_frame


func _wait_phys(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("VERIFY_FAIL: ", msg)


func _note(msg: String) -> void:
	_notes.append(msg)
	print("VERIFY_OK: ", msg)


func _player() -> CharacterBody3D:
	return get_first_node_in_group("player") as CharacterBody3D


func _alive_enemies() -> Array:
	var out: Array = []
	for n in get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not bool(n.get("dead")):
			out.append(n)
	return out


func _release_all_inputs() -> void:
	for act in ["move_forward", "move_back", "move_left", "move_right", "sprint", "aim", "cover", "crouch", "shoot"]:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func _clear_enemies() -> void:
	var p := _player()
	var ppos := p.global_position if p else Vector3.ZERO
	for e in _alive_enemies():
		if is_instance_valid(e):
			e.call("execute_headshot", ppos)


func _run() -> void:
	await _wait(25)
	_check_overcoat_mesh()
	await _start_env("dockyard")
	await _check_overcoat_runtime_and_movement()
	await _check_smooth_cover_and_varied_props()
	for env_id in ["dockyard", "citadel", "foundry", "rooftop"]:
		await _check_multi_chamber_env(env_id)
	await _check_tutorial()
	_release_all_inputs()
	var report := {
		"pass": _fails.is_empty(),
		"fail_count": _fails.size(),
		"fails": _fails,
		"checks_passed": _notes.size(),
	}
	print("VERIFY_FEATURES " + JSON.stringify(report))
	quit(0 if _fails.is_empty() else 1)


func _start_env(env_id: String) -> void:
	_release_all_inputs()
	_main = current_scene
	RunCfg.selected_env = env_id
	_main.call("start_run")
	await _wait_phys(15)
	await _wait(10)
	_main = current_scene


func _check_overcoat_mesh() -> void:
	var coat_data: Dictionary = HumanMesh.coat_skirt(32)
	var outer := coat_data.get("outer") as ArrayMesh
	var inner := coat_data.get("inner") as ArrayMesh
	if outer == null or inner == null:
		_fail("HumanMesh.coat_skirt(32) did not return outer/inner ArrayMeshes")
		return
	var arrays := outer.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var front_apron_hits := 0
	var back_panel_verts := 0
	for v in verts:
		if v.z > 0.06 and v.y < -0.10 and v.y > -0.58:
			back_panel_verts += 1
	# Check triangle centroids in front-center zone (-Z, |x|<0.045, y in [-0.56, -0.16])
	var tri_count := indices.size() / 3 if not indices.is_empty() else verts.size() / 3
	for t in tri_count:
		var a: Vector3 = verts[indices[t * 3]] if not indices.is_empty() else verts[t * 3]
		var b: Vector3 = verts[indices[t * 3 + 1]] if not indices.is_empty() else verts[t * 3 + 1]
		var c: Vector3 = verts[indices[t * 3 + 2]] if not indices.is_empty() else verts[t * 3 + 2]
		var cen := (a + b + c) / 3.0
		if cen.z < -0.04 and absf(cen.x) < 0.045 and cen.y < -0.16 and cen.y > -0.56:
			front_apron_hits += 1
	if front_apron_hits > 0:
		_fail("coat_skirt has %d solid triangles covering front-center (-Z apron zone)" % front_apron_hits)
	if back_panel_verts < 40:
		_fail("coat_skirt missing solid back drape geometry (+Z verts=%d)" % back_panel_verts)
	if front_apron_hits == 0 and back_panel_verts >= 40:
		_note("coat_skirt mesh geometry verified (front_apron_hits=0, back_verts=%d)" % back_panel_verts)


func _check_overcoat_runtime_and_movement() -> void:
	var p := _player()
	if p == null:
		_fail("missing player in dockyard")
		return
	# Clear enemies so combat/hits don't interfere with pure locomotion & coat measurements
	for n in _alive_enemies():
		n.set_physics_process(false)
		n.global_position = Vector3(0.0, 0.0, -7.5)
	p.set("_grace", 999.0)
	p.set("health", 100.0)
	p.global_position = Vector3(0.0, 0.1, 14.5)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	p.set("pitch", 0.0)
	await _wait_phys(25)

	var coat_tail := p.get("_coat_tail") as Node3D
	if coat_tail == null:
		_fail("player._coat_tail node is null")
		return

	# 1. Idle coat orientation (must hang softly backward <= 0, never forward > +2)
	var idle_rx: float = coat_tail.rotation_degrees.x
	if idle_rx > 1.0:
		_fail("idle CoatTail rotation_degrees.x is positive (%.2f deg, swinging forward like apron)" % idle_rx)
	else:
		_note("idle CoatTail pitch=%.2f deg (clean back drape)" % idle_rx)

	# 2. Smooth acceleration check
	Input.action_press("move_forward")
	await _wait_phys(1)
	var spd_f1 := Vector2(p.velocity.x, p.velocity.z).length()
	var walk_spd: float = float(p.get("WALK_SPEED"))
	if spd_f1 >= walk_spd * 0.90:
		_fail("movement snapped instantly to full walk speed on frame 1 (%.2f / %.2f)" % [spd_f1, walk_spd])
	await _wait_phys(28)
	var spd_walk := Vector2(p.velocity.x, p.velocity.z).length()
	if spd_walk < walk_spd * 0.82:
		_fail("walk speed did not ramp up cleanly (%.2f / %.2f)" % [spd_walk, walk_spd])
	else:
		_note("smooth walk acceleration ok (frame1=%.2f -> settled=%.2f)" % [spd_f1, spd_walk])

	# 3. Smooth deceleration check
	Input.action_release("move_forward")
	await _wait_phys(1)
	var decel_f1 := Vector2(p.velocity.x, p.velocity.z).length()
	if decel_f1 < walk_spd * 0.20:
		_fail("movement snapped instantly to zero on release (frame1=%.2f)" % decel_f1)
	await _wait_phys(30)
	var decel_settled := Vector2(p.velocity.x, p.velocity.z).length()
	if decel_settled > 0.40:
		_fail("movement did not decelerate to stop cleanly (%.2f)" % decel_settled)
	else:
		_note("smooth deceleration ok (release_f1=%.2f -> settled=%.2f)" % [decel_f1, decel_settled])

	# 4. Sprint + coat billow backward + stride cadence + turn banking
	p.global_position = Vector3(0.0, 0.1, 15.0)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	await _wait_phys(5)
	var prev_stride: float = float(p.get("_stride_phase"))
	var stride_accum := 0.0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var min_sprint_coat_rx := 999.0
	var max_sprint_coat_rx := -999.0
	var max_sprint_spd := 0.0
	var max_turn_bank := 0.0
	for i in 45:
		if i >= 20 and i < 36:
			p.set("yaw", float(p.get("yaw")) + 0.028)
		await _wait_phys(1)
		var cur_stride: float = float(p.get("_stride_phase"))
		stride_accum += fposmod(cur_stride - prev_stride, TAU)
		prev_stride = cur_stride
		var sp := Vector2(p.velocity.x, p.velocity.z).length()
		max_sprint_spd = maxf(max_sprint_spd, sp)
		var crx: float = coat_tail.rotation_degrees.x
		if i >= 12:
			min_sprint_coat_rx = minf(min_sprint_coat_rx, crx)
			max_sprint_coat_rx = maxf(max_sprint_coat_rx, crx)
		var bank := absf(float(p.get("_turn_lean"))) + absf(float(p.get("_lean_side")))
		max_turn_bank = maxf(max_turn_bank, bank)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var stride_delta: float = stride_accum
	var sprint_spd: float = float(p.get("SPRINT_SPEED"))
	if max_sprint_spd < sprint_spd * 0.82:
		_fail("sprint speed too low (%.2f vs %.2f)" % [max_sprint_spd, sprint_spd])
	if min_sprint_coat_rx > -10.0 or max_sprint_coat_rx > 0.0:
		_fail("sprint CoatTail did not billow backward cleanly (min=%.2f max=%.2f deg)" % [min_sprint_coat_rx, max_sprint_coat_rx])
	else:
		_note("sprint CoatTail billows backward (min=%.2f max=%.2f deg), spd=%.2f" % [min_sprint_coat_rx, max_sprint_coat_rx, max_sprint_spd])
	if stride_delta < 2.0:
		_fail("stride_phase barely advanced during sprint (delta=%.2f)" % stride_delta)
	if max_turn_bank < 0.015:
		_fail("turn banking/lateral lean missing during curved sprint (max=%.4f)" % max_turn_bank)
	else:
		_note("stride cadence (delta=%.2f) and turn banking (%.3f) verified" % [stride_delta, max_turn_bank])

	# 5. Smooth crouch transition & crouched coat pitch
	await _wait_phys(20)
	p.call("toggle_crouch")
	await _wait_phys(2)
	var cb_mid: float = float(p.get("crouch_blend"))
	if cb_mid <= 0.02 or cb_mid >= 0.98:
		_fail("crouch_blend did not interpolate smoothly (after 2 frames=%.3f)" % cb_mid)
	await _wait_phys(35)
	var cb_full: float = float(p.get("crouch_blend"))
	var crouch_coat_rx: float = coat_tail.rotation_degrees.x
	if cb_full < 0.88:
		_fail("crouch_blend did not settle near 1.0 (%.3f)" % cb_full)
	if crouch_coat_rx > -5.0:
		_fail("crouched CoatTail did not drape backward (%.2f deg)" % crouch_coat_rx)
	else:
		_note("smooth crouch blend (%.2f->%.2f) and crouched CoatTail (%.2f deg) ok" % [cb_mid, cb_full, crouch_coat_rx])
	p.call("toggle_crouch")
	await _wait_phys(35)
	if float(p.get("crouch_blend")) > 0.15:
		_fail("stand-up crouch_blend did not return near 0 (%.3f)" % float(p.get("crouch_blend")))


func _check_smooth_cover_and_varied_props() -> void:
	var p := _player()
	var coat_tail := p.get("_coat_tail") as Node3D
	var test_holder := Node3D.new()
	test_holder.name = "VerifyCoverProps"
	_main.add_child(test_holder)

	# Clear spot in Dockyard Ch0 (x=0, z=4..14 is kept clear)
	# A) Low cover crate (2.4 x 1.15 x 1.0) at (0, 0.575, 4.0)
	var low_box := StaticBody3D.new()
	low_box.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 1.15, 1.0)
	cs.shape = bs
	low_box.add_child(cs)
	low_box.position = Vector3(0.0, 0.575, 4.0)
	test_holder.add_child(low_box)
	await _wait_phys(3)

	# Smooth glide-in cover entry from ~2.4m away (z = 6.9, box south face is z = 4.5)
	p.global_position = Vector3(0.0, 0.1, 6.9)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	p.set("pitch", 0.0)
	await _wait_phys(2)
	var start_pos := p.global_position
	var entered: bool = bool(p.call("try_enter_cover"))
	var immediate_jump := p.global_position.distance_to(start_pos)
	var entering_flag: bool = bool(p.get("cover_entering"))
	if not entered or not bool(p.get("in_cover")) or not bool(p.get("cover_low")):
		_fail("low cover try_enter_cover failed from 2.4m")
	elif immediate_jump > 0.50 or not entering_flag:
		_fail("cover entry teleported instead of smooth glide (jump=%.2fm, cover_entering=%s)" % [immediate_jump, str(entering_flag)])
	else:
		_note("smooth glide-in cover entry started (immediate_jump=%.3fm, cover_entering=true)" % immediate_jump)

	# Let glide-in settle
	await _wait_phys(40)
	var arrived_dist := absf(p.global_position.z - 4.94)
	if bool(p.get("cover_entering")) or arrived_dist > 0.35:
		_fail("cover glide-in did not arrive cleanly at wall (entering=%s z=%.2f)" % [str(p.get("cover_entering")), p.global_position.z])
	else:
		_note("cover glide-in arrived cleanly at z=%.2f" % p.global_position.z)

	# Check coat pitch in low cover
	if coat_tail and coat_tail.rotation_degrees.x > -4.0:
		_fail("low cover CoatTail not draped back (%.2f deg)" % coat_tail.rotation_degrees.x)

	# Lateral slide + facing blend transition
	var x_before := p.global_position.x
	Input.action_press("move_left")
	await _wait_phys(18)
	Input.action_release("move_left")
	var x_left := p.global_position.x
	var face_left: float = float(p.get("_cover_facing_blend"))
	Input.action_press("move_right")
	await _wait_phys(24)
	Input.action_release("move_right")
	var x_right := p.global_position.x
	var face_right: float = float(p.get("_cover_facing_blend"))
	if x_left >= x_before - 0.15 or x_right <= x_left + 0.25:
		_fail("cover lateral slide did not move smoothly left/right (%.2f -> %.2f -> %.2f)" % [x_before, x_left, x_right])
	elif face_left >= face_right:
		_fail("cover facing blend did not shift smoothly from left to right (%.2f vs %.2f)" % [face_left, face_right])
	else:
		_note("cover slide & facing blend smooth (x: %.2f->%.2f->%.2f, face: %.2f->%.2f)" % [x_before, x_left, x_right, face_left, face_right])

	# Low cover peek over obstacle when aiming
	Input.action_press("aim")
	await _wait_phys(28)
	var peek_blend: float = float(p.get("_cover_peek_blend"))
	var cam_h: float = float(p.get("_cam_pivot_h"))
	if not bool(p.get("cover_peeking")) or peek_blend < 0.65 or cam_h < 1.42:
		_fail("low cover peek did not rise smoothly (peeking=%s blend=%.2f cam_h=%.2f)" % [str(p.get("cover_peeking")), peek_blend, cam_h])
	else:
		_note("low cover peek rose smoothly (blend=%.2f cam_h=%.2f)" % [peek_blend, cam_h])
	Input.action_release("aim")
	await _wait_phys(30)
	if float(p.get("_cover_peek_blend")) > 0.25:
		_fail("low cover peek did not ease back down on release (blend=%.2f)" % float(p.get("_cover_peek_blend")))

	# Corner wrap around east edge of low crate
	var old_n: Vector3 = p.get("cover_normal")
	Input.action_press("move_right")
	var wrapped := false
	for _i in 65:
		await _wait_phys(1)
		var cur_n: Vector3 = p.get("cover_normal")
		if absf(old_n.dot(cur_n)) < 0.35:
			wrapped = true
			break
	Input.action_release("move_right")
	await _wait_phys(25)
	if not wrapped or not bool(p.get("in_cover")) or bool(p.get("cover_wrapping")):
		_fail("corner wrap around crate edge failed (wrapped=%s in_cover=%s wrapping=%s)" % [str(wrapped), str(p.get("in_cover")), str(p.get("cover_wrapping"))])
	else:
		_note("smooth curved corner wrap around crate verified")

	# Clean detach by pulling away from cover normal
	var cn: Vector3 = p.get("cover_normal")
	p.set("yaw", atan2(-cn.x, -cn.z)) # face away from cover (along cover_normal)
	await _wait_phys(2)
	Input.action_press("move_forward")
	await _wait_phys(30)
	Input.action_release("move_forward")
	if bool(p.get("in_cover")):
		_fail("pulling away from cover did not cleanly detach")
	else:
		_note("intentional pull-away cover detach clean")

	low_box.queue_free()
	await _wait_phys(3)

	# B) High cover pillar (1.5 x 2.7 x 1.0) -> edge detection + lean out
	var tall_box := StaticBody3D.new()
	tall_box.collision_layer = 1
	var tcs := CollisionShape3D.new()
	var tbs := BoxShape3D.new()
	tbs.size = Vector3(1.5, 2.7, 1.0)
	tcs.shape = tbs
	tall_box.add_child(tcs)
	tall_box.position = Vector3(0.0, 1.35, 4.0)
	test_holder.add_child(tall_box)
	await _wait_phys(3)

	p.global_position = Vector3(0.45, 0.1, 6.1)
	p.velocity = Vector3.ZERO
	p.set("yaw", 0.0)
	await _wait_phys(2)
	if not bool(p.call("try_enter_cover")) or bool(p.get("cover_low")):
		_fail("high cover attach failed against 2.7m pillar")
	else:
		await _wait_phys(35)
		Input.action_press("move_right")
		await _wait_phys(12)
		Input.action_release("move_right")
		await _wait_phys(5)
		Input.action_press("aim")
		await _wait_phys(25)
		var peek_dir: float = float(p.get("cover_peek_dir"))
		var hi_blend: float = float(p.get("_cover_peek_blend"))
		if absf(peek_dir) < 0.5 or hi_blend < 0.60:
			_fail("high cover edge lean failed (edge=%s peek_dir=%.2f blend=%.2f)" % [str(p.get("cover_at_edge")), peek_dir, hi_blend])
		else:
			_note("high cover edge lean verified (peek_dir=%.1f blend=%.2f)" % [peek_dir, hi_blend])
		Input.action_release("aim")
		await _wait_phys(10)
		p.call("exit_cover")
	tall_box.queue_free()
	await _wait_phys(3)

	# C) Varied ArenaProps obstacles cover attach + detach (L-barricade, angled shield, pillar_with_wings, split_cover_cluster)
	var varied_cases := [
		{"name": "l_barricade", "build": func(parent: Node3D) -> void: ArenaProps.l_barricade(parent, Vector3(0.0, 0.0, 4.0), 3.2, 2.4, 1.18, 0.0, "dockyard", true), "p": Vector3(0.0, 0.1, 6.2), "yaw": 0.0},
		{"name": "angled_cover_shield", "build": func(parent: Node3D) -> void: ArenaProps.angled_cover_shield(parent, Vector3(0.0, 0.0, 4.0), 3.4, 1.22, 0.85, 0.42, "foundry", true), "p": Vector3(0.5, 0.1, 6.0), "yaw": 0.35},
		{"name": "pillar_with_wings", "build": func(parent: Node3D) -> void: ArenaProps.pillar_with_wings(parent, Vector3(0.0, 0.0, 4.0), 2.8, 1.85, 1.15, 0.0, "citadel", true, true), "p": Vector3(1.5, 0.1, 5.8), "yaw": 0.0},
		{"name": "split_cover_cluster", "build": func(parent: Node3D) -> void: ArenaProps.split_cover_cluster(parent, Vector3(0.0, 0.0, 4.0), 4.6, 1.15, 1.15, 0.0, "rooftop", true), "p": Vector3(-1.4, 0.1, 5.8), "yaw": 0.0},
	]
	for vc in varied_cases:
		var sub := Node3D.new()
		test_holder.add_child(sub)
		(vc["build"] as Callable).call(sub)
		await _wait_phys(3)
		p.global_position = vc["p"] as Vector3
		p.velocity = Vector3.ZERO
		p.set("yaw", float(vc["yaw"]))
		await _wait_phys(2)
		var ok := bool(p.call("try_enter_cover"))
		await _wait_phys(25)
		if not ok or not bool(p.get("in_cover")):
			_fail("cover attach failed on varied obstacle: " + str(vc["name"]))
		else:
			_note("varied obstacle cover attach ok: " + str(vc["name"]))
		p.call("exit_cover")
		sub.queue_free()
		await _wait_phys(3)

	test_holder.queue_free()
	await _wait_phys(3)


func _ray_hits_world(from: Vector3, to: Vector3) -> Dictionary:
	var space := root.world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return space.intersect_ray(q)


func _check_multi_chamber_env(env_id: String) -> void:
	await _start_env(env_id)
	var p := _player()
	p.set("_grace", 999.0)
	p.set("health", 100.0)

	if not bool(_main.call("is_multi_chamber")):
		_fail("%s: is_multi_chamber() returned false" % env_id)
		return
	var ch_count: int = int(_main.call("get_chamber_count"))
	var chambers: Array = _main.get("chambers")
	var gates: Array = _main.get("chamber_gates")
	if ch_count != 4 or chambers.size() != 4 or gates.size() != 3:
		_fail("%s: expected 4 chambers and 3 gates (got %d chambers, %d gates)" % [env_id, chambers.size(), gates.size()])
		return
	var map_b: Rect2 = _main.call("get_map_bounds")
	if map_b.size.x < 35.0 and map_b.size.y < 60.0:
		_fail("%s: map_bounds looks stuck at square size (%s)" % [env_id, str(map_b)])

	# Verify Gate 0 is initially closed and physically blocks a raycast across its center
	var g0: Dictionary = gates[0]
	var g0_pos: Vector3 = g0["pos"]
	var g0_along_z: bool = bool(g0["along_z"])
	var g0_axis := Vector3(1.5, 0.0, 0.0) if g0_along_z else Vector3(0.0, 0.0, 1.5)
	var hit_locked := _ray_hits_world(g0_pos + Vector3(0, 1.2, 0) + g0_axis, g0_pos + Vector3(0, 1.2, 0) - g0_axis)
	if bool(g0.get("open", true)) or hit_locked.is_empty():
		_fail("%s: Gate 0 did not start locked with active collision" % env_id)

	# Progress sequentially through all 4 chambers: Ch0 -> Ch1 -> Ch2 -> Ch3
	var saw_beyond_square := false
	for ch_idx in 4:
		var act_idx: int = int(_main.get("active_chamber_index"))
		var ch_state: String = str(_main.get("chamber_state"))
		var foes := _alive_enemies()
		if act_idx != ch_idx or ch_state != "combat" or foes.size() < 2:
			_fail("%s ch%d: expected combat wave active (act=%d state=%s alive=%d)" % [env_id, ch_idx, act_idx, ch_state, foes.size()])
			return

		# Record initial enemy positions, let AI simulate 40 physics frames, check navigation & bounds
		var init_pos: Dictionary = {}
		for e in foes:
			init_pos[e.get_instance_id()] = (e as Node3D).global_position
		await _wait_phys(40)
		var moved_cnt := 0
		for e in foes:
			if not is_instance_valid(e) or bool(e.get("dead")):
				continue
			var ep: Vector3 = (e as Node3D).global_position
			if is_nan(ep.x) or is_nan(ep.y) or is_nan(ep.z) or ep.y < -1.0:
				_fail("%s ch%d: enemy invalid/fell position %s" % [env_id, ch_idx, str(ep)])
			if absf(ep.x) > 20.0 or absf(ep.z) > 20.0:
				saw_beyond_square = true
			if ep.distance_to(init_pos[e.get_instance_id()] as Vector3) > 0.05:
				moved_cnt += 1
		if moved_cnt == 0:
			_fail("%s ch%d: no enemies moved during 40 physics frames" % [env_id, ch_idx])

		# On dockyard ch2, test save/load in mid-combat!
		if env_id == "dockyard" and ch_idx == 2:
			var save_path := "user://verify_chamber_combat.json"
			SaveMgr.delete_save(save_path)
			if not bool(_main.call("save_current_game", save_path)):
				_fail("dockyard ch2: save_current_game failed")
			elif not bool(_main.call("load_saved_game", save_path)):
				_fail("dockyard ch2: load_saved_game failed")
			else:
				await _wait_phys(15)
				_main = current_scene
				p = _player()
				p.set("_grace", 999.0)
				if int(_main.get("active_chamber_index")) != 2 or int(_main.get("unlocked_chamber_max")) < 2:
					_fail("dockyard ch2: save/load did not restore chamber_index=2 / unlocked>=2 (got %d/%d)" % [int(_main.get("active_chamber_index")), int(_main.get("unlocked_chamber_max"))])
				else:
					_note("dockyard ch2 combat save/load restored chamber state & open gates")
			SaveMgr.delete_save(save_path)

		# Clear all enemies in this chamber
		_clear_enemies()
		var got_draft := false
		for _w in 220:
			if bool(_main.get("awaiting_augment")):
				got_draft = true
				break
			await _wait_phys(1)
		if not got_draft:
			_fail("%s ch%d: clearing chamber did not open augment draft (alive=%d state=%s)" % [env_id, ch_idx, int(_main.get("alive")), str(_main.get("chamber_state"))])
			return
		_main.call("choose_augment", 0)
		await _wait_phys(5)

		if ch_idx < 3:
			# Verify chamber_state == "advance", next gate opens & collider clears, HUD reports waypoint
			if str(_main.get("chamber_state")) != "advance" or int(_main.get("target_chamber_index")) != ch_idx + 1:
				_fail("%s ch%d->%d: did not enter advance state (state=%s target=%d)" % [env_id, ch_idx, ch_idx + 1, str(_main.get("chamber_state")), int(_main.get("target_chamber_index"))])
				return
			# Wait for gate slide animation to finish
			await _wait(45)
			gates = _main.get("chamber_gates")
			var g: Dictionary = gates[ch_idx]
			if not bool(g.get("open", false)) or float(g.get("open_t", 0.0)) < 0.85:
				_fail("%s gate%d: did not animate open (open=%s open_t=%.2f)" % [env_id, ch_idx, str(g.get("open")), float(g.get("open_t", 0.0))])
			var gpos: Vector3 = g["pos"]
			var galong_z: bool = bool(g["along_z"])
			var gaxis := Vector3(1.5, 0.0, 0.0) if galong_z else Vector3(0.0, 0.0, 1.5)
			var hit_open := _ray_hits_world(gpos + Vector3(0, 1.2, 0) + gaxis, gpos + Vector3(0, 1.2, 0) - gaxis)
			if not hit_open.is_empty():
				_fail("%s gate%d: still blocking physics raycast after opening! hit=%s" % [env_id, ch_idx, str(hit_open.get("position"))])

			var hud_info: Dictionary = _main.call("get_chamber_hud_info")
			if not bool(hud_info.get("awaiting_entry", false)) or str(hud_info.get("next_name", "")).is_empty():
				_fail("%s ch%d: HUD chamber info missing awaiting_entry or next_name (%s)" % [env_id, ch_idx, str(hud_info)])

			# On dockyard Ch0->Ch1 advance state, also test save/load in "advance" state!
			if env_id == "dockyard" and ch_idx == 0:
				var save_adv := "user://verify_chamber_advance.json"
				SaveMgr.delete_save(save_adv)
				_main.call("save_current_game", save_adv)
				_main.call("load_saved_game", save_adv)
				await _wait_phys(15)
				_main = current_scene
				p = _player()
				p.set("_grace", 999.0)
				if str(_main.get("chamber_state")) != "advance" or int(_main.get("target_chamber_index")) != 1:
					_fail("dockyard advance save/load did not preserve advance state to Ch1")
				else:
					_note("dockyard advance-state save/load preserved open gate & target Ch1")
				SaveMgr.delete_save(save_adv)
				chambers = _main.get("chambers")
				gates = _main.get("chamber_gates")
				g = gates[ch_idx]
				gpos = g["pos"]

			# Physically traverse through the open gate into next chamber's trigger zone!
			var next_ch: Dictionary = chambers[ch_idx + 1]
			var trig: Rect2 = next_ch["trigger"]
			var trig_center := Vector3(trig.position.x + trig.size.x * 0.5, 0.1, trig.position.y + trig.size.y * 0.5)
			var to_next := (trig_center - gpos)
			to_next.y = 0.0
			var step_dir := to_next.normalized() if to_next.length() > 0.01 else Vector3(0, 0, -1)
			# Start 2.0m on approach side of gate and physically walk through with move_forward + sprint
			p.global_position = gpos - step_dir * 2.0 + Vector3(0, 0.1, 0)
			p.velocity = Vector3.ZERO
			p.set("yaw", atan2(-step_dir.x, -step_dir.z))
			Input.action_press("move_forward")
			Input.action_press("sprint")
			var triggered := false
			for _t in 110:
				await _wait_phys(1)
				if int(_main.get("active_chamber_index")) == ch_idx + 1 and str(_main.get("chamber_state")) == "combat":
					triggered = true
					break
			Input.action_release("sprint")
			Input.action_release("move_forward")
			if not triggered:
				_fail("%s gate%d->ch%d: physically sprinting through open gate failed to trigger wave (p=%s trig=%s act=%d state=%s)" % [
					env_id, ch_idx, ch_idx + 1, str(p.global_position), str(trig), int(_main.get("active_chamber_index")), str(_main.get("chamber_state"))
				])
				return
			await _wait_phys(8)

	if not saw_beyond_square:
		_fail("%s: no enemies observed beyond old ±20m square bounds!" % env_id)
	else:
		_note("%s: all 4 chambers, 3 gates, triggers, physics traversal & AI nav verified!" % env_id)


func _check_tutorial() -> void:
	await _start_env("tutorial")
	if bool(_main.call("is_multi_chamber")) or str(_main.get("chamber_state")) != "tutorial":
		_fail("tutorial did not preserve single-bay tutorial mode")
		return
	var start_step: int = int(_main.get("tutorial_step"))
	var p := _player()
	p.set("_grace", 999.0)
	for _s in 3:
		_clear_enemies()
		await _wait_phys(35)
	if int(_main.get("tutorial_step")) <= start_step:
		_fail("tutorial did not advance step cleanly (still %d)" % int(_main.get("tutorial_step")))
	else:
		_note("tutorial preserved and advances cleanly (step %d -> %d)" % [start_step, int(_main.get("tutorial_step"))])
