## Cuts any triangle mesh on a plane and fills every cap loop.
class_name MeshSlicer
extends RefCounted

const EPS := 0.00004
const WELD_SCALE := 100000.0

const _FLESH := preload("res://shaders/cap_flesh.gdshader")
const _STONE := preload("res://shaders/cap_stone.gdshader")
const _EDGE := preload("res://shaders/cut_edge.gdshader")


static func slice(mesh: Mesh, plane: Plane, cap: Material) -> Dictionary:
	return MeshSlicer.new()._slice(mesh, plane, cap)


static func flesh_cap() -> Material:
	var mat := ShaderMaterial.new()
	mat.shader = _FLESH
	mat.next_pass = edge_material(float(Time.get_ticks_msec()) * 0.001)
	return mat


static func stone_cap(tint: Color = Color(0.17, 0.15, 0.145)) -> Material:
	var mat := ShaderMaterial.new()
	mat.shader = _STONE
	mat.set_shader_parameter("base_color", Vector3(tint.r, tint.g, tint.b))
	mat.next_pass = edge_material(float(Time.get_ticks_msec()) * 0.001)
	return mat


static func wood_cap() -> Material:
	return stone_cap(Color(0.42, 0.29, 0.18))


static func edge_material(cut_time: float) -> ShaderMaterial:
	var edge := ShaderMaterial.new()
	edge.shader = _EDGE
	edge.set_shader_parameter("cut_time", cut_time)
	return edge


class _Surf:
	var mesh := ArrayMesh.new()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	var uv2_on := false
	var color_on := false
	var tan_on := false

	func begin(with_uv2: bool, with_color: bool, with_tan: bool) -> void:
		uv2_on = with_uv2
		color_on = with_color
		tan_on = with_tan
		verts = PackedVector3Array()
		normals = PackedVector3Array()
		uvs = PackedVector2Array()
		uv2s = PackedVector2Array()
		colors = PackedColorArray()
		tangents = PackedFloat32Array()
		indices = PackedInt32Array()

	func add(p: Vector3, nrm: Vector3, uv: Vector2, uv2: Vector2, col: Color, tan: Vector4) -> int:
		var i := verts.size()
		verts.push_back(p)
		normals.push_back(nrm)
		uvs.push_back(uv)
		if uv2_on:
			uv2s.push_back(uv2)
		if color_on:
			colors.push_back(col)
		if tan_on:
			tangents.push_back(tan.x)
			tangents.push_back(tan.y)
			tangents.push_back(tan.z)
			tangents.push_back(tan.w)
		return i

	func tri(a: int, b: int, c: int) -> void:
		indices.push_back(a)
		indices.push_back(b)
		indices.push_back(c)

	func commit(mat: Material) -> void:
		if indices.size() < 3:
			_drop_geom()
			return
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		if tan_on and tangents.size() == verts.size() * 4:
			arrays[Mesh.ARRAY_TANGENT] = tangents
		if color_on and colors.size() == verts.size():
			arrays[Mesh.ARRAY_COLOR] = colors
		if uv2_on and uv2s.size() == verts.size():
			arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mat != null:
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		_drop_geom()

	func add_raw(arrays: Array, mat: Material) -> void:
		var copy: Array = []
		copy.resize(Mesh.ARRAY_MAX)
		for i in Mesh.ARRAY_MAX:
			copy[i] = arrays[i]
		copy[Mesh.ARRAY_BONES] = null
		copy[Mesh.ARRAY_WEIGHTS] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy)
		if mat != null:
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)

	func _drop_geom() -> void:
		verts = PackedVector3Array()
		normals = PackedVector3Array()
		uvs = PackedVector2Array()
		uv2s = PackedVector2Array()
		colors = PackedColorArray()
		tangents = PackedFloat32Array()
		indices = PackedInt32Array()


class _Cap:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()

	func push(p: Vector3, nrm: Vector3, uv: Vector2, bu: Vector3) -> void:
		verts.push_back(p)
		normals.push_back(nrm)
		uvs.push_back(uv)
		tangents.push_back(bu.x)
		tangents.push_back(bu.y)
		tangents.push_back(bu.z)
		tangents.push_back(1.0)


var _plane: Plane
var _weld: Dictionary = {}
var _fwd: Dictionary = {}
var _pos: Dictionary = {}
var _above := _Surf.new()
var _below := _Surf.new()
var _separated := false
var _read: Dictionary = {}
var _points_above := PackedVector3Array()
var _points_below := PackedVector3Array()


