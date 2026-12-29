extends Node
## What each part of the ride costs the graphics card. -- --at=69 [--turn=yaw,pitch]  Run alone, with --disable-vsync --fixed-fps 4.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()


func cost(n := 36) -> float:
	var vp := get_viewport().get_viewport_rid()
	for i in 6:
		await get_tree().process_frame
	var all: Array[float] = []
	for i in n:
		await get_tree().process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	all.sort()
	return all[n / 2]


## Everything drawn, gathered by the shader that draws it.
func kinds(root: Node) -> Dictionary:
	var out := {}
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var m: Material = g.material_override
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = g.mesh
			if m == null and mesh and mesh.get_surface_count() > 0:
				m = g.get_active_material(0)
		elif g is MultiMeshInstance3D and g.multimesh:
			mesh = g.multimesh.mesh
			if m == null and mesh and mesh.get_surface_count() > 0:
				m = mesh.surface_get_material(0)
		var n := "plain"
		if m is ShaderMaterial and m.shader:
			n = (m as ShaderMaterial).shader.resource_path.get_file()
		out.get_or_add(n, []).append(g)
	return out


func run() -> void:
	Dev.skip_intro = true
	var stop := 69.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			stop = float(a.trim_prefix("--at="))
	Game.save_path = "user://test_cost.save"
	Game.settings_path = "user://test_cost.settings"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.goto_chapter(&"arrival", &"")
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	while Game.level.clock < stop:
		await get_tree().process_frame
	get_tree().paused = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var whole := await cost(60)
	print("COST everything %.2f ms at %s" % [whole, get_viewport().get_visible_rect().size])
	var rows: Array = []
	var all := kinds(Game.level)
	for k: String in (all if not "--trees" in OS.get_cmdline_user_args() else {}):
		var seen: Array = all[k].filter(func(g: GeometryInstance3D) -> bool: return g.visible)
		for g: GeometryInstance3D in seen:
			g.visible = false
		rows.append([whole - await cost(16), "%s (%d)" % [k, seen.size()]])
		for g: GeometryInstance3D in seen:
			g.visible = true
	var env: Environment = (Game.level.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	if "--trees" in OS.get_cmdline_user_args():
		rows.clear()
		var woods: Array = all["forest.gdshader"]
		var near := woods.filter(func(g: GeometryInstance3D) -> bool: return g.visibility_range_end > 0.0)
		var far := woods.filter(func(g: GeometryInstance3D) -> bool: return g.visibility_range_begin > 0.0)
		for s: float in [1.0, 0.4]:
			get_viewport().scaling_3d_scale = s * 0.75
			whole = await cost(30)
			for set_: Array in [["near trees", near], ["far trees", far]]:
				for g: GeometryInstance3D in set_[1]:
					g.visible = false
				rows.append([whole - await cost(24), "%s at scale %.1f (%d) of %.1f" % [set_[0], s, set_[1].size(), whole]])
				for g: GeometryInstance3D in set_[1]:
					g.visible = true
		for r: Array in rows:
			print("COST %5.2f ms  %s" % r)
		get_tree().quit()
		return
	for p: Array in [["ssao_enabled", false], ["volumetric_fog_enabled", false], ["glow_enabled", false], ["ssr_enabled", false], ["fog_enabled", false]]:
		var was: Variant = env.get(p[0])
		env.set(p[0], p[1])
		rows.append([whole - await cost(16), p[0]])
		env.set(p[0], was)
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	rows.append([whole - await cost(16), "sky reflections made bit by bit"])
	env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	for l: Light3D in Game.level.find_children("*", "Light3D", true, false):
		if l.shadow_enabled:
			l.shadow_enabled = false
			rows.append([whole - await cost(16), "shadow of %s" % l.name])
			l.shadow_enabled = true
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows.slice(0, 22):
		print("COST %5.2f ms  %s" % [r[0], r[1]])
	print("COST everything again %.2f ms" % await cost(60))
	get_tree().quit()
