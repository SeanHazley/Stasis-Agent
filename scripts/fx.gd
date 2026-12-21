class_name Fx
extends RefCounted

static var _puff_tex: ImageTexture = null


static func tracer(host: Node, a: Vector3, b: Vector3, color: Color, thickness: float) -> void:
	var length := a.distance_to(b)
	if length < 0.04:
		return
	var world := _world(host)
	if world == null:
		return

	var mid := (a + b) * 0.5
	var dir := (b - a) / length
	var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP

	# Bright core tracer beam
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, length)
	var mat := _glow(color, 7.5)
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = mid
	mi.look_at(mid + dir, up)

	# Soft wider tracer glow sheath
	var halo_mesh := BoxMesh.new()
	halo_mesh.size = Vector3(thickness * 2.6, thickness * 2.6, length)
	var halo_mat := _glow(Color(color.r, color.g, color.b, 0.22), 2.6)
	halo_mesh.material = halo_mat
	var halo_mi := MeshInstance3D.new()
	halo_mi.mesh = halo_mesh
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(halo_mi)
	halo_mi.global_position = mid
	halo_mi.look_at(mid + dir, up)

	var dur := 0.16 if Engine.time_scale > 0.8 else 0.28
	var tw := world.create_tween()
	tw.tween_property(mat, "emission_energy_multiplier", 0.0, dur)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.parallel().tween_property(halo_mat, "emission_energy_multiplier", 0.0, dur)
	tw.parallel().tween_property(halo_mat, "albedo_color:a", 0.0, dur)
	tw.tween_callback(mi.queue_free)
	tw.tween_callback(halo_mi.queue_free)

	# Bullet-time / Chrono Leap air shockwave rings along the bullet path!
	if Engine.time_scale < 0.85 and length > 1.8:
		var steps := mini(int(length / 2.6), 7)
		for i in range(1, steps + 1):
			var p := a.lerp(b, float(i) / float(steps + 1))
			_bullet_ripple(world, p, dir, up, color, float(i) * 0.015)


static func _bullet_ripple(world: Node, pos: Vector3, dir: Vector3, up: Vector3, color: Color, delay: float) -> void:
	var ring_mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.055
	torus.outer_radius = 0.082
	torus.rings = 12
	torus.ring_segments = 18
	var rcol := Color(color.r, color.g, color.b, 0.58)
	var rmat := _glow(rcol, 3.0)
	torus.material = rmat
	ring_mi.mesh = torus
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ring_mi)
	ring_mi.global_position = pos
	ring_mi.look_at(pos + dir, up)
	ring_mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	ring_mi.scale = Vector3.ONE * 0.35
	var tw := world.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(ring_mi, "scale", Vector3.ONE * 2.6, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.26)
	tw.parallel().tween_property(rmat, "emission_energy_multiplier", 0.0, 0.26)
	tw.tween_callback(ring_mi.queue_free)


