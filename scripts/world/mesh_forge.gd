## Triangle builder for gothic kit meshes. Distances are metres.
class_name MeshForge
extends RefCounted

var color: Color = Color.WHITE

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _c := PackedColorArray()


static func hash01(i: int) -> float:
	var x: int = i * 1103515245 + 12345
	x = (x ^ (x >> 16)) & 2147483647
	return float(x % 10000) / 9999.0


func vertex_count() -> int:
	return _p.size()


func commit(material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _p.is_empty():
		return mesh
	_wind()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _p
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _c
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var tool := SurfaceTool.new()
	tool.create_from(mesh, 0)
	tool.generate_tangents()
	var out := tool.commit()
	out.surface_set_material(0, material)
	return out


## Godot draws clockwise faces. Order each triangle so its front agrees with its normals.
func _wind() -> void:
	for i in range(0, _p.size() - 2, 3):
		var face := (_p[i + 1] - _p[i]).cross(_p[i + 2] - _p[i])
		if face.dot(_n[i] + _n[i + 1] + _n[i + 2]) > 0.0:
			var p := _p[i + 1]
			_p[i + 1] = _p[i + 2]
			_p[i + 2] = p
			var n := _n[i + 1]
			_n[i + 1] = _n[i + 2]
			_n[i + 2] = n
			var uv := _uv[i + 1]
			_uv[i + 1] = _uv[i + 2]
			_uv[i + 2] = uv
			var c := _c[i + 1]
			_c[i + 1] = _c[i + 2]
			_c[i + 2] = c


func add_tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3 = Vector3.ZERO, nb: Vector3 = Vector3.ZERO, nc: Vector3 = Vector3.ZERO) -> void:
	if na.length_squared() < 1e-12 and nb.length_squared() < 1e-12:
		var face := (b - a).cross(c - a)
		if face.length_squared() < 1e-12:
			return
		var fn := face.normalized()
		na = fn
		nb = fn
		nc = fn
	_push(a, na, _auto_uv(a))
	_push(b, nb, _auto_uv(b))
	_push(c, nc, _auto_uv(c))


func add_quad_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	var face := (b - a).cross(c - a)
	if face.length_squared() < 1e-12:
		face = Vector3.UP
	var fn := face.normalized()
	_push(a, fn, u0)
	_push(b, fn, u1)
	_push(c, fn, u2)
	_push(a, fn, u0)
	_push(c, fn, u2)
	_push(d, fn, u3)


func add_box(center: Vector3, size: Vector3) -> void:
	add_stone(center, size, 1)


func add_stone(center: Vector3, size: Vector3, seed: int) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var raw: Array[Vector3] = [
		Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz),
		Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
	]
	var chip := minf(minf(hx, hy), hz) * 0.28
	var corners: Array[Vector3] = []
	for i in 8:
		var pull := chip * (0.08 + hash01(seed * 17 + i * 29) * 0.55)
		if hash01(seed * 5 + i * 13) > 0.78:
			pull += chip * 0.95
		var dir := raw[i]
		var n := dir.normalized() if dir.length_squared() > 1e-8 else Vector3.UP
		corners.append(center + dir - n * pull)
	var faces: Array = [
		[4, 5, 6, 7, Vector3.UP],
		[0, 3, 2, 1, Vector3.DOWN],
		[1, 2, 6, 5, Vector3.RIGHT],
		[4, 7, 3, 0, Vector3.LEFT],
		[3, 7, 6, 2, Vector3.BACK],
		[0, 1, 5, 4, Vector3.FORWARD],
	]
	for face_i in faces.size():
		var f: Array = faces[face_i]
		var expect: Vector3 = f[4]
		var a: Vector3 = corners[int(f[0])]
		var b: Vector3 = corners[int(f[1])]
		var c: Vector3 = corners[int(f[2])]
		var d: Vector3 = corners[int(f[3])]
		var wound := (b - a).cross(c - a)
		if wound.dot(expect) < 0.0:
			var swap := b
			b = d
			d = swap
		var bump := (hash01(seed * 41 + face_i * 7) - 0.45) * minf(chip, 0.02)
		var mid := (a + b + c + d) * 0.25 + expect * bump
		add_tri(a, b, mid)
		add_tri(b, c, mid)
		add_tri(c, d, mid)
		add_tri(d, a, mid)


