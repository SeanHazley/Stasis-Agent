class_name ServiceLift
extends Node3D

## Freight lift bolted to the outside of the gala tower. It waits at the service yard at
## street level; step into the car and the gates drop and it climbs the tower face to the
## sky dock. During the ride Nocturne can look around, aim and shoot (the yard guards will
## shoot back), but can't walk, leap or take cover. It stays at the top, unless Nocturne
## turns up at the yard landing again (a fall off the dock), when it comes back down empty.
##
## The node sits at the car's footprint centre with y = 0; the car moves in y only.
## The car's visuals are interpolated between physics ticks the same way the player's are,
## and the lift updates before the player each tick, so he stays planted on the floor.

signal ride_started
signal ride_finished

const _TexGen := preload("res://scripts/tex_gen.gd")

const HALF := 1.4
const GATE_H := 1.2
## Open gates ride up clear of head height (bottom rail above 2 m).
const GATE_LIFT := 2.05
const BOARD_DWELL := 0.7
const CLOSE_T := 0.9
const RIDE_T := 12.5
const OPEN_T := 0.85
## Empty trip back down when he's waiting in the yard with the car parked at the top.
const RECALL_DWELL := 1.0
const DESCEND_T := 8.0
## How close to the car (horizontally) counts as waiting at the yard landing.
const CALL_RADIUS := 6.0
## The car rests a few centimetres proud of the yard so its plate doesn't z-fight the asphalt.
const BOTTOM_LIP := 0.03

enum { BOTTOM, CLOSING, RISING, OPENING, TOP, RECALL, DESCENDING, ARRIVING }

var bottom_y := -85.0
var top_y := 0.0
var state := BOTTOM

var _t := 0.0
var _dwell := 0.0
var _checked := false
var _prev_y := 0.0
var _curr_y := 0.0
var _car: AnimatableBody3D
var _vis: Node3D
var _gate_s_shape: CollisionShape3D
var _gate_n_shape: CollisionShape3D
var _landing_shape: CollisionShape3D
var _gate_s_vis: Node3D
var _gate_n_vis: Node3D
var _landing_vis: Node3D
var _cable: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _status_mat: StandardMaterial3D
var _gate_s_open := 1.0
var _gate_n_open := 0.0
var _landing_open := 0.0


func _init() -> void:
	# Move the car before the player reads its position each physics tick.
	process_physics_priority = -20


