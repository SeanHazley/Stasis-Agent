class_name ArenaProps
extends RefCounted

## Detailed procedural cover & industrial warehouse props powered by TexGen PBR maps.

const _TexGen = preload("res://scripts/tex_gen.gd")

const CONTAINER_TEAL := Color(0.18, 0.31, 0.37)
const CONTAINER_RUST := Color(0.42, 0.21, 0.17)
const CONCRETE_BARRIER := Color(0.35, 0.37, 0.40)
const HAZARD_YELLOW := Color(0.64, 0.48, 0.14)
const HAZARD_DARK := Color(0.13, 0.14, 0.16)
const DARK_STEEL := Color(0.17, 0.19, 0.22)
const GALV_STEEL := Color(0.36, 0.39, 0.43)
const DRUM_BLUE := Color(0.17, 0.29, 0.38)
const DRUM_RUST := Color(0.44, 0.22, 0.16)
const DRUM_OLIVE := Color(0.25, 0.30, 0.22)
const WOOD_BASE := Color(0.46, 0.37, 0.27)
const WOOD_PALLET := Color(0.38, 0.31, 0.23)
const WOOD_OLIVE := Color(0.29, 0.33, 0.25)

static var _cone_shader: Shader = null


static func add_collision_box(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


static func add_collision_box_rotated(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	rot_y: float = 0.0
) -> StaticBody3D:
	var body := add_collision_box(parent, pos, size)
	body.rotation.y = rot_y
	return body


static func _add_local_collision_box(
	parent: Node3D,
	local_pos: Vector3,
	size: Vector3,
	rot_deg: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := add_collision_box(parent, local_pos, size)
	if rot_deg != Vector3.ZERO:
		body.rotation_degrees = rot_deg
	return body


static func shipping_container(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	tint: Color = CONTAINER_TEAL,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "ShippingContainer"
	root.position = pos
	parent.add_child(root)

	var length := size.x
	var width := size.z
	if size.z > size.x:
		length = size.z
		width = size.x
		root.rotation.y = PI * 0.5
	var height := size.y

	var body_mat := _TexGen.corrugated_steel(tint)
	var rib_mat := _TexGen.corrugated_steel(tint.lightened(0.05))
	var frame_mat := _TexGen.gunmetal(tint.darkened(0.34), 0.76, 0.45)
	var rod_mat := _TexGen.gunmetal(Color(0.38, 0.41, 0.45), 0.72, 0.52)
	var gasket_mat := _TexGen.armor(HAZARD_DARK, 0.86, 0.12)
	var stencil_mat := _TexGen.armor(HAZARD_YELLOW.darkened(0.08), 0.82, 0.18)

	var half_l := length * 0.5
	var half_h := height * 0.5
	var half_w := width * 0.5

	# Inner corrugated shell inset slightly so corner posts & rails frame it crisply
	var shell_size := Vector3(maxf(length - 0.10, 0.2), maxf(height - 0.12, 0.2), maxf(width - 0.08, 0.2))
	_box(root, shell_size, Vector3.ZERO, body_mat)

	# Structural perimeter top & bottom rails
	var rail_t := clampf(minf(height, width) * 0.06, 0.05, 0.09)
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(
				root,
				Vector3(length, rail_t, rail_t),
				Vector3(0.0, sy * (half_h - rail_t * 0.5), sz * (half_w - rail_t * 0.5)),
				frame_mat
			)
		for sx in [-1.0, 1.0]:
			_box(
				root,
				Vector3(rail_t, rail_t, width),
				Vector3(sx * (half_l - rail_t * 0.5), sy * (half_h - rail_t * 0.5), 0.0),
				frame_mat
			)

	# Four heavy vertical corner posts & protruding ISO corner castings
	var post_w := clampf(rail_t * 1.25, 0.06, 0.12)
	var cast_w := post_w + 0.025
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = sx * (half_l - post_w * 0.5)
			var pz: float = sz * (half_w - post_w * 0.5)
			_box(root, Vector3(post_w, height, post_w), Vector3(px, 0.0, pz), frame_mat)
			for sy in [-1.0, 1.0]:
				_box(
					root,
					Vector3(cast_w, cast_w * 1.05, cast_w),
					Vector3(sx * (half_l - cast_w * 0.48), sy * (half_h - cast_w * 0.5), sz * (half_w - cast_w * 0.48)),
					frame_mat
				)

	# 3D corrugated steel ribs along both long side walls and roof deck
	var usable_l := maxf(length - post_w * 2.4, 0.4)
	var rib_pitch := 0.25
	var rib_count := maxi(int(floor(usable_l / rib_pitch)), 3)
	var rib_h := maxf(height - rail_t * 2.2, 0.2)
	var rib_d := 0.032
	for i in rib_count:
		var t := (float(i) + 0.5) / float(rib_count) - 0.5
		var rx := t * usable_l
		for sz in [-1.0, 1.0]:
			_box(
				root,
				Vector3(0.085, rib_h, rib_d),
				Vector3(rx, 0.0, sz * (half_w - 0.028)),
				rib_mat
			)
		_box(
			root,
			Vector3(0.09, 0.028, maxf(width - rail_t * 2.1, 0.2)),
			Vector3(rx, half_h - 0.045, 0.0),
			rib_mat
		)

	# Side stencil identification plate with steel frame trim & forklift base pockets
	var st_w := minf(length * 0.22, 0.85)
	var st_h := minf(height * 0.13, 0.22)
	for sz_plate: float in [-1.0, 1.0]:
		var sx_off: float = -sz_plate * length * 0.24
		var p_z: float = sz_plate * (half_w - 0.014)
		_box(root, Vector3(st_w + 0.05, st_h + 0.04, 0.018), Vector3(sx_off, half_h * 0.42, p_z - sz_plate * 0.004), frame_mat)
		_box(root, Vector3(st_w, st_h, 0.022), Vector3(sx_off, half_h * 0.42, p_z), stencil_mat)

	# Riveted corner gusset plates & roof lashing lugs
	for sx_g: float in [-1.0, 1.0]:
		for sz_g: float in [-1.0, 1.0]:
			for sy_g: float in [-1.0, 1.0]:
				var gx: float = sx_g * (half_l - post_w * 1.45)
				var gz: float = sz_g * (half_w - 0.020)
				var gy: float = sy_g * (half_h - rail_t * 1.55)
				_box(root, Vector3(0.16, 0.12, 0.026), Vector3(gx, gy, gz), frame_mat)
				# Protruding rivet bolt head
				_cyl(root, 0.012, 0.028, Vector3(gx + sx_g * 0.04, gy, gz + sz_g * 0.008), rod_mat, 24, Vector3(90.0, 0.0, 0.0), false)
			# Roof tie-down lashing shackles
			_box(root, Vector3(0.09, 0.045, 0.09), Vector3(sx_g * (half_l - 0.35), half_h + 0.018, sz_g * (half_w - 0.22)), rod_mat, false)

	if length >= 2.6:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(
					root,
					Vector3(0.30, 0.085, 0.038),
					Vector3(sx * length * 0.22, -half_h + 0.055, sz * (half_w - 0.018)),
					gasket_mat
				)

	# Double cargo doors on both ends (recessed panels, rubber center gasket, hinges, locking cam rods, hanging security cable)
	var door_span := maxf(width - post_w * 2.2, 0.3)
	var door_h := maxf(height - rail_t * 2.2, 0.3)
	for sx: float in [-1.0, 1.0]:
		var end_x := sx * (half_l - 0.035)
		# Vertical center gasket seam
		_box(root, Vector3(0.03, door_h, 0.032), Vector3(end_x + sx * 0.008, 0.0, 0.0), gasket_mat)
		# Horizontal door stiffener ribs
		for ry: float in [-0.30, 0.0, 0.30]:
			_box(root, Vector3(0.025, 0.045, door_span * 0.94), Vector3(end_x + sx * 0.01, ry * door_h, 0.0), rib_mat)
		# Four vertical locking rods + cam brackets + door latches
		for rz: float in [-0.36, -0.14, 0.14, 0.36]:
			var z_pos := rz * door_span
			_cyl(root, 0.014, door_h * 0.94, Vector3(end_x + sx * 0.026, 0.0, z_pos), rod_mat, 24)
			for cy in [-0.42, 0.42]:
				_box(root, Vector3(0.032, 0.04, 0.038), Vector3(end_x + sx * 0.022, cy * door_h, z_pos), frame_mat)
			_box(root, Vector3(0.025, 0.032, 0.09), Vector3(end_x + sx * 0.032, -door_h * 0.12, z_pos + 0.035), rod_mat)
		# Hanging steel security tie-cable & padlock hasp bracket across center latches
		_box(root, Vector3(0.04, 0.075, 0.18), Vector3(end_x + sx * 0.034, -door_h * 0.12, 0.0), frame_mat)
		_cyl(root, 0.009, 0.24, Vector3(end_x + sx * 0.042, -door_h * 0.24, -0.05), rod_mat, 24, Vector3(14.0, 0.0, 0.0), false)
		_cyl(root, 0.009, 0.24, Vector3(end_x + sx * 0.042, -door_h * 0.24, 0.05), rod_mat, 24, Vector3(-14.0, 0.0, 0.0), false)
		# Door side hinges
		for sz in [-1.0, 1.0]:
			for hy in [-0.34, 0.0, 0.34]:
				_box(root, Vector3(0.032, 0.045, 0.075), Vector3(end_x + sx * 0.018, hy * door_h, sz * (door_span * 0.46)), frame_mat)

	return root


static func jersey_barrier(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "JerseyBarrier"
	root.position = pos
	parent.add_child(root)

	var length := size.x
	var width := size.z
	if size.z > size.x:
		length = size.z
		width = size.x
		root.rotation.y = PI * 0.5
	var height := size.y

	var conc_mat := _TexGen.concrete_wall(CONCRETE_BARRIER)
	var dark_mat := _TexGen.concrete_wall(HAZARD_DARK)
	var hazard_mat := _TexGen.concrete_wall(HAZARD_YELLOW)
	var steel_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.48)

	# Split long barriers (>= 2.6m) into two segmented precast units for industrial realism
	var seg_count := 2 if length >= 2.6 else 1
	var gap := 0.06 if seg_count == 2 else 0.0
	var seg_len := (length - gap * float(seg_count - 1)) / float(seg_count)

	for i in seg_count:
		var seg_x := 0.0
		if seg_count == 2:
			seg_x = (-0.5 + float(i)) * (seg_len + gap)
		var seg := Node3D.new()
		seg.position = Vector3(seg_x, 0.0, 0.0)
		root.add_child(seg)

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = _build_jersey_array_mesh(seg_len, height, width, conc_mat)
		seg.add_child(mesh_inst)

		# Recessed forklift scupper pockets at the base
		for sx in [-0.26, 0.26]:
			for sz in [-1.0, 1.0]:
				_box(
					seg,
					Vector3(0.24, height * 0.12, 0.045),
					Vector3(sx * seg_len, -height * 0.43, sz * (width * 0.475)),
					dark_mat
				)

		# Weathered yellow & charcoal hazard stripes flush along upper sloped shoulder
		var stripe_y := height * 0.30
		var stripe_z := width * 0.175
		var slope_ang := atan2((0.54 - 0.28) * (width * 0.5), height * 0.52)
		for sx in [-0.36, 0.36]:
			for sz: float in [-1.0, 1.0]:
				var h_stripe := _box(
					seg,
					Vector3(seg_len * 0.16, height * 0.13, 0.024),
					Vector3(sx * seg_len, stripe_y, sz * stripe_z),
					hazard_mat
				)
				h_stripe.rotation.x = -sz * slope_ang
		for sz: float in [-1.0, 1.0]:
			var c_stripe := _box(
				seg,
				Vector3(seg_len * 0.18, height * 0.11, 0.022),
				Vector3(0.0, stripe_y, sz * stripe_z),
				dark_mat
			)
			c_stripe.rotation.x = -sz * slope_ang

		# Steel lifting eye loops recessed along top crown & gusseted end anchor plates
		for sx: float in [-0.28, 0.28]:
			var loop_x := sx * seg_len
			_cyl(seg, 0.016, 0.09, Vector3(loop_x - 0.035, height * 0.5 + 0.015, 0.0), steel_mat, 24)
			_cyl(seg, 0.016, 0.09, Vector3(loop_x + 0.035, height * 0.5 + 0.015, 0.0), steel_mat, 24)
			_box(seg, Vector3(0.10, 0.026, 0.032), Vector3(loop_x, height * 0.5 + 0.055, 0.0), steel_mat)
		# Beveled steel crown cap & bolted base corner anchor gussets
		_box(seg, Vector3(seg_len * 0.92, 0.028, width * 0.20), Vector3(0.0, height * 0.5 - 0.008, 0.0), dark_mat)
		for sx_b: float in [-0.46, 0.46]:
			for sz_b: float in [-1.0, 1.0]:
				_box(seg, Vector3(0.11, height * 0.14, 0.045), Vector3(sx_b * seg_len, -height * 0.42, sz_b * (width * 0.49)), steel_mat)
				_cyl(seg, 0.012, 0.03, Vector3(sx_b * seg_len, -height * 0.41, sz_b * (width * 0.51)), dark_mat, 24, Vector3(90.0, 0.0, 0.0), false)

	# Interlocking steel dowel tie bar + hanging coupling cable between twin segments
	if seg_count == 2:
		_box(root, Vector3(0.14, height * 0.14, width * 0.22), Vector3(0.0, -height * 0.15, 0.0), steel_mat)
		_cyl(root, 0.014, 0.24, Vector3(0.0, height * 0.42, width * 0.12), steel_mat, 24, Vector3(0.0, 0.0, 90.0), false)

	return root


static func crate_pallet(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "CratePallet"
	root.position = pos
	parent.add_child(root)

	var pallet_h := clampf(size.y * 0.14, 0.11, 0.15)
	var pallet_y := -size.y * 0.5 + pallet_h * 0.5
	_build_pallet_base(root, Vector3(0.0, pallet_y, 0.0), Vector3(size.x, pallet_h, size.z))

	var avail_h := maxf(size.y - pallet_h, 0.25)
	var base_y := -size.y * 0.5 + pallet_h

	# Subdivide wide or square footprints into multiple distinct military crates + optional top case
	if size.x >= 2.0 and size.z >= 2.0:
		var cw := size.x * 0.46
		var cd := size.z * 0.45
		_build_military_crate(root, Vector3(-size.x * 0.25, base_y + avail_h * 0.5, -size.z * 0.24), Vector3(cw, avail_h, cd), WOOD_BASE)
		_build_military_crate(root, Vector3(size.x * 0.24, base_y + avail_h * 0.46, -size.z * 0.22), Vector3(cw, avail_h * 0.92, cd), WOOD_OLIVE)
		_build_military_crate(root, Vector3(-size.x * 0.23, base_y + avail_h * 0.44, size.z * 0.24), Vector3(cw, avail_h * 0.88, cd), WOOD_OLIVE)
		oil_drum(root, Vector3(size.x * 0.25, base_y + minf(avail_h, 0.92) * 0.5, size.z * 0.24), minf(cw, cd) * 0.34, minf(avail_h, 0.92), DRUM_BLUE, HAZARD_YELLOW, false)
	elif size.x >= 2.2 or size.z >= 2.2:
		var long_x := size.x >= size.z
		var count := 2
		for i in count:
			var t := -0.25 if i == 0 else 0.25
			var c_size := Vector3(size.x * 0.46, avail_h * (0.98 if i == 0 else 0.86), size.z * 0.92) if long_x else Vector3(size.x * 0.92, avail_h * (0.98 if i == 0 else 0.86), size.z * 0.46)
			var c_pos := Vector3(t * size.x, base_y + c_size.y * 0.5, 0.0) if long_x else Vector3(0.0, base_y + c_size.y * 0.5, t * size.z)
			_build_military_crate(root, c_pos, c_size, WOOD_BASE if i == 0 else WOOD_OLIVE)
	else:
		_build_military_crate(root, Vector3(0.0, base_y + avail_h * 0.5, 0.0), Vector3(size.x * 0.94, avail_h, size.z * 0.94), WOOD_BASE)

	return root


static func drum_crate_cluster(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "DrumCrateCluster"
	root.position = pos
	parent.add_child(root)

	var pallet_h := 0.14
	var base_y := -size.y * 0.5 + pallet_h
	_build_pallet_base(root, Vector3(0.0, -size.y * 0.5 + pallet_h * 0.5, 0.0), Vector3(size.x, pallet_h, size.z))

	var avail_h := maxf(size.y - pallet_h, 0.4)
	var lower_h := clampf(avail_h * 0.56, 0.65, 1.15)
	var upper_h := maxf(avail_h - lower_h, 0.3)

	if size.y >= 1.9:
		# Tall 2.2m stacked crate & drum column (e.g., 1.3 x 2.2 x 1.3)
		var crate_w := size.x * 0.92
		var crate_d := size.z * 0.92
		_build_military_crate(root, Vector3(0.0, base_y + lower_h * 0.5, 0.0), Vector3(crate_w, lower_h, crate_d), WOOD_BASE)
		var top_y := base_y + lower_h
		var drum_r := clampf(minf(crate_w, crate_d) * 0.21, 0.20, 0.27)
		var drum_h := minf(upper_h, 0.90)
		oil_drum(root, Vector3(-crate_w * 0.24, top_y + drum_h * 0.5, -crate_d * 0.24), drum_r, drum_h, DRUM_RUST, HAZARD_YELLOW, false)
		oil_drum(root, Vector3(crate_w * 0.24, top_y + drum_h * 0.5, -crate_d * 0.24), drum_r, drum_h * 0.92, DRUM_BLUE, GALV_STEEL, false)
		var top_crate_h := upper_h * 0.85
		_build_military_crate(root, Vector3(0.0, top_y + top_crate_h * 0.5, crate_d * 0.24), Vector3(crate_w * 0.86, top_crate_h, crate_d * 0.42), WOOD_OLIVE)
	else:
		# Mid-height cluster (e.g., 1.6 x 1.7 x 1.6)
		var crate_w := size.x * 0.52
		var crate_d := size.z * 0.90
		_build_military_crate(root, Vector3(-size.x * 0.22, base_y + lower_h * 0.5, 0.0), Vector3(crate_w, lower_h, crate_d), WOOD_BASE)
		_build_military_crate(root, Vector3(-size.x * 0.20, base_y + lower_h + upper_h * 0.5, -size.z * 0.06), Vector3(crate_w * 0.86, upper_h, crate_d * 0.68), WOOD_OLIVE)
		var drum_r := clampf(minf(size.x * 0.21, size.z * 0.23), 0.24, 0.30)
		var drum_h := clampf(lower_h * 0.95, 0.80, 0.95)
		oil_drum(root, Vector3(size.x * 0.26, base_y + drum_h * 0.5, -size.z * 0.23), drum_r, drum_h, DRUM_BLUE, HAZARD_YELLOW, false)
		oil_drum(root, Vector3(size.x * 0.26, base_y + drum_h * 0.5, size.z * 0.23), drum_r, drum_h, DRUM_RUST, GALV_STEEL, false)

	return root


static func oil_drum(
	parent: Node3D,
	pos: Vector3,
	radius: float = 0.29,
	height: float = 0.88,
	tint: Color = DRUM_BLUE,
	band_color: Color = HAZARD_YELLOW,
	with_collision: bool = false
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, Vector3(radius * 2.0, height, radius * 2.0))

	var root := Node3D.new()
	root.name = "OilDrum"
	root.position = pos
	parent.add_child(root)

	var body_mat := _TexGen.armor(tint, 0.74, 0.42)
	var rib_mat := _TexGen.gunmetal(tint.darkened(0.28), 0.74, 0.50)
	var band_mat := _TexGen.armor(band_color, 0.80, 0.22)
	var plug_mat := _TexGen.gunmetal(Color(0.55, 0.45, 0.24), 0.72, 0.56)

	# Main ribbed steel cylinder
	_cyl(root, radius, height, Vector3.ZERO, body_mat, 24)
	# Painted identification belly stripe
	_cyl(root, radius + 0.004, height * 0.16, Vector3.ZERO, band_mat, 24)
	# Rolled top & bottom chime rims
	for sy in [-1.0, 1.0]:
		_cyl(root, radius + 0.014, 0.032, Vector3(0.0, sy * (height * 0.5 - 0.016), 0.0), rib_mat, 24)
	# Two iconic swedged rolling hoops
	for sy in [-1.0, 1.0]:
		_cyl(root, radius + 0.017, 0.036, Vector3(0.0, sy * height * 0.17, 0.0), rib_mat, 24)
	# Recessed top lid & brass/steel bung plugs
	_cyl(root, radius * 0.88, 0.014, Vector3(0.0, height * 0.5 - 0.006, 0.0), rib_mat, 24)
	_cyl(root, radius * 0.11, 0.024, Vector3(radius * 0.46, height * 0.5 + 0.004, 0.0), plug_mat, 24)
	_cyl(root, radius * 0.07, 0.024, Vector3(-radius * 0.44, height * 0.5 + 0.004, radius * 0.22), plug_mat, 24)

	return root


static func junction_box(parent: Node3D, pos: Vector3, outward_normal: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "JunctionBox"
	root.position = pos
	parent.add_child(root)

	var flat_n := Vector3(outward_normal.x, 0.0, outward_normal.z).normalized()
	if flat_n.length_squared() > 0.01:
		root.rotation.y = atan2(flat_n.x, flat_n.z)

	var box_mat := _TexGen.gunmetal(Color(0.24, 0.27, 0.30), 0.74, 0.48)
	var trim_mat := _TexGen.gunmetal(DARK_STEEL, 0.76, 0.44)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.82, 0.18)

	_box(root, Vector3(0.52, 0.68, 0.18), Vector3(0.0, 0.0, 0.09), box_mat)
	_box(root, Vector3(0.46, 0.60, 0.03), Vector3(0.0, 0.0, 0.185), trim_mat)
	_box(root, Vector3(0.42, 0.05, 0.02), Vector3(0.0, 0.22, 0.205), hazard_mat)
	# Rotary disconnect switch handle
	_box(root, Vector3(0.05, 0.12, 0.045), Vector3(0.15, -0.06, 0.21), trim_mat)
	# Conduit entry collars top & bottom
	for sx in [-0.14, 0.14]:
		_cyl(root, 0.032, 0.10, Vector3(sx, 0.38, 0.08), trim_mat, 24)
		_cyl(root, 0.032, 0.10, Vector3(sx, -0.38, 0.08), trim_mat, 24)

	# Subtle indicator lights (green operational + amber standby)
	_indicator_led(root, Vector3(-0.14, 0.12, 0.205), Color(0.18, 0.95, 0.48))
	_indicator_led(root, Vector3(-0.07, 0.12, 0.205), Color(1.0, 0.68, 0.18))
	return root


static func wall_conduit_run(
	parent: Node3D,
	start_pos: Vector3,
	end_pos: Vector3,
	pipe_count: int = 2
) -> Node3D:
	var root := Node3D.new()
	root.name = "ConduitRun"
	parent.add_child(root)

	var span := end_pos - start_pos
	var span_len := span.length()
	if span_len < 0.05:
		return root
	var mid := (start_pos + end_pos) * 0.5
	var dir := span / span_len
	var pipe_mat := _TexGen.gunmetal(GALV_STEEL.darkened(0.08), 0.74, 0.52)
	var clamp_mat := _TexGen.gunmetal(DARK_STEEL, 0.78, 0.44)

	var basis := Basis.IDENTITY
	if absf(dir.dot(Vector3.UP)) > 0.95:
		basis = Basis.IDENTITY
	else:
		var up_axis := Vector3.UP
		var right := dir.cross(up_axis).normalized()
		if right.length_squared() < 0.01:
			right = Vector3.RIGHT
		basis = Basis(right, dir, right.cross(dir).normalized())

	for i in pipe_count:
		var offset_v := (float(i) - float(pipe_count - 1) * 0.5) * 0.10
		var p_node := Node3D.new()
		p_node.position = mid + Vector3(0.0, offset_v, 0.0)
		p_node.basis = basis
		root.add_child(p_node)
		var radius := 0.028 if i == 0 else 0.022
		_cyl(p_node, radius, span_len, Vector3.ZERO, pipe_mat, 24, Vector3.ZERO, false)

	# Mounting clamp collars along the run
	var clamp_count := maxi(int(span_len / 3.2), 2)
	var clamp_size := Vector3(0.09, 0.08, 0.19 if pipe_count > 1 else 0.09)
	for c in clamp_count:
		var t := float(c + 1) / float(clamp_count + 1)
		var cp := start_pos.lerp(end_pos, t)
		var c_node := Node3D.new()
		c_node.position = cp
		c_node.basis = basis
		root.add_child(c_node)
		_box(c_node, clamp_size, Vector3.ZERO, clamp_mat, false)

	return root


static func vent_duct(
	parent: Node3D,
	center: Vector3,
	length: float,
	along_z: bool = false,
	section: Vector2 = Vector2(0.54, 0.42)
) -> Node3D:
	var root := Node3D.new()
	root.name = "VentDuct"
	root.position = center
	if along_z:
		root.rotation.y = PI * 0.5
	parent.add_child(root)

	var duct_mat := _TexGen.gunmetal(GALV_STEEL, 0.72, 0.50)
	var flange_mat := _TexGen.gunmetal(DARK_STEEL, 0.76, 0.46)

	_box(root, Vector3(length, section.y, section.x), Vector3.ZERO, duct_mat, false)
	var joint_count := maxi(int(length / 3.4), 2)
	for i in joint_count:
		var t := (float(i) + 0.5) / float(joint_count) - 0.5
		_box(
			root,
			Vector3(0.06, section.y + 0.06, section.x + 0.06),
			Vector3(t * (length - 0.4), 0.0, 0.0),
			flange_mat,
			false
		)

	return root


static func light_cone(
	parent: Node3D,
	top_pos: Vector3,
	color: Color,
	height: float = 4.2,
	top_radius: float = 0.30,
	bottom_radius: float = 2.45,
	intensity: float = 0.105
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 2
	mesh.cap_top = false
	mesh.cap_bottom = false

	var mat := ShaderMaterial.new()
	mat.shader = _get_cone_shader()
	mat.set_shader_parameter("cone_color", color)
	mat.set_shader_parameter("half_height", height * 0.5)
	mat.set_shader_parameter("intensity", intensity)
	mesh.material = mat

	var mi := MeshInstance3D.new()
	mi.name = "VolumetricLightCone"
	mi.mesh = mesh
	mi.position = top_pos - Vector3(0.0, height * 0.5, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func clerestory_window(
	parent: Node3D,
	center: Vector3,
	width: float,
	height: float,
	facing_normal: Vector3,
	panes_x: int = 5,
	panes_y: int = 2
) -> Node3D:
	var root := Node3D.new()
	root.name = "ClerestoryWindow"
	root.position = center
	parent.add_child(root)

	var flat_n := Vector3(facing_normal.x, 0.0, facing_normal.z).normalized()
	if flat_n.length_squared() > 0.01:
		root.rotation.y = atan2(flat_n.x, flat_n.z)

	var frame_mat := _TexGen.gunmetal(DARK_STEEL, 0.78, 0.42)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.42, 0.58, 0.76)
	glass_mat.roughness = 0.72
	glass_mat.metallic = 0.16
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.32, 0.50, 0.72)
	glass_mat.emission_energy_multiplier = 0.92

	# Glowing moonlit glass backing pane
	_box(root, Vector3(width - 0.10, height - 0.10, 0.04), Vector3(0.0, 0.0, 0.02), glass_mat, false)

	# Heavy perimeter frame lintel, sill, and jambs
	var bar := 0.09
	_box(root, Vector3(width, bar, 0.14), Vector3(0.0, height * 0.5 - bar * 0.5, 0.06), frame_mat, false)
	_box(root, Vector3(width, bar * 1.2, 0.18), Vector3(0.0, -height * 0.5 + bar * 0.5, 0.07), frame_mat, false)
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(bar, height, 0.14), Vector3(sx * (width * 0.5 - bar * 0.5), 0.0, 0.06), frame_mat, false)

	# Vertical & horizontal steel factory mullions
	for ix in range(1, panes_x):
		var x_pos := (float(ix) / float(panes_x) - 0.5) * (width - bar)
		_box(root, Vector3(0.045, height - bar, 0.09), Vector3(x_pos, 0.0, 0.05), frame_mat, false)
	for iy in range(1, panes_y):
		var y_pos := (float(iy) / float(panes_y) - 0.5) * (height - bar)
		_box(root, Vector3(width - bar, 0.045, 0.09), Vector3(0.0, y_pos, 0.05), frame_mat, false)

	return root


static func _build_pallet_base(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var p_mat := _TexGen.wood_crate(WOOD_PALLET)
	var p_dark := _TexGen.wood_crate(WOOD_PALLET.darkened(0.14))
	var runner_h := size.y * 0.34
	var block_h := size.y * 0.40
	var deck_h := size.y * 0.26

	var bot_y := center.y - size.y * 0.5
	# 3 bottom skids + 3 cross stringers (visible forklift pockets underneath)
	for sz in [-0.42, 0.0, 0.42]:
		_box(parent, Vector3(size.x, runner_h, minf(size.z * 0.11, 0.13)), Vector3(center.x, bot_y + runner_h * 0.5, center.z + sz * size.z), p_dark)
	for sx in [-0.42, 0.0, 0.42]:
		_box(parent, Vector3(minf(size.x * 0.11, 0.13), block_h, size.z * 0.96), Vector3(center.x + sx * size.x, bot_y + runner_h + block_h * 0.5, center.z), p_dark)

	# Slatted top deck boards & beveled end bumper trim
	var slat_count := maxi(int(size.x / 0.28), 4)
	var slat_w := (size.x * 0.96) / float(slat_count) * 0.78
	for i in slat_count:
		var t := (float(i) + 0.5) / float(slat_count) - 0.5
		_box(parent, Vector3(slat_w, deck_h, size.z), Vector3(center.x + t * size.x * 0.94, bot_y + runner_h + block_h + deck_h * 0.5, center.z), p_mat)
	for sx_bumper: float in [-1.0, 1.0]:
		_box(parent, Vector3(0.032, deck_h * 1.15, size.z * 0.98), Vector3(center.x + sx_bumper * (size.x * 0.49), bot_y + runner_h + block_h + deck_h * 0.45, center.z), p_dark)


static func _build_military_crate(parent: Node3D, center: Vector3, size: Vector3, tint: Color) -> void:
	var wood_mat := _TexGen.wood_crate(tint)
	var trim_mat := _TexGen.wood_crate(tint.darkened(0.15))
	var steel_mat := _TexGen.gunmetal(DARK_STEEL, 0.76, 0.46)
	var rivet_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.50)
	var strap_mat := _TexGen.gunmetal(Color(0.12, 0.13, 0.15), 0.80, 0.38)
	var stencil_mat := _TexGen.armor(HAZARD_YELLOW.darkened(0.12), 0.84, 0.15)

	# Recessed inner plank core & beveled overhanging lid cap
	_box(parent, Vector3(size.x - 0.05, size.y - 0.05, size.z - 0.05), center, wood_mat)
	_box(parent, Vector3(size.x + 0.015, 0.036, size.z + 0.015), center + Vector3(0.0, size.y * 0.5 - 0.018, 0.0), trim_mat)

	# Raised wooden perimeter frame cleats along top, bottom, and vertical edges
	var batten := clampf(minf(size.x, size.z) * 0.08, 0.045, 0.085)
	for sy in [-1.0, 1.0]:
		_box(parent, Vector3(size.x, batten, batten), center + Vector3(0.0, sy * (size.y * 0.5 - batten * 0.5), size.z * 0.5 - batten * 0.5), trim_mat)
		_box(parent, Vector3(size.x, batten, batten), center + Vector3(0.0, sy * (size.y * 0.5 - batten * 0.5), -size.z * 0.5 + batten * 0.5), trim_mat)
		_box(parent, Vector3(batten, batten, size.z), center + Vector3(size.x * 0.5 - batten * 0.5, sy * (size.y * 0.5 - batten * 0.5), 0.0), trim_mat)
		_box(parent, Vector3(batten, batten, size.z), center + Vector3(-size.x * 0.5 + batten * 0.5, sy * (size.y * 0.5 - batten * 0.5), 0.0), trim_mat)

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(
				parent,
				Vector3(batten, size.y, batten),
				center + Vector3(sx * (size.x * 0.5 - batten * 0.5), 0.0, sz * (size.z * 0.5 - batten * 0.5)),
				trim_mat
			)

	# Steel corner gusset brackets + protruding rivet bosses at all 8 corners
	var brk := batten * 1.50
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var c_corner := center + Vector3(sx * (size.x * 0.5 - brk * 0.45), sy * (size.y * 0.5 - brk * 0.45), sz * (size.z * 0.5 - brk * 0.45))
				_box(parent, Vector3(brk, brk, brk), c_corner, steel_mat)
				_box(parent, Vector3(brk * 1.12, brk * 0.45, brk * 0.45), c_corner + Vector3(0.0, 0.0, sz * 0.012), rivet_mat)

	# Heavy tension strapping bands wrapping around crate + crimped buckle seals on top
	for t in [-0.26, 0.26]:
		if size.x >= size.z:
			_box(parent, Vector3(0.036, size.y + 0.012, size.z + 0.014), center + Vector3(t * size.x, 0.0, 0.0), strap_mat)
			_box(parent, Vector3(0.06, 0.022, 0.08), center + Vector3(t * size.x, size.y * 0.5 + 0.008, 0.0), steel_mat)
		else:
			_box(parent, Vector3(size.x + 0.014, size.y + 0.012, 0.036), center + Vector3(0.0, 0.0, t * size.z), strap_mat)
			_box(parent, Vector3(0.08, 0.022, 0.06), center + Vector3(0.0, size.y * 0.5 + 0.008, t * size.z), steel_mat)

	# Forged side rope/wire carry handles & front clasp latches
	for sx_h: float in [-1.0, 1.0]:
		var hx: float = center.x + sx_h * (size.x * 0.5 + 0.004)
		_box(parent, Vector3(0.025, 0.05, minf(size.z * 0.36, 0.24)), Vector3(hx, center.y, center.z), steel_mat)
		_cyl(parent, 0.010, minf(size.z * 0.30, 0.20), Vector3(hx + sx_h * 0.015, center.y - 0.015, center.z), rivet_mat, 24, Vector3(90.0, 0.0, 0.0), false)
	for lx: float in [-0.18, 0.18]:
		_box(parent, Vector3(0.045, 0.095, 0.024), center + Vector3(lx * size.x, size.y * 0.5 - batten * 1.1, size.z * 0.5 + 0.006), rivet_mat)

	# Subtle tactical manifest tag
	_box(parent, Vector3(minf(size.x * 0.28, 0.26), minf(size.y * 0.14, 0.11), 0.02), center + Vector3(0.0, size.y * 0.12, size.z * 0.5 - 0.015), stencil_mat)


static func _build_jersey_array_mesh(length: float, height: float, width: float, mat: Material) -> ArrayMesh:
	var hl := length * 0.5
	var hy := height * 0.5
	var hw := width * 0.5

	# Jersey barrier cross-section (z, y) profile points from bottom-left clockwise around perimeter
	var y_toe := -hy + height * 0.14
	var y_mid := -hy + height * 0.42
	var y_top_chamfer := hy - height * 0.06
	var z_mid := hw * 0.54
	var z_upper := hw * 0.28
	var z_crown := hw * 0.22

	var profile: Array[Vector2] = [
		Vector2(-hw, -hy),
		Vector2(-hw, y_toe),
		Vector2(-z_mid, y_mid),
		Vector2(-z_upper, y_top_chamfer),
		Vector2(-z_crown, hy),
		Vector2(z_crown, hy),
		Vector2(z_upper, y_top_chamfer),
		Vector2(z_mid, y_mid),
		Vector2(hw, y_toe),
		Vector2(hw, -hy),
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Extruded longitudinal faces along X
	var n_pts := profile.size()
	var perim := 0.0
	for i in n_pts:
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n_pts]
		var seg_len := p0.distance_to(p1)
		var v0 := Vector3(-hl, p0.y, p0.x)
		var v1 := Vector3(-hl, p1.y, p1.x)
		var v2 := Vector3(hl, p1.y, p1.x)
		var v3 := Vector3(hl, p0.y, p0.x)
		var dz := p1.x - p0.x
		var dy := p1.y - p0.y
		# Outward normal in (Z, Y) for clockwise profile traversal
		var normal := Vector3(0.0, dz, -dy).normalized()
		var u_start := perim * 0.6
		var u_end := (perim + seg_len) * 0.6
		_add_quad(
			st,
			v0, v1, v2, v3,
			normal,
			Vector2(0.0, u_start),
			Vector2(0.0, u_end),
			Vector2(length * 0.6, u_end),
			Vector2(length * 0.6, u_start)
		)
		perim += seg_len

	# End caps at -X and +X (triangulated convex fan from centroid)
	var center_2d := Vector2.ZERO
	for p in profile:
		center_2d += p
	center_2d /= float(n_pts)

	for sx: float in [-1.0, 1.0]:
		var x_pos := sx * hl
		var cap_n := Vector3(sx, 0.0, 0.0)
		var vc := Vector3(x_pos, center_2d.y, center_2d.x)
		var uvc := Vector2(center_2d.x * 0.6 + 0.5, center_2d.y * 0.6 + 0.5)
		for i in n_pts:
			var p0 := profile[i]
			var p1 := profile[(i + 1) % n_pts]
			var v0 := Vector3(x_pos, p0.y, p0.x)
			var v1 := Vector3(x_pos, p1.y, p1.x)
			_add_tri(
				st,
				vc, v0, v1,
				cap_n,
				uvc,
				Vector2(p0.x * 0.6 + 0.5, p0.y * 0.6 + 0.5),
				Vector2(p1.x * 0.6 + 0.5, p1.y * 0.6 + 0.5)
			)

	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


static func _add_quad(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	v3: Vector3,
	normal: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	uv3: Vector2
) -> void:
	_add_tri(st, v0, v1, v2, normal, uv0, uv1, uv2)
	_add_tri(st, v0, v2, v3, normal, uv0, uv2, uv3)


static func _add_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	normal: Vector3,
	ua: Vector2,
	ub: Vector2,
	uc: Vector2
) -> void:
	# Godot front-facing triangles are clockwise when viewed from outside: (b-a)x(c-a) opposes outward normal
	if (b - a).cross(c - a).dot(normal) > 0.0:
		st.set_normal(normal)
		st.set_uv(ua)
		st.add_vertex(a)
		st.set_normal(normal)
		st.set_uv(uc)
		st.add_vertex(c)
		st.set_normal(normal)
		st.set_uv(ub)
		st.add_vertex(b)
	else:
		st.set_normal(normal)
		st.set_uv(ua)
		st.add_vertex(a)
		st.set_normal(normal)
		st.set_uv(ub)
		st.add_vertex(b)
		st.set_normal(normal)
		st.set_uv(uc)
		st.add_vertex(c)


## ============================================================================
## Ashen Citadel Courtyard Props
## ============================================================================

static func stone_obelisk_fountain(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "StoneObeliskFountain"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var stone_mat := _TexGen.concrete_wall(Color(0.62, 0.54, 0.44))
	var trim_mat := _TexGen.concrete_floor(Color(0.50, 0.43, 0.35))
	var brass_mat := _TexGen.gunmetal(Color(0.58, 0.46, 0.24), 0.74, 0.52)

	var span := minf(size.x, size.z)
	var rad := maxf(span * 0.48, 0.45)

	# Tiered sandstone fountain rim with beveled curb & 8 carved octagonal pilaster buttresses
	_cyl(root, rad, size.y * 0.30, Vector3(0.0, size.y * 0.15, 0.0), trim_mat, 32)
	_cyl(root, rad * 0.90, size.y * 0.46, Vector3(0.0, size.y * 0.23, 0.0), stone_mat, 32)
	_cyl(root, rad * 0.94, 0.075, Vector3(0.0, size.y * 0.46, 0.0), trim_mat, 32)
	for i in 8:
		var ang: float = float(i) * PI * 0.25
		var buttress := _box(
			root,
			Vector3(0.18, size.y * 0.44, 0.16),
			Vector3(cos(ang) * (rad * 0.89), size.y * 0.23, sin(ang) * (rad * 0.89)),
			trim_mat
		)
		buttress.rotation.y = -ang

	# Shimmering dark-teal basin water surface + concentric painted ripple rings (roughness >= 0.72)
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.10, 0.26, 0.30)
	water_mat.roughness = 0.72
	water_mat.metallic = 0.28
	water_mat.metallic_specular = 0.85
	var ripple_mat := StandardMaterial3D.new()
	ripple_mat.albedo_color = Color(0.24, 0.52, 0.56)
	ripple_mat.roughness = 0.72
	ripple_mat.metallic = 0.22
	ripple_mat.metallic_specular = 0.90
	ripple_mat.emission_enabled = true
	ripple_mat.emission = Color(0.14, 0.34, 0.38)
	ripple_mat.emission_energy_multiplier = 0.35

	var water_y := size.y * 0.44
	_cyl(root, rad * 0.78, 0.04, Vector3(0.0, water_y, 0.0), water_mat, 32, Vector3.ZERO, false)
	for rf in [0.68, 0.52, 0.36]:
		_cyl(root, rad * float(rf), 0.046, Vector3(0.0, water_y + 0.002, 0.0), ripple_mat, 32, Vector3.ZERO, false)
		_cyl(root, rad * (float(rf) - 0.04), 0.050, Vector3(0.0, water_y + 0.003, 0.0), water_mat, 32, Vector3.ZERO, false)

	# Central pedestal + 4 brass water spouts + tapered stone obelisk spire + brass finial
	var ped_w := rad * 0.48
	_box(root, Vector3(ped_w * 1.18, 0.10, ped_w * 1.18), Vector3(0.0, size.y * 0.28, 0.0), trim_mat)
	_box(root, Vector3(ped_w, size.y * 0.55, ped_w), Vector3(0.0, size.y * 0.48, 0.0), stone_mat)
	_box(root, Vector3(ped_w * 1.22, 0.10, ped_w * 1.22), Vector3(0.0, size.y * 0.76, 0.0), trim_mat)
	_box(root, Vector3(ped_w * 1.08, 0.06, ped_w * 1.08), Vector3(0.0, size.y * 0.82, 0.0), stone_mat)

	for i in 4:
		var ang_s: float = float(i) * PI * 0.5
		var dir_s := Vector3(cos(ang_s), 0.0, sin(ang_s))
		var spout := _box(root, Vector3(0.14, 0.07, 0.08), dir_s * (ped_w * 0.56) + Vector3(0.0, size.y * 0.62, 0.0), brass_mat)
		spout.rotation.y = -ang_s
		# Splash foam ring in water beneath each spout
		_cyl(root, 0.11, 0.054, dir_s * (rad * 0.48) + Vector3(0.0, water_y + 0.006, 0.0), ripple_mat, 24, Vector3.ZERO, false)

	var spire := MeshInstance3D.new()
	spire.mesh = _build_obelisk_spire_mesh(ped_w * 0.36, ped_w * 0.18, size.y * 0.74, stone_mat)
	spire.position = Vector3(0.0, size.y * 0.84, 0.0)
	root.add_child(spire)

	_box(root, Vector3(ped_w * 0.42, 0.06, ped_w * 0.42), Vector3(0.0, size.y * 1.24, 0.0), brass_mat)
	_box(root, Vector3(ped_w * 0.30, 0.16, ped_w * 0.30), Vector3(0.0, size.y * 1.62, 0.0), brass_mat)
	return root


static func stone_planter_wall(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "StonePlanterWall"
	root.position = pos
	parent.add_child(root)

	var stone_mat := _TexGen.concrete_wall(Color(0.58, 0.50, 0.40))
	var cap_mat := _TexGen.concrete_floor(Color(0.66, 0.58, 0.47))
	var moss_mat := _TexGen.fabric(Color(0.22, 0.31, 0.19), 0.92)
	var iron_mat := _TexGen.gunmetal(Color(0.18, 0.19, 0.21), 0.78, 0.44)

	var sx := size.x
	var sy := size.y
	var sz := size.z

	# Wide stepped plinth base + core wall
	_box(root, Vector3(sx, sy * 0.18, sz), Vector3(0.0, -sy * 0.41, 0.0), cap_mat)
	_box(root, Vector3(sx * 0.94, sy * 0.68, sz * 0.88), Vector3(0.0, -sy * 0.04, 0.0), stone_mat)
	# Overhanging carved stone capstones
	_box(root, Vector3(sx, sy * 0.14, sz), Vector3(0.0, sy * 0.37, 0.0), cap_mat)

	# Pilaster end piers
	var pier_w := minf(sx * 0.18, 0.36)
	for s in [-1.0, 1.0]:
		_box(root, Vector3(pier_w, sy, sz * 0.98), Vector3(s * (sx * 0.5 - pier_w * 0.5), 0.0, 0.0), cap_mat)
		_box(root, Vector3(pier_w * 0.72, 0.10, sz * 0.72), Vector3(s * (sx * 0.5 - pier_w * 0.5), sy * 0.5 + 0.04, 0.0), iron_mat)

	# Recessed weathered planter moss/earth crown inset slightly below cap
	_box(root, Vector3(maxf(sx - pier_w * 2.1, 0.25), 0.10, sz * 0.52), Vector3(0.0, sy * 0.45, 0.0), moss_mat)
	return root


static func fallen_column(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "FallenColumn"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var stone_mat := _TexGen.concrete_wall(Color(0.64, 0.56, 0.45))
	var trim_mat := _TexGen.concrete_floor(Color(0.52, 0.45, 0.36))
	var iron_mat := _TexGen.gunmetal(Color(0.28, 0.20, 0.16), 0.78, 0.44)
	var moss_mat := _TexGen.fabric(Color(0.20, 0.30, 0.18), 0.92)

	var long_len := maxf(size.x, size.z)
	var short_w := minf(size.x, size.z)
	var rot_y := PI * 0.5 if size.z > size.x else 0.0
	var holder := Node3D.new()
	holder.rotation.y = rot_y
	root.add_child(holder)

	# Stepped broken pedestal rubble blocks & fallen plinth fragments supporting the shaft
	_box(holder, Vector3(long_len * 0.88, size.y * 0.32, short_w * 0.88), Vector3(0.0, size.y * 0.16, 0.0), trim_mat)
	_box(holder, Vector3(long_len * 0.34, size.y * 0.52, short_w * 0.92), Vector3(-long_len * 0.28, size.y * 0.26, 0.0), stone_mat)
	_box(holder, Vector3(long_len * 0.24, size.y * 0.20, short_w * 0.48), Vector3(long_len * 0.26, size.y * 0.10, short_w * 0.30), trim_mat)

	# Horizontal fluted stone drum shaft + carved longitudinal fluting ribs + capital & volute bosses
	var radius := clampf(minf(size.y * 0.40, short_w * 0.42), 0.26, 0.52)
	var shaft_y := size.y * 0.36 + radius * 0.86
	var shaft_len := long_len * 0.86
	_cyl(holder, radius, shaft_len, Vector3(0.05, shaft_y, 0.0), stone_mat, 24, Vector3(0.0, 0.0, 90.0))
	for i in 8:
		var ang_f: float = float(i) * PI * 0.25
		_box(
			holder,
			Vector3(shaft_len * 0.92, 0.036, 0.036),
			Vector3(0.05, shaft_y + cos(ang_f) * radius * 0.96, sin(ang_f) * radius * 0.96),
			trim_mat
		)
	# Carved stepped capital collar, abacus slab, & scrolled volute bosses
	_cyl(holder, radius * 1.18, 0.16, Vector3(long_len * 0.44, shaft_y, 0.0), trim_mat, 24, Vector3(0.0, 0.0, 90.0))
	_box(holder, Vector3(0.18, radius * 2.15, radius * 2.15), Vector3(-long_len * 0.40, shaft_y, 0.0), trim_mat)
	_box(holder, Vector3(0.10, radius * 2.32, radius * 2.32), Vector3(-long_len * 0.46, shaft_y, 0.0), stone_mat)
	for sz_v: float in [-1.0, 1.0]:
		_cyl(holder, radius * 0.32, 0.22, Vector3(-long_len * 0.38, shaft_y + radius * 0.72, sz_v * radius * 0.88), trim_mat, 24, Vector3(0.0, 0.0, 90.0))
	# Protruding rusted iron rebar dowel pins at the fractured end
	for sy_r: float in [-0.30, 0.30]:
		_cyl(holder, 0.016, 0.24, Vector3(long_len * 0.48, shaft_y + sy_r * radius, sy_r * radius * 0.5), iron_mat, 24, Vector3(0.0, 0.0, 90.0), false)
	# Creeping moss tuft draped across top of fallen shaft
	_box(holder, Vector3(long_len * 0.28, 0.08, radius * 0.95), Vector3(0.02, shaft_y + radius * 0.94, 0.0), moss_mat, false)
	return root


static func courtyard_arch_bay(
	parent: Node3D,
	center: Vector3,
	width: float,
	height: float,
	facing_normal: Vector3
) -> Node3D:
	var root := Node3D.new()
	root.name = "CourtyardArchBay"
	root.position = center
	parent.add_child(root)

	var flat_n := Vector3(facing_normal.x, 0.0, facing_normal.z).normalized()
	if flat_n.length_squared() > 0.01:
		root.rotation.y = atan2(flat_n.x, flat_n.z)

	var stone_mat := _TexGen.concrete_wall(Color(0.56, 0.47, 0.38))
	var trim_mat := _TexGen.concrete_floor(Color(0.66, 0.57, 0.46))
	var iron_mat := _TexGen.gunmetal(Color(0.16, 0.17, 0.20), 0.78, 0.45)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.95, 0.68, 0.34)
	glow_mat.roughness = 0.72
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.92, 0.56, 0.22)
	glow_mat.emission_energy_multiplier = 0.85

	# Glowing sunset recessed archway window + wrought-iron grille
	_box(root, Vector3(width * 0.78, height * 0.72, 0.06), Vector3(0.0, 0.0, 0.02), glow_mat, false)
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.28, height, 0.32), Vector3(sx * (width * 0.44), 0.0, 0.08), stone_mat, false)
	_box(root, Vector3(width, 0.26, 0.36), Vector3(0.0, height * 0.5 - 0.13, 0.08), trim_mat, false)
	_box(root, Vector3(width, 0.20, 0.36), Vector3(0.0, -height * 0.5 + 0.10, 0.08), trim_mat, false)
	for ix in range(-2, 3):
		_box(root, Vector3(0.045, height * 0.72, 0.06), Vector3(float(ix) * (width * 0.15), 0.0, 0.08), iron_mat, false)
	return root


static func brazier_lantern(parent: Node3D, pos: Vector3, scale_h: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "BrazierLantern"
	root.position = pos
	parent.add_child(root)

	var stone_mat := _TexGen.concrete_wall(Color(0.54, 0.47, 0.38))
	var trim_mat := _TexGen.concrete_floor(Color(0.46, 0.40, 0.33))
	var iron_mat := _TexGen.gunmetal(Color(0.18, 0.18, 0.20), 0.78, 0.46)
	var brass_mat := _TexGen.gunmetal(Color(0.56, 0.44, 0.22), 0.74, 0.52)

	# Stepped beveled stone pedestal + forged wrought-iron cradle arms + fire bowl
	_box(root, Vector3(0.52, 0.14, 0.52), Vector3(0.0, 0.07, 0.0), trim_mat)
	_box(root, Vector3(0.42, 0.12, 0.42), Vector3(0.0, 0.19, 0.0), stone_mat)
	_cyl(root, 0.16, 0.72 * scale_h, Vector3(0.0, 0.24 + 0.36 * scale_h, 0.0), stone_mat, 24)
	var bowl_y := 0.24 + 0.76 * scale_h
	_cyl(root, 0.22, 0.06, Vector3(0.0, bowl_y - 0.10, 0.0), trim_mat, 24)
	_cyl(root, 0.30, 0.15, Vector3(0.0, bowl_y, 0.0), iron_mat, 24)
	_cyl(root, 0.34, 0.045, Vector3(0.0, bowl_y + 0.065, 0.0), brass_mat, 24)

	# 4 forged iron scroll ribs & hanging brass chain tassels around bowl rim
	for i in 4:
		var ang_b: float = float(i) * PI * 0.5
		var bx: float = cos(ang_b)
		var bz: float = sin(ang_b)
		var arm := _box(root, Vector3(0.14, 0.24, 0.04), Vector3(bx * 0.26, bowl_y - 0.03, bz * 0.26), iron_mat)
		arm.rotation.y = -ang_b
		_cyl(root, 0.010, 0.16, Vector3(bx * 0.33, bowl_y - 0.03, bz * 0.33), brass_mat, 24, Vector3.ZERO, false)

	# Multi-layered glowing ember core + charred dark coal chunks
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.65, 0.24)
	ember_mat.roughness = 0.74
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.50, 0.15)
	ember_mat.emission_energy_multiplier = 2.1
	var hot_core_mat := StandardMaterial3D.new()
	hot_core_mat.albedo_color = Color(1.0, 0.88, 0.56)
	hot_core_mat.roughness = 0.72
	hot_core_mat.emission_enabled = true
	hot_core_mat.emission = Color(1.0, 0.72, 0.26)
	hot_core_mat.emission_energy_multiplier = 2.6

	_cyl(root, 0.25, 0.08, Vector3(0.0, bowl_y + 0.07, 0.0), ember_mat, 24, Vector3.ZERO, false)
	var core := MeshInstance3D.new()
	var core_sp := SphereMesh.new()
	core_sp.radius = 0.13
	core_sp.height = 0.14
	core_sp.radial_segments = 32
	core_sp.rings = 16
	core_sp.material = hot_core_mat
	core.mesh = core_sp
	core.position = Vector3(0.0, bowl_y + 0.09, 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	for i in 5:
		var ang_c: float = float(i) * TAU / 5.0
		var coal := _box(root, Vector3(0.07, 0.055, 0.07), Vector3(cos(ang_c) * 0.14, bowl_y + 0.11, sin(ang_c) * 0.14), iron_mat, false)
		coal.rotation_degrees = Vector3(float(i * 23), float(i * 41), 15.0)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, bowl_y + 0.36, 0.0)
	light.light_color = Color(1.0, 0.66, 0.32)
	light.light_energy = 2.0
	light.omni_range = 11.5
	light.omni_attenuation = 0.90
	light.shadow_enabled = false
	root.add_child(light)
	return root


