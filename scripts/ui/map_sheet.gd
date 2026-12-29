## The knight's map of Atarax: the land as it is, the places of the story in gold, the others in green, and where he stands.
class_name MapSheet
extends Control

const SIDE := 5120.0
const GOLD := Color(0.55, 0.33, 0.06)
const GREEN := Color(0.20, 0.32, 0.17)
const INK := Color(0.16, 0.10, 0.07)
const RED := Color(0.66, 0.08, 0.05)

var font: Font
var _sheet: Texture2D = load("res://assets/textures/map_sheet.png")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.012, 0.86))
	var s := minf(size.y * 0.92, size.x * 0.92)
	var o := (size - Vector2(s, s)) * 0.5
	draw_texture_rect(_sheet, Rect2(o, Vector2(s, s)), false)
	if not (Game.level and Game.level.get(&"land") is Atarax):
		return
	var k := s / 1080.0
	var spot := func(x: float, z: float) -> Vector2: return o + Vector2(x / SIDE + 0.5, z / SIDE + 0.5) * s
	var land: Atarax = Game.level.land
	for id: String in land.places:
		var p: Dictionary = land.places[id]
		var at: Vector2 = spot.call(p.at[0], p.at[2])
		var story: bool = p.kind == "story"
		var c := GOLD if story else GREEN
		var been := Game.has_flag(StringName("been_" + id))
		draw_circle(at, 9.0 * k, INK)
		draw_circle(at, 6.5 * k, c.lightened(0.25) if been else Color(0.80, 0.71, 0.55))
		var px := int((34 if story else 27) * k)
		var w := font.get_string_size(str(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var t := at + Vector2({"ironskeep": -w - 20.0 * k, "catacombs": -w * 0.75, "basetone": 20.0 * k, "indrel": 20.0 * k}.get(id, -w * 0.5), 12.0 * k if id in ["ironskeep", "basetone", "indrel"] else 44.0 * k)
		draw_string_outline(font, t, str(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(9 * k), Color(0.86, 0.78, 0.63, 0.92))
		draw_string(font, t, str(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, px, c.darkened(0.45))
	for id: StringName in Game.level.beams:
		var b: Vector3 = Game.level.beams[id].global_position
		var at: Vector2 = spot.call(b.x, b.z)
		draw_line(at, at - Vector2(0, 46 * k), RED, 5.0 * k)
		draw_circle(at, 5.0 * k, RED)
	var kept := Game.carried()
	for i in kept.size():  # what he carries, in the margin
		var y := o.y + s - (kept.size() - i) * 52.0 * k
		draw_string_outline(font, Vector2(o.x + 26 * k, y), str(kept[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k), int(9 * k), Color(0.86, 0.78, 0.63, 0.92))
		draw_string(font, Vector2(o.x + 26 * k, y), str(kept[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k), RED.darkened(0.3))
	if is_instance_valid(Game.player):
		var q: Vector3 = Game.player.global_position
		var at: Vector2 = spot.call(q.x, q.z)
		var a := -Game.player.yaw as float
		var tip := PackedVector2Array()
		for v: Vector2 in [Vector2(0, -19), Vector2(11, 13), Vector2(0, 6), Vector2(-11, 13)]:
			tip.append(at + v.rotated(a) * k)
		draw_colored_polygon(tip, INK)
		draw_polyline(tip + PackedVector2Array([tip[0]]), Color(0.95, 0.88, 0.74), 2.0 * k, true)