static func impact(host: Node, at: Vector3, shot_from: Vector3) -> void:
	var world := _world(host)
	if world == null:
		return

	# Bright flash core + brief spark illumination
	var mesh := SphereMesh.new()
	mesh.radius = 0.055
	mesh.height = 0.11
	mesh.radial_segments = 12
	mesh.rings = 6
	var mat := _glow(Color(1.0, 0.92, 0.72), 10.0)
	mesh.material = mat
	var flash := MeshInstance3D.new()
	flash.mesh = mesh
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(flash)
	flash.global_position = at
	var tw := world.create_tween()
	tw.tween_property(flash, "scale", Vector3.ONE * 4.0, 0.08)
	tw.parallel().tween_property(mat, "emission_energy_multiplier", 0.0, 0.11)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.11)
	tw.tween_callback(flash.queue_free)

	var spark_light := OmniLight3D.new()
	spark_light.light_color = Color(1.0, 0.80, 0.44)
	spark_light.light_energy = 2.4
	spark_light.omni_range = 2.2
	spark_light.shadow_enabled = false
	world.add_child(spark_light)
	spark_light.global_position = at
	var ltw := world.create_tween()
	ltw.tween_property(spark_light, "light_energy", 0.0, 0.075)
	ltw.tween_callback(spark_light.queue_free)

	var dir := at - shot_from
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD

	# Rich incandescent metal/concrete spark streaks oriented along travel arc
	for i in 10:
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		var streak_len := randf_range(0.08, 0.16)
		box.size = Vector3(0.014, 0.014, streak_len)
		var scol := Color(1.0, randf_range(0.62, 0.90), randf_range(0.22, 0.52), 0.95)
		var sm := _glow(scol, randf_range(5.5, 8.5))
		box.material = sm
		shard.mesh = box
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(shard)
		shard.global_position = at
		var scatter := (-dir * randf_range(0.25, 0.55)) + Vector3(
			randf_range(-0.55, 0.55),
			randf_range(0.06, 0.58),
			randf_range(-0.55, 0.55)
		)
		if scatter.length_squared() > 0.0001:
			var sdir := scatter.normalized()
			var sup := Vector3.RIGHT if absf(sdir.dot(Vector3.UP)) > 0.98 else Vector3.UP
			shard.look_at(at + sdir, sup)
		var peak := at + scatter * 0.55 + Vector3(0.0, 0.10, 0.0)
		var end_pos := at + scatter + Vector3(0.0, -0.08, 0.0)
		var sdur := randf_range(0.16, 0.28)
		var st := world.create_tween()
		st.tween_property(shard, "global_position", peak, sdur * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		st.tween_property(shard, "global_position", end_pos, sdur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		st.parallel().tween_property(shard, "scale", Vector3(0.2, 0.2, 0.05), sdur * 0.55)
		st.parallel().tween_property(sm, "albedo_color:a", 0.0, sdur * 0.55)
		st.tween_callback(shard.queue_free)

	# Concrete/metal debris chips
	for i in 4:
		var chip := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(0.024, 0.018, 0.028)
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.albedo_color = Color(0.28, 0.30, 0.33)
		cbox.material = cmat
		chip.mesh = cbox
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(chip)
		chip.global_position = at
		var cscatter := (-dir * randf_range(0.15, 0.35)) + Vector3(
			randf_range(-0.38, 0.38),
			randf_range(0.08, 0.36),
			randf_range(-0.38, 0.38)
		)
		var cdur := randf_range(0.22, 0.34)
		var ct := world.create_tween()
		ct.tween_property(chip, "global_position", at + cscatter, cdur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ct.parallel().tween_property(chip, "rotation", Vector3(randf_range(4, 10), randf_range(4, 10), randf_range(4, 10)), cdur)
		ct.parallel().tween_property(chip, "scale", Vector3.ZERO, cdur)
		ct.tween_callback(chip.queue_free)

	# Impact dust puffs
	for i in 4:
		var puff_pos := at + (-dir * 0.08) + Vector3(
			randf_range(-0.08, 0.08),
			randf_range(-0.04, 0.08),
			randf_range(-0.08, 0.08)
		)
		var drift := (-dir * randf_range(0.14, 0.34)) + Vector3(
			randf_range(-0.18, 0.18),
			randf_range(0.12, 0.32),
			randf_range(-0.18, 0.18)
		)
		_spawn_puff(
			world,
			puff_pos,
			drift,
			Color(0.66, 0.64, 0.60, randf_range(0.24, 0.36)),
			randf_range(0.16, 0.24),
			randf_range(0.48, 0.72),
			randf_range(0.38, 0.60)
		)

	# Fading scorch mark when impact strikes static world geometry
	_spawn_scorch_mark(host, world, at, dir)


static func muzzle(host: Node, at: Vector3) -> void:
	var world := _world(host)
	if world == null:
		return

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.84, 0.50)
	light.light_energy = 7.5
	light.omni_range = 4.5
	light.shadow_enabled = false
	world.add_child(light)
	light.global_position = at
	var tw := world.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.055)
	tw.tween_callback(light.queue_free)

	# 3D Muzzle flash flare
	var flare := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	var fmat := _glow(Color(1.0, 0.88, 0.55, 0.9), 6.0)
	sphere.material = fmat
	flare.mesh = sphere
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(flare)
	flare.global_position = at
	var ftw := world.create_tween()
	ftw.tween_property(flare, "scale", Vector3(1.8, 1.8, 2.8), 0.04)
	ftw.parallel().tween_property(fmat, "albedo_color:a", 0.0, 0.045)
	ftw.tween_callback(flare.queue_free)

	# Subtle muzzle smoke puffs drifting upward from barrel
	for i in 3:
		var offset := Vector3(randf_range(-0.03, 0.03), randf_range(-0.02, 0.04), randf_range(-0.03, 0.03))
		var drift := Vector3(randf_range(-0.16, 0.16), randf_range(0.24, 0.48), randf_range(-0.16, 0.16))
		_spawn_puff(
			world,
			at + offset,
			drift,
			Color(0.72, 0.75, 0.78, randf_range(0.18, 0.28)),
			randf_range(0.12, 0.18),
			randf_range(0.42, 0.62),
			randf_range(0.45, 0.70)
		)

	# Ejecting brass shell casing
	var casing := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.008
	cyl.height = 0.028
	cyl.radial_segments = 8
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.85, 0.68, 0.28)
	bmat.roughness = 0.35
	bmat.metallic = 0.8
	cyl.material = bmat
	casing.mesh = cyl
	casing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(casing)
	casing.global_position = at + Vector3(0, 0.03, 0)
	var eject_end := at + Vector3(randf_range(-0.45, 0.45), -0.35, randf_range(-0.45, 0.45))
	var ctw := world.create_tween()
	ctw.tween_property(casing, "global_position", eject_end, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ctw.parallel().tween_property(casing, "rotation", Vector3(randf_range(3, 9), randf_range(3, 9), randf_range(3, 9)), 0.28)
	ctw.tween_callback(casing.queue_free)


static func time_stop_wave(host: Node, at: Vector3, color: Color = Color(0.32, 0.88, 1.0, 0.72), max_scale: float = 8.5) -> void:
	var world := _world(host)
	if world == null:
		return

	# Temporal light pulse blooming softly to illuminate nearby silhouettes & concrete
	var pulse_light := OmniLight3D.new()
	pulse_light.light_color = Color(color.r, color.g, color.b)
	pulse_light.light_energy = 0.0
	pulse_light.omni_range = maxf(max_scale * 1.1, 6.0)
	pulse_light.shadow_enabled = false
	world.add_child(pulse_light)
	pulse_light.global_position = at + Vector3(0.0, 0.9, 0.0)
	var ltw := world.create_tween()
	ltw.set_ignore_time_scale(true)
	ltw.tween_property(pulse_light, "light_energy", 3.2, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ltw.tween_property(pulse_light, "light_energy", 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ltw.tween_callback(pulse_light.queue_free)

	# Primary horizontal shockwave ring
	_spawn_wave_ring(world, at + Vector3(0, 0.25, 0), Vector3.ZERO, color, 3.8, max_scale, 0.40, 0.0, true)
	# Secondary counter-tilted harmonic ripple ring
	var soft_col := Color(lerpf(color.r, 1.0, 0.25), lerpf(color.g, 1.0, 0.25), lerpf(color.b, 1.0, 0.25), color.a * 0.62)
	_spawn_wave_ring(world, at + Vector3(0, 0.68, 0), Vector3(14.0, 0.0, -11.0), soft_col, 2.8, max_scale * 0.82, 0.42, 0.035, true)
	# Third trailing inner pulse ring
	_spawn_wave_ring(world, at + Vector3(0, 0.45, 0), Vector3(-9.0, 0.0, 12.0), Color(color.r, color.g, color.b, color.a * 0.45), 2.2, max_scale * 0.56, 0.44, 0.07, true)

	# Translucent expanding temporal refraction dome
	var dome := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.45
	sp.height = 0.90
	sp.radial_segments = 24
	sp.rings = 12
	var dmat := _glow(Color(color.r, color.g, color.b, 0.0), 0.0)
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sp.material = dmat
	dome.mesh = sp
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(dome)
	dome.global_position = at + Vector3(0.0, 0.75, 0.0)
	dome.scale = Vector3.ONE * 0.35
	var dtw := world.create_tween()
	dtw.set_ignore_time_scale(true)
	dtw.tween_property(dome, "scale", Vector3.ONE * (max_scale * 0.75), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var dmat_tw := world.create_tween()
	dmat_tw.set_ignore_time_scale(true)
	dmat_tw.tween_property(dmat, "albedo_color:a", 0.16, 0.045)
	dmat_tw.parallel().tween_property(dmat, "emission_energy_multiplier", 1.5, 0.045)
	dmat_tw.tween_property(dmat, "albedo_color:a", 0.0, 0.315)
	dmat_tw.parallel().tween_property(dmat, "emission_energy_multiplier", 0.0, 0.315)
	dtw.tween_callback(dome.queue_free)

	# Suspended chrono-spark motes radiating outward
	for i in 8:
		var ang := float(i) * TAU / 8.0 + randf_range(-0.2, 0.2)
		var mote := MeshInstance3D.new()
		var msp := SphereMesh.new()
		msp.radius = 0.028
		msp.height = 0.056
		msp.radial_segments = 8
		msp.rings = 4
		var mmat := _glow(Color(color.r, color.g, color.b, 0.85), 4.0)
		msp.material = mmat
		mote.mesh = msp
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mote)
		var start_p := at + Vector3(cos(ang) * 0.35, randf_range(0.35, 1.35), sin(ang) * 0.35)
		mote.global_position = start_p
		var end_p := start_p + Vector3(cos(ang) * randf_range(1.2, 2.4), randf_range(-0.15, 0.45), sin(ang) * randf_range(1.2, 2.4))
		var mtw := world.create_tween()
		mtw.set_ignore_time_scale(true)
		mtw.tween_property(mote, "global_position", end_p, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		mtw.parallel().tween_property(mote, "scale", Vector3.ZERO, 0.42)
		mtw.parallel().tween_property(mmat, "albedo_color:a", 0.0, 0.42)
		mtw.tween_callback(mote.queue_free)


static func pickup_burst(host: Node, at: Vector3) -> void:
	var world := _world(host)
	if world == null:
		return

	var light := OmniLight3D.new()
	light.light_color = Color(0.28, 0.98, 0.84)
	light.light_energy = 2.4
	light.omni_range = 3.2
	light.shadow_enabled = false
	world.add_child(light)
	light.global_position = at
	var ltw := world.create_tween()
	ltw.tween_property(light, "light_energy", 0.0, 0.24)
	ltw.tween_callback(light.queue_free)

	_spawn_wave_ring(world, at, Vector3.ZERO, Color(0.28, 0.98, 0.84, 0.65), 3.4, 1.8, 0.26, 0.0)

	for i in 8:
		var orb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.035
		sp.height = 0.07
		var mat := _glow(Color(0.28, 0.98, 0.84, 0.95), 4.5)
		sp.material = mat
		orb.mesh = sp
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(orb)
		orb.global_position = at
		var offset := Vector3(randf_range(-0.55, 0.55), randf_range(0.15, 0.75), randf_range(-0.55, 0.55))
		var tw := world.create_tween()
		tw.tween_property(orb, "global_position", at + offset, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(orb, "scale", Vector3.ZERO, 0.26)
		tw.tween_callback(orb.queue_free)


static func _spawn_wave_ring(
	world: Node,
	pos: Vector3,
	rot_deg: Vector3,
	color: Color,
	energy: float,
	max_scale: float,
	dur: float,
	delay: float,
	ignore_time_scale: bool = false
) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.43
	torus.outer_radius = 0.52
	torus.rings = 24
	torus.ring_segments = 32
	var mat := _glow(color, energy)
	if ignore_time_scale:
		mat.albedo_color.a = 0.0
		mat.emission_energy_multiplier = 0.0
	torus.material = mat
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ring)
	ring.global_position = pos
	ring.rotation_degrees = rot_deg
	ring.scale = Vector3.ONE * 0.35
	var tw := world.create_tween()
	if ignore_time_scale:
		tw.set_ignore_time_scale(true)
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(ring, "scale", Vector3(max_scale, 1.2, max_scale), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if ignore_time_scale:
		var mtw := world.create_tween()
		mtw.set_ignore_time_scale(true)
		if delay > 0.0:
			mtw.tween_interval(delay)
		var in_dur := minf(0.045, dur * 0.25)
		mtw.tween_property(mat, "albedo_color:a", color.a, in_dur)
		mtw.parallel().tween_property(mat, "emission_energy_multiplier", energy, in_dur)
		mtw.tween_property(mat, "albedo_color:a", 0.0, maxf(0.05, dur - in_dur))
		mtw.parallel().tween_property(mat, "emission_energy_multiplier", 0.0, maxf(0.05, dur - in_dur))
	else:
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, dur)
		tw.parallel().tween_property(mat, "emission_energy_multiplier", 0.0, dur)
	tw.tween_callback(ring.queue_free)


static func explosion(host: Node, at: Vector3, radius: float = 3.8) -> void:
	var world := _world(host)
	if world == null:
		return

	# Bright expanding fireball core
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.64
	sphere.radial_segments = 18
	sphere.rings = 10
	var cmat := _glow(Color(1.0, 0.72, 0.28, 0.95), 11.0)
	sphere.material = cmat
	core.mesh = sphere
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(core)
	core.global_position = at
	var ctw := world.create_tween()
	ctw.tween_property(core, "scale", Vector3.ONE * (radius * 0.92), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ctw.parallel().tween_property(cmat, "albedo_color:a", 0.0, 0.24)
	ctw.parallel().tween_property(cmat, "emission_energy_multiplier", 0.0, 0.24)
	ctw.tween_callback(core.queue_free)

	# Ground-parallel shockwave ring
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.42
	torus.rings = 12
	torus.ring_segments = 28
	var rmat := _glow(Color(1.0, 0.52, 0.16, 0.85), 6.0)
	torus.material = rmat
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ring)
	ring.global_position = at + Vector3(0.0, 0.08, 0.0)
	var rtw := world.create_tween()
	rtw.tween_property(ring, "scale", Vector3(radius * 2.2, 1.0, radius * 2.2), 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rtw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.30)
	rtw.parallel().tween_property(rmat, "emission_energy_multiplier", 0.0, 0.30)
	rtw.tween_callback(ring.queue_free)

	# Warm explosion illumination flash
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.22)
	light.light_energy = 11.0
	light.omni_range = radius * 2.8
	light.shadow_enabled = false
	world.add_child(light)
	light.global_position = at + Vector3(0.0, 0.35, 0.0)
	var ltw := world.create_tween()
	ltw.tween_property(light, "light_energy", 0.0, 0.26)
	ltw.tween_callback(light.queue_free)

	# Fast streaking incandescent sparks
	for i in 16:
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.022, 0.022, randf_range(0.16, 0.34))
		var scol := Color(1.0, randf_range(0.45, 0.82), randf_range(0.12, 0.32), 0.96)
		var sm := _glow(scol, randf_range(6.0, 9.5))
		box.material = sm
		shard.mesh = box
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(shard)
		shard.global_position = at + Vector3(0.0, 0.12, 0.0)
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(1.8, radius * 1.15)
		var dir := Vector3(cos(ang), randf_range(0.45, 1.35), sin(ang)).normalized()
		var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		shard.look_at(shard.global_position + dir, up)
		var peak := at + Vector3(cos(ang) * spd * 0.55, randf_range(0.65, 1.7), sin(ang) * spd * 0.55)
		var end_pos := at + Vector3(cos(ang) * spd, -0.05, sin(ang) * spd)
		var sdur := randf_range(0.28, 0.46)
		var st := world.create_tween()
		st.tween_property(shard, "global_position", peak, sdur * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		st.tween_property(shard, "global_position", end_pos, sdur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		st.parallel().tween_property(sm, "albedo_color:a", 0.0, sdur * 0.55)
		st.tween_callback(shard.queue_free)

	# Rising dark soot/smoke cloud puffs
	for i in 10:
		var p_off := Vector3(randf_range(-0.65, 0.65), randf_range(0.05, 0.45), randf_range(-0.65, 0.65))
		var drift := Vector3(randf_range(-0.85, 0.85), randf_range(0.8, 2.2), randf_range(-0.85, 0.85))
		_spawn_puff(
			world,
			at + p_off,
			drift,
			Color(0.20, 0.19, 0.18, randf_range(0.45, 0.65)),
			0.45,
			1.85,
			randf_range(0.7, 1.25)
		)

	_spawn_scorch_mark(host, world, at + Vector3(0.0, 0.05, 0.0), Vector3.DOWN)


static func smoke_trail(host: Node, at: Vector3) -> void:
	var world := _world(host)
	if world == null:
		return
	_spawn_puff(
		world,
		at,
		Vector3(randf_range(-0.12, 0.12), randf_range(0.18, 0.36), randf_range(-0.12, 0.12)),
		Color(0.68, 0.68, 0.70, 0.32),
		0.11,
		0.30,
		0.36
	)


static func _spawn_puff(
	world: Node,
	pos: Vector3,
	drift: Vector3,
	color: Color,
	start_scale: float,
	end_scale: float,
	dur: float
) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := _puff_mat(color, true)
	quad.material = mat
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * start_scale
	var tw := world.create_tween()
	tw.tween_property(mi, "global_position", pos + drift, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3.ONE * end_scale, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.tween_callback(mi.queue_free)


static func _spawn_scorch_mark(host: Node, world: Node, at: Vector3, dir: Vector3) -> void:
	if not (host is Node3D):
		return
	var world_3d := (host as Node3D).get_world_3d()
	if world_3d == null:
		return
	var query := PhysicsRayQueryParameters3D.create(at - dir * 0.14, at + dir * 0.14)
	query.collision_mask = 1
	var hit := world_3d.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var hit_pos: Vector3 = hit.position
	var hit_norm: Vector3 = (hit.normal as Vector3).normalized()
	if hit_norm.length_squared() < 0.01:
		return

	var scorch := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var sz := randf_range(0.22, 0.34)
	quad.size = Vector2(sz, sz)
	var mat := _puff_mat(Color(0.06, 0.06, 0.07, 0.72), false)
	quad.material = mat
	scorch.mesh = quad
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(scorch)

	var up_ref := Vector3.RIGHT if absf(hit_norm.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var tangent := up_ref.cross(hit_norm).normalized()
	var bitangent := hit_norm.cross(tangent).normalized()
	var basis := Basis(tangent, bitangent, hit_norm).rotated(hit_norm, randf_range(0.0, TAU))
	scorch.global_transform = Transform3D(basis, hit_pos + hit_norm * 0.008)

	var tw := world.create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(scorch.queue_free)


static func _puff_mat(color: Color, billboard: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.albedo_texture = _get_puff_tex()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	else:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _get_puff_tex() -> ImageTexture:
	if _puff_tex != null:
		return _puff_tex
	var size := 64
	var fn := FastNoiseLite.new()
	fn.seed = 4242
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.075
	fn.fractal_octaves = 3
	var n_bytes := fn.get_image(size, size, false, false, true).get_data()
	var rgba := PackedByteArray()
	rgba.resize(size * size * 4)
	var half := float(size) * 0.5
	for y in size:
		var ny := (float(y) + 0.5 - half) / half
		var row := y * size
		for x in size:
			var nx := (float(x) + 0.5 - half) / half
			var idx := row + x
			var r := sqrt(nx * nx + ny * ny)
			var falloff := clampf(1.0 - r, 0.0, 1.0)
			falloff = falloff * falloff
			var wisp := 0.58 + (float(n_bytes[idx]) / 255.0) * 0.42
			var alpha := clampf(falloff * wisp, 0.0, 1.0)
			var o := idx * 4
			rgba[o] = 255
			rgba[o + 1] = 255
			rgba[o + 2] = 255
			rgba[o + 3] = clampi(int(alpha * 255.0 + 0.5), 0, 255)
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, rgba)
	img.generate_mipmaps()
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _world(host: Node) -> Node:
	if host == null or not is_instance_valid(host) or host.get_tree() == null:
		return null
	var world := host.get_tree().current_scene
	if world == null:
		world = host.get_tree().root
	return world