func _slice(mesh: Mesh, plane: Plane, cap: Material) -> Dictionary:
	if mesh == null or mesh.get_surface_count() == 0:
		return {}
	if plane.normal.length_squared() < 1e-12:
		return {}
	_plane = plane.normalized()
	_register_on_plane(mesh)
	for si in mesh.get_surface_count():
		_cut_surface(mesh, si)
	if not _separated:
		return {}
	var loops := _build_loops()
	var cap_mat := cap if cap != null else MeshSlicer.stone_cap()
	var center := Vector3.ZERO
	var radius := 0.0
	if not _pos.is_empty():
		for k in _pos.keys():
			center += _pos[k] as Vector3
		center /= float(_pos.size())
		for k in _pos.keys():
			radius = maxf(radius, center.distance_to(_pos[k] as Vector3))
	_fill_caps(loops, cap_mat)
	return {
		"above": _above.mesh,
		"below": _below.mesh,
		"cap_center": center,
		"cap_radius": radius,
		"above_points": _points_above,
		"below_points": _points_below,
	}


func _wkey(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * WELD_SCALE), roundi(p.y * WELD_SCALE), roundi(p.z * WELD_SCALE))


func _canon_original(p: Vector3) -> Vector3:
	var k := _wkey(p)
	if not _weld.has(k):
		_weld[k] = p
	return _weld[k] as Vector3


func _canon_new(raw: Vector3) -> Vector3:
	var k := _wkey(raw)
	if _weld.has(k):
		return _weld[k] as Vector3
	var snapped := Vector3(float(k.x) / WELD_SCALE, float(k.y) / WELD_SCALE, float(k.z) / WELD_SCALE)
	_weld[k] = snapped
	return snapped


func _register_on_plane(mesh: Mesh) -> void:
	for si in mesh.get_surface_count():
		var arrays := _tri_arrays(mesh, si)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for p in verts:
			if absf(_plane.distance_to(p)) <= EPS:
				_canon_original(p)


## Reading a surface back from the renderer is slow, so each one is read once per cut.
func _tri_arrays(mesh: Mesh, si: int) -> Array:
	if not _read.has(si):
		_read[si] = _read_arrays(mesh, si)
	return _read[si]


func _read_arrays(mesh: Mesh, si: int) -> Array:
	if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
		var st := SurfaceTool.new()
		st.create_from(mesh, si)
		var tmp := ArrayMesh.new()
		st.commit(tmp)
		if tmp.get_surface_count() == 0:
			return []
		return tmp.surface_get_arrays(0)
	return mesh.surface_get_arrays(si)