func add_cylinder(a: Vector3, b: Vector3, radius_a: float, radius_b: float, sides: int, jitter: float = 0.0, seed: int = 0) -> void:
	var axis := b - a
	var length := axis.length()
	if length < 1e-5:
		return
	var frame := _frame_y(axis / length)
	var rings := 4 if jitter > 0.0 else 2
	var rows: Array = []
	for r in rings:
		var t := float(r) / float(rings - 1)
		var rad := lerpf(radius_a, radius_b, t)
		var row: Array[Vector3] = []
		var nrow: Array[Vector3] = []
		for s in sides:
			var ang := TAU * float(s) / float(sides)
			var wave := 1.0 + jitter * sin(ang * 3.0 + t * 9.0 + float(seed)) * 0.35
			wave += jitter * (hash01(seed + r * 19 + s) - 0.5) * 0.5
			var local := Vector3(cos(ang) * rad * wave, t * length, sin(ang) * rad * wave)
			var p: Vector3 = a + frame * local
			var lateral := Vector3(cos(ang), 0.0, sin(ang))
			var nr: Vector3 = (frame * lateral).normalized()
			row.append(p)
			nrow.append(nr)
		rows.append(row)
		rows.append(nrow)
	for r in rings - 1:
		var row_a: Array = rows[r * 2]
		var nrm_a: Array = rows[r * 2 + 1]
		var row_b: Array = rows[(r + 1) * 2]
		var nrm_b: Array = rows[(r + 1) * 2 + 1]
		for s in sides:
			var s2 := (s + 1) % sides
			add_tri(row_a[s], row_b[s], row_b[s2], nrm_a[s], nrm_b[s], nrm_b[s2])
			add_tri(row_a[s], row_b[s2], row_a[s2], nrm_a[s], nrm_b[s2], nrm_a[s2])
	if radius_a > 0.004:
		_fan(a, frame, radius_a, sides, true)
	if radius_b > 0.004:
		_fan(b, frame, radius_b, sides, false)


func add_ellipsoid(center: Vector3, radii: Vector3, seg: int, rings: int) -> void:
	var rows_p: Array = []
	var rows_n: Array = []
	for r in rings + 1:
		var v := float(r) / float(rings)
		var phi := lerpf(-PI * 0.5, PI * 0.5, v)
		var cp := cos(phi)
		var sp := sin(phi)
		var row_p: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		for s in seg:
			var th := TAU * float(s) / float(seg)
			var nrm := Vector3(cos(th) * cp, sp, sin(th) * cp)
			row_p.append(center + Vector3(nrm.x * radii.x, nrm.y * radii.y, nrm.z * radii.z))
			row_n.append(nrm.normalized())
		rows_p.append(row_p)
		rows_n.append(row_n)
	for r in rings:
		for s in seg:
			var s2 := (s + 1) % seg
			var a: Vector3 = rows_p[r][s]
			var b: Vector3 = rows_p[r][s2]
			var c: Vector3 = rows_p[r + 1][s2]
			var d: Vector3 = rows_p[r + 1][s]
			var na: Vector3 = rows_n[r][s]
			var nb: Vector3 = rows_n[r][s2]
			var nc: Vector3 = rows_n[r + 1][s2]
			var nd: Vector3 = rows_n[r + 1][s]
			if a.distance_squared_to(b) < 1e-8:
				add_tri(a, c, d, na, nc, nd)
			elif c.distance_squared_to(d) < 1e-8:
				add_tri(a, b, c, na, nb, nc)
			else:
				add_tri(a, b, c, na, nb, nc)
				add_tri(a, c, d, na, nc, nd)


func add_lathe(profile: PackedVector2Array, sides: int, jitter: float = 0.0, seed: int = 0) -> void:
	if profile.size() < 2:
		return
	var normals := _profile_normals(profile)
	var rows_p: Array = []
	var rows_n: Array = []
	for i in profile.size():
		var row_p: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		for s in sides:
			var ang := TAU * float(s) / float(sides)
			var wave := 1.0
			if jitter > 0.0:
				wave += jitter * sin(ang * 4.0 + profile[i].y * 2.5) 
				wave += jitter * 0.35 * sin(ang * float(3 + (seed % 3)) + float(seed))
				if hash01(seed * 9 + int(profile[i].y * 10.0)) > 0.92 and absf(ang - float(seed % 5)) < 0.7:
					wave -= jitter * 1.4
			var rad := maxf(profile[i].x * wave, 0.0)
			var n2: Vector2 = normals[i]
			row_p.append(Vector3(cos(ang) * rad, profile[i].y, sin(ang) * rad))
			row_n.append(Vector3(cos(ang) * n2.x, n2.y, sin(ang) * n2.x).normalized())
		rows_p.append(row_p)
		rows_n.append(row_n)
	for i in profile.size() - 1:
		for s in sides:
			var s2 := (s + 1) % sides
			add_tri(rows_p[i][s], rows_p[i + 1][s], rows_p[i + 1][s2], rows_n[i][s], rows_n[i + 1][s], rows_n[i + 1][s2])
			add_tri(rows_p[i][s], rows_p[i + 1][s2], rows_p[i][s2], rows_n[i][s], rows_n[i + 1][s2], rows_n[i][s2])


