extends RefCounted

## Reads the meshes the live main scene already built. Does not spawn a second gun.


static func inspect(root: Node) -> Dictionary:
	var player := _find_group(root, "player")
	var gun: Node = player.get_node_or_null("Body/Gun") if player else null
	var gun_rows := _walk(gun) if gun else []
	var muzzle: Node3D = null
	if gun:
		muzzle = gun.get_node_or_null("Muzzle") as Node3D
	var barrel_z := _barrel_center_z(gun)
	var muzzle_z := 0.0
	if muzzle:
		muzzle_z = muzzle.position.z
	var enemy := _living_enemy(root)
	var enemy_gun: Node = _find_gun(enemy) if enemy else null
	var enemy_rows := _walk(enemy_gun) if enemy_gun else []
	var body_rows := _walk(enemy.get_node_or_null("Visual")) if enemy else []
	var floor_ok := _has_authored_floor(root)
	var wall_ok := _has_authored_wall(root)
	var msaa := int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0))
	var cam_offset := Vector3.ZERO
	var body_ok := false
	if player and player.has_method("_apply_view"):
		player._apply_view()
	if player and player.get_node_or_null("Camera3D"):
		cam_offset = player.get_node("Camera3D").global_position - player.global_position
		cam_offset.y = 0.0
	body_ok = _has_body_mesh(player.get_node_or_null("Body") if player else null)
	var lit_ok := _lit_characters(player, enemy) and _shadow_key(root) and _bullet_visible(enemy)
	var gun_ok: bool = _matte_weapon(gun_rows) and _has_cylinder(gun_rows) and _has_grip(gun) and muzzle_z < barrel_z - 0.01
	var enemy_ok: bool = enemy_gun != null and _matte_weapon(enemy_rows) and _has_cylinder(enemy_rows)
	var curves_ok := _curves_dense(body_rows) and _curves_dense(gun_rows) and _curves_dense(enemy_rows)
	return {
		"third_person": cam_offset.length() > 1.6 and body_ok,
		"cam_back": cam_offset.length(),
		"body": body_ok,
		"lit": lit_ok,
		"muzzle_z": muzzle_z,
		"barrel_z": barrel_z,
		"muzzle_ahead": muzzle_z < barrel_z - 0.01,
		"gun": gun_rows,
		"gun_ok": gun_ok,
		"enemy_weapon": enemy_rows,
		"enemy_weapon_ok": enemy_ok,
		"body_curves_ok": _curves_dense(body_rows),
		"curves_ok": curves_ok,
		"floor_shader": floor_ok,
		"wall_authored": wall_ok,
		"msaa_3d": msaa,
		"msaa_on": msaa > 0,
		"pass": gun_ok and enemy_ok and curves_ok and floor_ok and wall_ok and msaa > 0 and cam_offset.length() > 1.6 and body_ok and lit_ok,
	}


static func _living_enemy(root: Node) -> Node:
	return _find_group(root, "enemy")


static func _find_group(node: Node, group_name: String) -> Node:
	if node.is_in_group(group_name) and not bool(node.get("dead")):
		return node
	for child in node.get_children():
		var found := _find_group(child, group_name)
		if found:
			return found
	return null


static func _find_gun(enemy: Node) -> Node:
	var visual := enemy.get_node_or_null("Visual")
	if visual:
		return visual.get_node_or_null("Gun")
	return null


static func _walk(node: Node) -> Array:
	var rows: Array = []
	if node == null:
		return rows
	if node is MeshInstance3D:
		rows.append(_surface(node))
	for child in node.get_children():
		rows.append_array(_walk(child))
	return rows


static func _surface(mi: MeshInstance3D) -> Dictionary:
	var mat: Material = mi.get_active_material(0)
	if mat == null and mi.mesh:
		mat = mi.mesh.surface_get_material(0)
	var rough := -1.0
	var metal := -1.0
	var emission := 0.0
	var kind := "none"
	var is_lens := false
	if mat is StandardMaterial3D:
		var standard := mat as StandardMaterial3D
		kind = "standard"
		# Glasses / goggle lenses are meant to be glossy (EnemyTex.lens: rim-lit, specular 0.8).
		is_lens = standard.rim_enabled and standard.metallic_specular >= 0.8 and standard.roughness < 0.3
		rough = standard.roughness
		metal = standard.metallic
		emission = standard.emission_energy_multiplier if standard.emission_enabled else 0.0
	elif mat is ShaderMaterial:
		kind = "shader"
	var mesh_type := ""
	var segs := -1
	if mi.mesh:
		mesh_type = mi.mesh.get_class()
		if mi.mesh is SphereMesh:
			segs = (mi.mesh as SphereMesh).radial_segments
		elif mi.mesh is CapsuleMesh:
			segs = (mi.mesh as CapsuleMesh).radial_segments
		elif mi.mesh is CylinderMesh:
			segs = (mi.mesh as CylinderMesh).radial_segments
	var ext := Vector3.ZERO
	if mi.mesh:
		ext = mi.mesh.get_aabb().size * mi.scale.abs()
	return {
		"name": mi.name,
		"mesh": mesh_type,
		"merged": mi.mesh is ArrayMesh and str(mi.name).begins_with("Kit"),
		# Small trim (lenses, indicator LEDs, cables) is exempt from the matte / dense-curve rules.
		"detail": is_lens or ext.length() < 0.06 or minf(ext.x, minf(ext.y, ext.z)) < 0.015,
		"segments": segs,
		"material": kind,
		"roughness": rough,
		"metallic": metal,
		"emission": emission,
	}