func _cut_surface(mesh: Mesh, si: int) -> void:
	var arrays := _tri_arrays(mesh, si)
	if arrays.is_empty():
		return
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts == null or verts.is_empty():
		return
	var vmin := 1.0e30
	var vmax := -1.0e30
	for p in verts:
		var d := _plane.distance_to(p)
		vmin = minf(vmin, d)
		vmax = maxf(vmax, d)
	var mat: Material = mesh.surface_get_material(si)
	if vmin > EPS:
		_above.add_raw(arrays, mat)
		_points_above.append_array(_thin(verts))
		return
	if vmax < -EPS:
		_below.add_raw(arrays, mat)
		_points_below.append_array(_thin(verts))
		return
	if vmin < -EPS and vmax > EPS:
		_separated = true
	var raw_n = arrays[Mesh.ARRAY_NORMAL]
	var raw_uv = arrays[Mesh.ARRAY_TEX_UV]
	var raw_uv2 = arrays[Mesh.ARRAY_TEX_UV2]
	var raw_c = arrays[Mesh.ARRAY_COLOR]
	var raw_t = arrays[Mesh.ARRAY_TANGENT]
	var idx := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
		idx = arrays[Mesh.ARRAY_INDEX]
	if idx.size() < 3:
		idx = PackedInt32Array(range(verts.size()))
	var n := verts.size()
	var has_n := raw_n is PackedVector3Array and (raw_n as PackedVector3Array).size() == n
	var has_uv := raw_uv is PackedVector2Array and (raw_uv as PackedVector2Array).size() == n
	var has_uv2 := raw_uv2 is PackedVector2Array and (raw_uv2 as PackedVector2Array).size() == n
	var has_c := raw_c is PackedColorArray and (raw_c as PackedColorArray).size() == n
	var has_t := raw_t is PackedFloat32Array and (raw_t as PackedFloat32Array).size() == n * 4
	_above.begin(has_uv2, has_c, has_t)
	_below.begin(has_uv2, has_c, has_t)
	# every vertex goes to its own side once; triangles that stay whole only need their indices renamed
	var dist := PackedFloat32Array()
	var side := PackedByteArray()
	var place := PackedInt32Array()
	dist.resize(n)
	side.resize(n)
	place.resize(n)
	var keep_a := PackedInt32Array()
	var keep_b := PackedInt32Array()
	var pn := _plane.normal
	var pd := _plane.d
	for i in n:
		var d := pn.dot(verts[i]) - pd
		dist[i] = d
		if d > EPS:
			side[i] = 1
			place[i] = keep_a.size()
			keep_a.push_back(i)
		elif d < -EPS:
			side[i] = 2
			place[i] = keep_b.size()
			keep_b.push_back(i)
		else:
			side[i] = 4
	_gather(_above, keep_a, verts, raw_n, raw_uv, raw_uv2, raw_c, raw_t, has_n, has_uv)
	_gather(_below, keep_b, verts, raw_n, raw_uv, raw_uv2, raw_c, raw_t, has_n, has_uv)
	var ia := PackedInt32Array()
	var ib := PackedInt32Array()
	var split := PackedInt32Array()
	for t in range(0, idx.size() - 2, 3):
		var i0 := idx[t]
		var i1 := idx[t + 1]
		var i2 := idx[t + 2]
		var code := side[i0] | side[i1] | side[i2]
		if code == 1:
			ia.push_back(place[i0])
			ia.push_back(place[i1])
			ia.push_back(place[i2])
		elif code == 2:
			ib.push_back(place[i0])
			ib.push_back(place[i1])
			ib.push_back(place[i2])
		else:
			split.push_back(t)
	_above.indices = ia
	_below.indices = ib
	for t in split:
		var i0 := idx[t]
		var i1 := idx[t + 1]
		var i2 := idx[t + 2]
		if (side[i0] | side[i1] | side[i2]) & 3 == 3:
			_separated = true
		var poly: Array = [
			_vert_at(verts, raw_n, raw_uv, raw_uv2, raw_c, raw_t, has_n, has_uv, has_uv2, has_c, has_t, i0, dist[i0]),
			_vert_at(verts, raw_n, raw_uv, raw_uv2, raw_c, raw_t, has_n, has_uv, has_uv2, has_c, has_t, i1, dist[i1]),
			_vert_at(verts, raw_n, raw_uv, raw_uv2, raw_c, raw_t, has_n, has_uv, has_uv2, has_c, has_t, i2, dist[i2]),
		]
		var face := _safe_n((verts[i1] - verts[i0]).cross(verts[i2] - verts[i0]), _plane.normal)
		_emit_poly(_above, _clip(poly, true), true, face)
		_emit_poly(_below, _clip(poly, false), false, face)
	_points_above.append_array(_thin(_above.verts))
	_points_below.append_array(_thin(_below.verts))
	_above.commit(mat)
	_below.commit(mat)


func _gather(dst: _Surf, keep: PackedInt32Array, verts: PackedVector3Array, raw_n, raw_uv, raw_uv2, raw_c, raw_t, has_n: bool, has_uv: bool) -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var count := keep.size()
	v.resize(count)
	nn.resize(count)
	uv.resize(count)
	var src_n: PackedVector3Array = raw_n if has_n else PackedVector3Array()
	var src_uv: PackedVector2Array = raw_uv if has_uv else PackedVector2Array()
	for k in count:
		v[k] = verts[keep[k]]
	if has_n:
		for k in count:
			nn[k] = src_n[keep[k]]
	else:
		nn.fill(Vector3.UP)
	if has_uv:
		for k in count:
			uv[k] = src_uv[keep[k]]
	dst.verts = v
	dst.normals = nn
	dst.uvs = uv
	if dst.uv2_on:
		var src: PackedVector2Array = raw_uv2
		for k in count:
			dst.uv2s.push_back(src[keep[k]])
	if dst.color_on:
		var src: PackedColorArray = raw_c
		for k in count:
			dst.colors.push_back(src[keep[k]])
	if dst.tan_on:
		var src: PackedFloat32Array = raw_t
		var out := PackedFloat32Array()
		out.resize(count * 4)
		for k in count:
			var o := keep[k] * 4
			var q := k * 4
			out[q] = src[o]
			out[q + 1] = src[o + 1]
			out[q + 2] = src[o + 2]
			out[q + 3] = src[o + 3]
		dst.tangents = out