## ============================================================================
## Ironworks Crucible Props
## ============================================================================

static func foundry_crucible_vat(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "FoundryCrucibleVat"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var vat_mat := _TexGen.gunmetal(Color(0.20, 0.22, 0.25), 0.78, 0.48)
	var rib_mat := _TexGen.gunmetal(Color(0.32, 0.24, 0.20), 0.76, 0.46)
	var rivet_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.52)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.24)

	var slag_mat := StandardMaterial3D.new()
	slag_mat.albedo_color = Color(1.0, 0.46, 0.14)
	slag_mat.roughness = 0.72
	slag_mat.emission_enabled = true
	slag_mat.emission = Color(1.0, 0.38, 0.10)
	slag_mat.emission_energy_multiplier = 1.85

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.80, 0.34)
	core_mat.roughness = 0.72
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.62, 0.18)
	core_mat.emission_energy_multiplier = 2.35

	var rad := clampf(minf(size.x, size.z) * 0.45, 0.48, 0.86)
	var h := size.y

	# Heavy cylindrical steel crucible shell + beveled collar bands + pouring spout lip
	_cyl(root, rad, h * 0.94, Vector3(0.0, h * 0.47, 0.0), vat_mat, 24)
	_cyl(root, rad * 1.07, 0.09, Vector3(0.0, h * 0.10, 0.0), rib_mat, 24)
	_cyl(root, rad * 1.07, 0.09, Vector3(0.0, h * 0.54, 0.0), hazard_mat, 24)
	_cyl(root, rad * 1.11, 0.11, Vector3(0.0, h * 0.92, 0.0), rib_mat, 24)
	_cyl(root, rad * 1.04, 0.05, Vector3(0.0, h * 0.97, 0.0), rivet_mat, 24)
	# Pouring spout chute at front rim
	_box(root, Vector3(0.26, 0.10, 0.28), Vector3(0.0, h * 0.94, rad + 0.07), rib_mat)
	_box(root, Vector3(0.16, 0.04, 0.22), Vector3(0.0, h * 0.97, rad + 0.08), slag_mat, false)

	# 4 vertical riveted gusset ribs around drum perimeter
	for i in 4:
		var ang_r: float = float(i) * PI * 0.5 + PI * 0.25
		var rx: float = cos(ang_r) * (rad + 0.02)
		var rz: float = sin(ang_r) * (rad + 0.02)
		var g_rib := _box(root, Vector3(0.08, h * 0.78, 0.08), Vector3(rx, h * 0.48, rz), rib_mat)
		g_rib.rotation.y = -ang_r
		_cyl(root, 0.015, 0.04, Vector3(cos(ang_r) * (rad + 0.06), h * 0.34, sin(ang_r) * (rad + 0.06)), rivet_mat, 24, Vector3.ZERO, false)

	# Trunnion lugs with bolster gussets + hanging hoist chain cables
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.22, 0.26, 0.22), Vector3(sx * (rad + 0.06), h * 0.72, 0.0), rib_mat)
		_box(root, Vector3(0.16, 0.18, 0.14), Vector3(sx * (rad + 0.04), h * 0.56, 0.0), rivet_mat)
		_cyl(root, 0.022, 0.42, Vector3(sx * (rad + 0.14), h * 0.54, 0.0), rivet_mat, 24, Vector3(0.0, 0.0, sx * 8.0), false)

	# Multi-layered glowing molten slag pool + bright inner convection core + slag crust ring
	_cyl(root, rad * 0.86, 0.05, Vector3(0.0, h * 0.94, 0.0), slag_mat, 24, Vector3.ZERO, false)
	_cyl(root, rad * 0.52, 0.056, Vector3(0.0, h * 0.946, 0.0), core_mat, 24, Vector3.ZERO, false)
	return root


