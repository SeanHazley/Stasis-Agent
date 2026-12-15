@tool
class_name DirectorSand
extends Node3D

## Reusable in-game 3D character for Director Sand (built on PropUtil + HumanMesh).

var parts: Dictionary = {}


func _ready() -> void:
	rebuild_model()


func rebuild_model() -> void:
	var existing := get_node_or_null("Body")
	if existing != null:
		remove_child(existing)
		existing.queue_free()
	var body := Node3D.new()
	body.name = "Body"
	add_child(body)
	parts = PropUtil.build_director_sand_body(body)
