## A sculpted figure from tools/sculpt.py: gives each surface its shader and, if it has a face, moves it.
class_name Figure
extends Node3D

const LOOKS := {
	"skin": {"rough": 0.47, "pores": 1.3, "bleed": 0.55, "fuzz": 0.06},
	"hair": {"rough": 0.60, "strands": 1.2, "fuzz": 0.12},
	"cloak": {"rough": 0.96, "weave": 1.3, "fuzz": 0.10, "gain": 0.8},
	"wool": {"rough": 0.96, "weave": 1.3, "fuzz": 0.10, "gain": 0.75},
	"wool2": {"rough": 0.96, "weave": 1.1, "fuzz": 0.06, "gain": 0.7},
	"quilt": {"rough": 0.94, "weave": 1.0, "fuzz": 0.06, "gain": 0.62},
	"leather": {"rough": 0.56, "cracks": 1.4},
	"steel": {"rough": 0.42, "metal": 0.9, "wear": 0.85, "gain": 0.42},
	"plate": {"rough": 0.36, "metal": 0.92, "wear": 0.30, "gain": 0.36},
	"plate2": {"rough": 0.36, "metal": 0.92, "wear": 0.30, "gain": 0.36},
	"mail": {"rough": 0.45, "metal": 0.8, "rings": 1.0, "gain": 0.6},
	"hide": {"rough": 0.62, "strands": 0.5, "wet": 0.15},
}
const EYES := Vector3(0.0315, 0.001, -0.0735)  # from the middle of the skull
const SKULL := Vector3(0, 0.145, -0.065)  # from the neck joint
const TILT := 9.0

static var _mats := {}

var head: Node3D
var gaze := Vector3.ZERO  # degrees the head has turned: pitch, yaw, roll
var glance := Vector2.ZERO  # degrees the eyes have moved in the head: pitch, yaw
var track := PackedFloat32Array()  # how open the mouth is, 50 a second, from the recording
var track_at := -1.0
var _gaze := Vector3.ZERO
var _glance := Vector2.ZERO
var _eyes: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _face: Array[ShaderMaterial] = []
var _blink := 2.0
var _time := 0.0
var _mouth := 0.0


static func make(model: String) -> Figure:
	var f := Figure.new()
	f.name = model.capitalize()
	var n := Assets.model(model)
	f.add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var kind: String = mi.mesh.surface_get_material(i).resource_name if mi.mesh.surface_get_material(i) else "wool"
			mi.set_surface_override_material(i, look(kind, mi.name == &"Head"))
			if mi.name == &"Head" and kind == "skin":
				f._face.append(mi.get_surface_override_material(i))
	f.head = n.find_child("Head", true, false)
	if f.head:
		f._make_eyes()
	return f


static func look(kind: String, own := false) -> ShaderMaterial:
	if _mats.has(kind) and not own:
		return _mats[kind]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/strands.gdshader") if kind in ["strands", "lashes"] else preload("res://shaders/figure.gdshader")
	for k: String in LOOKS.get(kind, {}):
		m.set_shader_parameter(k, LOOKS[kind][k])
	if not own:
		_mats[kind] = m
	return m


func _make_eyes() -> void:
	var skull := Node3D.new()
	skull.position = SKULL
	skull.rotation_degrees.x = TILT
	head.add_child(skull)
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://shaders/eye.gdshader")
	var lid_skin := StandardMaterial3D.new()
	lid_skin.albedo_color = Color(0.30, 0.195, 0.145)
	lid_skin.roughness = 0.6
	for s in [-1.0, 1.0]:
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.0139
		sm.height = 0.0278
		sm.material = wet
		ball.mesh = sm
		ball.position = Vector3(EYES.x * s, EYES.y, EYES.z)
		skull.add_child(ball)
		_eyes.append(ball)
		var lid := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.0146
		hm.height = 0.0146
		hm.is_hemisphere = true
		hm.material = lid_skin
		lid.mesh = hm
		lid.position = ball.position
		skull.add_child(lid)
		_lids.append(lid)


func say(mouth: Array) -> void:
	track = PackedFloat32Array(mouth)
	track_at = 0.0


## Turns head and eyes toward a point in the world; the eyes get there first.
func watch(point: Vector3, share := 0.7) -> void:
	var d := global_basis.inverse() * (point - head.global_position - Vector3(0, SKULL.y, 0))
	var yaw := rad_to_deg(atan2(-d.x, -d.z))
	var up := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	gaze = Vector3(up * share, yaw * share, gaze.z)
	glance = Vector2(up * (1.0 - share), yaw * (1.0 - share))


## Lets the head hang and the eyes rest somewhere: angles from straight ahead.
func rest(pitch: float, yaw: float, eyes := Vector2.ZERO, roll := 0.0) -> void:
	gaze = Vector3(pitch, yaw, roll)
	glance = eyes


func _process(delta: float) -> void:
	if head == null:
		return
	_time += delta
	_gaze = _gaze.lerp(gaze, 1.0 - exp(-2.6 * delta))
	_glance = _glance.lerp(glance, 1.0 - exp(-14.0 * delta))
	var idle := Vector3(sin(_time * 0.73) * 0.9 + sin(_time * 1.9) * 0.4, sin(_time * 0.51 + 1.0) * 1.2, sin(_time * 0.62) * 0.8)
	var open := 0.0
	if track_at >= 0.0:
		var i := int(track_at * 50.0)
		open = track[i] if i < track.size() else 0.0
		track_at = track_at + delta if i < track.size() else -1.0
	_mouth = lerpf(_mouth, open, 1.0 - exp(-26.0 * delta))
	head.rotation_degrees = _gaze + idle + Vector3(-_mouth * 1.2, 0, 0)
	for m in _face:
		m.set_shader_parameter("talk", _mouth)
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.8, 5.0)
	var shut := 1.0 - absf(_blink + 0.08) / 0.08 if _blink < 0.0 else 0.0
	var dart := Vector2(sin(_time * 2.3), cos(_time * 1.7)) * 0.6
	for i in 2:
		_eyes[i].rotation_degrees = Vector3(_glance.x - TILT + dart.x, _glance.y + dart.y, 0)
		_lids[i].rotation_degrees.x = lerpf(1.0 + minf(_glance.x, 0.0) * 0.6, -80.0, clampf(shut, 0, 1))