static func steel_girder_stack(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "SteelGirderStack"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var steel_mat := _TexGen.gunmetal(Color(0.25, 0.28, 0.33), 0.74, 0.52)
	var rust_mat := _TexGen.corrugated_steel(Color(0.38, 0.22, 0.17))
	var wood_mat := _TexGen.wood_crate(WOOD_PALLET)

	var length := size.x
	var width := size.z
	if size.z > size.x:
		length = size.z
		width = size.x
		root.rotation.y = PI * 0.5

	# Timber dunnage sleepers at bottom & mid-tier
	for sx in [-0.36, 0.36]:
		_box(root, Vector3(0.14, 0.10, width * 0.96), Vector3(sx * length, 0.05, 0.0), wood_mat)

	var cols := maxi(int(width / 0.42), 2)
	var rows := maxi(int((size.y - 0.10) / 0.38), 2)
	var beam_w := (width * 0.92) / float(cols) * 0.84
	var beam_h := (size.y - 0.14) / float(rows) * 0.86

	for r in rows:
		var by := 0.12 + (float(r) + 0.5) * ((size.y - 0.14) / float(rows))
		for c in cols:
			var bz := ((float(c) + 0.5) / float(cols) - 0.5) * width * 0.92
			var mat := rust_mat if ((r + c) % 2 == 1) else steel_mat
			# I-beam top & bottom flanges + narrower web
			_box(root, Vector3(length, beam_h * 0.24, beam_w), Vector3(0.0, by + beam_h * 0.36, bz), mat)
			_box(root, Vector3(length, beam_h * 0.24, beam_w), Vector3(0.0, by - beam_h * 0.36, bz), mat)
			_box(root, Vector3(length * 0.99, beam_h * 0.56, beam_w * 0.36), Vector3(0.0, by, bz), mat)
	return root


static func blast_shield_barrier(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "BlastShieldBarrier"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var plate_mat := _TexGen.gunmetal(Color(0.22, 0.24, 0.28), 0.76, 0.48)
	var frame_mat := _TexGen.gunmetal(Color(0.14, 0.16, 0.19), 0.78, 0.46)
	var rivet_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.52)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.24)

	var length := size.x
	var width := size.z
	if size.z > size.x:
		length = size.z
		width = size.x
		root.rotation.y = PI * 0.5

	# Heavy floor base plate + sloped steel shield wall + beveled top visor cap
	_box(root, Vector3(length, 0.12, width), Vector3(0.0, 0.06, 0.0), frame_mat)
	var shield := _box(root, Vector3(length * 0.98, size.y * 0.92, 0.18), Vector3(0.0, size.y * 0.50, 0.0), plate_mat)
	shield.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	_box(root, Vector3(length * 0.99, 0.075, 0.26), Vector3(0.0, size.y * 0.95, -0.07), frame_mat)
	_box(root, Vector3(length * 0.94, 0.11, 0.22), Vector3(0.0, size.y * 0.78, -0.04), hazard_mat)

	# Armored viewport slit frame with dark grille bars
	_box(root, Vector3(minf(length * 0.36, 1.15), 0.14, 0.23), Vector3(0.0, size.y * 0.65, -0.02), frame_mat)
	for gx: float in [-0.24, 0.0, 0.24]:
		_box(root, Vector3(0.035, 0.12, 0.24), Vector3(gx, size.y * 0.65, -0.02), rivet_mat)

	# Vertical buttress ribs + angled triangular gusset braces + protruding rivet bolts
	var rib_count := maxi(int(length / 1.1), 3)
	for i in rib_count:
		var rx := ((float(i) + 0.5) / float(rib_count) - 0.5) * (length * 0.86)
		_box(root, Vector3(0.11, size.y * 0.88, width * 0.82), Vector3(rx, size.y * 0.44, 0.0), frame_mat)
		for sz_g: float in [-1.0, 1.0]:
			var brace := _box(root, Vector3(0.07, size.y * 0.48, 0.11), Vector3(rx, size.y * 0.26, sz_g * width * 0.30), rivet_mat)
			brace.rotation_degrees = Vector3(sz_g * 32.0, 0.0, 0.0)
		for ry_b: float in [0.22, 0.50, 0.84]:
			_cyl(root, 0.014, 0.24, Vector3(rx, size.y * ry_b, 0.0), rivet_mat, 24, Vector3(90.0, 0.0, 0.0), false)

	# Grounding cable loop & base anchor lug on flank
	_box(root, Vector3(0.08, 0.08, 0.08), Vector3(length * 0.46, 0.13, width * 0.36), rivet_mat)
	_cyl(root, 0.014, 0.34, Vector3(length * 0.48, 0.16, width * 0.18), frame_mat, 24, Vector3(72.0, 0.0, 0.0), false)
	return root


