"""Shared mesh cleanup, decimation and glTF export for the rig job.

Blender is Z-up. With export_yup, Blender (x, y, z) becomes glTF (x, z, -y).
Godot 4.7 imports that glTF without another axis flip, so:
    godot (x, y, z) = (blender_x, blender_z, -blender_y)
Feet on the ground are Blender z = 0. A figure that faces Blender +Y faces Godot -Z.
A sword whose flat normal is Blender -Y has that flat facing Godot +Z.
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "logs" / "shots"

# godot (x, y, z) from a blender point
def to_godot(p):
    return (float(p[0]), float(p[2]), float(-p[1]))


def enable_gltf():
    import addon_utils
    addon_utils.enable("io_scene_gltf2")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    enable_gltf()


def args_after_dd():
    argv = sys.argv
    if "--" not in argv:
        return []
    return argv[argv.index("--") + 1:]


def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [o for o in bpy.data.objects if o not in before and o.type == "MESH"]


def _apply_world(obj):
    """Bake the full world matrix into the vertices and clear the transform."""
    activate(obj)
    if obj.parent is not None:
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if obj.data and obj.data.users > 1:
        obj.data = obj.data.copy()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def join_meshes(objs):
    alive = [o for o in objs if o.type == "MESH" and len(o.data.vertices) > 0]
    if not alive:
        raise RuntimeError("no mesh data in the input")
    for o in alive:
        _apply_world(o)
    activate(alive[0])
    for o in alive:
        o.select_set(True)
    if len(alive) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    # Drop anything that is not this mesh (empties, cameras the importer added).
    for o in list(bpy.data.objects):
        if o != obj:
            bpy.data.objects.remove(o, do_unlink=True)
    return obj


def get_verts(obj):
    n = len(obj.data.vertices)
    flat = np.empty(n * 3, dtype=np.float64)
    obj.data.vertices.foreach_get("co", flat)
    return flat.reshape(-1, 3)


def set_verts(obj, verts):
    arr = np.asarray(verts, dtype=np.float64).reshape(-1)
    obj.data.vertices.foreach_set("co", arr)
    obj.data.update()


def recalc_normals(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def merge_doubles(obj, dist):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=float(dist))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def drop_loose(obj, min_ratio=0.01):
    """Delete islands smaller than min_ratio of the largest island. Returns the count removed."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    seen = set()
    islands = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        comp = [v]
        while stack:
            cur = stack.pop()
            for e in cur.link_edges:
                other = e.other_vert(cur)
                if other.index not in seen:
                    seen.add(other.index)
                    stack.append(other)
                    comp.append(other)
        islands.append(comp)
    if len(islands) <= 1:
        bm.free()
        return 0
    islands.sort(key=len, reverse=True)
    main = len(islands[0])
    doomed = []
    for comp in islands[1:]:
        if len(comp) < max(8, int(min_ratio * main)):
            doomed.extend(comp)
    removed = len(doomed)
    if doomed:
        bmesh.ops.delete(bm, geom=doomed, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return removed


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def decimate_to(obj, target):
    """Collapse-decimate toward target triangles. UVs stay on the mesh."""
    target = int(target)
    current = tri_count(obj)
    if current <= target or current < 20:
        return current
    activate(obj)
    # Two passes: the collapse ratio is only approximate.
    for _ in range(3):
        current = tri_count(obj)
        if current <= int(target * 1.08):
            break
        ratio = max(0.02, min(0.95, target / float(current)))
        mod = obj.modifiers.new("Decimate", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return tri_count(obj)


def downscale_textures(max_edge=2048):
    changed = 0
    for img in bpy.data.images:
        if img.size[0] < 1 or img.size[1] < 1:
            continue
        w, h = int(img.size[0]), int(img.size[1])
        long_edge = max(w, h)
        if long_edge <= max_edge:
            continue
        scale = max_edge / float(long_edge)
        nw = max(1, int(round(w * scale)))
        nh = max(1, int(round(h * scale)))
        img.scale(nw, nh)
        try:
            img.pack()
        except RuntimeError:
            pass
        changed += 1
        print(f"TEXTURE {img.name} {w}x{h} -> {nw}x{nh}")
    return changed


def load_clean(path):
    """Import, join, weld exact doubles, drop floating specks. Object ends at the origin."""
    meshes = import_glb(path)
    obj = join_meshes(meshes)
    verts = get_verts(obj)
    diag = float(np.linalg.norm(verts.max(axis=0) - verts.min(axis=0)))
    merge_doubles(obj, max(diag * 1e-5, 1e-7))
    removed = drop_loose(obj, 0.01)
    print(f"CLEAN verts={len(obj.data.vertices)} loose_removed={removed} diag={diag:.4f}")
    return obj


def export_glb(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    kwargs = dict(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_animations=False,
        export_skins=True,
        export_morph=False,
        export_lights=False,
        export_cameras=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_draco_mesh_compression_enable=False,
        export_meshopt_compression_enable=False,
        export_leaf_bone=False,
        export_influence_nb=4,
        export_rest_position_armature=True,
    )
    # Drop any keyword this Blender build does not have.
    rna = {p.identifier for p in bpy.ops.export_scene.gltf.get_rna_type().properties}
    kwargs = {k: v for k, v in kwargs.items() if k in rna}
    bpy.ops.export_scene.gltf(**kwargs)
    print(f"EXPORT {path}")


def _ensure_world():
    scene = bpy.context.scene
    world = scene.world
    if world is None:
        world = bpy.data.worlds.new("World")
        scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.34, 0.33, 0.32, 1.0)
        bg.inputs[1].default_value = 0.9
    return scene


def _add_sun():
    light = bpy.data.lights.new("rig_sun", "SUN")
    light.energy = 4.5
    ob = bpy.data.objects.new("rig_sun", light)
    bpy.context.scene.collection.objects.link(ob)
    ob.rotation_euler = (math.radians(58), math.radians(8), math.radians(-28))
    fill = bpy.data.lights.new("rig_fill", "AREA")
    fill.energy = 250
    fill.size = 3.0
    fob = bpy.data.objects.new("rig_fill", fill)
    bpy.context.scene.collection.objects.link(fob)
    fob.location = (-2.2, -1.4, 2.4)
    fob.rotation_euler = (math.radians(60), 0.0, math.radians(-40))
    return ob


def _camera(name, location, target, ortho_scale):
    data = bpy.data.cameras.new(name)
    data.type = "ORTHO"
    data.ortho_scale = ortho_scale
    data.clip_start = 0.01
    data.clip_end = 200.0
    cam = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = Vector(location)
    direction = Vector(target) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Z").to_euler()
    return cam


def _marker(location, radius, color, name):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    ob.location = Vector(location)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (color[0], color[1], color[2], 1.0)
            bsdf.inputs["Emission Strength"].default_value = 1.2
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (color[0], color[1], color[2], 1.0)
    mesh.materials.append(mat)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def render_still(path, camera):
    scene = bpy.context.scene
    scene.camera = camera
    scene.render.filepath = str(path)
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_x = 840
    scene.render.resolution_y = 1100
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    try:
        scene.view_settings.view_transform = "Standard"
    except (TypeError, AttributeError):
        pass
    bpy.context.view_layer.update()
    bpy.ops.render.render(write_still=True)
    print(f"RENDER {path}")


def setup_render(obj):
    scene = _ensure_world()
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_WORKBENCH"
    try:
        scene.eevee.taa_render_samples = 8
    except AttributeError:
        pass
    _add_sun()
    for poly in obj.data.polygons:
        poly.use_smooth = True
    obj.data.update()
    bpy.context.view_layer.update()


def frame_span(obj):
    bpy.context.view_layer.update()
    dims = obj.dimensions
    return float(dims.x), float(dims.y), float(dims.z)


def clay_if_untextured(obj):
    """Give an untextured mesh a flat clay colour so the render still reads."""
    textured = False
    for mat in obj.data.materials:
        if mat and mat.node_tree:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    textured = True
    if textured:
        return
    mat = bpy.data.materials.new("clay")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.55, 0.42, 0.36, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.72
    obj.data.materials.append(mat)
