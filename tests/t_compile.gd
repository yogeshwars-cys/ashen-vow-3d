## Loads every script and shader in the project so parse errors show up in one run.
extends Node

func _ready() -> void:
	var bad := 0
	var n := 0
	for dir in ["res://scripts", "res://shaders", "res://tests"]:
		for path in _walk(dir):
			n += 1
			var res := load(path)
			if res == null or (res is GDScript and not (res as GDScript).can_instantiate() and not (res as GDScript).is_abstract()):
				bad += 1
				print("FAIL load ", path)
	print("%s compile: %d files, %d bad" % ["PASS" if bad == 0 else "FAIL", n, bad])
	get_tree().quit(1 if bad else 0)

func _walk(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".gdshader"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_walk(dir + "/" + d))
	return out