static func furnace_silo(
	parent: Node3D,
	pos: Vector3,
	radius: float,
	height: float,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, Vector3(radius * 2.0, height, radius * 2.0))

	var root := Node3D.new()
	root.name = "FurnaceSilo"
	root.position = Vector3(pos.x, pos.y - height * 0.5, pos.z)
	parent.add_child(root)

	var hull_mat := _TexGen.gunmetal(Color(0.21, 0.22, 0.25), 0.78, 0.48)
	var collar_mat := _TexGen.corrugated_steel(Color(0.36, 0.20, 0.15))
	var rivet_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.52)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.52, 0.16)
	glow_mat.roughness = 0.72
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.42, 0.12)
	glow_mat.emission_energy_multiplier = 2.0

	_cyl(root, radius, height, Vector3(0.0, height * 0.5, 0.0), hull_mat, 24)
	# Stepped beveled dome cap & exhaust chimney collar at top
	_cyl(root, radius * 0.78, 0.26, Vector3(0.0, height + 0.10, 0.0), collar_mat, 24)
	_cyl(root, radius * 0.42, 0.45, Vector3(0.0, height + 0.35, 0.0), hull_mat, 24)
	_cyl(root, radius * 0.48, 0.08, Vector3(0.0, height + 0.56, 0.0), rivet_mat, 24)

	for frac in [0.12, 0.44, 0.76, 0.96]:
		_cyl(root, radius * 1.07, 0.12, Vector3(0.0, height * frac, 0.0), collar_mat, 24)

	# 6 vertical riveted seam ribs & base gusset plates
	for i in 6:
		var ang_s: float = float(i) * TAU / 6.0
		var sr := _box(
			root,
			Vector3(0.09, height * 0.92, 0.10),
			Vector3(cos(ang_s) * (radius + 0.01), height * 0.48, sin(ang_s) * (radius + 0.01)),
			collar_mat
		)
		sr.rotation.y = -ang_s
		var gus := _box(
			root,
			Vector3(0.16, 0.32, 0.16),
			Vector3(cos(ang_s) * (radius + 0.05), 0.16, sin(ang_s) * (radius + 0.05)),
			rivet_mat
		)
		gus.rotation.y = -ang_s

	# Armored blast-door inspection hatch frame with glowing ember core slits
	_box(root, Vector3(radius * 0.88, 0.36, radius * 2.08), Vector3(0.0, 1.15, 0.0), collar_mat)
	_box(root, Vector3(radius * 0.75, 0.22, radius * 2.12), Vector3(0.0, 1.15, 0.0), glow_mat, false)
	for bx_g: float in [-0.22, 0.0, 0.22]:
		_box(root, Vector3(0.045, 0.24, radius * 2.14), Vector3(bx_g * radius, 1.15, 0.0), hull_mat, false)

	# Vertical steel maintenance ladder rails & hanging armored power cable along hull flank
	var lad_x := radius + 0.06
	for sz_l: float in [-0.20, 0.20]:
		_cyl(root, 0.018, height * 0.84, Vector3(lad_x, height * 0.48, sz_l), rivet_mat, 24, Vector3.ZERO, false)
	var rung_n := maxi(int(height / 0.45), 4)
	for r_idx in rung_n:
		var ry: float = 0.45 + float(r_idx) * 0.45
		if ry < height * 0.88:
			_cyl(root, 0.014, 0.40, Vector3(lad_x, ry, 0.0), rivet_mat, 24, Vector3(90.0, 0.0, 0.0), false)
	_cyl(root, 0.024, height * 0.62, Vector3(-radius - 0.05, height * 0.44, 0.24), collar_mat, 24, Vector3(0.0, 0.0, 6.0), false)
	return root


static func gantry_crane_bridge(parent: Node3D, center: Vector3, span: float) -> Node3D:
	var root := Node3D.new()
	root.name = "GantryCraneBridge"
	root.position = center
	parent.add_child(root)

	var crane_mat := _TexGen.armor(Color(0.56, 0.40, 0.14), 0.78, 0.34)
	var dark_mat := _TexGen.gunmetal(DARK_STEEL, 0.76, 0.48)

	# Twin spanning overhead bridge girders + central hoist trolley + pulley drum + hanging hook block
	for sz in [-0.55, 0.55]:
		_box(root, Vector3(span, 0.46, 0.26), Vector3(0.0, 0.0, sz), crane_mat, false)
	_box(root, Vector3(2.2, 0.36, 1.55), Vector3(-2.5, 0.28, 0.0), dark_mat, false)
	_cyl(root, 0.22, 0.95, Vector3(-2.5, 0.05, 0.0), dark_mat, 24, Vector3(90.0, 0.0, 0.0), false)
	for sx in [-0.28, 0.28]:
		_cyl(root, 0.018, 1.5, Vector3(-2.5 + sx, -0.75, 0.0), dark_mat, 24, Vector3.ZERO, false)
	_box(root, Vector3(0.75, 0.26, 0.45), Vector3(-2.5, -1.55, 0.0), crane_mat, false)
	_box(root, Vector3(0.14, 0.24, 0.12), Vector3(-2.5, -1.80, 0.0), dark_mat, false)
	return root


static func molten_trench_strip(
	parent: Node3D,
	center: Vector3,
	length: float,
	width: float,
	along_z: bool = false
) -> Node3D:
	var root := Node3D.new()
	root.name = "MoltenTrenchStrip"
	root.position = center
	if along_z:
		root.rotation.y = PI * 0.5
	parent.add_child(root)

	var grate_mat := _TexGen.gunmetal(DARK_STEEL, 0.76, 0.50)
	var slag_mat := StandardMaterial3D.new()
	slag_mat.albedo_color = Color(1.0, 0.46, 0.14)
	slag_mat.roughness = 0.72
	slag_mat.emission_enabled = true
	slag_mat.emission = Color(1.0, 0.38, 0.10)
	slag_mat.emission_energy_multiplier = 1.65

	_box(root, Vector3(length, 0.016, width * 0.74), Vector3(0.0, 0.008, 0.0), slag_mat, false)
	for sz in [-0.5, 0.5]:
		_box(root, Vector3(length, 0.028, 0.09), Vector3(0.0, 0.014, sz * width), grate_mat, false)
	var bars := maxi(int(length / 0.65), 6)
	for i in bars:
		var bx := ((float(i) + 0.5) / float(bars) - 0.5) * (length - 0.3)
		_box(root, Vector3(0.07, 0.026, width), Vector3(bx, 0.016, 0.0), grate_mat, false)
	return root


static func _build_obelisk_spire_mesh(base_half: float, top_half: float, height: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var shaft_h := height * 0.80
	var b0 := Vector3(-base_half, 0.0, -base_half)
	var b1 := Vector3(base_half, 0.0, -base_half)
	var b2 := Vector3(base_half, 0.0, base_half)
	var b3 := Vector3(-base_half, 0.0, base_half)

	var t0 := Vector3(-top_half, shaft_h, -top_half)
	var t1 := Vector3(top_half, shaft_h, -top_half)
	var t2 := Vector3(top_half, shaft_h, top_half)
	var t3 := Vector3(-top_half, shaft_h, top_half)

	var apex := Vector3(0.0, height, 0.0)

	var side_pairs := [
		[b0, b1, t1, t0],
		[b1, b2, t2, t1],
		[b2, b3, t3, t2],
		[b3, b0, t0, t3],
	]
	for pair in side_pairs:
		var p0: Vector3 = pair[0]
		var p1: Vector3 = pair[1]
		var p2: Vector3 = pair[2]
		var p3: Vector3 = pair[3]
		var mid_out := Vector3((p0.x + p1.x) * 0.5, 0.15, (p0.z + p1.z) * 0.5).normalized()
		_add_quad(st, p0, p1, p2, p3, mid_out, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		var pyr_n := Vector3((p3.x + p2.x) * 0.5, 0.55, (p3.z + p2.z) * 0.5).normalized()
		_add_tri(st, p3, p2, apex, pyr_n, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1))

	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


static func _indicator_led(parent: Node3D, pos: Vector3, color: Color) -> void:
	var led := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.020
	sp.height = 0.040
	sp.radial_segments = 32
	sp.rings = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	sp.material = mat
	led.mesh = sp
	led.position = pos
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(led)


# ==============================================================================
# Meridian Skyline Rooftop Props
# ==============================================================================

static func rooftop_helipad(
	parent: Node3D,
	pos: Vector3,
	radius: float = 5.6
) -> Node3D:
	var root := Node3D.new()
	root.name = "RooftopHelipad"
	root.position = pos
	parent.add_child(root)

	var pad_mat := _TexGen.concrete_floor(Color(0.20, 0.22, 0.26))
	var curb_mat := _TexGen.gunmetal(Color(0.26, 0.29, 0.34), 0.80, 0.36)
	var paint_mat := _TexGen.armor(Color(0.76, 0.60, 0.18), 0.84, 0.14)
	var ring_mat := _TexGen.armor(Color(0.68, 0.54, 0.18), 0.86, 0.12)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.96, 0.76, 0.30)
	lamp_mat.roughness = 0.74
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.72, 0.26)
	lamp_mat.emission_energy_multiplier = 1.65

	# Subtle raised asphalt-concrete helipad apron (non-blocking flush deck)
	_cyl(root, radius, 0.045, Vector3(0.0, 0.022, 0.0), pad_mat, 36, Vector3.ZERO, false)
	_cyl(root, radius + 0.18, 0.030, Vector3(0.0, 0.015, 0.0), curb_mat, 36, Vector3.ZERO, false)

	# Painted perimeter ring segments & corner chevron dashes
	var segs := 16
	var ring_r := radius * 0.84
	for i in segs:
		var ang := float(i) * TAU / float(segs)
		var seg := _box(root, Vector3(1.18, 0.014, 0.22), Vector3(cos(ang) * ring_r, 0.048, sin(ang) * ring_r), ring_mat, false)
		seg.rotation.y = -ang + PI * 0.5

	# Bold painted "H" marking in center of the landing pad
	var h_span := radius * 0.44
	var h_len := radius * 0.68
	var bar_w := 0.42
	_box(root, Vector3(bar_w, 0.016, h_len), Vector3(-h_span * 0.5, 0.050, 0.0), paint_mat, false)
	_box(root, Vector3(bar_w, 0.016, h_len), Vector3(h_span * 0.5, 0.050, 0.0), paint_mat, false)
	_box(root, Vector3(h_span, 0.016, bar_w), Vector3(0.0, 0.050, 0.0), paint_mat, false)

	# 8 perimeter flush helipad marker beacons
	for i in 8:
		var ang := float(i) * TAU / 8.0 + PI * 0.125
		var lp := Vector3(cos(ang) * (radius + 0.02), 0.06, sin(ang) * (radius + 0.02))
		_cyl(root, 0.12, 0.07, lp, curb_mat, 24, Vector3.ZERO, false)
		_cyl(root, 0.075, 0.045, lp + Vector3(0.0, 0.045, 0.0), lamp_mat, 24, Vector3.ZERO, false)
	return root


static func rooftop_hvac_unit(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "RooftopHVAC"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var length := size.x
	var width := size.z
	if size.z > size.x:
		length = size.z
		width = size.x
		root.rotation.y = PI * 0.5
	var h := size.y

	var body_mat := _TexGen.gunmetal(Color(0.30, 0.34, 0.39), 0.78, 0.42)
	var frame_mat := _TexGen.gunmetal(Color(0.16, 0.19, 0.23), 0.78, 0.48)
	var louver_mat := _TexGen.gunmetal(Color(0.11, 0.13, 0.16), 0.82, 0.42)
	var copper_mat := _TexGen.gunmetal(Color(0.46, 0.31, 0.21), 0.74, 0.50)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW.darkened(0.08), 0.82, 0.18)

	# Steel vibration-isolation base skids
	for sz: float in [-1.0, 1.0]:
		_box(root, Vector3(length * 0.98, 0.12, 0.16), Vector3(0.0, 0.06, sz * (width * 0.40)), frame_mat)

	# Main galvanized chiller cabinet + beveled top drip lip
	_box(root, Vector3(length * 0.96, h * 0.78, width * 0.92), Vector3(0.0, 0.12 + h * 0.39, 0.0), body_mat)
	_box(root, Vector3(length, 0.08, width * 0.98), Vector3(0.0, 0.12 + h * 0.80, 0.0), frame_mat)
	_box(root, Vector3(length * 0.92, 0.07, width * 0.96), Vector3(0.0, 0.22, 0.0), hazard_mat)

	# Vertical corner armor posts
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(root, Vector3(0.10, h * 0.84, 0.10), Vector3(sx * (length * 0.46), 0.10 + h * 0.42, sz * (width * 0.44)), frame_mat)

	# Louvered intake vents along both long faces
	var louver_rows := 5
	for sz: float in [-1.0, 1.0]:
		_box(root, Vector3(length * 0.72, h * 0.44, 0.06), Vector3(0.0, 0.14 + h * 0.44, sz * (width * 0.46)), louver_mat)
		for ri in louver_rows:
			var ly := 0.14 + h * (0.26 + float(ri) * 0.09)
			_box(root, Vector3(length * 0.68, 0.025, 0.09), Vector3(0.0, ly, sz * (width * 0.465)), frame_mat, false)

	# Twin circular rooftop exhaust fan shrouds + hubs & protective cross-grilles
	var fan_r := minf(width * 0.34, length * 0.21)
	var fan_y := 0.12 + h * 0.84
	for sx: float in [-0.25, 0.25]:
		var fx := sx * length
		_cyl(root, fan_r, 0.16, Vector3(fx, fan_y, 0.0), frame_mat, 24)
		_cyl(root, fan_r * 0.84, 0.17, Vector3(fx, fan_y + 0.01, 0.0), louver_mat, 24, Vector3.ZERO, false)
		_cyl(root, fan_r * 0.22, 0.19, Vector3(fx, fan_y + 0.02, 0.0), body_mat, 24, Vector3.ZERO, false)
		_box(root, Vector3(fan_r * 1.75, 0.024, 0.035), Vector3(fx, fan_y + 0.085, 0.0), frame_mat, false)
		_box(root, Vector3(0.035, 0.024, fan_r * 1.75), Vector3(fx, fan_y + 0.085, 0.0), frame_mat, false)

	# Side copper refrigerant pipe loops
	for sy: float in [0.35, 0.56]:
		_cyl(root, 0.036, width * 0.64, Vector3(length * 0.50, h * sy, 0.0), copper_mat, 24, Vector3(90.0, 0.0, 0.0), false)
	return root


static func rooftop_skylight(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "RooftopSkylight"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var length := size.x
	var width := size.z
	if size.z > size.x:
		length = size.z
		width = size.x
		root.rotation.y = PI * 0.5
	var h := size.y

	var curb_mat := _TexGen.concrete_wall(Color(0.28, 0.30, 0.34))
	var steel_mat := _TexGen.gunmetal(Color(0.15, 0.17, 0.21), 0.76, 0.48)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.86, 0.68, 0.42)
	glass_mat.roughness = 0.74
	glass_mat.metallic = 0.14
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.95, 0.72, 0.38)
	glass_mat.emission_energy_multiplier = 0.85

	# Heavy concrete rooftop curb wall (low cover base)
	var curb_h := h * 0.54
	_box(root, Vector3(length, curb_h, width), Vector3(0.0, curb_h * 0.5, 0.0), curb_mat)
	_box(root, Vector3(length + 0.10, 0.08, width + 0.10), Vector3(0.0, curb_h + 0.04, 0.0), steel_mat)

	# Pitched dual-slope glass skylight canopy + dark steel mullions
	var roof_h := h * 0.42
	var slope_w := sqrt(pow(width * 0.48, 2.0) + pow(roof_h, 2.0))
	var slope_ang := rad_to_deg(atan2(roof_h, width * 0.48))
	for sz: float in [-1.0, 1.0]:
		var pane := _box(root, Vector3(length * 0.92, 0.055, slope_w), Vector3(0.0, curb_h + 0.06 + roof_h * 0.5, sz * width * 0.24), glass_mat, false)
		pane.rotation_degrees = Vector3(sz * slope_ang, 0.0, 0.0)
	# Ridge beam & transverse iron ribs
	_box(root, Vector3(length * 0.98, 0.10, 0.10), Vector3(0.0, curb_h + 0.06 + roof_h, 0.0), steel_mat)
	var rib_n := maxi(int(length / 0.78), 3)
	for i in rib_n:
		var rx := ((float(i) / float(maxi(rib_n - 1, 1))) - 0.5) * (length * 0.92)
		for sz: float in [-1.0, 1.0]:
			var rib := _box(root, Vector3(0.075, 0.09, slope_w + 0.04), Vector3(rx, curb_h + 0.06 + roof_h * 0.5, sz * width * 0.24), steel_mat)
			rib.rotation_degrees = Vector3(sz * slope_ang, 0.0, 0.0)
	# End gable plates
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.08, roof_h * 0.65, width * 0.72), Vector3(sx * length * 0.47, curb_h + 0.06 + roof_h * 0.34, 0.0), steel_mat)
	return root


static func rooftop_transformer(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "RooftopTransformer"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var length := size.x
	var width := size.z
	if size.z > size.x:
		length = size.z
		width = size.x
		root.rotation.y = PI * 0.5
	var h := size.y

	var body_mat := _TexGen.gunmetal(Color(0.20, 0.24, 0.28), 0.78, 0.48)
	var fin_mat := _TexGen.gunmetal(Color(0.14, 0.16, 0.20), 0.80, 0.46)
	var ceramic_mat := _TexGen.concrete_wall(Color(0.62, 0.58, 0.52))
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.82, 0.20)
	var copper_mat := _TexGen.gunmetal(Color(0.56, 0.38, 0.22), 0.74, 0.50)

	# Concrete plinth & dark steel housing
	_box(root, Vector3(length, 0.14, width), Vector3(0.0, 0.07, 0.0), fin_mat)
	_box(root, Vector3(length * 0.90, h * 0.76, width * 0.78), Vector3(0.0, 0.14 + h * 0.38, 0.0), body_mat)
	_box(root, Vector3(length * 0.94, 0.08, width * 0.84), Vector3(0.0, 0.14 + h * 0.78, 0.0), fin_mat)
	_box(root, Vector3(length * 0.92, 0.10, width * 0.82), Vector3(0.0, 0.26, 0.0), hazard_mat)

	# Vertical radiator cooling fins along both long faces
	var fins := maxi(int(length / 0.28), 6)
	for i in fins:
		var fx := ((float(i) + 0.5) / float(fins) - 0.5) * (length * 0.82)
		for sz: float in [-1.0, 1.0]:
			_box(root, Vector3(0.05, h * 0.62, 0.14), Vector3(fx, 0.16 + h * 0.38, sz * (width * 0.43)), fin_mat, false)

	# High-voltage ceramic insulator bushings & copper busbar on top
	var bush_n := clampi(int(length / 0.95), 3, 5)
	var top_y := 0.14 + h * 0.82
	for i in bush_n:
		var bx := ((float(i) + 0.5) / float(bush_n) - 0.5) * (length * 0.68)
		_cyl(root, 0.075, 0.28, Vector3(bx, top_y + 0.14, 0.0), ceramic_mat, 24)
		_cyl(root, 0.105, 0.04, Vector3(bx, top_y + 0.09, 0.0), ceramic_mat, 24, Vector3.ZERO, false)
		_cyl(root, 0.105, 0.04, Vector3(bx, top_y + 0.19, 0.0), ceramic_mat, 24, Vector3.ZERO, false)
		_cyl(root, 0.032, 0.08, Vector3(bx, top_y + 0.31, 0.0), copper_mat, 24, Vector3.ZERO, false)
	_cyl(root, 0.022, length * 0.68, Vector3(0.0, top_y + 0.33, 0.0), copper_mat, 24, Vector3(0.0, 0.0, 90.0), false)
	return root


static func rooftop_penthouse(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos, size)

	var root := Node3D.new()
	root.name = "RooftopPenthouse"
	root.position = Vector3(pos.x, pos.y - size.y * 0.5, pos.z)
	parent.add_child(root)

	var w := size.x
	var h := size.y
	var d := size.z

	var wall_mat := _TexGen.concrete_wall(Color(0.27, 0.29, 0.33))
	var trim_mat := _TexGen.gunmetal(Color(0.15, 0.17, 0.21), 0.78, 0.46)
	var door_mat := _TexGen.gunmetal(Color(0.22, 0.26, 0.30), 0.76, 0.48)
	var brass_mat := _TexGen.gunmetal(Color(0.58, 0.46, 0.22), 0.74, 0.52)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.84, 0.54)
	lamp_mat.roughness = 0.72
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.76, 0.40)
	lamp_mat.emission_energy_multiplier = 1.85

	# Concrete stairwell access penthouse + sloped overhang cornice
	_box(root, Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), wall_mat)
	_box(root, Vector3(w + 0.26, 0.16, d + 0.26), Vector3(0.0, h + 0.08, 0.0), trim_mat)
	_box(root, Vector3(w + 0.10, 0.24, d + 0.10), Vector3(0.0, 0.12, 0.0), trim_mat)

	# Heavy steel roof-access storm door on +Z face with warm bulkhead cage lamp
	var door_z := d * 0.5 + 0.04
	_box(root, Vector3(1.18, 2.18, 0.10), Vector3(0.0, 1.09, door_z), trim_mat)
	_box(root, Vector3(1.02, 2.04, 0.12), Vector3(0.0, 1.08, door_z + 0.02), door_mat)
	_box(root, Vector3(0.24, 0.06, 0.08), Vector3(0.32, 1.05, door_z + 0.09), brass_mat, false)
	_box(root, Vector3(1.42, 0.10, 0.42), Vector3(0.0, 2.26, door_z + 0.16), trim_mat)
	_box(root, Vector3(0.34, 0.16, 0.16), Vector3(0.0, 2.48, door_z + 0.08), lamp_mat, false)

	var bulkhead_light := OmniLight3D.new()
	bulkhead_light.position = Vector3(0.0, 2.42, door_z + 0.42)
	bulkhead_light.light_color = Color(1.0, 0.76, 0.42)
	bulkhead_light.light_energy = 1.55
	bulkhead_light.omni_range = 10.5
	bulkhead_light.shadow_enabled = false
	root.add_child(bulkhead_light)

	# Steel roof access ladder on +X side
	var lad_x := w * 0.5 + 0.08
	for rz: float in [-0.22, 0.22]:
		_cyl(root, 0.024, h + 0.55, Vector3(lad_x, (h + 0.55) * 0.5, rz), trim_mat, 24, Vector3.ZERO, false)
	var rungs := int(h / 0.34)
	for ri in rungs:
		_cyl(root, 0.018, 0.44, Vector3(lad_x, 0.32 + float(ri) * 0.34, 0.0), brass_mat, 24, Vector3(90.0, 0.0, 0.0), false)

	# Top exhaust gooseneck turbine cap
	_cyl(root, 0.36, 0.45, Vector3(-w * 0.22, h + 0.36, -d * 0.15), trim_mat, 24)
	_cyl(root, 0.48, 0.12, Vector3(-w * 0.22, h + 0.62, -d * 0.15), door_mat, 24)
	return root