## A few hundred points are plenty for a collision hull.
func _thin(verts: PackedVector3Array) -> PackedVector3Array:
	var step := maxi(1, ceili(verts.size() / 400.0))
	if step == 1:
		return verts
	var out := PackedVector3Array()
	for i in range(0, verts.size(), step):
		out.push_back(verts[i])
	return out


func _vert_at(verts: PackedVector3Array, raw_n, raw_uv, raw_uv2, raw_c, raw_t, has_n: bool, has_uv: bool, has_uv2: bool, has_c: bool, has_t: bool, i: int, dist: float) -> Dictionary:
	var p := verts[i]
	var on := absf(dist) <= EPS
	if on:
		p = _canon_original(p)
		dist = 0.0
	var face := _plane.normal
	return {
		"p": p,
		"n": _attr_n(raw_n, has_n, i, face),
		"uv": _attr_uv(raw_uv, has_uv, i),
		"uv2": _attr_uv(raw_uv2, has_uv2, i),
		"c": _attr_c(raw_c, has_c, i),
		"t": _attr_t(raw_t, has_t, i, face),
		"d": dist,
		"on": on,
	}


func _attr_n(raw_n, has_n: bool, i: int, face: Vector3) -> Vector3:
	if not has_n:
		return face
	return _safe_n((raw_n as PackedVector3Array)[i], face)


func _attr_uv(raw_uv, has_uv: bool, i: int) -> Vector2:
	if not has_uv:
		return Vector2.ZERO
	var uv: Vector2 = (raw_uv as PackedVector2Array)[i]
	if not uv.is_finite():
		return Vector2.ZERO
	return uv


func _attr_c(raw_c, has_c: bool, i: int) -> Color:
	if not has_c:
		return Color.WHITE
	return (raw_c as PackedColorArray)[i]


func _attr_t(raw_t, has_t: bool, i: int, face: Vector3) -> Vector4:
	if not has_t:
		var t := _tangent_from(face)
		return Vector4(t.x, t.y, t.z, 1.0)
	var f := raw_t as PackedFloat32Array
	var o := i * 4
	var v := Vector3(f[o], f[o + 1], f[o + 2])
	if not v.is_finite() or v.length_squared() < 1e-12:
		v = _tangent_from(face)
	else:
		v = v.normalized()
	var w := f[o + 3]
	if not is_finite(w) or absf(w) < 0.5:
		w = 1.0
	return Vector4(v.x, v.y, v.z, w)


func _tangent_from(n: Vector3) -> Vector3:
	var t := n.cross(Vector3.UP)
	if t.length_squared() < 1e-8:
		t = n.cross(Vector3.RIGHT)
	return t.normalized()


func _safe_n(n: Vector3, fallback: Vector3) -> Vector3:
	if not n.is_finite() or n.length_squared() < 1e-12:
		if fallback.is_finite() and fallback.length_squared() > 1e-12:
			return fallback.normalized()
		return Vector3.UP
	return n.normalized()


func _clip(poly: Array, keep_pos: bool) -> Array:
	var res: Array = []
	var n := poly.size()
	for i in n:
		var a: Dictionary = poly[i]
		var b: Dictionary = poly[(i + 1) % n]
		var a_in := _inside(a, keep_pos)
		var b_in := _inside(b, keep_pos)
		if a_in and b_in:
			res.append(b)
		elif a_in and not b_in:
			res.append(_intersect(a, b))
		elif not a_in and b_in:
			res.append(_intersect(a, b))
			res.append(b)
	return _dedup(res)


func _inside(v: Dictionary, keep_pos: bool) -> bool:
	var d := float(v["d"])
	if keep_pos:
		return d >= -EPS
	return d <= EPS


