"""Drops a wool cloak over the driver with Blender's cloth simulation.
python tools/drape.py  ->  art_src/driver_cloak.npz (then: tools/figures.sh driver)"""
import subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]; TMP = ROOT / "logs/tmp"
try:
    import bpy
except ImportError:
    bpy = None
import numpy as np

if bpy is None:
    sys.path.insert(0, str(ROOT / "tools")); import sculpt as S
    TMP.mkdir(parents=True, exist_ok=True)
    def body(p):
        return np.minimum(np.minimum(S.driver_core(p) - .012, S.box(p, (0, .40, -.02), (1.0, .06, .19), .02)), S.box(p, (0, .1, -.55), (1.0, .02, .3)))
    P, N, T = S.mesh(body, (-.9, .0, -.75), (.9, 1.5, .45), .014); np.savez(TMP / "driver_body.npz", P=P, T=T)
    r = subprocess.run(["C:/Program Files/Blender Foundation/Blender 5.2/blender.exe", "-b", "--factory-startup", "--python-exit-code", "1", "-P", __file__], capture_output=True, text=True)
    print("\n".join(l for l in r.stdout.splitlines() + r.stderr.splitlines() if "DRAPED" in l or "rror" in l or "line " in l)); sys.exit(r.returncode)

bpy.ops.wm.read_factory_settings(use_empty=True)
up = lambda P: np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1)  # game to Blender


def add(name, P, F_):
    m = bpy.data.meshes.new(name); m.from_pydata(up(P).tolist(), [], F_.tolist()); o = bpy.data.objects.new(name, m); bpy.context.collection.objects.link(o); return o


d = np.load(TMP / "driver_body.npz"); b = add("body", d["P"], d["T"]); b.modifiers.new("c", "COLLISION"); b.collision.thickness_outer = .006; b.collision.cloth_friction = 12
na, nr = 108, 40; a = np.linspace(0, 2 * np.pi, na, endpoint=False); t = np.linspace(0, 1, nr) ** .9; A, Q = np.meshgrid(a, t); back = .5 + .5 * np.cos(A)
far = .47 + .45 * back ** .8 + .10 * np.sin(A) ** 2; r = .085 + far * Q  # longer behind than in front
P = np.stack([np.sin(A) * r, 1.105 - .22 * Q + .010 * np.sin(A * 9 + 1) * Q + .008 * np.sin(A * 23) * Q, -.075 + np.cos(A) * r], -1).reshape(-1, 3)
i = np.arange(nr - 1)[:, None] * na; j = np.arange(na); k = (j + 1) % na; F_ = np.stack([i + j, i + k, i + na + k, i + na + j], -1).reshape(-1, 4)
c = add("cloak", P, F_); g = c.vertex_groups.new(name="pin"); g.add(list(range(na)), 1.0, "ADD"); m = c.modifiers.new("cloth", "CLOTH"); s = m.settings
s.quality = 5; s.mass = .45; s.tension_stiffness = 18; s.compression_stiffness = 18; s.shear_stiffness = 6; s.bending_stiffness = .9; s.air_damping = 1.2; s.vertex_group_mass = "pin"; m.collision_settings.distance_min = .006; m.collision_settings.use_self_collision = True; m.collision_settings.self_distance_min = .006; m.collision_settings.collision_quality = 2
sc = bpy.context.scene; sc.frame_end = 56; m.point_cache.frame_end = 56
import time; t0 = time.time()
for f in range(1, 57):
    sc.frame_set(f)
    if time.time() - t0 > 150:
        break
print("DRAPED frames", f, round(time.time() - t0), "s")
w = c.modifiers.new("fine", "SUBSURF"); w.levels = 1; w.render_levels = 1
e = c.evaluated_get(bpy.context.evaluated_depsgraph_get()); V = np.array([v.co for v in e.data.vertices]); V = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
q = np.array([p.vertices for p in e.data.polygons], np.int32); np.savez_compressed(ROOT / "art_src/driver_cloak.npz", P=V.astype(np.float32), Q=q); print("DRAPED", V.min(0).round(2), V.max(0).round(2))