func add_sweep(profile: PackedVector2Array, frames: Array, outward_hint: Vector3 = Vector3.INF) -> void:
	var rings := frames.size()
	var pn := profile.size()
	if rings < 2 or pn < 2:
		return
	var pos: Array[Vector3] = []
	pos.resize(rings * pn)
	for i in rings:
		var xf: Transform3D = frames[i]
		for j in pn:
			pos[i * pn + j] = xf * Vector3(profile[j].x, profile[j].y, 0.0)
	var acc: Array[Vector3] = []
	acc.resize(rings * pn)
	for i in acc.size():
		acc[i] = Vector3.ZERO
	var flip := false
	var tested := false
	for i in rings - 1:
		for j in pn - 1:
			var a := i * pn + j
			var b := a + 1
			var d := (i + 1) * pn + j
			var c := d + 1
			var face := (pos[b] - pos[a]).cross(pos[d] - pos[a])
			if not tested and outward_hint != Vector3.INF and face.length_squared() > 1e-10:
				flip = face.dot(outward_hint - pos[a]) < 0.0
				tested = true
			if flip:
				face = -face
			acc[a] += face
			acc[b] += face
			acc[c] += face
			acc[d] += face
	for i in rings - 1:
		for j in pn - 1:
			var a := i * pn + j
			var b := a + 1
			var d := (i + 1) * pn + j
			var c := d + 1
			var na := _safe(acc[a])
			var nb := _safe(acc[b])
			var nc := _safe(acc[c])
			var nd := _safe(acc[d])
			if flip:
				add_tri(pos[a], pos[d], pos[b], na, nd, nb)
				add_tri(pos[b], pos[d], pos[c], nb, nd, nc)
			else:
				add_tri(pos[a], pos[b], pos[d], na, nb, nd)
				add_tri(pos[b], pos[c], pos[d], nb, nc, nd)


func add_disc(center: Vector3, normal: Vector3, radius: float, sides: int) -> void:
	var n := _safe(normal)
	var frame := _frame_y(n)
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var p0 := center + frame * Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := center + frame * Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		add_tri(center, p0, p1, n, n, n)


static func profile_mould(scale: float) -> PackedVector2Array:
	var raw := PackedVector2Array([
		Vector2(0.00, 0.00), Vector2(0.00, 0.16), Vector2(0.04, 0.20),
		Vector2(0.07, 0.32), Vector2(0.12, 0.40), Vector2(0.17, 0.32),
		Vector2(0.20, 0.22), Vector2(0.28, 0.28), Vector2(0.38, 0.12),
		Vector2(0.42, 0.26), Vector2(0.50, 0.36), Vector2(0.58, 0.22),
		Vector2(0.66, 0.08), Vector2(0.66, 0.00),
	])
	var out := PackedVector2Array()
	for p in raw:
		out.append(p * scale)
	return out


static func profile_rib(width: float, depth: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-width, 0.0),
		Vector2(-width * 0.62, depth * 0.28),
		Vector2(-width * 0.22, depth * 0.72),
		Vector2(0.0, depth),
		Vector2(width * 0.22, depth * 0.72),
		Vector2(width * 0.62, depth * 0.28),
		Vector2(width, 0.0),
	])