func _intersect(a: Dictionary, b: Dictionary) -> Dictionary:
	var da := float(a["d"])
	var db := float(b["d"])
	var denom := da - db
	var tv := 0.0
	if absf(denom) > 1e-12:
		tv = clampf(da / denom, 0.0, 1.0)
	var p := (a["p"] as Vector3).lerp(b["p"] as Vector3, tv)
	p = _canon_new(p)
	var nrm := _safe_n((a["n"] as Vector3).lerp(b["n"] as Vector3, tv), _plane.normal)
	var uv: Vector2 = (a["uv"] as Vector2).lerp(b["uv"] as Vector2, tv)
	var uv2: Vector2 = (a["uv2"] as Vector2).lerp(b["uv2"] as Vector2, tv)
	var col: Color = (a["c"] as Color).lerp(b["c"] as Color, tv)
	var ta: Vector4 = a["t"]
	var tb: Vector4 = b["t"]
	var td := Vector3(ta.x, ta.y, ta.z).lerp(Vector3(tb.x, tb.y, tb.z), tv)
	if td.length_squared() < 1e-12:
		td = _tangent_from(nrm)
	else:
		td = td.normalized()
	var tw := ta.w if tv < 0.5 else tb.w
	return {
		"p": p,
		"n": nrm,
		"uv": uv,
		"uv2": uv2,
		"c": col,
		"t": Vector4(td.x, td.y, td.z, tw),
		"d": 0.0,
		"on": true,
	}


func _dedup(poly: Array) -> Array:
	var out: Array = []
	for v in poly:
		if out.is_empty() or (v["p"] as Vector3).distance_squared_to(out[out.size() - 1]["p"] as Vector3) > 1e-14:
			out.append(v)
	if out.size() >= 2 and (out[0]["p"] as Vector3).distance_squared_to(out[out.size() - 1]["p"] as Vector3) <= 1e-14:
		out.pop_back()
	return out


func _emit_poly(dst: _Surf, poly: Array, record: bool, face: Vector3) -> void:
	if poly.size() < 3:
		return
	var strict := false
	for v in poly:
		if absf(float(v["d"])) > EPS:
			strict = true
			break
	var ids: PackedInt32Array = PackedInt32Array()
	ids.resize(poly.size())
	for i in poly.size():
		var v: Dictionary = poly[i]
		var nrm := _safe_n(v["n"], face)
		ids[i] = dst.add(v["p"], nrm, v["uv"], v["uv2"], v["c"], v["t"])
	for i in range(1, poly.size() - 1):
		var p0: Vector3 = poly[0]["p"]
		var p1: Vector3 = poly[i]["p"]
		var p2: Vector3 = poly[i + 1]["p"]
		if (p1 - p0).cross(p2 - p0).length_squared() < 1e-16:
			continue
		dst.tri(ids[0], ids[i], ids[i + 1])
	if record and strict:
		for i in poly.size():
			var a: Dictionary = poly[i]
			var b: Dictionary = poly[(i + 1) % poly.size()]
			if bool(a["on"]) and bool(b["on"]):
				_add_edge(a["p"], b["p"])


func _add_edge(a: Vector3, b: Vector3) -> void:
	var ka := _wkey(a)
	var kb := _wkey(b)
	if ka == kb:
		return
	_pos[ka] = a
	_pos[kb] = b
	if not _fwd.has(ka):
		_fwd[ka] = {}
	var row: Dictionary = _fwd[ka]
	row[kb] = int(row.get(kb, 0)) + 1


func _build_loops() -> Array:
	_cancel_pairs()
	var loops: Array = []
	var guard := 0
	while guard < 100000:
		guard += 1
		var start_a: Variant = null
		var start_b: Variant = null
		for ka in _fwd.keys():
			var row: Dictionary = _fwd[ka]
			for kb in row.keys():
				if int(row[kb]) > 0:
					start_a = ka
					start_b = kb
					break
			if start_a != null:
				break
		if start_a == null:
			break
		var loop := PackedVector3Array()
		var cur: Vector3i = start_a
		var nxt: Vector3i = start_b
		var closed := false
		var steps := 0
		while steps < 100000:
			steps += 1
			var row: Dictionary = _fwd[cur]
			row[nxt] = int(row.get(nxt, 0)) - 1
			loop.push_back(_pos[cur] as Vector3)
			if nxt == start_a:
				closed = true
				break
			var nxt2: Variant = _next_out(nxt)
			if nxt2 == null:
				break
			cur = nxt
			nxt = nxt2
		if closed and loop.size() >= 3:
			var clean := _clean_loop(loop)
			if clean.size() >= 3:
				loops.append(clean)
	return loops


func _next_out(ka: Vector3i) -> Variant:
	if not _fwd.has(ka):
		return null
	var row: Dictionary = _fwd[ka]
	for kb in row.keys():
		if int(row[kb]) > 0:
			return kb
	return null


