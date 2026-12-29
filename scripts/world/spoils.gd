## What can be carried away from the slain, as something to look at.
class_name Spoils
extends RefCounted


static func make(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.rotation.y = randf() * TAU
	match id:
		&"serpent_scales":
			for i in 5:
				var f := MeshForge.new()
				f.color = Color(0.10, 0.11, 0.06)
				f.add_stone(Vector3.ZERO, Vector3(0.30, 0.03, 0.36), i)
				var mi := MeshInstance3D.new()
				var m := StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = true
				m.roughness = 0.22
				m.metallic = 0.35
				mi.mesh = f.commit(m)
				mi.position = Vector3(sin(i * 2.4) * 0.16, i * 0.035 - 0.15, cos(i * 2.4) * 0.16)
				mi.rotation = Vector3(0.16 * sin(i), i * 1.3, 0.14 * cos(i))
				n.add_child(mi)
		&"serpent_fang":
			var t := Tendril.new()
			var pts: Array[Vector3] = []
			for i in 11:
				var k := i / 10.0
				pts.append(Vector3(k * k * 0.16, 0.55 * k - 0.15, 0))
			t.points = pts
			t.thick = 0.062
			t.tip = 0.003
			t.rebuild()
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.72, 0.64, 0.45)
			m.roughness = 0.25
			t.material_override = m
			n.add_child(t)
		&"venom_sac":
			var mi := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.13
			s.height = 0.30
			s.material = Atarax._material("venom")
			mi.mesh = s
			n.add_child(mi)
	return n