static func profile_circle(radius: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		out.append(Vector2(cos(a) * radius, sin(a) * radius))
	return out


static func arch_points_2d(span: float, rise: float, per_side: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var side := maxi(per_side, 3)
	var h := maxf(rise, span * 0.18)
	if h < span * 0.48:
		var rr := h * 0.5 + (span * span) / (8.0 * h)
		var cx := span * 0.5
		var cy := h - rr
		var a0 := atan2(-cy, -cx)
		var a1 := atan2(-cy, span - cx)
		for i in side * 2 + 1:
			var a := lerpf(a0, a1, float(i) / float(side * 2))
			pts.append(Vector2(cx + cos(a) * rr, cy + sin(a) * rr))
		return pts
	var radius := (h * h) / span + span * 0.25
	var a_spring := PI
	var a_apex := atan2(h, span * 0.5 - radius)
	for i in side + 1:
		var a := lerpf(a_spring, a_apex, float(i) / float(side))
		pts.append(Vector2(radius + cos(a) * radius, sin(a) * radius))
	var c2 := span - radius
	var b_apex := atan2(h, span * 0.5 - c2)
	for i in range(1, side + 1):
		var a2 := lerpf(b_apex, 0.0, float(i) / float(side))
		pts.append(Vector2(c2 + cos(a2) * radius, sin(a2) * radius))
	return pts


static func arch_between(p0: Vector3, p1: Vector3, rise: float, per_side: int) -> PackedVector3Array:
	var flat := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var span := flat.length()
	var out := PackedVector3Array()
	if span < 0.05:
		out.append(p0)
		out.append(p1)
		return out
	var dir := flat / span
	var shape := arch_points_2d(span, rise, per_side)
	for p in shape:
		out.append(p0 + dir * p.x + Vector3.UP * p.y)
	if out.size() > 0:
		out[0] = p0
		out[out.size() - 1] = p1
	return out


static func arch_half_to(spring: Vector3, crown: Vector3, per_side: int) -> PackedVector3Array:
	var flat := Vector3(crown.x - spring.x, 0.0, crown.z - spring.z)
	var half_span := flat.length()
	var out := PackedVector3Array()
	if half_span < 0.05:
		out.append(spring)
		out.append(crown)
		return out
	var dir := flat / half_span
	var rise := maxf(crown.y - spring.y, 0.2)
	var shape := arch_points_2d(half_span * 2.0, rise, per_side)
	for p in shape:
		if p.x > half_span + 0.02:
			break
		out.append(spring + dir * p.x + Vector3.UP * p.y)
	if out.is_empty():
		out.append(spring)
	out[out.size() - 1] = crown
	return out


static func mould_frames(pts: PackedVector3Array, lateral: Vector3) -> Array[Transform3D]:
	var frames: Array[Transform3D] = []
	var lat := lateral.normalized()
	for i in pts.size():
		var tangent := _tangent(pts, i)
		var extrados := lat.cross(tangent)
		if extrados.length_squared() < 1e-8:
			extrados = Vector3.UP
		extrados = extrados.normalized()
		frames.append(Transform3D(Basis(extrados, lat, tangent).orthonormalized(), pts[i]))
	return frames


static func rib_frames(pts: PackedVector3Array, plane_n: Vector3) -> Array[Transform3D]:
	var frames: Array[Transform3D] = []
	var across := plane_n.normalized()
	for i in pts.size():
		var tangent := _tangent(pts, i)
		var inward := across.cross(tangent)
		if inward.length_squared() < 1e-8:
			inward = Vector3.DOWN
		frames.append(Transform3D(Basis(across, inward.normalized(), tangent).orthonormalized(), pts[i]))
	if frames.is_empty():
		return frames
	if frames[frames.size() / 2].basis.y.y > 0.0:
		for i in frames.size():
			var b := frames[i].basis
			frames[i] = Transform3D(Basis(-b.x, -b.y, b.z).orthonormalized(), frames[i].origin)
	return frames


static func sample_curve(pts: PackedVector3Array, t: float) -> Vector3:
	if pts.is_empty():
		return Vector3.ZERO
	if pts.size() == 1:
		return pts[0]
	var x := clampf(t, 0.0, 1.0) * float(pts.size() - 1)
	var i := mini(int(x), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], x - float(i))


static func _tangent(pts: PackedVector3Array, i: int) -> Vector3:
	var i0 := maxi(i - 1, 0)
	var i1 := mini(i + 1, pts.size() - 1)
	var t := pts[i1] - pts[i0]
	if t.length_squared() < 1e-10:
		return Vector3.UP
	return t.normalized()


func _push(p: Vector3, nrm: Vector3, uv: Vector2) -> void:
	_p.append(p)
	_n.append(_safe(nrm))
	_uv.append(uv)
	_c.append(color)


func _auto_uv(p: Vector3) -> Vector2:
	return Vector2(p.x * 0.31 + p.z * 0.07, p.y * 0.31 + p.x * 0.04)


func _safe(n: Vector3) -> Vector3:
	if n.length_squared() < 1e-12:
		return Vector3.UP
	return n.normalized()


func _frame_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var x := Vector3.UP.cross(y)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT.cross(y)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _fan(center: Vector3, frame: Basis, radius: float, sides: int, at_start: bool) -> void:
	var n := (frame * Vector3(0, -1 if at_start else 1, 0)).normalized()
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var p0 := center + frame * Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := center + frame * Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		if at_start:
			add_tri(center, p1, p0, n, n, n)
		else:
			add_tri(center, p0, p1, n, n, n)


func _profile_normals(profile: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(profile.size())
	for i in profile.size():
		var prev: Vector2 = profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[mini(i + 1, profile.size() - 1)]
		var tangent := next - prev
		if tangent.length_squared() < 1e-10:
			out[i] = Vector2(1, 0)
		else:
			out[i] = Vector2(tangent.y, -tangent.x).normalized()
	return out
