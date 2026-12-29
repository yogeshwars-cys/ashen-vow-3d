"""Run by sculpt_dead.py inside Blender: collapses edges until a mesh is light. in.npz <name>_P/_T -> out.npz <name>1 (whole) and <name>0 (crude)."""
import sys
import bpy, numpy as np
a, b = sys.argv[sys.argv.index("--") + 1:]; src = np.load(a); out = {}
for name in sorted({k[:-2] for k in src}):
    P, T = src[name + "_P"], src[name + "_T"]; part = len(T) < 4000
    for tag, goal in (("1", 620 if part else 4200), ("0", 260 if part else 1250)):
        me = bpy.data.meshes.new(name); me.from_pydata(P.tolist(), [], T.tolist()); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, goal / len(T)); m.use_collapse_triangulate = True
        e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles(); v = np.empty(len(e.vertices) * 3, np.float32); e.vertices.foreach_get("co", v); t = np.empty(len(e.loop_triangles) * 3, np.int32); e.loop_triangles.foreach_get("vertices", t)
        out[name + tag + "_P"], out[name + tag + "_T"] = v.reshape(-1, 3), t.reshape(-1, 3); bpy.data.objects.remove(ob)
np.savez(b, **out)
