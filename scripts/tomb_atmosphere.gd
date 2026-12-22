extends Node

## Mission 04: blends the open moonlit field into the sealed, soul-lit tomb as Nocturne
## walks down the mausoleum stair, then warms the air as he nears the Warden's arena.

const SURFACE := {"amb": Color(0.40, 0.47, 0.66), "amb_e": 1.15, "fog": Color(0.17, 0.22, 0.33), "fog_d": 0.010}
const TOMB := {"amb": Color(0.50, 0.56, 0.58), "amb_e": 2.0, "fog": Color(0.08, 0.14, 0.15), "fog_d": 0.012}
const ARENA := {"amb": Color(0.62, 0.50, 0.45), "amb_e": 2.2, "fog": Color(0.24, 0.11, 0.07), "fog_d": 0.009}

var env: Environment
var moon: DirectionalLight3D
var moon_energy := 1.0
var disk: MeshInstance3D
var arena_z := -138.0
## The tomb has far more torches than the renderer will draw at once, so only near ones burn.
const LIGHT_NEAR := 48.0
const LIGHT_FAR := 64.0
var _lights: Array[OmniLight3D] = []
var _energy: Array[float] = []
var _surface: Array[Node3D] = []


func _ready() -> void:
	# After the level has finished building.
	_gather.call_deferred()


func _gather() -> void:
	for nm in ["Horizon", "Grass"]:
		var n3 := get_parent().find_child(nm, true, false) as Node3D
		if n3:
			_surface.append(n3)
	for n in get_parent().find_children("*", "OmniLight3D", true, false):
		var l := n as OmniLight3D
		_lights.append(l)
		_energy.append(l.light_energy)


func _tend_lights(p: Vector3) -> void:
	for i in _lights.size():
		var l := _lights[i]
		if not is_instance_valid(l):
			continue
		var d := l.global_position - p
		# Floors hide each other, so height counts for more.
		d.y *= 1.6
		var k := 1.0 - smoothstep(LIGHT_NEAR, LIGHT_FAR, d.length())
		l.visible = k > 0.0
		l.light_energy = _energy[i] * k


func _process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or env == null:
		return
	_tend_lights(p.global_position)
	var y := p.global_position.y
	for n in _surface:
		n.visible = y > -3.0
	var under := smoothstep(1.5, 10.0, -y)
	var deep := smoothstep(-arena_z - 12.0, -arena_z + 6.0, -p.global_position.z) * under
	var amb: Color = (SURFACE["amb"] as Color).lerp(TOMB["amb"] as Color, under).lerp(ARENA["amb"] as Color, deep)
	var fog: Color = (SURFACE["fog"] as Color).lerp(TOMB["fog"] as Color, under).lerp(ARENA["fog"] as Color, deep)
	env.ambient_light_color = amb
	env.ambient_light_energy = lerpf(lerpf(float(SURFACE["amb_e"]), float(TOMB["amb_e"]), under), float(ARENA["amb_e"]), deep)
	env.fog_light_color = fog
	env.fog_density = lerpf(lerpf(float(SURFACE["fog_d"]), float(TOMB["fog_d"]), under), float(ARENA["fog_d"]), deep)
	if disk and moon:
		# Ride along at the edge of view, so the moon never shifts or clips.
		disk.global_position = Vector3(p.global_position.x, 0.0, p.global_position.z) + moon.global_transform.basis.z * 150.0
		disk.visible = under < 0.5
	if moon:
		moon.light_energy = moon_energy * (1.0 - under)
		moon.visible = under < 0.99