## Characters and guns read as matte / satin. Armour shells sit at ~0.6 by design.
const MATTE_MIN := 0.55


static func _matte_weapon(rows: Array) -> bool:
	if rows.is_empty():
		return false
	for row in rows:
		if bool(row.detail):
			continue
		if float(row.roughness) < MATTE_MIN:
			return false
		if float(row.emission) > 0.35:
			return false
	return true


static func _has_cylinder(rows: Array) -> bool:
	var boxes := 0
	var cylinders := 0
	var merged := false
	for row in rows:
		if bool(row.merged):
			# Enemy kit is merged into one mesh per material at configure(); the
			# primitives are no longer separate nodes to count.
			merged = true
		if str(row.mesh) == "BoxMesh":
			boxes += 1
		if str(row.mesh) == "CylinderMesh":
			cylinders += 1
			if int(row.segments) < 24 and not bool(row.detail):
				return false
	return merged or (cylinders > 0 and boxes > 0)


static func _has_grip(gun: Node) -> bool:
	for child in gun.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var size: Vector3 = (child.mesh as BoxMesh).size
			if size.y > size.z and size.y > size.x:
				return true
	return false


static func _barrel_center_z(gun: Node) -> float:
	if gun == null:
		return 0.0
	for child in gun.get_children():
		if child is MeshInstance3D and child.mesh is CylinderMesh:
			return child.position.z
	return 0.0


static func _curves_dense(rows: Array) -> bool:
	for row in rows:
		if bool(row.detail):
			continue
		var mesh := str(row.mesh)
		var segs := int(row.segments)
		if mesh == "SphereMesh" and segs < 32:
			return false
		if (mesh == "CapsuleMesh" or mesh == "CylinderMesh") and segs < 24:
			return false
	return true


static func _has_authored_floor(root: Node) -> bool:
	return _find_floor(root)


static func _has_body_mesh(body: Node) -> bool:
	if body == null:
		return false
	return not _walk(body).is_empty()


static func _shadow_key(node: Node) -> bool:
	if node is DirectionalLight3D and (node as DirectionalLight3D).shadow_enabled:
		return true
	for child in node.get_children():
		if _shadow_key(child):
			return true
	return false


static func _lit_characters(player: Node, enemy: Node) -> bool:
	var rows: Array = []
	if player:
		rows.append_array(_walk(player.get_node_or_null("Body")))
	if enemy:
		rows.append_array(_walk(enemy.get_node_or_null("Visual")))
	if rows.is_empty():
		return false
	var metal := false
	for row in rows:
		if str(row.material) == "shader":
			return false
		if bool(row.detail):
			continue
		if float(row.roughness) < MATTE_MIN:
			return false
		if float(row.metallic) > 0.2 and float(row.roughness) >= MATTE_MIN:
			metal = true
		if float(row.metallic) > 0.2 and str(row.mesh) == "CapsuleMesh":
			return false
	return metal


static func _bullet_visible(enemy: Node) -> bool:
	if enemy == null:
		return false
	var from: Vector3 = enemy.global_position + Vector3(0, 1.2, 0)
	Bullet.spawn(from, from + Vector3(0, 0, 4), 1.0, enemy)
	var world := enemy.get_tree().root if enemy.get_tree() else enemy.get_parent()
	for child in world.get_children():
		if child is Bullet and not _walk(child).is_empty():
			return true
	return false


static func _is_floor_mesh(mesh: Mesh) -> bool:
	if mesh is PlaneMesh:
		return true
	if mesh is BoxMesh:
		var sz: Vector3 = (mesh as BoxMesh).size
		return sz.y <= 0.6 and sz.x >= 8.0 and sz.z >= 8.0
	return false


static func _find_floor(node: Node) -> bool:
	if node is MeshInstance3D and _is_floor_mesh((node as MeshInstance3D).mesh):
		var mat: Material = (node as MeshInstance3D).get_active_material(0)
		if mat == null:
			mat = (node as MeshInstance3D).mesh.surface_get_material(0)
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).roughness >= 0.7 and not (mat as StandardMaterial3D).emission_enabled:
			return true
	for child in node.get_children():
		if _find_floor(child):
			return true
	return false


static func _has_authored_wall(root: Node) -> bool:
	return _find_wall(root)


static func _find_wall(node: Node) -> bool:
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		if mesh is BoxMesh:
			var size: Vector3 = (mesh as BoxMesh).size
			if size.y > 2.0 and (size.x > 10.0 or size.z > 10.0):
				var mat: Material = (node as MeshInstance3D).get_active_material(0)
				if mat == null:
					mat = mesh.surface_get_material(0)
				if mat is StandardMaterial3D and (mat as StandardMaterial3D).roughness >= 0.7:
					return true
	for child in node.get_children():
		if _find_wall(child):
			return true
	return false