## Builds the car, guide rails, hoist head and the top landing gate. `mats` needs
## "steel", "brass", "gold_glow" and "red_glow" (the penthouse palette).
func setup(p_bottom_y: float, p_top_y: float, mats: Dictionary) -> void:
	bottom_y = p_bottom_y
	top_y = p_top_y
	var steel: Material = mats["steel"]
	var plate := _TexGen.gunmetal(Color(0.30, 0.31, 0.33), 0.74, 0.62)
	var hazard := StandardMaterial3D.new()
	hazard.albedo_color = Color(0.70, 0.54, 0.12)
	hazard.roughness = 0.75
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(1.0, 0.92, 0.78)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.86, 0.62)
	_lamp_mat.emission_energy_multiplier = 2.4
	_status_mat = StandardMaterial3D.new()
	_status_mat.albedo_color = Color(0.3, 1.0, 0.5)
	_status_mat.emission_enabled = true
	_status_mat.emission = Color(0.3, 1.0, 0.5)
	_status_mat.emission_energy_multiplier = 3.0

	# --- Car: physics body ---
	_car = AnimatableBody3D.new()
	_car.name = "LiftCar"
	_car.sync_to_physics = true
	_car.collision_layer = 1
	_car.collision_mask = 0
	_car.position = Vector3(0.0, bottom_y + BOTTOM_LIP, 0.0)
	add_child(_car)
	_shape(_car, Vector3(HALF * 2.0, 0.24, HALF * 2.0), Vector3(0.0, -0.12, 0.0))
	for sx in [-1.0, 1.0]:
		_shape(_car, Vector3(0.1, GATE_H, HALF * 2.0), Vector3(sx * (HALF - 0.05), GATE_H * 0.5, 0.0))
	_gate_s_shape = _shape(_car, Vector3(HALF * 2.0, GATE_H, 0.1), Vector3(0.0, GATE_H * 0.5, HALF - 0.05))
	_gate_n_shape = _shape(_car, Vector3(HALF * 2.0, GATE_H, 0.1), Vector3(0.0, GATE_H * 0.5, -(HALF - 0.05)))

	# --- Car: visuals (interpolated, so not parented to the body) ---
	_vis = Node3D.new()
	_vis.name = "LiftCarVisual"
	_vis.top_level = true
	add_child(_vis)
	_box(_vis, Vector3(HALF * 2.0, 0.24, HALF * 2.0), Vector3(0.0, -0.12, 0.0), plate)
	_box(_vis, Vector3(HALF * 2.0, 0.02, 0.16), Vector3(0.0, 0.006, HALF - 0.1), hazard)
	_box(_vis, Vector3(HALF * 2.0, 0.02, 0.16), Vector3(0.0, 0.006, -(HALF - 0.1)), hazard)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_box(_vis, Vector3(0.12, 2.7, 0.12), Vector3(cx * (HALF - 0.06), 1.35, cz * (HALF - 0.06)), steel)
	for i in 2:
		var along_x := i == 0
		for s in [-1.0, 1.0]:
			if along_x:
				_box(_vis, Vector3(HALF * 2.0, 0.12, 0.12), Vector3(0.0, 2.7, s * (HALF - 0.06)), steel)
			else:
				_box(_vis, Vector3(0.12, 0.12, HALF * 2.0), Vector3(s * (HALF - 0.06), 2.7, 0.0), steel)
	# Side rails: top and mid bars with mesh infill.
	for sx in [-1.0, 1.0]:
		var x: float = sx * (HALF - 0.05)
		_box(_vis, Vector3(0.07, 0.07, HALF * 2.0), Vector3(x, GATE_H, 0.0), steel)
		_box(_vis, Vector3(0.05, 0.05, HALF * 2.0), Vector3(x, GATE_H * 0.5, 0.0), steel)
		for k in 11:
			var z := -HALF + 0.24 + float(k) * 0.234
			_box(_vis, Vector3(0.025, GATE_H, 0.025), Vector3(x, GATE_H * 0.5, z), steel)
	_gate_s_vis = _gate(_vis, HALF - 0.05, steel, hazard)
	_gate_n_vis = _gate(_vis, -(HALF - 0.05), steel, hazard)
	# Control box with a status lamp, and a caged work light under the top frame.
	_box(_vis, Vector3(0.1, 0.42, 0.26), Vector3(HALF - 0.14, 1.25, HALF - 0.5), steel)
	_sphere(_vis, 0.045, Vector3(HALF - 0.2, 1.36, HALF - 0.5), _status_mat)
	_box(_vis, Vector3(0.5, 0.08, 0.22), Vector3(0.0, 2.6, 0.0), _lamp_mat)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.64)
	lamp.light_energy = 1.5
	lamp.omni_range = 9.0
	lamp.omni_attenuation = 0.6
	lamp.position = Vector3(0.0, 2.3, 0.0)
	_vis.add_child(lamp)
	# Amber beacon on the frame: marks the lift from across the yard.
	var beacon := StandardMaterial3D.new()
	beacon.albedo_color = Color(1.0, 0.6, 0.15)
	beacon.emission_enabled = true
	beacon.emission = Color(1.0, 0.55, 0.12)
	beacon.emission_energy_multiplier = 4.0
	_sphere(_vis, 0.11, Vector3(HALF - 0.06, 2.86, HALF - 0.06), beacon)
	# Guide shoes riding the rails.
	for sx in [-1.0, 1.0]:
		for sy in [0.25, 2.45]:
			_box(_vis, Vector3(0.14, 0.3, 0.16), Vector3(sx * (HALF + 0.05), sy, -(HALF - 0.1)), steel)
	_cable = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.035
	cyl.height = 1.0
	cyl.radial_segments = 24
	cyl.material = steel
	_cable.mesh = cyl
	_cable.top_level = true
	add_child(_cable)

	# --- Static: guide rails up the tower face, tie brackets, hoist head ---
	var rail_h := (top_y + 6.0) - bottom_y
	for sx in [-1.0, 1.0]:
		var rx: float = sx * (HALF + 0.2)
		_box(self, Vector3(0.16, rail_h, 0.22), Vector3(rx, bottom_y + rail_h * 0.5, -(HALF - 0.1)), steel)
		var y := bottom_y + 4.0
		while y < top_y + 5.0:
			_box(self, Vector3(0.12, 0.12, 0.5), Vector3(rx, y, -(HALF + 0.18)), steel)
			y += 7.0
	_box(self, Vector3(HALF * 2.0 + 0.9, 0.36, 0.5), Vector3(0.0, top_y + 6.0, -(HALF - 0.1)), steel)
	_box(self, Vector3(1.1, 0.8, 0.9), Vector3(0.0, top_y + 6.55, -(HALF - 0.25)), steel)
	_sphere(self, 0.16, Vector3(0.0, top_y + 7.1, -(HALF - 0.25)), mats["red_glow"])

	# --- Top landing gate across the gap in the sky-dock balustrade ---
	var landing := StaticBody3D.new()
	landing.name = "LiftLandingGate"
	landing.collision_layer = 1
	landing.collision_mask = 0
	landing.position = Vector3(0.0, top_y, -(HALF + 1.12))
	add_child(landing)
	_landing_shape = _shape(landing, Vector3(HALF * 2.0 + 0.2, 1.25, 0.1), Vector3(0.0, 0.625, 0.0))
	_landing_vis = _gate(landing, 0.0, mats["brass"], hazard)

	_curr_y = _car.position.y
	_prev_y = _curr_y
	_apply_gates()
	_place_visuals(_curr_y)


