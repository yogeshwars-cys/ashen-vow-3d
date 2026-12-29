"""Blender: turns art_src/mesh/<name>.npz into assets/models/<name>.glb (decimated, textured, and rigged for characters).
blender -b --factory-startup -P tools/build_models.py -- <name> [...]
Mesh data is in Godot axes; Blender (x, y, z) = Godot (x, -z, y)."""
import bpy, sys, os
import numpy as np
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRIS = dict(acolyte=8000, penitent=9500, cantor=8000, vesna=9000, statue_saint=7000, choir_head=9000, choir_body=15000, gauntlet_arm=5000,
            sword_penitent=3500, sword_ossuary=3500, sword_thorn=3500, hook_knife=1800, maul=2500)
SURF = dict(acolyte=(.9, 0), penitent=(.6, .45), cantor=(.8, 0), vesna=(.85, 0), statue_saint=(.95, 0), choir_head=(.55, .35), choir_body=(.6, .35),
            gauntlet_arm=(.42, .8), sword_penitent=(.3, .9), sword_ossuary=(.45, .7), sword_thorn=(.28, .9), hook_knife=(.6, .6), maul=(.7, .4))
# joints read off the front paintings, in pixels; _r is the subject's right hand (image left)
J = {
    "acolyte": dict(hips=(415, 655), spine=(415, 565), chest=(415, 455), neck=(415, 335), head=(415, 275), top=(415, 140),
                    arm_r=[(300, 372), (255, 500), (215, 628), (200, 735)], arm_l=[(530, 372), (582, 500), (612, 628), (628, 735)],
                    leg_r=[(358, 690), (338, 880), (326, 1030), (300, 1088)], leg_l=[(474, 690), (494, 880), (506, 1030), (536, 1088)]),
    "penitent": dict(hips=(415, 645), spine=(415, 585), chest=(415, 470), neck=(415, 365), head=(415, 320), top=(415, 75),
                     arm_r=[(305, 412), (270, 530), (250, 648), (235, 745)], arm_l=[(527, 412), (568, 530), (590, 648), (606, 745)],
                     leg_r=[(352, 695), (340, 900), (330, 1060), (300, 1122)], leg_l=[(480, 695), (492, 900), (506, 1060), (532, 1122)]),
    "cantor": dict(hips=(412, 655), spine=(412, 580), chest=(412, 480), neck=(412, 375), head=(412, 335), top=(412, 235),
                   arm_r=[(335, 432), (265, 530), (195, 620), (130, 678)], arm_l=[(490, 432), (560, 530), (630, 620), (697, 678)],
                   leg_r=[(372, 690), (370, 880), (365, 1030), (352, 1082)], leg_l=[(455, 690), (460, 880), (462, 1030), (482, 1082)]),
}
RADIUS = dict(hips=1.7, spine=1.8, chest=1.9, neck=1.0, head=1.7, upper_arm=.85, forearm=.75, hand=.8, thigh=1.15, shin=.8, foot=.8)


def b(v):
    return Vector((v[0], -v[2], v[1]))


def make_mesh(name, d):
    me = bpy.data.meshes.new(name)
    V = d["v"]
    me.from_pydata([tuple(b(v)) for v in V], [], [tuple(int(i) for i in f) for f in d["f"]])
    uv = me.uv_layers.new(name="UVMap")
    flat = d["uv"].reshape(-1, 2).astype(np.float32).copy()
    flat[:, 1] = 1 - flat[:, 1]
    loops = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loops)
    if not np.array_equal(loops, d["f"].reshape(-1)):
        raise SystemExit("loop order changed")
    uv.data.foreach_set("uv", flat.ravel())
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    mod = ob.modifiers.new("s", "SMOOTH"); mod.factor = .35; mod.iterations = 2 if "sword" not in name else 1
    n = len(me.polygons)
    if n > TRIS[name]:
        mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = TRIS[name] / n; mod.use_collapse_triangulate = True
    for mod in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if not (name.startswith("sword") or name == "hook_knife"):
        side_chart(ob, d["side_map"])
    if name.startswith("sword") or name == "hook_knife":
        bpy.ops.object.shade_smooth_by_angle(angle=.6)
    else:
        bpy.ops.object.shade_smooth()
    return ob


def side_chart(ob, sm):
    """Faces that look sideways take their colour from the side painting instead of the stretched front one."""
    me = ob.data
    uv = me.uv_layers.active.data
    vn = me.vertex_normals
    for p in me.polygons:
        n = sum((vn[v].vector for v in p.vertices), Vector()) / len(p.vertices)
        if abs((n + p.normal * .5).normalized().x) < .74:
            continue
        for li in p.loop_indices:
            z = -me.vertices[me.loops[li].vertex_index].co.y
            uv[li].uv.x = .75 + .25 * min(max(z * sm[0] + sm[1], .01), .99)


