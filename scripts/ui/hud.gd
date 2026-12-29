## Everything drawn over play: a bone line for life, a gold thread for fervour, a dot, and the boss line. Hides when calm.
class_name Hud
extends Control

const BONE := Color(0.902, 0.847, 0.784)
const GOLD := Color(0.93, 0.74, 0.40)
const RED := Color(0.66, 0.10, 0.07)

var font: Font
var _show := 0.0
var _calm := 9.0
var _hp := 1.0
var _hp_ghost := 1.0
var _boss := -1.0
var _boss_ghost := 1.0
var _boss_title := ""
var _boss_in := 0.0
var _arcs: Array = []  # [angle, life]
var _tick := 0.0
var _tick_color := BONE
var _weapon := ""
var _weapon_t := 0.0
var _player: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	Game.hit_landed.connect(func(result: StringName, _kind: StringName) -> void:
		if result in [&"hit", &"cut", &"dead", &"core", &"blocked"]:
			_tick = 1.0
			_tick_color = {&"core": GOLD, &"blocked": Color(0.6, 0.6, 0.62), &"dead": RED, &"cut": GOLD}.get(result, BONE)
			_calm = 0.0)
	Game.boss_started.connect(func(title: String) -> void:
		_boss_title = title
		_boss = 1.0
		_boss_ghost = 1.0)
	Game.boss_health.connect(func(r: float) -> void: _boss = r)
	Game.boss_ended.connect(func() -> void: _boss = -1.0)
	Game.chapter_started.connect(func(_a: StringName, _b: String) -> void: _boss = -1.0)


func _bind(p: Node) -> void:
	_player = p
	_hp = p.health / p.max_health
	_hp_ghost = _hp
	p.hurt.connect(func(_amount: float, from: Vector3) -> void:
		_calm = 0.0
		var local := Basis(Vector3.UP, -p.yaw) * from
		_arcs.append([atan2(local.x, -local.z), 1.0]))
	p.weapon_changed.connect(func(title: String) -> void:
		_weapon = title
		_weapon_t = 2.4)


func _process(delta: float) -> void:
	var real := TimeFx.real_delta(delta)
	var p := Game.player
	if p != _player and is_instance_valid(p) and p.has_signal(&"weapon_changed"):
		_bind(p)
	if is_instance_valid(p) and &"fervour" in p:
		_hp = lerpf(_hp, p.health / p.max_health, 1.0 - exp(-real * 18.0))
		_hp_ghost = maxf(_hp, _hp_ghost - real * 0.35)
		if p.blade_mode or p.health < p.max_health * 0.98 or p.stamina < p.max_stamina * 0.9:
			_calm = 0.0
	_calm += real
	_show = move_toward(_show, 1.0 if _calm < 4.0 or _boss >= 0.0 else 0.0, real * (5.0 if _calm < 4.0 else 1.0))
	_boss_in = move_toward(_boss_in, 1.0 if _boss >= 0.0 else 0.0, real * 0.8)
	_boss_ghost = maxf(_boss, _boss_ghost - real * 0.2)
	_tick = maxf(0.0, _tick - real * 5.0)
	_weapon_t = maxf(0.0, _weapon_t - real)
	for a: Array in _arcs:
		a[1] -= real * 1.1
	_arcs = _arcs.filter(func(a: Array) -> bool: return a[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	var p := _player
	if not is_instance_valid(p) or not (&"fervour" in p) or p.dead:
		return
	var s := size
	var mid := s * 0.5
	if not p.blade_mode and not p.locked:
		draw_circle(mid, 1.8, Color(BONE, 0.55))
	if _tick > 0.0:
		var r := 9.0 + (1.0 - _tick) * 7.0
		for i in 4:
			var d := Vector2.from_angle(PI / 4 + i * PI / 2)
			draw_line(mid + d * r, mid + d * (r + 7.0), Color(_tick_color, _tick), 1.6, true)
	for a: Array in _arcs:
		draw_arc(mid, 150.0, a[0] - PI / 2 - 0.33, a[0] - PI / 2 + 0.33, 24, Color(RED, a[1] * 0.85), 5.0, true)
	if _show > 0.01:
		var x := 72.0
		var y := s.y - 78.0
		var w := 300.0
		_line(Vector2(x, y), w, _hp, _hp_ghost, 5.0, BONE.lerp(RED, clampf(1.0 - _hp * 2.2, 0.0, 1.0)))
		_line(Vector2(x, y + 13.0), w * 0.72, clampf(p.stamina / p.max_stamina, 0, 1), 0.0, 2.0, Color(0.56, 0.58, 0.56))
		for i in p.max_flasks:
			_vial(Vector2(x + w + 26.0 + i * 20.0, y + 4.0), i < p.flasks)
		var f: float = p.fervour / p.max_fervour
		var half := 150.0 * f
		var fy := s.y - 71.0
		var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006) if f >= 0.999 else 0.75
		draw_line(Vector2(mid.x - 150, fy), Vector2(mid.x + 150, fy), Color(GOLD, 0.14 * _show), 1.0, true)
		if half > 1.0:
			draw_line(Vector2(mid.x - half, fy), Vector2(mid.x + half, fy), Color(GOLD, 0.16 * _show * pulse), 9.0, true)
			draw_line(Vector2(mid.x - half, fy), Vector2(mid.x + half, fy), Color(1.0, 0.86, 0.56, _show * pulse + 0.1), 2.0, true)
	if _weapon_t > 0.0:
		_text(Vector2(72, s.y - 104), _weapon, 21, Color(BONE, minf(1.0, _weapon_t)), false)
	if _boss_in > 0.01:
		var w2 := 620.0 * _boss_in
		_text(Vector2(mid.x, 66), _boss_title, 25, Color(BONE, _boss_in), true)
		_line(Vector2(mid.x - w2 * 0.5, 84), w2, maxf(_boss, 0.0), _boss_ghost, 3.0, Color(0.80, 0.23, 0.15, _boss_in))


func _line(at: Vector2, w: float, v: float, ghost: float, thick: float, c: Color) -> void:
	var a := _show if _boss_in < 0.01 or thick != 3.0 else 1.0
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(w + 2, thick + 2)), Color(0, 0, 0, 0.45 * a))
	if ghost > v:
		draw_rect(Rect2(at, Vector2(w * ghost, thick)), Color(RED, 0.6 * a))
	draw_rect(Rect2(at, Vector2(w * v, thick)), Color(c, c.a * a))


func _vial(at: Vector2, full: bool) -> void:
	var pts := PackedVector2Array([at + Vector2(-2, -9), at + Vector2(2, -9), at + Vector2(2, -4), at + Vector2(6, 4), at + Vector2(4, 8), at + Vector2(-4, 8), at + Vector2(-6, 4), at + Vector2(-2, -4)])
	if full:
		draw_colored_polygon(pts, Color(0.80, 0.24, 0.10, _show))
	pts.append(pts[0])
	draw_polyline(pts, Color(BONE, 0.7 * _show), 1.2, true)


func _text(at: Vector2, text: String, px: int, c: Color, centre: bool) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var o := at - Vector2(w * 0.5 if centre else 0.0, 0)
	draw_string(font, o + Vector2(1, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, c.a * 0.8))
	draw_string(font, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