static func rooftop_water_tower(
	parent: Node3D,
	pos: Vector3,
	with_collision: bool = true
) -> Node3D:
	if with_collision:
		add_collision_box(parent, pos + Vector3(0.0, 2.4, 0.0), Vector3(2.8, 4.8, 2.8))

	var root := Node3D.new()
	root.name = "RooftopWaterTower"
	root.position = pos
	parent.add_child(root)

	var steel_mat := _TexGen.gunmetal(Color(0.17, 0.19, 0.23), 0.78, 0.48)
	var wood_mat := _TexGen.weathered_wood(Color(0.36, 0.28, 0.20))
	var cap_mat := _TexGen.gunmetal(Color(0.22, 0.25, 0.29), 0.80, 0.42)
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.18, 0.14)
	beacon_mat.roughness = 0.72
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.16, 0.12)
	beacon_mat.emission_energy_multiplier = 2.4

	# 4 angled steel trestle legs + cross-bracing
	var leg_h := 3.6
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var leg := _box(root, Vector3(0.20, leg_h, 0.20), Vector3(sx * 1.05, leg_h * 0.5, sz * 1.05), steel_mat)
			leg.rotation_degrees = Vector3(sz * 4.5, 0.0, -sx * 4.5)
	for by: float in [1.3, 2.55, 3.55]:
		_box(root, Vector3(2.25, 0.14, 0.14), Vector3(0.0, by, -1.0), steel_mat, false)
		_box(root, Vector3(2.25, 0.14, 0.14), Vector3(0.0, by, 1.0), steel_mat, false)
		_box(root, Vector3(0.14, 0.14, 2.25), Vector3(-1.0, by, 0.0), steel_mat, false)
		_box(root, Vector3(0.14, 0.14, 2.25), Vector3(1.0, by, 0.0), steel_mat, false)

	# Central riser pipe
	_cyl(root, 0.22, leg_h + 0.2, Vector3(0.0, leg_h * 0.5, 0.0), steel_mat, 24)

	# Timber-stave cylindrical water tank + iron tension hoops
	var tank_r := 1.48
	var tank_h := 3.1
	var tank_y := leg_h + tank_h * 0.5 + 0.12
	_cyl(root, tank_r, tank_h, Vector3(0.0, tank_y, 0.0), wood_mat, 32)
	for hy: float in [-1.15, -0.45, 0.35, 1.10]:
		_cyl(root, tank_r + 0.045, 0.09, Vector3(0.0, tank_y + hy, 0.0), steel_mat, 32, Vector3.ZERO, false)

	# Conical pitched roof cap + finial & glowing red aviation warning beacon
	var cone := CylinderMesh.new()
	cone.top_radius = 0.06
	cone.bottom_radius = tank_r + 0.26
	cone.height = 1.45
	cone.radial_segments = 32
	cone.material = cap_mat
	var cone_mi := MeshInstance3D.new()
	cone_mi.mesh = cone
	cone_mi.position = Vector3(0.0, tank_y + tank_h * 0.5 + 0.72, 0.0)
	root.add_child(cone_mi)

	var sp := SphereMesh.new()
	sp.radius = 0.16
	sp.height = 0.32
	sp.radial_segments = 32
	sp.rings = 16
	sp.material = beacon_mat
	var b_mi := MeshInstance3D.new()
	b_mi.mesh = sp
	b_mi.position = Vector3(0.0, tank_y + tank_h * 0.5 + 1.56, 0.0)
	b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(b_mi)
	return root


static func rooftop_radio_mast(
	parent: Node3D,
	pos: Vector3,
	height: float = 11.5
) -> Node3D:
	var root := Node3D.new()
	root.name = "RooftopRadioMast"
	root.position = pos
	parent.add_child(root)

	var steel_mat := _TexGen.gunmetal(Color(0.20, 0.23, 0.28), 0.76, 0.50)
	var dish_mat := _TexGen.concrete_wall(Color(0.62, 0.65, 0.70))
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.18, 0.14)
	beacon_mat.roughness = 0.72
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.14, 0.10)
	beacon_mat.emission_energy_multiplier = 2.6

	# Concrete anchor pedestal
	_box(root, Vector3(1.5, 0.55, 1.5), Vector3(0.0, 0.275, 0.0), steel_mat)

	# 4 tapered lattice legs + horizontal tie collars
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var leg := _cyl(root, 0.055, height, Vector3(sx * 0.34, height * 0.5 + 0.3, sz * 0.34), steel_mat, 24, Vector3(-sz * 2.4, 0.0, sx * 2.4))
			leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tiers := 6
	for ti in tiers:
		var ty := 1.4 + float(ti) * ((height - 2.0) / float(tiers))
		var tw := lerpf(0.95, 0.36, float(ti) / float(tiers))
		_box(root, Vector3(tw, 0.07, tw), Vector3(0.0, ty, 0.0), steel_mat, false)

	# Microwave drum transceivers near upper section
	_cyl(root, 0.44, 0.22, Vector3(0.46, height * 0.68, 0.0), dish_mat, 24, Vector3(0.0, 0.0, 90.0), false)
	_cyl(root, 0.36, 0.20, Vector3(-0.40, height * 0.80, 0.20), dish_mat, 24, Vector3(90.0, 0.0, 0.0), false)

	# Tip needle & glowing red aviation strobe beacon
	_cyl(root, 0.032, 2.4, Vector3(0.0, height + 1.4, 0.0), steel_mat, 24, Vector3.ZERO, false)
	var sp := SphereMesh.new()
	sp.radius = 0.16
	sp.height = 0.32
	sp.radial_segments = 32
	sp.rings = 16
	sp.material = beacon_mat
	var tip := MeshInstance3D.new()
	tip.mesh = sp
	tip.position = Vector3(0.0, height + 2.65, 0.0)
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tip)
	return root


static func _get_cone_shader() -> Shader:
	if _cone_shader != null:
		return _cone_shader
	_cone_shader = Shader.new()
	_cone_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec4 cone_color : source_color = vec4(1.0, 0.82, 0.56, 1.0);
