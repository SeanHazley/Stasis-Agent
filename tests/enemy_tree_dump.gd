extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := load("res://scenes/enemy.tscn") as PackedScene
	for k in ["rifleman", "rifleman", "rifleman", "rifleman", "rifleman", "rifleman", "breacher", "breacher", "marksman", "grenadier", "juggernaut", "juggernaut"]:
		var e := scene.instantiate()
		var tb := Time.get_ticks_usec()
		root.add_child(e)
		print("TREE build %s took %.2f ms" % [k, float(Time.get_ticks_usec() - tb) / 1000.0])
		var t0 := Time.get_ticks_usec()
		e.call("configure", 2, false, k)
		print("TREE configure %s took %.2f ms" % [k, float(Time.get_ticks_usec() - t0) / 1000.0])
		await process_frame
		var mis := e.find_children("*", "MeshInstance3D", true, false)
		var by_parent := {}
		var tris := 0
		var surfaces := 0
		var shadow_on := 0
		for m in mis:
			var mi := m as MeshInstance3D
			var par := str(mi.get_parent().name)
			by_parent[par] = int(by_parent.get(par, 0)) + 1
			if mi.mesh:
				surfaces += mi.mesh.get_surface_count()
				for si in mi.mesh.get_surface_count():
					var arr := mi.mesh.surface_get_arrays(si)
					var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
					var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					tris += (idx.size() if idx.size() > 0 else verts.size()) / 3
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadow_on += 1
		print("TREE %s meshes=%d surfaces=%d tris=%d shadow_casters=%d nodes=%d" % [k, mis.size(), surfaces, tris, shadow_on, e.find_children("*", "", true, false).size()])
		var keys := by_parent.keys()
		keys.sort_custom(func(a, b): return int(by_parent[a]) > int(by_parent[b]))
		for p in keys.slice(0, 30):
			print("   %-28s %d" % [p, by_parent[p]])
		var metas := {}
		for m in mis:
			for mk in (m as Node).get_meta_list():
				metas[mk] = int(metas.get(mk, 0)) + 1
		print("   metas ", metas)
		e.queue_free()
	quit(0)
