extends Node
## The whole opening ride: every recorded line is heard once, in order, uncut, with its subtitle and a moving mouth.
## Run with --fixed-fps 30 so that it goes faster than life.

const ORDER := ["sure", "none", "piece", "name", "breath", "nameless", "here", "luck", "debt"]
const HIS := ["sure", "none", "piece", "name", "here", "luck", "debt"]

var fails := 0
var now := 0.0


func check(what: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + what + "  " + info)
	if not ok:
		fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()


func _process(delta: float) -> void:
	now += delta


func run() -> void:
	Game.save_path = "user://test_%d.save" % OS.get_process_id()
	Game.settings_path = Game.save_path + ".settings"
	var seen: Array = []  # [name, start, length, widest mouth]
	var known := {}
	var idle := 0.0
	get_tree().node_added.connect(func(n: Node) -> void:
		if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D):
			return
		var s: AudioStream = n.get("stream")
		if s and s.resource_path.contains("vo_ride_") and not known.has(n.get_instance_id()):
			known[n.get_instance_id()] = true
			seen.append([s.resource_path.get_file().get_basename().trim_prefix("vo_ride_"), now, s.get_length(), 0.0]))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.goto_chapter(&"arrival", &"")
	while Game.chapter != &"arrival" or Game.player == null:
		await get_tree().process_frame
	var began := now
	var man: Figure = null
	while Game.chapter == &"arrival" and now - began < 140.0:
		await get_tree().process_frame
		if man == null or not is_instance_valid(man):
			man = _find(main)
		if man == null:
			continue
		var last: Array = seen.back() if seen else ["", -99.0, 0.0, 0.0]
		var since: float = now - last[1]
		if since < last[2]:
			last[3] = maxf(last[3], man._mouth)
		elif since > last[2] + 0.4:
			idle = maxf(idle, man._mouth)
	var names := seen.map(func(s: Array) -> String: return s[0])
	check("all nine recordings are played once, in order", names == ORDER, str(names))
	for i in seen.size():
		var s: Array = seen[i]
		if i + 1 < seen.size():
			check("'%s' is not talked over" % s[0], s[1] + s[2] <= seen[i + 1][1], "%.1f s long, next after %.1f s" % [s[2], seen[i + 1][1] - s[1]])
		if s[0] in HIS:
			check("his mouth moves with '%s'" % s[0], s[3] > 0.45, "opens to %.2f" % s[3])
		else:
			check("his mouth is still while the knight makes '%s'" % s[0], s[3] < 0.05, "%.2f" % s[3])
		var line := StringName("ride_" + ("pause" if s[0] == "breath" else String(s[0])))
		var shown := 0.0
		for l: Array in StoryData.LINES[line]:
			shown += l[2]
		check("the subtitle stays for all of '%s'" % s[0], shown >= s[2], "%.1f s for %.1f s" % [shown, s[2]])
	check("his mouth is shut between lines", idle < 0.05, "%.2f" % idle)
	check("the ride leads on", Game.chapter != &"arrival", "%.0f s, to %s" % [now - began, Game.chapter])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)


func _find(main: Node) -> Figure:
	for n in main.find_children("*", "Node3D", true, false):
		if n.get("soldier") is Figure:
			return n.get("soldier")
	return null