func _cancel_pairs() -> void:
	var list: Array = []
	for ka in _fwd.keys():
		var row: Dictionary = _fwd[ka]
		for kb in row.keys():
			if _less_key(ka, kb):
				list.append(ka)
				list.append(kb)
	var i := 0
	while i + 1 < list.size():
		var ka: Vector3i = list[i]
		var kb: Vector3i = list[i + 1]
		i += 2
		var ab := int((_fwd[ka] as Dictionary).get(kb, 0))
		var ba := 0
		if _fwd.has(kb):
			ba = int((_fwd[kb] as Dictionary).get(ka, 0))
		var c := mini(ab, ba)
		if c <= 0:
			continue
		(_fwd[ka] as Dictionary)[kb] = ab - c
		if not _fwd.has(kb):
			_fwd[kb] = {}
		(_fwd[kb] as Dictionary)[ka] = ba - c


func _less_key(a: Vector3i, b: Vector3i) -> bool:
	if a.x != b.x:
		return a.x < b.x
	if a.y != b.y:
		return a.y < b.y
	return a.z < b.z


func _clean_loop(loop: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in loop:
		if out.is_empty() or out[out.size() - 1].distance_squared_to(p) > 1e-12:
			out.push_back(p)
	if out.size() >= 2 and out[0].distance_squared_to(out[out.size() - 1]) <= 1e-12:
		out.resize(out.size() - 1)
	return out


func _basis() -> Array:
	var n := _plane.normal
	var bu := n.cross(Vector3.UP)
	if bu.length_squared() < 1e-8:
		bu = n.cross(Vector3.RIGHT)
	bu = bu.normalized()
	var bv := n.cross(bu).normalized()
	return [bu, bv]


func _fill_caps(loops: Array, mat: Material) -> void:
	if loops.is_empty():
		return
	var basis: Array = _basis()
	var bu: Vector3 = basis[0]
	var bv: Vector3 = basis[1]
	var count := loops.size()
	var p2s: Array = []
	var areas: Array = []
	for loop in loops:
		var p2 := PackedVector2Array()
		for p in loop:
			p2.push_back(Vector2(bu.dot(p), bv.dot(p)))
		p2s.append(p2)
		areas.append(_area2(p2))
	var parent: Array = []
	parent.resize(count)
	for i in count:
		parent[i] = -1
		var best := INF
		for j in count:
			if i == j or absf(areas[j]) <= absf(areas[i]) + 1e-8:
				continue
			if _contains(p2s[j], p2s[i]) and absf(areas[j]) < best:
				best = absf(areas[j])
				parent[i] = j
	var depth: Array = []
	depth.resize(count)
	for i in count:
		depth[i] = _depth(parent, i)
	var below := _Cap.new()
	var above := _Cap.new()
	for i in count:
		if int(depth[i]) % 2 != 0:
			continue
		if absf(float(areas[i])) < 1e-10:
			continue
		var holes_2: Array = []
		var holes_3: Array = []
		for j in count:
			if int(parent[j]) == i and int(depth[j]) % 2 == 1:
				holes_2.append(p2s[j])
				holes_3.append(loops[j])
		var tris := _triangulate_region(p2s[i], loops[i], holes_2, holes_3)
		if tris.is_empty():
			continue
		tris = _orient_to_loop(tris, loops[i])
		var lc := _centroid3(loops[i])
		var lr := 0.0
		for p in loops[i]:
			lr = maxf(lr, lc.distance_to(p))
		_push_cap(below, tris, _plane.normal, lc, lr, bu, bv)
		_push_cap(above, _flip_tris(tris), -_plane.normal, lc, lr, bu, bv)
	_commit_cap(_below.mesh, below, mat)
	_commit_cap(_above.mesh, above, mat)


func _depth(parent: Array, i: int) -> int:
	var d := 0
	var p := int(parent[i])
	var guard := 0
	while p >= 0 and guard < 64:
		d += 1
		p = int(parent[p])
		guard += 1
	return d


func _contains(outer: PackedVector2Array, inner: PackedVector2Array) -> bool:
	if outer.size() < 3 or inner.size() < 3:
		return false
	if Geometry2D.is_point_in_polygon(_centroid2(inner), outer):
		return true
	var hit := 0
	for p in inner:
		if Geometry2D.is_point_in_polygon(p, outer):
			hit += 1
	return hit * 2 > inner.size()


func _area2(poly: PackedVector2Array) -> float:
	var a := 0.0
	var n := poly.size()
	for i in n:
		var p := poly[i]
		var q := poly[(i + 1) % n]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


func _centroid2(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	return c / float(maxi(poly.size(), 1))


func _centroid3(poly: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in poly:
		c += p
	return c / float(maxi(poly.size(), 1))


func _triangulate_region(outer2: PackedVector2Array, outer3: PackedVector3Array, holes2: Array, holes3: Array) -> PackedVector3Array:
	var o2 := outer2
	var o3 := outer3
	if _area2(o2) < 0.0:
		o2 = _rev2(o2)
		o3 = _rev3(o3)
	var h2s: Array = []
	var h3s: Array = []
	for i in holes2.size():
		var h2: PackedVector2Array = holes2[i]
		var h3: PackedVector3Array = holes3[i]
		if _area2(h2) > 0.0:
			h2 = _rev2(h2)
			h3 = _rev3(h3)
		h2s.append(h2)
		h3s.append(h3)
	var c := _centroid2(o2)
	var rad := 0.001
	for p in o2:
		rad = maxf(rad, p.distance_to(c))
	var s := 80.0 / rad
	var s2 := _scale2(o2, c, s)
	var s3 := o3
	for i in h2s.size():
		var bridged: Array = _bridge(s2, s3, _scale2(h2s[i], c, s), h3s[i])
		if bridged.is_empty():
			continue
		s2 = bridged[0]
		s3 = bridged[1]
	var tris := _tris_from_poly(s2, s3)
	if not tris.is_empty():
		return tris
	tris = _tris_delaunay(o2, o3, h2s, h3s, c, s)
	if not tris.is_empty():
		return tris
	if holes2.is_empty():
		return _fan(outer3)
	return PackedVector3Array()


func _scale2(poly: PackedVector2Array, c: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(poly.size())
	for i in poly.size():
		out[i] = (poly[i] - c) * s
	return out


func _rev2(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(poly.size())
	var n := poly.size()
	for i in n:
		out[i] = poly[n - 1 - i]
	return out


func _rev3(poly: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(poly.size())
	var n := poly.size()
	for i in n:
		out[i] = poly[n - 1 - i]
	return out


func _bridge(outer2: PackedVector2Array, outer3: PackedVector3Array, hole2: PackedVector2Array, hole3: PackedVector3Array) -> Array:
	if outer2.size() < 3 or hole2.size() < 3:
		return []
	var hi := 0
	for i in hole2.size():
		if hole2[i].x > hole2[hi].x:
			hi = i
	var hp := hole2[hi]
	var n := outer2.size()
	var best_d := 1.0e20
	var best_i := -1
	for i in n:
		var a := outer2[i]
		var b := outer2[(i + 1) % n]
		if (a.y > hp.y) == (b.y > hp.y):
			continue
		var dy := b.y - a.y
		if absf(dy) < 1.0e-8:
			continue
		var tv := (hp.y - a.y) / dy
		var x := a.x + tv * (b.x - a.x)
		if x < hp.x - 1.0e-3:
			continue
		var d := x - hp.x
		if d < best_d:
			best_d = d
			best_i = i
	if best_i < 0:
		return []
	var i1 := (best_i + 1) % n
	var connect := best_i if outer2[best_i].x >= outer2[i1].x else i1
	var r2 := PackedVector2Array()
	var r3 := PackedVector3Array()
	for i in range(connect + 1):
		r2.push_back(outer2[i])
		r3.push_back(outer3[i])
	var hs := hole2.size()
	for k in hs:
		var j := (hi + k) % hs
		r2.push_back(hole2[j])
		r3.push_back(hole3[j])
	r2.push_back(hole2[hi])
	r3.push_back(hole3[hi])
	for i in range(connect, n):
		r2.push_back(outer2[i])
		r3.push_back(outer3[i])
	return [r2, r3]


func _tris_from_poly(p2: PackedVector2Array, p3: PackedVector3Array) -> PackedVector3Array:
	if p2.size() < 3 or p2.size() != p3.size():
		return PackedVector3Array()
	var idx := Geometry2D.triangulate_polygon(p2)
	return _idx_to_tris(idx, p3)


func _idx_to_tris(idx: PackedInt32Array, p3: PackedVector3Array) -> PackedVector3Array:
	var tris := PackedVector3Array()
	if idx.size() < 3:
		return tris
	var t := 0
	while t + 2 < idx.size():
		var ia := idx[t]
		var ib := idx[t + 1]
		var ic := idx[t + 2]
		t += 3
		if ia < 0 or ib < 0 or ic < 0 or ia >= p3.size() or ib >= p3.size() or ic >= p3.size():
			continue
		var a := p3[ia]
		var b := p3[ib]
		var c := p3[ic]
		if (b - a).cross(c - a).length_squared() < 1e-16:
			continue
		tris.push_back(a)
		tris.push_back(b)
		tris.push_back(c)
	return tris


func _tris_delaunay(outer2: PackedVector2Array, outer3: PackedVector3Array, holes2: Array, holes3: Array, c: Vector2, s: float) -> PackedVector3Array:
	var all2 := PackedVector2Array()
	var all3 := PackedVector3Array()
	for i in outer2.size():
		all2.push_back((outer2[i] - c) * s)
		all3.push_back(outer3[i])
	var scaled_holes: Array = []
	for h in holes2:
		var sh := _scale2(h, c, s)
		scaled_holes.append(sh)
		for p in sh:
			all2.push_back(p)
	for h in holes3:
		for p in h:
			all3.push_back(p)
	var idx := Geometry2D.triangulate_delaunay(all2)
	var kept := PackedInt32Array()
	var outer_s := _scale2(outer2, c, s)
	var t := 0
	while t + 2 < idx.size():
		var ia := idx[t]
		var ib := idx[t + 1]
		var ic := idx[t + 2]
		t += 3
		if ia < 0 or ib < 0 or ic < 0 or ia >= all2.size() or ib >= all2.size() or ic >= all2.size():
			continue
		var m := (all2[ia] + all2[ib] + all2[ic]) / 3.0
		if not Geometry2D.is_point_in_polygon(m, outer_s):
			continue
		var in_hole := false
		for sh in scaled_holes:
			if Geometry2D.is_point_in_polygon(m, sh):
				in_hole = true
				break
		if in_hole:
			continue
		kept.push_back(ia)
		kept.push_back(ib)
		kept.push_back(ic)
	return _idx_to_tris(kept, all3)


func _fan(pts: PackedVector3Array) -> PackedVector3Array:
	var tris := PackedVector3Array()
	if pts.size() < 3:
		return tris
	var c := _centroid3(pts)
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		if (a - c).cross(b - c).length_squared() < 1e-16:
			continue
		tris.push_back(c)
		tris.push_back(a)
		tris.push_back(b)
	return tris


func _orient_to_loop(tris: PackedVector3Array, loop: PackedVector3Array) -> PackedVector3Array:
	var next := {}
	var n := loop.size()
	for i in n:
		next[loop[i]] = loop[(i + 1) % n]
	for i in range(0, tris.size() - 2, 3):
		for k in 3:
			var p0 := tris[i + k]
			var p1 := tris[i + (k + 1) % 3]
			if next.get(p0) == p1 and next.get(p1) != p0:
				return tris
			if next.get(p1) == p0 and next.get(p0) != p1:
				return _flip_tris(tris)
	return _align_normal(tris, _plane.normal)


func _align_normal(tris: PackedVector3Array, desired: Vector3) -> PackedVector3Array:
	var i := 0
	while i + 2 < tris.size():
		var n := (tris[i + 1] - tris[i]).cross(tris[i + 2] - tris[i])
		if n.length_squared() > 1e-12:
			if n.dot(desired) < 0.0:
				return _flip_tris(tris)
			return tris
		i += 3
	return tris


func _flip_tris(tris: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(tris.size())
	var i := 0
	while i + 2 < tris.size():
		out[i] = tris[i]
		out[i + 1] = tris[i + 2]
		out[i + 2] = tris[i + 1]
		i += 3
	return out


func _push_cap(dst: _Cap, tris: PackedVector3Array, normal: Vector3, center: Vector3, radius: float, bu: Vector3, bv: Vector3) -> void:
	var inv := 1.0 / (2.0 * maxf(radius, 0.00001))
	var nn := _safe_n(normal, Vector3.UP)
	for p in tris:
		var q := Vector2(bu.dot(p - center), bv.dot(p - center))
		dst.push(p, nn, q * inv + Vector2(0.5, 0.5), bu)


func _commit_cap(mesh: ArrayMesh, cap: _Cap, mat: Material) -> void:
	if cap.verts.size() < 3:
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = cap.verts
	arrays[Mesh.ARRAY_NORMAL] = cap.normals
	arrays[Mesh.ARRAY_TEX_UV] = cap.uvs
	arrays[Mesh.ARRAY_TANGENT] = cap.tangents
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if mat != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