uniform float half_height = 2.1;
uniform float intensity = 0.105;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	float t = clamp((v_local_y + half_height) / max(half_height * 2.0, 0.001), 0.0, 1.0);
	float vertical_fade = pow(t, 1.45) * smoothstep(1.0, 0.90, t);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel_fade = pow(clamp(ndv, 0.0, 1.0), 1.85);
	float alpha = vertical_fade * fresnel_fade * intensity;
	ALBEDO = cone_color.rgb;
	ALPHA = alpha;
}
"""
	return _cone_shader


static func _box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _cyl(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segs: int = 24,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = maxi(segs, 24)
	mesh.rings = 1
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	segs: int = 32,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = maxi(segs, 32)
	mesh.rings = 16
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ==============================================================================
# Multi-Chamber Architecture, Controllable Gates & Varied Tactical Obstacles
# ==============================================================================
# All builders below use floor-base `pos` (`pos.y = floor_y`, typically 0.0).
# Low cover colliders target 1.05m-1.30m (detected as cover_low by player.gd);
# full-height cover colliders target 2.15m-3.0m (detected as standing cover).


static func _theme_palette(theme: String) -> Dictionary:
	match theme:
		"citadel":
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(1.0, 0.72, 0.34)
			glow.roughness = 0.74
			glow.emission_enabled = true
			glow.emission = Color(1.0, 0.60, 0.22)
			glow.emission_energy_multiplier = 1.65
			return {
				"primary": _TexGen.concrete_wall(Color(0.60, 0.52, 0.42)),
				"secondary": _TexGen.concrete_floor(Color(0.68, 0.60, 0.49)),
				"trim": _TexGen.gunmetal(Color(0.16, 0.17, 0.20), 0.78, 0.46),
				"accent": _TexGen.gunmetal(Color(0.58, 0.46, 0.24), 0.74, 0.52),
				"frame": _TexGen.gothic_stone(Color(0.48, 0.41, 0.34)),
				"dark": _TexGen.gunmetal(Color(0.14, 0.15, 0.18), 0.80, 0.42),
				"glow": glow,
				"locked_color": Color(1.0, 0.30, 0.14),
				"open_color": Color(0.24, 0.90, 0.58),
			}
		"foundry":
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(1.0, 0.48, 0.14)
			glow.roughness = 0.72
			glow.emission_enabled = true
			glow.emission = Color(1.0, 0.38, 0.10)
			glow.emission_energy_multiplier = 1.95
			return {
				"primary": _TexGen.gunmetal(Color(0.21, 0.23, 0.27), 0.76, 0.48),
				"secondary": _TexGen.corrugated_steel(Color(0.38, 0.21, 0.16)),
				"trim": _TexGen.gunmetal(Color(0.14, 0.15, 0.18), 0.78, 0.46),
				"accent": _TexGen.armor(Color(0.62, 0.44, 0.14), 0.78, 0.26),
				"frame": _TexGen.gunmetal(Color(0.54, 0.38, 0.22), 0.74, 0.50),
				"dark": _TexGen.gunmetal(Color(0.11, 0.12, 0.15), 0.80, 0.44),
				"glow": glow,
				"locked_color": Color(1.0, 0.28, 0.10),
				"open_color": Color(0.20, 0.92, 0.72),
			}
		"rooftop":
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.86, 0.68, 0.42)
			glow.roughness = 0.74
			glow.metallic = 0.14
			glow.emission_enabled = true
			glow.emission = Color(0.95, 0.72, 0.38)
			glow.emission_energy_multiplier = 1.15
			return {
				"primary": _TexGen.concrete_wall(Color(0.26, 0.29, 0.34)),
				"secondary": _TexGen.gunmetal(Color(0.22, 0.26, 0.32), 0.76, 0.48),
				"trim": _TexGen.gunmetal(Color(0.14, 0.16, 0.20), 0.78, 0.48),
				"accent": _TexGen.armor(Color(0.70, 0.54, 0.18), 0.80, 0.20),
				"frame": _TexGen.concrete_floor(Color(0.35, 0.38, 0.44)),
				"dark": _TexGen.gunmetal(Color(0.10, 0.12, 0.16), 0.82, 0.42),
				"glow": glow,
				"locked_color": Color(1.0, 0.22, 0.16),
				"open_color": Color(0.22, 0.88, 1.0),
			}
		_:
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.58, 0.82, 1.0)
			glow.roughness = 0.72
			glow.emission_enabled = true
			glow.emission = Color(0.45, 0.74, 0.98)
			glow.emission_energy_multiplier = 1.35
			return {
				"primary": _TexGen.corrugated_steel(CONTAINER_TEAL),
				"secondary": _TexGen.concrete_wall(CONCRETE_BARRIER),
				"trim": _TexGen.gunmetal(DARK_STEEL, 0.76, 0.48),
				"accent": _TexGen.armor(HAZARD_YELLOW, 0.80, 0.22),
				"frame": _TexGen.gunmetal(GALV_STEEL, 0.74, 0.50),
				"dark": _TexGen.armor(HAZARD_DARK, 0.84, 0.18),
				"glow": glow,
				"locked_color": Color(1.0, 0.24, 0.14),
				"open_color": Color(0.18, 0.92, 0.62),
			}


## Controllable sliding chamber blast gate / security doorway.
## `pos` is floor-center of the opening (`pos.y = floor_y`).
## `along_z = false`: opening spans world X (player walks through along Z).
## `along_z = true`: opening spans world Z (player walks through along X).
static func chamber_gate(
	parent: Node3D,
	pos: Vector3,
	width: float = 5.4,
	height: float = 3.6,
	along_z: bool = false,
	theme: String = "dockyard",
	starts_locked: bool = true
) -> Dictionary:
	var root := Node3D.new()
	root.name = "ChamberGate"
	root.position = pos
	if along_z:
		root.rotation.y = PI * 0.5
	parent.add_child(root)

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var secondary_mat: Material = pal["secondary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]
	var dark_mat: Material = pal["dark"]
	var locked_col: Color = pal["locked_color"]
	var open_col: Color = pal["open_color"]

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = locked_col
	beacon_mat.roughness = 0.72
	beacon_mat.emission_enabled = true
	beacon_mat.emission = locked_col
	beacon_mat.emission_energy_multiplier = 2.25

	# Flush floor threshold sill plate (walkable, highlights chamber transition)
	_box(root, Vector3(width + 0.60, 0.022, 0.86), Vector3(0.0, 0.011, 0.0), trim_mat, false)
	for sz_t: float in [-0.36, 0.36]:
		_box(root, Vector3(width - 0.10, 0.026, 0.09), Vector3(0.0, 0.013, sz_t), accent_mat, false)

	# Heavy flanking doorway jamb housings positioned OUTSIDE the clear `width` opening
	var jamb_w := 0.54
	var jamb_d := 0.92
	var jamb_h := height + 0.42
	for sx: float in [-1.0, 1.0]:
		var jx: float = sx * (width * 0.5 + jamb_w * 0.5)
		_box(root, Vector3(jamb_w, jamb_h, jamb_d), Vector3(jx, jamb_h * 0.5, 0.0), trim_mat)
		_box(root, Vector3(jamb_w + 0.10, 0.24, jamb_d + 0.10), Vector3(jx, 0.12, 0.0), frame_mat)
		_box(root, Vector3(jamb_w + 0.08, 0.18, jamb_d + 0.08), Vector3(jx, height - 0.12, 0.0), accent_mat)
		# Dual-sided status lock domes mounted on each jamb at eye/chest height
		for sz_l: float in [-1.0, 1.0]:
			_box(root, Vector3(0.24, 0.44, 0.08), Vector3(jx, 2.25, sz_l * (jamb_d * 0.5 + 0.03)), dark_mat, false)
			_sphere(root, 0.078, Vector3(jx, 2.25, sz_l * (jamb_d * 0.5 + 0.09)), beacon_mat, 32, false)

	# Overhead lintel header & sliding track beam (compact profile on rooftop so skyline stays open)
	var header_h := 0.38 if theme == "rooftop" else 0.52
	var header_y := height + header_h * 0.5
	_box(root, Vector3(width + jamb_w * 2.0 + 0.14, header_h, jamb_d + 0.08), Vector3(0.0, header_y, 0.0), trim_mat)
	_box(root, Vector3(width + 0.24, 0.12, 0.36), Vector3(0.0, height - 0.04, 0.0), dark_mat, false)

	# Theme-specific architectural lintel crowning details
	if theme == "citadel":
		_box(root, Vector3(width + jamb_w * 2.3, 0.18, jamb_d + 0.26), Vector3(0.0, height + header_h + 0.09, 0.0), secondary_mat)
		_box(root, Vector3(0.76, 0.62, jamb_d + 0.18), Vector3(0.0, header_y + 0.06, 0.0), secondary_mat)
		for sx_c: float in [-1.0, 1.0]:
			_cyl(root, 0.16, 0.32, Vector3(sx_c * (width * 0.5 + jamb_w * 0.5), height + header_h + 0.30, 0.0), accent_mat, 24)
	elif theme == "foundry":
		for sx_p: float in [-0.30, 0.30]:
			_cyl(root, 0.09, 0.72, Vector3(sx_p * width, header_y + 0.34, 0.0), frame_mat, 24, Vector3(0.0, 0.0, 90.0))
		_box(root, Vector3(width * 0.84, 0.12, jamb_d + 0.14), Vector3(0.0, header_y - 0.14, 0.0), accent_mat, false)
	elif theme == "rooftop":
		for sx_r: float in [-1.0, 1.0]:
			_cyl(root, 0.06, 0.65, Vector3(sx_r * (width * 0.5 + jamb_w * 0.5), height + header_h + 0.32, 0.0), trim_mat, 24, Vector3.ZERO, false)
			_sphere(root, 0.09, Vector3(sx_r * (width * 0.5 + jamb_w * 0.5), height + header_h + 0.68, 0.0), beacon_mat, 32, false)
	else:
		# Dockyard overhead hydraulic track gussets
		for sx_d: float in [-0.32, 0.0, 0.32]:
			_box(root, Vector3(0.24, header_h + 0.16, jamb_d + 0.16), Vector3(sx_d * width, header_y + 0.04, 0.0), frame_mat)

	# Dual-sided overhead status light strip + dynamic OmniLight3D beacon
	for sz_b: float in [-1.0, 1.0]:
		_box(root, Vector3(minf(width * 0.44, 2.2), 0.13, 0.07), Vector3(0.0, header_y, sz_b * (jamb_d * 0.5 + 0.06)), beacon_mat, false)

	var beacon_light := OmniLight3D.new()
	beacon_light.position = Vector3(0.0, height + 0.18, 0.0)
	beacon_light.light_color = locked_col
	beacon_light.light_energy = 1.25
	beacon_light.omni_range = 8.5
	beacon_light.omni_attenuation = 1.05
	beacon_light.shadow_enabled = false
	root.add_child(beacon_light)

	# Twin armored sliding gate leaves (retract cleanly outward into/along flanking bulkhead walls)
	var leaf_w := width * 0.5 + 0.03
	var leaf_h := height - 0.08
	var left_closed_x := -width * 0.25
	var right_closed_x := width * 0.25
	var slide_dist := width * 0.49

	var left_leaf := Node3D.new()
	left_leaf.name = "LeftLeaf"
	left_leaf.position = Vector3(left_closed_x, 0.0, 0.0)
	root.add_child(left_leaf)

	var right_leaf := Node3D.new()
	right_leaf.name = "RightLeaf"
	right_leaf.position = Vector3(right_closed_x, 0.0, 0.0)
	root.add_child(right_leaf)

	for pair in [[left_leaf, -1.0], [right_leaf, 1.0]]:
		var leaf: Node3D = pair[0]
		var side: float = float(pair[1])
		# Core slab & perimeter armor frame
		_box(leaf, Vector3(leaf_w - 0.06, leaf_h, 0.22), Vector3(0.0, leaf_h * 0.5 + 0.02, 0.0), primary_mat)
		_box(leaf, Vector3(leaf_w, 0.14, 0.28), Vector3(0.0, 0.09, 0.0), trim_mat)
		_box(leaf, Vector3(leaf_w, 0.14, 0.28), Vector3(0.0, leaf_h - 0.04, 0.0), trim_mat)
		# Interlocking seam edge & outer edge flange
		_box(leaf, Vector3(0.10, leaf_h, 0.30), Vector3(-side * (leaf_w * 0.5 - 0.05), leaf_h * 0.5 + 0.02, 0.0), accent_mat)
		_box(leaf, Vector3(0.10, leaf_h, 0.28), Vector3(side * (leaf_w * 0.5 - 0.05), leaf_h * 0.5 + 0.02, 0.0), trim_mat)
		# Horizontal armor stiffener ribs & theme relief details
		for ry: float in [0.28, 0.52, 0.78]:
			_box(leaf, Vector3(leaf_w * 0.88, 0.11, 0.28), Vector3(0.0, leaf_h * ry, 0.0), trim_mat)
		# Center caution / emblem plaque + armored security bars
		_box(leaf, Vector3(leaf_w * 0.56, 0.20, 0.27), Vector3(0.0, leaf_h * 0.40, 0.0), secondary_mat)
		if theme == "citadel":
			for ix in [-0.26, 0.0, 0.26]:
				_box(leaf, Vector3(0.055, leaf_h * 0.30, 0.29), Vector3(ix * leaf_w, leaf_h * 0.66, 0.0), accent_mat)
		elif theme == "rooftop":
			_box(leaf, Vector3(leaf_w * 0.64, leaf_h * 0.24, 0.25), Vector3(0.0, leaf_h * 0.66, 0.0), dark_mat)
			for ix in [-0.20, 0.0, 0.20]:
				_box(leaf, Vector3(0.045, leaf_h * 0.26, 0.28), Vector3(ix * leaf_w, leaf_h * 0.66, 0.0), frame_mat)
		else:
			_box(leaf, Vector3(leaf_w * 0.70, 0.14, 0.29), Vector3(0.0, leaf_h * 0.64, 0.0), accent_mat)
			for sz_b: float in [-0.15, 0.15]:
				_box(leaf, Vector3(0.22, 0.22, 0.04), Vector3(-side * (leaf_w * 0.26), leaf_h * 0.52, sz_b), frame_mat, false)

	# Blocking gate collider (disabled cleanly when gate opens)
	var gate_body := StaticBody3D.new()
	gate_body.name = "GateCollider"
	gate_body.collision_layer = 1
	gate_body.collision_mask = 0
	gate_body.position = Vector3(0.0, height * 0.5, 0.0)
	var gate_shape := CollisionShape3D.new()
	var gate_box := BoxShape3D.new()
	gate_box.size = Vector3(width, height, 0.52)
	gate_shape.shape = gate_box
	gate_body.add_child(gate_shape)
	root.add_child(gate_body)

	var gate_data: Dictionary = {
		"root": root,
		"left_leaf": left_leaf,
		"right_leaf": right_leaf,
		"left_closed_x": left_closed_x,
		"right_closed_x": right_closed_x,
		"slide_dist": slide_dist,
		"collider": gate_body,
		"collision_shape": gate_shape,
		"beacon_mat": beacon_mat,
		"beacon_light": beacon_light,
		"locked_color": locked_col,
		"open_color": open_col,
		"is_open": false,
		"open_t": 0.0,
		"width": width,
		"height": height,
		"along_z": along_z,
		"theme": theme,
	}
	if not starts_locked:
		set_chamber_gate_state(gate_data, 1.0, true)
	return gate_data


## Smoothly updates a gate returned by `chamber_gate(...)`.
## `open_t` in [0.0..1.0]; disables physics collision once open_t >= 0.45.
static func set_chamber_gate_state(gate: Dictionary, open_t: float, unlocked: bool = true) -> void:
	if gate.is_empty():
		return
	var t := clampf(open_t, 0.0, 1.0)
	var eased := t * t * (3.0 - 2.0 * t)
	var slide_dist := float(gate.get("slide_dist", 2.6))
	var left_leaf: Variant = gate.get("left_leaf", null)
	if left_leaf is Node3D and is_instance_valid(left_leaf):
		(left_leaf as Node3D).position.x = lerpf(
			float(gate.get("left_closed_x", -1.35)),
			float(gate.get("left_closed_x", -1.35)) - slide_dist,
			eased
		)
	var right_leaf: Variant = gate.get("right_leaf", null)
	if right_leaf is Node3D and is_instance_valid(right_leaf):
		(right_leaf as Node3D).position.x = lerpf(
			float(gate.get("right_closed_x", 1.35)),
			float(gate.get("right_closed_x", 1.35)) + slide_dist,
			eased
		)

	var locked_col: Color = gate.get("locked_color", Color(1.0, 0.24, 0.14))
	var open_col: Color = gate.get("open_color", Color(0.18, 0.92, 0.62))
	var col_t := 1.0 if (unlocked or t > 0.08) else 0.0
	var active_col := locked_col.lerp(open_col, col_t)
	var beacon_mat: Variant = gate.get("beacon_mat", null)
	if beacon_mat is StandardMaterial3D:
		var bm := beacon_mat as StandardMaterial3D
		bm.albedo_color = active_col
		bm.emission = active_col
		bm.emission_energy_multiplier = lerpf(2.25, 2.55, col_t)
	var beacon_light: Variant = gate.get("beacon_light", null)
	if beacon_light is OmniLight3D and is_instance_valid(beacon_light):
		var bl := beacon_light as OmniLight3D
		bl.light_color = active_col
		bl.light_energy = lerpf(1.20, 1.55, col_t)

	var passable := t >= 0.45
	var gate_shape: Variant = gate.get("collision_shape", null)
	if gate_shape is CollisionShape3D and is_instance_valid(gate_shape):
		(gate_shape as CollisionShape3D).disabled = passable
	var gate_body: Variant = gate.get("collider", null)
	if gate_body is StaticBody3D and is_instance_valid(gate_body):
		(gate_body as StaticBody3D).collision_layer = 0 if passable else 1

	gate["open_t"] = t
	gate["is_open"] = passable


## L-shaped tactical barricade with 2 separate StaticBody3D arms (clean inner pocket & outer corner wrap).
## Footprint centered around `pos` (floor-base), strictly within `arm_x x height x arm_z`.
static func l_barricade(
	parent: Node3D,
	pos: Vector3,
	arm_x: float = 3.2,
	arm_z: float = 2.6,
	height: float = 1.18,
	rot_y: float = 0.0,
	theme: String = "dockyard",
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "LBarricade"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var secondary_mat: Material = pal["secondary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]

	var t := clampf(minf(arm_x, arm_z) * 0.28, 0.68, 0.90)
	var ax := maxf(arm_x, t + 0.8)
	var az := maxf(arm_z, t + 0.8)
	var arm_z_len := az - t

	var arm_x_pos := Vector3(0.0, height * 0.5, -az * 0.5 + t * 0.5)
	var arm_z_pos := Vector3(-ax * 0.5 + t * 0.5, height * 0.5, t * 0.5)
	var corner_pos := Vector3(-ax * 0.5 + t * 0.5, 0.0, -az * 0.5 + t * 0.5)

	if with_collision:
		_add_local_collision_box(root, arm_x_pos, Vector3(ax, height, t))
		_add_local_collision_box(root, arm_z_pos, Vector3(t, height, arm_z_len))

	# Arm X structure (base plinth + armored/stone wall core + sloped coping cap + accent stripe)
	_box(root, Vector3(ax, 0.16, t + 0.08), Vector3(arm_x_pos.x, 0.08, arm_x_pos.z), trim_mat)
	_box(root, Vector3(ax - 0.06, height - 0.24, t * 0.88), Vector3(arm_x_pos.x, 0.14 + (height - 0.24) * 0.5, arm_x_pos.z), primary_mat)
	_box(root, Vector3(ax + 0.04, 0.11, t + 0.06), Vector3(arm_x_pos.x, height - 0.055, arm_x_pos.z), secondary_mat)
	_box(root, Vector3(ax * 0.86, 0.10, t * 0.94), Vector3(arm_x_pos.x, height * 0.72, arm_x_pos.z), accent_mat)

	# Arm Z structure
	_box(root, Vector3(t + 0.08, 0.16, arm_z_len + 0.06), Vector3(arm_z_pos.x, 0.08, arm_z_pos.z), trim_mat)
	_box(root, Vector3(t * 0.88, height - 0.24, arm_z_len), Vector3(arm_z_pos.x, 0.14 + (height - 0.24) * 0.5, arm_z_pos.z), primary_mat)
	_box(root, Vector3(t + 0.06, 0.11, arm_z_len + 0.06), Vector3(arm_z_pos.x, height - 0.055, arm_z_pos.z), secondary_mat)
	_box(root, Vector3(t * 0.94, 0.10, arm_z_len * 0.82), Vector3(arm_z_pos.x, height * 0.72, arm_z_pos.z), accent_mat)

	# Reinforced corner bollard pier + end buttress caps
	_box(root, Vector3(t + 0.14, height + 0.10, t + 0.14), Vector3(corner_pos.x, (height + 0.10) * 0.5, corner_pos.z), frame_mat)
	_box(root, Vector3(t + 0.20, 0.09, t + 0.20), Vector3(corner_pos.x, height + 0.10, corner_pos.z), trim_mat)
	# End caps & stiffening ribs along both arms
	_box(root, Vector3(0.22, height + 0.04, t + 0.10), Vector3(ax * 0.5 - 0.11, height * 0.5 + 0.02, arm_x_pos.z), frame_mat)
	_box(root, Vector3(t + 0.10, height + 0.04, 0.22), Vector3(arm_z_pos.x, height * 0.5 + 0.02, az * 0.5 - 0.11), frame_mat)
	for rx_f: float in [0.0, 0.28]:
		_box(root, Vector3(0.12, height * 0.84, t + 0.04), Vector3(rx_f * ax, height * 0.44, arm_x_pos.z), trim_mat)
	_box(root, Vector3(t + 0.04, height * 0.84, 0.12), Vector3(arm_z_pos.x, height * 0.44, arm_z_pos.z), trim_mat)
	return root


## Angled/diagonal tactical cover shield (true rotated StaticBody3D normal for angled cover snapping).
static func angled_cover_shield(
	parent: Node3D,
	pos: Vector3,
	length: float = 3.4,
	height: float = 1.22,
	depth: float = 0.85,
	rot_y: float = 0.35,
	theme: String = "dockyard",
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "AngledCoverShield"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var secondary_mat: Material = pal["secondary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]

	# Heavy floor stabilizer footplate
	_box(root, Vector3(length, 0.14, depth), Vector3(0.0, 0.07, 0.0), trim_mat)
	# Faceted armored / masonry main body with slight tactical rake
	var core := _box(root, Vector3(length * 0.94, height * 0.86, depth * 0.52), Vector3(0.0, height * 0.50, 0.0), primary_mat)
	core.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
	_box(root, Vector3(length * 0.98, 0.10, depth * 0.64), Vector3(0.0, height - 0.05, -0.04), secondary_mat)
	_box(root, Vector3(length * 0.88, 0.11, depth * 0.60), Vector3(0.0, height * 0.76, -0.02), accent_mat)

	# Heavy triangular gusset buttresses + end wing stanchions
	var rib_n := maxi(int(length / 1.15), 3)
	for i in rib_n:
		var rx: float = ((float(i) + 0.5) / float(rib_n) - 0.5) * (length * 0.84)
		_box(root, Vector3(0.12, height * 0.88, depth * 0.86), Vector3(rx, height * 0.45, 0.0), frame_mat)
		for sz: float in [-1.0, 1.0]:
			var brace := _box(root, Vector3(0.08, height * 0.46, 0.12), Vector3(rx, height * 0.26, sz * depth * 0.30), trim_mat)
			brace.rotation_degrees = Vector3(sz * 28.0, 0.0, 0.0)
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.20, height * 0.94, depth * 0.92), Vector3(sx * (length * 0.5 - 0.10), height * 0.47, 0.0), trim_mat)
	return root


## Split waist-high cover cluster: two flanking cover modules separated by a walkable/shootable center gap.
static func split_cover_cluster(
	parent: Node3D,
	pos: Vector3,
	span: float = 4.6,
	gap: float = 1.15,
	height: float = 1.15,
	rot_y: float = 0.0,
	theme: String = "dockyard",
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "SplitCoverCluster"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var secondary_mat: Material = pal["secondary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]
	var glow_mat: Material = pal["glow"]

	var actual_gap := clampf(gap, 0.95, maxf(span - 1.7, 0.95))
	var wing_w := maxf((span - actual_gap) * 0.5, 0.85)
	var depth := 0.86

	# Subtle floor threshold strip bridging the center peek/flank gap (flush, non-blocking)
	_box(root, Vector3(actual_gap + 0.16, 0.018, depth * 0.72), Vector3(0.0, 0.009, 0.0), trim_mat, false)

	for side_idx in 2:
		var side := -1.0 if side_idx == 0 else 1.0
		var wx := side * (actual_gap * 0.5 + wing_w * 0.5)
		var wh := height + (0.04 if side_idx == 0 else -0.02)
		if with_collision:
			_add_local_collision_box(root, Vector3(wx, wh * 0.5, 0.0), Vector3(wing_w, wh, depth))

		# Stepped base + core block + heavy top cap
		_box(root, Vector3(wing_w + 0.04, 0.16, depth + 0.06), Vector3(wx, 0.08, 0.0), trim_mat)
		_box(root, Vector3(wing_w - 0.04, wh - 0.24, depth * 0.88), Vector3(wx, 0.14 + (wh - 0.24) * 0.5, 0.0), primary_mat)
		_box(root, Vector3(wing_w + 0.04, 0.11, depth + 0.04), Vector3(wx, wh - 0.055, 0.0), secondary_mat)
		# Inner gap framing bollard + theme signature accent
		var inner_x := side * (actual_gap * 0.5 + 0.12)
		_box(root, Vector3(0.22, wh + 0.08, depth + 0.08), Vector3(inner_x, (wh + 0.08) * 0.5, 0.0), frame_mat)
		if theme == "dockyard":
			# Stacked sandbag / modular concrete blocks resting atop the cap
			for sb in 3:
				var sbx := wx + (float(sb) - 1.0) * (wing_w * 0.26)
				_cyl(root, 0.14, wing_w * 0.30, Vector3(sbx, wh + 0.05, 0.0), secondary_mat, 24, Vector3(0.0, 0.0, 90.0), false)
			_box(root, Vector3(wing_w * 0.72, 0.10, depth * 0.94), Vector3(wx, wh * 0.66, 0.0), accent_mat)
		elif theme == "citadel":
			_cyl(root, 0.13, 0.22, Vector3(inner_x, wh + 0.18, 0.0), accent_mat, 24)
			_box(root, Vector3(wing_w * 0.68, 0.14, depth * 0.94), Vector3(wx, wh * 0.52, 0.0), secondary_mat)
		elif theme == "foundry":
			_box(root, Vector3(wing_w * 0.64, 0.10, depth * 0.94), Vector3(wx, wh * 0.68, 0.0), accent_mat)
			_box(root, Vector3(wing_w * 0.50, 0.08, depth * 0.96), Vector3(wx, 0.26, 0.0), glow_mat, false)
		else:
			_box(root, Vector3(wing_w * 0.80, 0.09, depth * 0.94), Vector3(wx, wh * 0.72, 0.0), accent_mat)
			_box(root, Vector3(wing_w * 0.66, 0.06, 0.06), Vector3(wx, wh + 0.14, 0.0), trim_mat, false)
	return root


## Mixed-height cover: central full-height pillar (standing peek) with 1 or 2 waist-high low cover wings.
static func pillar_with_wings(
	parent: Node3D,
	pos: Vector3,
	pillar_h: float = 2.8,
	wing_len: float = 1.85,
	wing_h: float = 1.15,
	rot_y: float = 0.0,
	theme: String = "dockyard",
	two_wings: bool = true,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "PillarWithWings"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var secondary_mat: Material = pal["secondary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]
	var glow_mat: Material = pal["glow"]

	var pw := 1.06
	var wing_d := 0.74
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, pillar_h * 0.5, 0.0), Vector3(pw, pillar_h, pw))

	# Central full-height column with theme architecture
	_box(root, Vector3(pw + 0.14, 0.22, pw + 0.14), Vector3(0.0, 0.11, 0.0), trim_mat)
	if theme == "citadel":
		_cyl(root, pw * 0.46, pillar_h - 0.38, Vector3(0.0, 0.20 + (pillar_h - 0.38) * 0.5, 0.0), primary_mat, 24)
		for i in 8:
			var ang: float = float(i) * PI * 0.25
			_box(root, Vector3(0.06, pillar_h - 0.44, 0.06), Vector3(cos(ang) * pw * 0.46, pillar_h * 0.5, sin(ang) * pw * 0.46), secondary_mat)
		_box(root, Vector3(pw + 0.18, 0.20, pw + 0.18), Vector3(0.0, pillar_h - 0.10, 0.0), secondary_mat)
	else:
		_box(root, Vector3(pw * 0.92, pillar_h - 0.34, pw * 0.92), Vector3(0.0, 0.18 + (pillar_h - 0.34) * 0.5, 0.0), primary_mat)
		_box(root, Vector3(pw + 0.10, 0.16, pw + 0.10), Vector3(0.0, pillar_h - 0.08, 0.0), trim_mat)
		_box(root, Vector3(pw + 0.02, 0.14, pw + 0.02), Vector3(0.0, 1.55, 0.0), accent_mat)
		for sx_c: float in [-1.0, 1.0]:
			for sz_c: float in [-1.0, 1.0]:
				_box(root, Vector3(0.14, pillar_h - 0.16, 0.14), Vector3(sx_c * pw * 0.44, pillar_h * 0.5, sz_c * pw * 0.44), frame_mat)
	# Subtle upper accent light strip on pillar
	_box(root, Vector3(pw * 0.55, 0.09, pw + 0.06), Vector3(0.0, pillar_h - 0.34, 0.0), glow_mat, false)

	# One or two waist-high tactical wings extending along ±X
	var wing_sides: Array[float] = [-1.0, 1.0]
	if not two_wings:
		wing_sides = [1.0]
	for side in wing_sides:
		var wx: float = side * (pw * 0.5 + wing_len * 0.5)
		if with_collision:
			_add_local_collision_box(root, Vector3(wx, wing_h * 0.5, 0.0), Vector3(wing_len, wing_h, wing_d))
		_box(root, Vector3(wing_len, 0.14, wing_d + 0.06), Vector3(wx, 0.07, 0.0), trim_mat)
		_box(root, Vector3(wing_len - 0.04, wing_h - 0.22, wing_d * 0.88), Vector3(wx, 0.13 + (wing_h - 0.22) * 0.5, 0.0), secondary_mat)
		_box(root, Vector3(wing_len + 0.04, 0.10, wing_d + 0.04), Vector3(wx, wing_h - 0.05, 0.0), frame_mat)
		_box(root, Vector3(wing_len * 0.82, 0.09, wing_d * 0.94), Vector3(wx, wing_h * 0.68, 0.0), accent_mat)
		_box(root, Vector3(0.18, wing_h + 0.04, wing_d + 0.08), Vector3(side * (pw * 0.5 + wing_len - 0.09), wing_h * 0.5 + 0.02, 0.0), trim_mat)
	return root


## Interior arched doorway bulkhead / partition wall with completely unobstructed central passage.
static func arched_bulkhead(
	parent: Node3D,
	pos: Vector3,
	total_width: float = 10.0,
	opening_width: float = 4.6,
	wall_height: float = 5.6,
	arch_height: float = 3.6,
	along_z: bool = false,
	theme: String = "dockyard",
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "ArchedBulkhead"
	root.position = pos
	if along_z:
		root.rotation.y = PI * 0.5
	parent.add_child(root)

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var secondary_mat: Material = pal["secondary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]

	var wall_t := 0.78
	var open_w := clampf(opening_width, 2.8, maxf(total_width - 1.4, 2.8))
	var wing_w := maxf((total_width - open_w) * 0.5, 0.7)
	var lintel_h := maxf(wall_height - arch_height, 0.55)

	# Flanking solid bulkhead wall wings
	for side: float in [-1.0, 1.0]:
		var wx: float = side * (open_w * 0.5 + wing_w * 0.5)
		if with_collision:
			_add_local_collision_box(root, Vector3(wx, wall_height * 0.5, 0.0), Vector3(wing_w, wall_height, wall_t))
		_box(root, Vector3(wing_w, wall_height, wall_t), Vector3(wx, wall_height * 0.5, 0.0), primary_mat)
		_box(root, Vector3(wing_w + 0.04, 0.38, wall_t + 0.08), Vector3(wx, 0.19, 0.0), trim_mat)
		_box(root, Vector3(wing_w + 0.04, 0.24, wall_t + 0.10), Vector3(wx, wall_height - 0.12, 0.0), frame_mat)
		# Jamb pilaster framing the opening edge
		var jamb_x: float = side * (open_w * 0.5 + 0.22)
		_box(root, Vector3(0.44, wall_height, wall_t + 0.18), Vector3(jamb_x, wall_height * 0.5, 0.0), secondary_mat)
		_box(root, Vector3(0.48, 0.16, wall_t + 0.22), Vector3(jamb_x, arch_height - 0.08, 0.0), accent_mat)
		# Angled arch haunch / chamfer spandrel high in the doorway corners (well above head clearance)
		var haunch := _box(root, Vector3(0.74, 0.24, wall_t + 0.10), Vector3(side * (open_w * 0.5 - 0.22), arch_height - 0.20, 0.0), trim_mat)
		haunch.rotation_degrees = Vector3(0.0, 0.0, side * 42.0)

	# Overhead header lintel spanning the opening (always above `arch_height`)
	var lintel_y := arch_height + lintel_h * 0.5
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, lintel_y, 0.0), Vector3(open_w, lintel_h, wall_t))
	_box(root, Vector3(open_w + 0.20, lintel_h, wall_t), Vector3(0.0, lintel_y, 0.0), primary_mat)
	_box(root, Vector3(open_w + 0.72, 0.26, wall_t + 0.22), Vector3(0.0, arch_height + 0.13, 0.0), frame_mat)
	_box(root, Vector3(open_w + 0.40, 0.14, wall_t + 0.24), Vector3(0.0, arch_height + 0.34, 0.0), accent_mat)
	return root


## Raised tactical platform / dais with smooth walkable ramps on `ramp_sides` (`"+z"`, `"-z"`, `"+x"`, `"-x"`)
## and optional waist-high parapet cover along non-ramp edges.
static func tactical_platform(
	parent: Node3D,
	pos: Vector3,
	size: Vector3 = Vector3(6.4, 0.75, 4.6),
	ramp_sides: Array = ["+z"],
	theme: String = "dockyard",
	with_railing: bool = true,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "TacticalPlatform"
	root.position = pos
	parent.add_child(root)

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var secondary_mat: Material = pal["secondary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]

	var w := maxf(size.x, 2.4)
	var h := clampf(size.y, 0.35, 1.35)
	var d := maxf(size.z, 2.4)

	# Main platform deck body + coping trim
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d))
	_box(root, Vector3(w, h - 0.08, d), Vector3(0.0, (h - 0.08) * 0.5, 0.0), primary_mat)
	_box(root, Vector3(w + 0.08, 0.10, d + 0.08), Vector3(0.0, h - 0.05, 0.0), secondary_mat)
	_box(root, Vector3(w + 0.10, 0.08, d + 0.10), Vector3(0.0, 0.08, 0.0), trim_mat)

	var ramp_lookup := {}
	for side_v in ramp_sides:
		ramp_lookup[str(side_v).to_lower()] = true

	var ramp_run := clampf(h * 2.55, 1.55, 3.1)
	var slope_len := sqrt(h * h + ramp_run * ramp_run)
	var theta := atan2(h, ramp_run)
	var slab_t := 0.26

	var side_defs := [
		["+z", 0.0, w, d * 0.5],
		["-z", PI, w, d * 0.5],
		["+x", PI * 0.5, d, w * 0.5],
		["-x", -PI * 0.5, d, w * 0.5],
	]
	for sd in side_defs:
		var side_key: String = sd[0]
		var rot_y: float = float(sd[1])
		var edge_span: float = float(sd[2])
		var half_dist: float = float(sd[3])

		var holder := Node3D.new()
		holder.rotation.y = rot_y
		root.add_child(holder)

		if ramp_lookup.has(side_key):
			var ramp_w := clampf(edge_span * 0.56, 1.85, maxf(edge_span - 0.4, 1.85))
			var top_mid := Vector3(0.0, h * 0.5, half_dist + ramp_run * 0.5)
			var norm_off := Vector3(0.0, cos(theta), sin(theta)) * (slab_t * 0.5)
			var ramp_center := top_mid - norm_off
			if with_collision:
				_add_local_collision_box(holder, ramp_center, Vector3(ramp_w, slab_t, slope_len), Vector3(rad_to_deg(theta), 0.0, 0.0))
			var ramp_mesh := _box(holder, Vector3(ramp_w, slab_t, slope_len), ramp_center, secondary_mat)
			ramp_mesh.rotation.x = theta
			# Ramp side curbs + subtle traction strips
			for sx_c: float in [-1.0, 1.0]:
				var curb := _box(holder, Vector3(0.14, slab_t + 0.14, slope_len), ramp_center + Vector3(sx_c * (ramp_w * 0.5 + 0.05), 0.05, 0.0), trim_mat)
				curb.rotation.x = theta
			var tread_n := maxi(int(ramp_run / 0.42), 3)
			for ti in tread_n:
				var f: float = (float(ti) + 0.5) / float(tread_n)
				var tp := Vector3(0.0, lerpf(h, 0.0, f) + 0.012, half_dist + f * ramp_run)
				var tr := _box(holder, Vector3(ramp_w * 0.86, 0.022, 0.09), tp, accent_mat, false)
				tr.rotation.x = theta
		elif with_railing:
			# Waist-high tactical parapet cover along non-ramp edge (centered, leaving subtle end flair)
			var rail_len := maxf(edge_span * 0.68, 1.4)
			var rail_h := 1.10
			var rail_t := 0.36
			var rail_pos := Vector3(0.0, h + rail_h * 0.5, half_dist - rail_t * 0.5)
			if with_collision:
				_add_local_collision_box(holder, rail_pos, Vector3(rail_len, rail_h, rail_t))
			_box(holder, Vector3(rail_len, rail_h - 0.10, rail_t * 0.84), Vector3(0.0, h + (rail_h - 0.10) * 0.5, rail_pos.z), primary_mat)
			_box(holder, Vector3(rail_len + 0.08, 0.10, rail_t + 0.06), Vector3(0.0, h + rail_h - 0.05, rail_pos.z), frame_mat)
			_box(holder, Vector3(rail_len * 0.88, 0.09, rail_t + 0.02), Vector3(0.0, h + rail_h * 0.72, rail_pos.z), accent_mat)
			for sx_p: float in [-1.0, 1.0]:
				_box(holder, Vector3(0.18, rail_h + 0.05, rail_t + 0.08), Vector3(sx_p * (rail_len * 0.5 - 0.08), h + rail_h * 0.5 + 0.02, rail_pos.z), trim_mat)
	return root


## Overhead architectural catwalk / skybridge overhang (clear underneath for walking & third-person camera).
static func catwalk_overhang(
	parent: Node3D,
	pos: Vector3,
	length: float = 8.0,
	width: float = 2.2,
	clearance_h: float = 3.55,
	along_z: bool = false,
	theme: String = "dockyard",
	with_pillars: bool = false
) -> Node3D:
	var root := Node3D.new()
	root.name = "CatwalkOverhang"
	root.position = pos
	if along_z:
		root.rotation.y = PI * 0.5
	parent.add_child(root)

	var pal := _theme_palette(theme)
	var primary_mat: Material = pal["primary"]
	var trim_mat: Material = pal["trim"]
	var accent_mat: Material = pal["accent"]
	var frame_mat: Material = pal["frame"]
	var glow_mat: Material = pal["glow"]

	# Twin spanning main steel/stone girders + deck grating
	_box(root, Vector3(length, 0.18, width), Vector3(0.0, clearance_h, 0.0), primary_mat, false)
	for sz: float in [-1.0, 1.0]:
		var ez: float = sz * (width * 0.5 - 0.08)
		_box(root, Vector3(length, 0.30, 0.16), Vector3(0.0, clearance_h - 0.06, ez), trim_mat, false)
		# Safety handrails along both catwalk edges
		_box(root, Vector3(length, 0.06, 0.06), Vector3(0.0, clearance_h + 1.02, ez), accent_mat, false)
		_box(root, Vector3(length, 0.045, 0.045), Vector3(0.0, clearance_h + 0.56, ez), frame_mat, false)
		var post_n := maxi(int(length / 1.8), 3)
		for pi in post_n:
			var px: float = ((float(pi) / float(maxi(post_n - 1, 1))) - 0.5) * (length - 0.3)
			_box(root, Vector3(0.055, 1.02, 0.055), Vector3(px, clearance_h + 0.52, ez), trim_mat, false)

	# Transverse under-deck cross ribs & subtle underside strip lamps
	var rib_n := maxi(int(length / 2.2), 3)
	for ri in rib_n:
		var rx: float = ((float(ri) + 0.5) / float(rib_n) - 0.5) * (length - 0.8)
		_box(root, Vector3(0.14, 0.20, width - 0.12), Vector3(rx, clearance_h - 0.16, 0.0), frame_mat, false)
	for lx: float in [-length * 0.25, length * 0.25]:
		_box(root, Vector3(0.95, 0.06, 0.22), Vector3(lx, clearance_h - 0.12, 0.0), glow_mat, false)

	# Optional end support columns (with collisions only when explicitly requested)
	if with_pillars:
		for sx: float in [-1.0, 1.0]:
			for sz_p: float in [-1.0, 1.0]:
				var pp := Vector3(sx * (length * 0.5 - 0.24), clearance_h * 0.5, sz_p * (width * 0.5 - 0.20))
				_box(root, Vector3(0.28, clearance_h, 0.28), pp, trim_mat)
				_add_local_collision_box(root, pp, Vector3(0.32, clearance_h, 0.32))
	return root


# ==============================================================================
# Theme-Specific Signature Tactical Obstacles
# ==============================================================================

## Dockyard Signature 1: Industrial pallet racking packed with crates & drums (full-height cover).
static func dockyard_cargo_rack(
	parent: Node3D,
	pos: Vector3,
	length: float = 3.8,
	depth: float = 1.35,
	height: float = 2.55,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "DockyardCargoRack"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))

	var upright_mat := _TexGen.gunmetal(Color(0.15, 0.24, 0.30), 0.76, 0.48)
	var beam_mat := _TexGen.armor(Color(0.68, 0.34, 0.12), 0.78, 0.24)
	var dark_mat := _TexGen.gunmetal(DARK_STEEL, 0.78, 0.46)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.20)

	# 3 vertical steel rack frames (left, center, right) with diagonal X-bracing & anchor feet
	for sx: float in [-0.48, 0.0, 0.48]:
		var px: float = sx * length
		for sz: float in [-1.0, 1.0]:
			var pz: float = sz * (depth * 0.5 - 0.06)
			_box(root, Vector3(0.10, height, 0.10), Vector3(px, height * 0.5, pz), upright_mat)
			_box(root, Vector3(0.22, 0.08, 0.22), Vector3(px, 0.04, pz), hazard_mat)
		for sy: float in [0.22, 0.62, 0.94]:
			_box(root, Vector3(0.07, 0.07, depth - 0.08), Vector3(px, height * sy, 0.0), upright_mat)

	# Heavy orange steel load beams at 2 shelf tiers + top tie bar
	var shelf1_y := 0.18
	var shelf2_y := height * 0.54
	for sy_b: float in [shelf1_y, shelf2_y, height - 0.08]:
		for sz: float in [-1.0, 1.0]:
			_box(root, Vector3(length, 0.11, 0.08), Vector3(0.0, sy_b, sz * (depth * 0.5 - 0.05)), beam_mat)
	_box(root, Vector3(length - 0.14, 0.05, depth - 0.14), Vector3(0.0, shelf1_y + 0.03, 0.0), dark_mat)
	_box(root, Vector3(length - 0.14, 0.05, depth - 0.14), Vector3(0.0, shelf2_y + 0.03, 0.0), dark_mat)

	# Loaded lower shelf: military crates & drums creating solid chest/torso cover
	var bay_w := (length - 0.42) * 0.5
	var lower_h := maxf(shelf2_y - shelf1_y - 0.16, 0.72)
	_build_military_crate(root, Vector3(-length * 0.24, shelf1_y + 0.06 + lower_h * 0.5, 0.0), Vector3(bay_w * 0.92, lower_h, depth * 0.84), WOOD_BASE)
	_build_military_crate(root, Vector3(length * 0.16, shelf1_y + 0.06 + lower_h * 0.46, 0.0), Vector3(bay_w * 0.56, lower_h * 0.92, depth * 0.82), WOOD_OLIVE)
	oil_drum(root, Vector3(length * 0.38, shelf1_y + 0.06 + minf(lower_h * 0.45, 0.44), 0.0), minf(depth * 0.26, 0.29), minf(lower_h * 0.90, 0.88), DRUM_RUST, HAZARD_YELLOW, false)

	# Loaded upper shelf: olive & timber crates creating full standing-height cover
	var upper_h := maxf(height - shelf2_y - 0.24, 0.65)
	_build_military_crate(root, Vector3(-length * 0.24, shelf2_y + 0.06 + upper_h * 0.46, 0.0), Vector3(bay_w * 0.88, upper_h * 0.92, depth * 0.80), WOOD_OLIVE)
	_build_military_crate(root, Vector3(length * 0.24, shelf2_y + 0.06 + upper_h * 0.48, 0.0), Vector3(bay_w * 0.86, upper_h * 0.96, depth * 0.80), WOOD_BASE)
	return root


## Dockyard Signature 2: Parked warehouse forklift + loaded cargo pallet choke (asymmetric high-cab + low-pallet cover).
static func dockyard_forklift_choke(
	parent: Node3D,
	pos: Vector3,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "DockyardForkliftChoke"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var body_mat := _TexGen.armor(Color(0.66, 0.46, 0.14), 0.78, 0.28)
	var dark_mat := _TexGen.gunmetal(DARK_STEEL, 0.78, 0.46)
	var steel_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.52)
	var tire_mat := _TexGen.armor(Color(0.10, 0.11, 0.13), 0.90, 0.06)
	var seat_mat := _TexGen.leather(Color(0.14, 0.14, 0.16), 0.84)

	# Two distinct colliders: high cab/mast (2.15m standing cover) + loaded front pallet (1.12m low cover)
	if with_collision:
		_add_local_collision_box(root, Vector3(-0.62, 1.08, 0.0), Vector3(1.85, 2.16, 1.32))
		_add_local_collision_box(root, Vector3(1.05, 0.56, 0.0), Vector3(1.42, 1.12, 1.28))

	# Heavy counterweight chassis & stepped rear bumper
	_box(root, Vector3(1.75, 0.74, 1.24), Vector3(-0.66, 0.62, 0.0), body_mat)
	_box(root, Vector3(0.42, 0.62, 1.26), Vector3(-1.38, 0.58, 0.0), dark_mat)
	_box(root, Vector3(0.60, 0.12, 1.16), Vector3(-0.62, 1.02, 0.0), dark_mat)
	# Operator seat & steering column
	_box(root, Vector3(0.46, 0.14, 0.46), Vector3(-0.78, 1.12, 0.0), seat_mat)
	_box(root, Vector3(0.12, 0.46, 0.44), Vector3(-0.98, 1.36, 0.0), seat_mat)
	var steer := _cyl(root, 0.032, 0.54, Vector3(-0.26, 1.22, 0.0), dark_mat, 24, Vector3(0.0, 0.0, 22.0), false)
	steer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Four heavy industrial rubber tires with steel wheel hubs
	for tx: float in [-1.18, -0.05]:
		var r := 0.30 if tx < -0.5 else 0.36
		for sz: float in [-1.0, 1.0]:
			_cyl(root, r, 0.24, Vector3(tx, r, sz * 0.58), tire_mat, 24, Vector3(90.0, 0.0, 0.0))
			_cyl(root, r * 0.46, 0.26, Vector3(tx, r, sz * 0.58), steel_mat, 24, Vector3(90.0, 0.0, 0.0), false)

	# Overhead ROPS protective cage pillars + roof grille + amber safety dome
	for px: float in [-1.24, -0.10]:
		for sz: float in [-0.54, 0.54]:
			_box(root, Vector3(0.08, 1.22, 0.08), Vector3(px, 1.56, sz), dark_mat)
	_box(root, Vector3(1.26, 0.10, 1.18), Vector3(-0.67, 2.15, 0.0), dark_mat)
	var beacon_m := StandardMaterial3D.new()
	beacon_m.albedo_color = Color(1.0, 0.62, 0.16)
	beacon_m.roughness = 0.72
	beacon_m.emission_enabled = true
	beacon_m.emission = Color(1.0, 0.54, 0.12)
	beacon_m.emission_energy_multiplier = 1.9
	_sphere(root, 0.085, Vector3(-1.12, 2.26, 0.0), beacon_m, 32, false)

	# Twin vertical hydraulic lift mast rails & steel forks
	for sz_m: float in [-0.36, 0.36]:
		_box(root, Vector3(0.14, 2.22, 0.12), Vector3(0.26, 1.16, sz_m), dark_mat)
		_box(root, Vector3(1.38, 0.06, 0.12), Vector3(0.98, 0.12, sz_m), steel_mat)
	_box(root, Vector3(0.10, 0.16, 0.88), Vector3(0.26, 1.92, 0.0), steel_mat)
	_box(root, Vector3(0.10, 0.16, 0.88), Vector3(0.26, 0.96, 0.0), steel_mat)

	# Loaded wooden crate pallet resting on the forks (low cover wing)
	_build_pallet_base(root, Vector3(1.05, 0.22, 0.0), Vector3(1.36, 0.14, 1.24))
	_build_military_crate(root, Vector3(1.05, 0.70, 0.0), Vector3(1.26, 0.84, 1.16), WOOD_BASE)
	return root


## Dockyard Signature 3: Heavy maritime steel cargo bulkhead with bollards & hazard skirt (low cover).
static func dockyard_cargo_bulkhead(
	parent: Node3D,
	pos: Vector3,
	length: float = 3.6,
	height: float = 1.24,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "DockyardCargoBulkhead"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var depth := 0.92
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))

	var steel_mat := _TexGen.corrugated_steel(CONTAINER_RUST)
	var frame_mat := _TexGen.gunmetal(DARK_STEEL, 0.76, 0.48)
	var galv_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.52)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.20)

	_box(root, Vector3(length, 0.16, depth), Vector3(0.0, 0.08, 0.0), frame_mat)
	_box(root, Vector3(length - 0.12, height - 0.24, depth * 0.74), Vector3(0.0, 0.14 + (height - 0.24) * 0.5, 0.0), steel_mat)
	_box(root, Vector3(length + 0.04, 0.12, depth * 0.88), Vector3(0.0, height - 0.06, 0.0), frame_mat)
	_box(root, Vector3(length * 0.88, 0.12, depth * 0.80), Vector3(0.0, height * 0.74, 0.0), hazard_mat)

	# Corrugated vertical stiffening plates + twin maritime mooring bollards at ends
	var rib_n := maxi(int(length / 0.55), 5)
	for i in rib_n:
		var rx: float = ((float(i) + 0.5) / float(rib_n) - 0.5) * (length - 0.48)
		_box(root, Vector3(0.09, height * 0.78, depth * 0.84), Vector3(rx, height * 0.48, 0.0), galv_mat)
	for sx: float in [-1.0, 1.0]:
		var bx: float = sx * (length * 0.5 - 0.22)
		_cyl(root, 0.17, height + 0.14, Vector3(bx, (height + 0.14) * 0.5, 0.0), frame_mat, 24)
		_cyl(root, 0.22, 0.09, Vector3(bx, height + 0.12, 0.0), hazard_mat, 24)
	return root


## Citadel Signature 1: Carved terraced marble/limestone balustrade (waist-high cover).
static func citadel_balustrade(
	parent: Node3D,
	pos: Vector3,
	length: float = 3.8,
	height: float = 1.15,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "CitadelBalustrade"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var depth := 0.76
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))

	var stone_mat := _TexGen.concrete_wall(Color(0.62, 0.54, 0.44))
	var marble_mat := _TexGen.concrete_floor(Color(0.72, 0.65, 0.54))
	var trim_mat := _TexGen.gothic_stone(Color(0.50, 0.43, 0.36))
	var brass_mat := _TexGen.gunmetal(Color(0.58, 0.46, 0.24), 0.74, 0.52)

	# Stepped terraced base plinth + solid lower stone dado (protects crouching operative)
	_box(root, Vector3(length + 0.08, 0.18, depth + 0.08), Vector3(0.0, 0.09, 0.0), trim_mat)
	_box(root, Vector3(length - 0.08, height * 0.42, depth * 0.84), Vector3(0.0, 0.18 + height * 0.21, 0.0), stone_mat)
	# Wide carved marble handrail coping
	_box(root, Vector3(length + 0.06, 0.14, depth + 0.06), Vector3(0.0, height - 0.07, 0.0), marble_mat)

	# Turned cylindrical balusters between the dado and top rail
	var bal_h := maxf(height - (0.18 + height * 0.42) - 0.14, 0.28)
	var bal_y := 0.18 + height * 0.42 + bal_h * 0.5
	var usable_l := maxf(length - 0.96, 0.8)
	var bal_n := maxi(int(usable_l / 0.34), 4)
	for i in bal_n:
		var bx: float = ((float(i) + 0.5) / float(bal_n) - 0.5) * usable_l
		_cyl(root, 0.068, bal_h, Vector3(bx, bal_y, 0.0), marble_mat, 24)
		_cyl(root, 0.092, 0.07, Vector3(bx, bal_y, 0.0), stone_mat, 24)

	# Heavy end newel piers topped with bronze finial urns
	for sx: float in [-1.0, 1.0]:
		var px: float = sx * (length * 0.5 - 0.28)
		_box(root, Vector3(0.54, height + 0.08, depth + 0.10), Vector3(px, (height + 0.08) * 0.5, 0.0), marble_mat)
		_cyl(root, 0.14, 0.16, Vector3(px, height + 0.16, 0.0), brass_mat, 24)
		_sphere(root, 0.11, Vector3(px, height + 0.28, 0.0), brass_mat, 32)
	return root


## Citadel Signature 2: Colonnade archway (intact or dramatically broken) with walkable open span.
static func citadel_colonnade_arch(
	parent: Node3D,
	pos: Vector3,
	span: float = 4.6,
	height: float = 4.2,
	rot_y: float = 0.0,
	broken: bool = false,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "CitadelColonnadeArch"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var stone_mat := _TexGen.concrete_wall(Color(0.62, 0.54, 0.44))
	var marble_mat := _TexGen.concrete_floor(Color(0.70, 0.62, 0.51))
	var trim_mat := _TexGen.gothic_stone(Color(0.49, 0.42, 0.35))
	var moss_mat := _TexGen.fabric(Color(0.20, 0.30, 0.17), 0.92)

	var col_r := 0.36
	var col_x := maxf(span * 0.5 - col_r - 0.06, 1.35)
	var col_h := height - 1.15

	# Two fluted columns (each with its own high-cover collider; center span stays 100% walkable!)
	for side_idx in 2:
		var sx: float = -1.0 if side_idx == 0 else 1.0
		var this_h := col_h if (not broken or side_idx == 0) else col_h * 0.76
		var cx: float = sx * col_x
		if with_collision:
			_add_local_collision_box(root, Vector3(cx, this_h * 0.5, 0.0), Vector3(col_r * 2.2, this_h, col_r * 2.2))
		_box(root, Vector3(col_r * 2.4, 0.26, col_r * 2.4), Vector3(cx, 0.13, 0.0), trim_mat)
		_box(root, Vector3(col_r * 2.1, 0.18, col_r * 2.1), Vector3(cx, 0.34, 0.0), marble_mat)
		_cyl(root, col_r, this_h - 0.56, Vector3(cx, 0.42 + (this_h - 0.56) * 0.5, 0.0), stone_mat, 24)
		for fi in 8:
			var ang: float = float(fi) * PI * 0.25
			_box(root, Vector3(0.045, this_h - 0.62, 0.045), Vector3(cx + cos(ang) * col_r * 0.96, 0.42 + (this_h - 0.56) * 0.5, sin(ang) * col_r * 0.96), marble_mat)
		if not broken or side_idx == 0:
			_box(root, Vector3(col_r * 2.45, 0.24, col_r * 2.45), Vector3(cx, this_h, 0.0), marble_mat)
		else:
			# Fractured crown on broken right column
			var cap := _box(root, Vector3(col_r * 1.9, 0.20, col_r * 1.9), Vector3(cx - 0.04, this_h - 0.04, 0.0), trim_mat)
			cap.rotation_degrees = Vector3(4.0, 12.0, -14.0)

	# Segmented stone arch voussoirs overhead (above y >= col_h + 0.12)
	var arch_r := col_x
	var segs := 9
	for i in segs:
		if broken and i >= 4 and i <= 7:
			continue
		var frac: float = (float(i) + 0.5) / float(segs)
		var ang: float = lerpf(PI, 0.0, frac)
		var ax: float = cos(ang) * arch_r
		var ay: float = col_h + 0.14 + sin(ang) * minf(1.05, arch_r * 0.48)
		var seg_len := (PI * arch_r) / float(segs) * 0.96
		var vous := _box(root, Vector3(seg_len, 0.42, 0.72), Vector3(ax, ay, 0.0), marble_mat if (i % 2 == 0) else stone_mat)
		vous.rotation.z = ang - PI * 0.5
		if i == 4 and not broken:
			# Carved keystone at apex
			_box(root, Vector3(0.46, 0.58, 0.84), Vector3(0.0, ay + 0.04, 0.0), marble_mat)

	# Moss accent on arch shoulder
	_box(root, Vector3(0.56, 0.09, 0.52), Vector3(-col_x * 0.65, col_h + 0.82, 0.0), moss_mat, false)
	return root


## Citadel Signature 3: Stepped marble sentinel statue plinth (wide low plinth + tall central statue core).
static func citadel_statue_plinth(
	parent: Node3D,
	pos: Vector3,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "CitadelStatuePlinth"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var stone_mat := _TexGen.concrete_wall(Color(0.60, 0.52, 0.43))
	var marble_mat := _TexGen.concrete_floor(Color(0.71, 0.64, 0.54))
	var dark_stone := _TexGen.gothic_stone(Color(0.42, 0.37, 0.32))
	var brass_mat := _TexGen.gunmetal(Color(0.58, 0.46, 0.24), 0.74, 0.52)

	# Layered collision: wide waist-high plinth + narrower full-height statue monolith
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, 0.56, 0.0), Vector3(1.85, 1.12, 1.85))
		_add_local_collision_box(root, Vector3(0.0, 1.32, 0.0), Vector3(0.92, 2.64, 0.92))

	# Stepped octagonal-feel marble pedestal base
	_box(root, Vector3(1.94, 0.20, 1.94), Vector3(0.0, 0.10, 0.0), dark_stone)
	_box(root, Vector3(1.66, 0.76, 1.66), Vector3(0.0, 0.58, 0.0), stone_mat)
	_box(root, Vector3(1.82, 0.16, 1.82), Vector3(0.0, 1.04, 0.0), marble_mat)
	# Engraved bronze dedication plaques on all four plinth faces
	for sz: float in [-1.0, 1.0]:
		_box(root, Vector3(0.84, 0.36, 0.04), Vector3(0.0, 0.58, sz * 0.84), brass_mat, false)
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.04, 0.36, 0.84), Vector3(sx * 0.84, 0.58, 0.0), brass_mat, false)

	# Stylized sculpted armored sentinel statue standing atop the plinth
	_box(root, Vector3(0.88, 0.16, 0.88), Vector3(0.0, 1.20, 0.0), dark_stone)
	# Cloaked lower robe/pillar & armored torso
	_cyl(root, 0.34, 0.82, Vector3(0.0, 1.66, 0.0), marble_mat, 24)
	_box(root, Vector3(0.68, 0.46, 0.42), Vector3(0.0, 2.18, 0.0), marble_mat)
	for sx_s: float in [-0.36, 0.36]:
		var pauldron := _box(root, Vector3(0.24, 0.22, 0.36), Vector3(sx_s, 2.32, 0.0), brass_mat)
		pauldron.rotation_degrees = Vector3(0.0, 0.0, -signf(sx_s) * 18.0)
	# Hooded/helmed sentinel head & upright ceremonial blade
	_sphere(root, 0.18, Vector3(0.0, 2.58, 0.0), marble_mat, 32)
	_box(root, Vector3(0.08, 1.15, 0.14), Vector3(0.0, 1.88, 0.34), brass_mat)
	_box(root, Vector3(0.36, 0.07, 0.10), Vector3(0.0, 2.26, 0.34), brass_mat)
	return root


## Foundry Signature 1: Industrial ore conveyor belt with armored heat skirt & glowing ore (low cover).
static func foundry_conveyor_shield(
	parent: Node3D,
	pos: Vector3,
	length: float = 4.2,
	height: float = 1.20,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "FoundryConveyorShield"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var depth := 1.12
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))

	var steel_mat := _TexGen.gunmetal(Color(0.20, 0.22, 0.26), 0.76, 0.48)
	var rust_mat := _TexGen.corrugated_steel(Color(0.38, 0.21, 0.15))
	var belt_mat := _TexGen.armor(Color(0.11, 0.12, 0.14), 0.88, 0.12)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.24)
	var ore_mat := StandardMaterial3D.new()
	ore_mat.albedo_color = Color(1.0, 0.46, 0.14)
	ore_mat.roughness = 0.74
	ore_mat.emission_enabled = true
	ore_mat.emission = Color(1.0, 0.36, 0.10)
	ore_mat.emission_energy_multiplier = 1.75

	# Heavy A-frame steel legs & armored lower blast skirt
	var leg_n := maxi(int(length / 1.4), 3)
	for i in leg_n:
		var lx: float = ((float(i) / float(maxi(leg_n - 1, 1))) - 0.5) * (length - 0.36)
		_box(root, Vector3(0.14, height * 0.88, depth * 0.94), Vector3(lx, height * 0.44, 0.0), steel_mat)
	_box(root, Vector3(length - 0.12, height * 0.68, depth * 0.76), Vector3(0.0, height * 0.36, 0.0), rust_mat)
	# Upper conveyor trough & dark cleated belt deck
	_box(root, Vector3(length, 0.22, depth), Vector3(0.0, height - 0.22, 0.0), steel_mat)
	_box(root, Vector3(length - 0.14, 0.10, depth * 0.82), Vector3(0.0, height - 0.08, 0.0), belt_mat)
	# Transverse steel belt cleats & glowing slag ore chunks
	var cleat_n := maxi(int(length / 0.52), 5)
	for ci in cleat_n:
		var cx: float = ((float(ci) + 0.5) / float(cleat_n) - 0.5) * (length - 0.4)
		_box(root, Vector3(0.06, 0.04, depth * 0.78), Vector3(cx, height - 0.02, 0.0), steel_mat, false)
		if ci % 2 == 0:
			var ore := _box(root, Vector3(0.24, 0.14, 0.26), Vector3(cx + 0.12, height + 0.03, ((ci % 3) - 1) * 0.16), ore_mat, false)
			ore.rotation_degrees = Vector3(12.0, float(ci * 37), 8.0)

	# End drum rollers + front hazard sideguard rail
	for sx: float in [-1.0, 1.0]:
		_cyl(root, 0.16, depth * 0.90, Vector3(sx * (length * 0.5 - 0.08), height - 0.22, 0.0), steel_mat, 24, Vector3(90.0, 0.0, 0.0))
	_box(root, Vector3(length * 0.94, 0.12, 0.08), Vector3(0.0, height - 0.06, depth * 0.48), hazard_mat)
	return root


## Foundry Signature 2: Slag channel dike & heat-deflector barrier (waist-high cover).
static func foundry_slag_barrier(
	parent: Node3D,
	pos: Vector3,
	length: float = 3.4,
	height: float = 1.24,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "FoundrySlagBarrier"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var depth := 1.04
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))

	var iron_mat := _TexGen.gunmetal(Color(0.18, 0.19, 0.22), 0.78, 0.50)
	var rust_mat := _TexGen.corrugated_steel(Color(0.40, 0.20, 0.14))
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.24)
	var slag_mat := StandardMaterial3D.new()
	slag_mat.albedo_color = Color(1.0, 0.48, 0.14)
	slag_mat.roughness = 0.72
	slag_mat.emission_enabled = true
	slag_mat.emission = Color(1.0, 0.36, 0.10)
	slag_mat.emission_energy_multiplier = 2.1

	# Heavy cast-iron curb base with recessed glowing slag channel on front lip
	_box(root, Vector3(length, 0.22, depth), Vector3(0.0, 0.11, 0.0), iron_mat)
	_box(root, Vector3(length * 0.88, 0.06, 0.26), Vector3(0.0, 0.23, depth * 0.30), slag_mat, false)
	# Sloped blast splash wall + heavy coping beam
	var wall := _box(root, Vector3(length * 0.94, height * 0.84, 0.34), Vector3(0.0, 0.20 + height * 0.42, -0.10), rust_mat)
	wall.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	_box(root, Vector3(length, 0.12, 0.42), Vector3(0.0, height - 0.06, -0.18), iron_mat)
	_box(root, Vector3(length * 0.86, 0.11, 0.38), Vector3(0.0, height * 0.78, -0.14), hazard_mat)

	# Heavy cast iron buttress ribs spanning across the slag channel
	var rib_n := maxi(int(length / 0.95), 4)
	for i in rib_n:
		var rx: float = ((float(i) / float(maxi(rib_n - 1, 1))) - 0.5) * (length - 0.24)
		_box(root, Vector3(0.14, height * 0.82, depth * 0.92), Vector3(rx, height * 0.42, 0.0), iron_mat)
	return root


## Foundry Signature 3: Full-height louvered furnace heat-baffle wall with copper coolant manifolds (high cover).
static func foundry_heat_baffle(
	parent: Node3D,
	pos: Vector3,
	length: float = 3.4,
	height: float = 2.45,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "FoundryHeatBaffle"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var depth := 0.84
	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))

	var steel_mat := _TexGen.gunmetal(Color(0.20, 0.22, 0.25), 0.76, 0.50)
	var dark_mat := _TexGen.gunmetal(Color(0.13, 0.14, 0.17), 0.78, 0.46)
	var copper_mat := _TexGen.gunmetal(Color(0.56, 0.38, 0.22), 0.74, 0.52)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.24)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.50, 0.14)
	ember_mat.roughness = 0.72
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.38, 0.10)
	ember_mat.emission_energy_multiplier = 1.65

	# Heavy floor plinth, top cap, and twin side I-beam columns
	_box(root, Vector3(length + 0.10, 0.22, depth + 0.10), Vector3(0.0, 0.11, 0.0), dark_mat)
	_box(root, Vector3(length + 0.10, 0.20, depth + 0.08), Vector3(0.0, height - 0.10, 0.0), dark_mat)
	for sx: float in [-1.0, 1.0]:
		var px: float = sx * (length * 0.5 - 0.18)
		_box(root, Vector3(0.34, height, depth), Vector3(px, height * 0.5, 0.0), steel_mat)
		_box(root, Vector3(0.38, 0.14, depth + 0.04), Vector3(px, 0.45, 0.0), hazard_mat)
		# Vertical copper coolant riser pipe hugging outer flanks
		_cyl(root, 0.055, height * 0.86, Vector3(sx * (length * 0.5 + 0.02), height * 0.48, 0.0), copper_mat, 24, Vector3.ZERO, false)

	# Glowing inner heat core masked behind angled steel blast louvers
	var inner_w := maxf(length - 0.72, 1.2)
	_box(root, Vector3(inner_w * 0.94, height - 0.56, 0.12), Vector3(0.0, height * 0.50, 0.0), ember_mat, false)
	var louver_n := 7
	for li in louver_n:
		var ly: float = 0.42 + (float(li) + 0.5) / float(louver_n) * (height - 0.76)
		var louv := _box(root, Vector3(inner_w, 0.14, depth * 0.76), Vector3(0.0, ly, 0.0), steel_mat)
		louv.rotation_degrees = Vector3(24.0, 0.0, 0.0)
	# Overhead horizontal copper manifold bar
	_cyl(root, 0.065, length + 0.12, Vector3(0.0, height + 0.08, 0.0), copper_mat, 24, Vector3(0.0, 0.0, 90.0), false)
	return root


## Rooftop Signature 1: Illuminated glass atrium skylight divider (waist-high cover).
static func rooftop_skylight_divider(
	parent: Node3D,
	pos: Vector3,
	length: float = 4.2,
	width: float = 1.5,
	height: float = 1.22,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "RooftopSkylightDivider"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, width))

	var curb_mat := _TexGen.concrete_wall(Color(0.28, 0.31, 0.36))
	var coping_mat := _TexGen.concrete_floor(Color(0.37, 0.40, 0.46))
	var steel_mat := _TexGen.gunmetal(Color(0.14, 0.17, 0.21), 0.76, 0.48)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.88, 0.72, 0.46)
	glass_mat.roughness = 0.74
	glass_mat.metallic = 0.14
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.96, 0.74, 0.40)
	glass_mat.emission_energy_multiplier = 1.05

	var curb_h := height * 0.58
	_box(root, Vector3(length, curb_h, width), Vector3(0.0, curb_h * 0.5, 0.0), curb_mat)
	_box(root, Vector3(length + 0.12, 0.09, width + 0.12), Vector3(0.0, curb_h + 0.045, 0.0), coping_mat)
	# End architectural parapet piers
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.32, height * 0.96, width + 0.10), Vector3(sx * (length * 0.5 - 0.16), height * 0.48, 0.0), coping_mat)

	# Pitched atrium glass canopy + steel mullions
	var roof_h := maxf(height - curb_h - 0.08, 0.36)
	var slope_w := sqrt(pow(width * 0.46, 2.0) + pow(roof_h, 2.0))
	var slope_ang := rad_to_deg(atan2(roof_h, width * 0.46))
	for sz: float in [-1.0, 1.0]:
		var pane := _box(root, Vector3(length - 0.68, 0.05, slope_w), Vector3(0.0, curb_h + 0.08 + roof_h * 0.5, sz * width * 0.23), glass_mat, false)
		pane.rotation_degrees = Vector3(sz * slope_ang, 0.0, 0.0)
	_box(root, Vector3(length - 0.60, 0.10, 0.12), Vector3(0.0, curb_h + 0.08 + roof_h, 0.0), steel_mat)
	var rib_n := maxi(int(length / 0.85), 4)
	for i in rib_n:
		var rx: float = ((float(i) / float(maxi(rib_n - 1, 1))) - 0.5) * (length - 0.72)
		for sz: float in [-1.0, 1.0]:
			var rib := _box(root, Vector3(0.07, 0.085, slope_w + 0.04), Vector3(rx, curb_h + 0.08 + roof_h * 0.5, sz * width * 0.23), steel_mat)
			rib.rotation_degrees = Vector3(sz * slope_ang, 0.0, 0.0)
	return root


## Rooftop Signature 2: L-shaped oversized galvanized HVAC trunk duct elbow on steel saddles (true L low cover).
static func rooftop_duct_elbow(
	parent: Node3D,
	pos: Vector3,
	arm_x: float = 3.0,
	arm_z: float = 2.4,
	height: float = 1.22,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "RooftopDuctElbow"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var duct_mat := _TexGen.gunmetal(Color(0.32, 0.36, 0.42), 0.76, 0.46)
	var flange_mat := _TexGen.gunmetal(Color(0.16, 0.19, 0.23), 0.78, 0.48)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW.darkened(0.06), 0.82, 0.18)

	var duct_w := 0.94
	var ax := maxf(arm_x, duct_w + 0.8)
	var az := maxf(arm_z, duct_w + 0.8)
	var arm_z_len := az - duct_w
	var leg_h := 0.28
	var trunk_h := maxf(height - leg_h, 0.74)
	var trunk_y := leg_h + trunk_h * 0.5

	var arm_x_pos := Vector3(0.0, height * 0.5, -az * 0.5 + duct_w * 0.5)
	var arm_z_pos := Vector3(-ax * 0.5 + duct_w * 0.5, height * 0.5, duct_w * 0.5)
	var corner_x := -ax * 0.5 + duct_w * 0.5
	var corner_z := -az * 0.5 + duct_w * 0.5

	if with_collision:
		_add_local_collision_box(root, arm_x_pos, Vector3(ax, height, duct_w))
		_add_local_collision_box(root, arm_z_pos, Vector3(duct_w, height, arm_z_len))

	# Arm X galvanized duct + steel saddle stands + bolted flange rings
	_box(root, Vector3(ax, trunk_h, duct_w), Vector3(0.0, trunk_y, corner_z), duct_mat)
	for sx: float in [-0.34, 0.0, 0.38]:
		var fx: float = sx * ax
		_box(root, Vector3(0.09, trunk_h + 0.09, duct_w + 0.09), Vector3(fx, trunk_y, corner_z), flange_mat)
		_box(root, Vector3(0.18, leg_h, duct_w + 0.12), Vector3(fx, leg_h * 0.5, corner_z), flange_mat)
	# Louvered end intake cap on +X end
	_box(root, Vector3(0.10, trunk_h + 0.06, duct_w + 0.06), Vector3(ax * 0.5 - 0.04, trunk_y, corner_z), hazard_mat)

	# Arm Z galvanized duct + saddles + flange collars
	_box(root, Vector3(duct_w, trunk_h, arm_z_len), Vector3(corner_x, trunk_y, arm_z_pos.z), duct_mat)
	for sz_f: float in [-0.20, 0.34]:
		var fz: float = arm_z_pos.z + sz_f * arm_z_len
		_box(root, Vector3(duct_w + 0.09, trunk_h + 0.09, 0.09), Vector3(corner_x, trunk_y, fz), flange_mat)
		_box(root, Vector3(duct_w + 0.12, leg_h, 0.18), Vector3(corner_x, leg_h * 0.5, fz), flange_mat)
	_box(root, Vector3(duct_w + 0.06, trunk_h + 0.06, 0.10), Vector3(corner_x, trunk_y, az * 0.5 - 0.04), hazard_mat)

	# Mitered elbow corner reinforcement collar
	_box(root, Vector3(duct_w + 0.12, trunk_h + 0.10, duct_w + 0.12), Vector3(corner_x, trunk_y, corner_z), flange_mat)
	return root


## Rooftop Signature 3: Twin standby rooftop diesel generator bank (full-height tactical cover).
static func rooftop_generator_bank(
	parent: Node3D,
	pos: Vector3,
	length: float = 3.4,
	width: float = 1.6,
	height: float = 2.15,
	rot_y: float = 0.0,
	with_collision: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "RooftopGeneratorBank"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	if with_collision:
		_add_local_collision_box(root, Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, width))

	var hull_mat := _TexGen.armor(Color(0.20, 0.27, 0.30), 0.78, 0.36)
	var frame_mat := _TexGen.gunmetal(Color(0.14, 0.16, 0.20), 0.78, 0.48)
	var pipe_mat := _TexGen.gunmetal(GALV_STEEL, 0.74, 0.54)
	var louver_mat := _TexGen.gunmetal(Color(0.09, 0.11, 0.14), 0.82, 0.42)
	var hazard_mat := _TexGen.armor(HAZARD_YELLOW, 0.80, 0.22)

	# Heavy fuel-tank skid base + caution skirt
	_box(root, Vector3(length, 0.24, width), Vector3(0.0, 0.12, 0.0), frame_mat)
	_box(root, Vector3(length * 0.96, 0.09, width + 0.04), Vector3(0.0, 0.26, 0.0), hazard_mat)

	# Acoustic steel generator canopy + sloped rain roof
	var body_h := height - 0.34
	_box(root, Vector3(length * 0.94, body_h, width * 0.90), Vector3(0.0, 0.24 + body_h * 0.5, 0.0), hull_mat)
	_box(root, Vector3(length, 0.12, width * 0.98), Vector3(0.0, height - 0.06, 0.0), frame_mat)

	# Dual acoustic service doors & louvered air intakes along both long faces
	for sz: float in [-1.0, 1.0]:
		var fz: float = sz * (width * 0.46)
		for sx: float in [-0.25, 0.25]:
			_box(root, Vector3(length * 0.38, body_h * 0.72, 0.05), Vector3(sx * length, 0.24 + body_h * 0.52, fz), frame_mat)
			_box(root, Vector3(length * 0.32, body_h * 0.44, 0.07), Vector3(sx * length, 0.24 + body_h * 0.56, fz), louver_mat)

	# Control panel & operational LEDs on +X end face
	_box(root, Vector3(0.08, 0.62, 0.54), Vector3(length * 0.48, 1.32, 0.0), frame_mat)
	_indicator_led(root, Vector3(length * 0.525, 1.48, -0.10), Color(0.18, 0.95, 0.48))
	_indicator_led(root, Vector3(length * 0.525, 1.48, 0.04), Color(1.0, 0.68, 0.18))

	# Twin vertical exhaust muffler stacks rising cleanly above the housing
	for sx_e: float in [-0.24, 0.24]:
		var ex: float = sx_e * length
		_cyl(root, 0.11, 0.58, Vector3(ex, height + 0.26, -width * 0.18), pipe_mat, 24)
		_cyl(root, 0.055, 0.46, Vector3(ex, height + 0.68, -width * 0.18), frame_mat, 24)
	return root