def material(name, ob):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    img = nt.nodes.new("ShaderNodeTexImage"); img.image = bpy.data.images.load(f"{ROOT}/art_src/mesh/{name}_albedo.png")
    nt.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
    nor = nt.nodes.new("ShaderNodeTexImage"); nor.image = bpy.data.images.load(f"{ROOT}/art_src/mesh/{name}_normal.png")
    nor.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nor.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value, bsdf.inputs["Metallic"].default_value = SURF[name]
    ob.data.materials.append(mat)


def rig(name, ob, d):
    j, px, cx, base, centre = J[name], float(d["px"]), float(d["cx"]), float(d["base"]), d["centre"]

    def g(p):
        return np.array([-(p[0] - cx) * px, (base - p[1]) * px, -centre[min(int(p[1]), len(centre) - 1)] * px])
    seg = [("hips", None, g(j["hips"]), g(j["spine"])), ("spine", "hips", g(j["spine"]), g(j["chest"])), ("chest", "spine", g(j["chest"]), g(j["neck"])),
           ("neck", "chest", g(j["neck"]), g(j["head"])), ("head", "neck", g(j["head"]), g(j["top"]))]
    for s in "rl":
        a, l = [g(p) for p in j["arm_" + s]], [g(p) for p in j["leg_" + s]]
        l[3] = l[3] + np.array([0, 0, -.10])
        seg += [("upper_arm_" + s, "chest", a[0], a[1]), ("forearm_" + s, "upper_arm_" + s, a[1], a[2]), ("hand_" + s, "forearm_" + s, a[2], a[3]),
                ("thigh_" + s, "hips", l[0], l[1]), ("shin_" + s, "thigh_" + s, l[1], l[2]), ("foot_" + s, "shin_" + s, l[2], l[3])]
    arm = bpy.data.armatures.new("Rig")
    ao = bpy.data.objects.new("Rig", arm)
    bpy.context.collection.objects.link(ao)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = ao; ao.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for nm, par, a, z in seg:
        eb = arm.edit_bones.new(nm)
        eb.head, eb.tail = b(a), b(z)
        if par:
            eb.parent = arm.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")
    n = len(ob.data.vertices)
    co = np.empty(n * 3, np.float32); ob.data.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    P = np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)
    D = np.empty((n, len(seg)))
    for i, (nm, par, a, z) in enumerate(seg):
        t = np.clip(((P - a) @ (z - a)) / max((z - a) @ (z - a), 1e-9), 0, 1)
        off = P - (a + t[:, None] * (z - a))
        off[:, 2] *= .6
        D[:, i] = np.linalg.norm(off, axis=1) / RADIUS[nm.rsplit("_", 1)[0] if nm[-2:] in ("_r", "_l") else nm]
        if nm[-2:] in ("_r", "_l"):  # a limb never grabs the other side
            sign = 1 if a[0] > 0 else -1
            D[P[:, 0] * sign < -.01, i] += 9
    W = np.zeros_like(D); W[np.arange(n), D.argmin(1)] = 1
    E = np.empty(len(ob.data.edges) * 2, np.int32); ob.data.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
    deg = np.bincount(E.ravel(), minlength=n)[:, None] + 1e-9
    for _ in range(9):  # soften along the surface, so separate limbs never bleed into each other
        S = np.zeros_like(W); np.add.at(S, E[:, 0], W[E[:, 1]]); np.add.at(S, E[:, 1], W[E[:, 0]])
        W = .45 * W + .55 * S / deg
    top4 = np.argsort(-W, 1)[:, :4]
    groups = [ob.vertex_groups.new(name=s[0]) for s in seg]
    for v in range(n):
        w = W[v, top4[v]]; w = w / w.sum()
        for k, x in zip(top4[v], w):
            if x > .01:
                groups[k].add([v], float(x), "REPLACE")
    ob.parent = ao
    ob.modifiers.new("Armature", "ARMATURE").object = ao


for name in sys.argv[sys.argv.index("--") + 1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    d = np.load(f"{ROOT}/art_src/mesh/{name}.npz")
    ob = make_mesh(name, d)
    material(name, ob)
    if name in J:
        rig(name, ob, d)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=f"{ROOT}/assets/models/{name}.glb", export_format="GLB", use_selection=True, export_yup=True,
                              export_image_format="JPEG", export_image_quality=88, export_tangents=True, export_animations=False)
    print("BUILT", name, len(ob.data.polygons), "tris")