## World position of the car floor's centre (what a rider stands on). Taken from the height
## set this tick: the physics-synced body itself only reports it after the next step.
func car_origin() -> Vector3:
	return global_transform * Vector3(0.0, _curr_y, 0.0) if is_inside_tree() else position + Vector3(0.0, _curr_y, 0.0)


func is_riding() -> bool:
	return state == CLOSING or state == RISING or state == OPENING


## True while the car is on its way somewhere, with or without a rider.
func is_moving() -> bool:
	return is_riding() or state == RECALL or state == DESCENDING or state == ARRIVING


## Where to put Nocturne if a save caught him mid-ride: stepping off at the top.
func top_exit() -> Vector3:
	return global_position + Vector3(0.0, top_y + 0.1, -(HALF + 1.9))


## A saved position inside the shaft above the yard (a save taken mid-ride) maps to the top.
func safe_pos(p: Vector3) -> Vector3:
	var lx := p.x - global_position.x
	var lz := p.z - global_position.z
	if absf(lx) < HALF + 0.6 and absf(lz) < HALF + 0.6 and p.y > bottom_y + 1.0 and p.y < top_y - 0.6:
		return top_exit()
	return p


## Puts the car where the player is: at the top if he's already up on the dock.
func sync_to_player(p: Vector3) -> void:
	_checked = true
	if p.y > (bottom_y + top_y) * 0.5:
		_snap_top()
	else:
		state = BOTTOM
		_t = 0.0
		_dwell = 0.0
		_set_car_y(bottom_y + BOTTOM_LIP)
		_prev_y = _curr_y
		_gate_s_open = 1.0
		_gate_n_open = 0.0
		_landing_open = 0.0
		_apply_gates()


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


func _physics_process(dt: float) -> void:
	if _car == null:
		return
	var p := _player()
	if not _checked and p:
		sync_to_player(p.global_position)
	# The car's own position lags a tick (physics-synced body), so work from the last height set.
	var y := _curr_y
	match state:
		BOTTOM:
			if p and _can_board(p):
				_dwell += dt
			else:
				_dwell = 0.0
			if _dwell >= BOARD_DWELL:
				_begin(p)
		CLOSING:
			_t += dt
			_gate_s_open = 1.0 - clampf(_t / CLOSE_T, 0.0, 1.0)
			if _t >= CLOSE_T:
				state = RISING
				_t = 0.0
				AudioFx.play_3d(self, "gas_hiss", car_origin() + Vector3(0.0, 1.0, 0.0), -10.0, 0.55, 30.0)
		RISING:
			_t += dt
			var u := clampf(_t / RIDE_T, 0.0, 1.0)
			# Smootherstep: eases off the yard and settles gently at the dock.
			var e := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
			y = lerpf(bottom_y + BOTTOM_LIP, top_y, e)
			if u >= 1.0:
				y = top_y
				state = OPENING
				_t = 0.0
				AudioFx.play_3d(self, "reload_finish", car_origin() + Vector3(0.0, 1.0, 0.0), -3.0, 0.5, 30.0)
		OPENING:
			_t += dt
			var o := clampf(_t / OPEN_T, 0.0, 1.0)
			_gate_n_open = o
			_landing_open = o
			if _t >= OPEN_T:
				_finish(p)
		TOP:
			if p and _waiting_below(p):
				_dwell += dt
			else:
				_dwell = 0.0
			if _dwell >= RECALL_DWELL:
				state = RECALL
				_t = 0.0
				_dwell = 0.0
				AudioFx.play_3d(self, "reload_finish", car_origin() + Vector3(0.0, 1.0, -HALF), -6.0, 0.42, 30.0)
		RECALL:
			# Shut the dock landing behind the car before it leaves, so the edge isn't open.
			_t += dt
			var c := 1.0 - clampf(_t / CLOSE_T, 0.0, 1.0)
			_gate_n_open = c
			_landing_open = c
			if _t >= CLOSE_T:
				state = DESCENDING
				_t = 0.0
				AudioFx.play_3d(self, "gas_hiss", car_origin() + Vector3(0.0, 1.0, 0.0), -10.0, 0.5, 30.0)
		DESCENDING:
			_t += dt
			var u := clampf(_t / DESCEND_T, 0.0, 1.0)
			var e := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
			y = lerpf(top_y, bottom_y + BOTTOM_LIP, e)
			if u >= 1.0:
				y = bottom_y + BOTTOM_LIP
				state = ARRIVING
				_t = 0.0
				AudioFx.play_3d(self, "reload_finish", Vector3(global_position.x, y + 1.0, global_position.z), -3.0, 0.5, 30.0)
		ARRIVING:
			_t += dt
			_gate_s_open = clampf(_t / OPEN_T, 0.0, 1.0)
			if _t >= OPEN_T:
				state = BOTTOM
				_t = 0.0
				_dwell = 0.0
	_prev_y = _curr_y
	_set_car_y(y)
	_apply_gates()


