extends Node3D
## Pushes a knight-sized body along every road and says what stands in its way. Headless, a few seconds.


func _ready() -> void:
	var land := Atarax.new(true)
	add_child(land)
	land.harden()
	for i in 4:
		await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.35
	var bad := 0
	var to: Vector3 = land.bridge_at(0.03)
	var hub := land.place(&"ironskeep")
	land.roads["to the bridge"] = {"line": [[hub.x, hub.z], [lerpf(hub.x, to.x, 0.5), lerpf(hub.z, to.z, 0.5)], [lerpf(hub.x, to.x, 0.9), lerpf(hub.z, to.z, 0.9)]]}
	land.roads.erase("causeway")  # drawn across the air; the bridge goes straight
	for road: String in land.roads:
		var line: Array = land.roads[road].line
		var last := Vector3.INF
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1])
			var b := Vector2(line[i + 1][0], line[i + 1][1])
			for t: float in [0.0, 0.25, 0.5, 0.75]:
				var p := a.lerp(b, t)
				var at := Vector3(p.x, land.height_at(p.x, p.y) + 1.2, p.y)
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cap
				q.transform.origin = at
				for hit in space.intersect_shape(q, 3):
					if at.distance_to(last) < 6.0:
						continue
					last = at
					bad += 1
					var body: Node3D = hit.collider
					print("FAIL %s blocked at %s by a body at %s, its part %d" % [road, at.snappedf(0.1), body.global_position.snappedf(0.1), hit.shape])
				var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 30, 0), at - Vector3(0, 30, 0)))
				if down.is_empty() or absf(down.position.y - at.y + 1.2) > 0.35:
					if at.distance_to(last) > 6.0:
						last = at
						bad += 1
						print("FAIL %s at %s: something overhead or no ground (%s)" % [road, at.snappedf(0.1), down.get("position", "none")])
	print("%s roads: %d places blocked" % ["PASS" if bad == 0 else "FAIL", bad])
	get_tree().quit()