func _process(_dt: float) -> void:
	if _car == null:
		return
	var f := Engine.get_physics_interpolation_fraction()
	_place_visuals(lerpf(_prev_y, _curr_y, f))
	var riding := is_moving()
	_status_mat.emission = Color(1.0, 0.62, 0.18) if riding else (Color(0.3, 1.0, 0.5) if state == BOTTOM else Color(0.5, 0.5, 0.55))
	_status_mat.albedo_color = _status_mat.emission


func _can_board(p: Node3D) -> bool:
	if bool(p.get("dead")) or (p.has_method("is_leaping") and bool(p.call("is_leaping"))):
		return false
	var c := car_origin()
	var d := p.global_position - c
	return absf(d.x) < HALF - 0.3 and absf(d.z) < HALF - 0.3 and d.y > -0.3 and d.y < 0.7


## He's back down in the yard, near the foot of the lift, with the car up at the dock.
func _waiting_below(p: Node3D) -> bool:
	if bool(p.get("dead")):
		return false
	var d := p.global_position - global_position
	return p.global_position.y < bottom_y + 2.5 and Vector2(d.x, d.z).length() < CALL_RADIUS


func _begin(p: Node3D) -> void:
	state = CLOSING
	_t = 0.0
	_dwell = 0.0
	if p and p.has_method("begin_ride"):
		p.call("begin_ride", self)
	AudioFx.play_3d(self, "reload_finish", car_origin() + Vector3(0.0, 1.0, HALF), -2.0, 0.42, 30.0)
	ride_started.emit()


func _finish(p: Node3D) -> void:
	state = TOP
	_t = 0.0
	if p and p.has_method("end_ride"):
		p.call("end_ride")
	ride_finished.emit()


func _snap_top() -> void:
	state = TOP
	_t = 0.0
	_set_car_y(top_y)
	_prev_y = _curr_y
	_gate_s_open = 0.0
	_gate_n_open = 1.0
	_landing_open = 1.0
	_apply_gates()
	_place_visuals(_curr_y)


func _set_car_y(y: float) -> void:
	_car.position.y = y
	_curr_y = y


func _apply_gates() -> void:
	_gate_s_shape.disabled = _gate_s_open > 0.5
	_gate_n_shape.disabled = _gate_n_open > 0.5
	_landing_shape.disabled = _landing_open > 0.5
	_gate_s_vis.position.y = _gate_s_open * GATE_LIFT
	_gate_n_vis.position.y = _gate_n_open * GATE_LIFT
	_landing_vis.position.y = _landing_open * GATE_LIFT


func _place_visuals(y: float) -> void:
	# Both nodes are top_level, so their transforms are already in world space.
	var c := global_position if is_inside_tree() else position
	_vis.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, y, c.z))
	var top_pt := top_y + 6.0
	var bot_pt := y + 2.72
	var len := maxf(0.05, top_pt - bot_pt)
	_cable.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, len, 1.0)), Vector3(c.x, bot_pt + len * 0.5, c.z))


## A freight gate: vertical bars between two rails. It lifts straight up to open.
func _gate(parent: Node3D, z: float, bar_mat: Material, rail_mat: Material) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	var holder := Node3D.new()
	holder.position = Vector3(0.0, 0.0, z)
	g.add_child(holder)
	_box(holder, Vector3(HALF * 2.0 - 0.14, 0.08, 0.06), Vector3(0.0, GATE_H - 0.04, 0.0), rail_mat)
	_box(holder, Vector3(HALF * 2.0 - 0.14, 0.08, 0.06), Vector3(0.0, 0.12, 0.0), rail_mat)
	var n := 12
	for k in n:
		var x := -HALF + 0.17 + float(k) * (HALF * 2.0 - 0.34) / float(n - 1)
		_box(holder, Vector3(0.025, GATE_H - 0.12, 0.025), Vector3(x, GATE_H * 0.5 + 0.02, 0.0), bar_mat)
	return g


func _shape(body: CollisionObject3D, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)
	return cs


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	parent.add_child(mi)
	return mi
