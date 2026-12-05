"""Blender: import First_Island_Floating_Village.glb, sort it into the brief's collections, save the .blend.
run: blender -b --factory-startup --python glb_to_blend.py -- <in.glb> <out.blend>
"""
import bpy, sys, json, mathutils
argv = sys.argv[sys.argv.index("--") + 1:]
GLB, OUT = argv[0], argv[1]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB, merge_vertices=False, import_shading="NORMALS")
scene = bpy.context.scene
scene.name = "First_Island_Floating_Village"

TOP = ["Island_Terrain", "Village", "Village_Defenses", "Forest", "River_And_Lake", "Mountain", "Dungeon_Entrance",
       "Colosseum", "Spawn_Markers", "Lighting", "Cameras", "Sky_And_Clouds", "Landmarks", "Collisions", "Markers"]
cols = {}
for name in TOP:
    c = bpy.data.collections.new(name); scene.collection.children.link(c); cols[name] = c

def top_ancestor(o):
    chain = []
    while o is not None:
        chain.append(o); o = o.parent
    return chain  # leaf ... root

moved = {k: 0 for k in TOP}; other = 0
for o in list(scene.objects):
    chain = top_ancestor(o)
    names = [c.name.split(".")[0] for c in chain]
    hit = next((n for n in reversed(names) if n in cols), None)
    if hit is None:
        if o.type == "CAMERA": hit = "Cameras"
        elif o.type == "LIGHT": hit = "Lighting"
    if hit is None: other += 1; continue
    for uc in list(o.users_collection): uc.objects.unlink(o)
    cols[hit].objects.link(o); moved[hit] += 1

# markers / collision helpers must not render
for cn in ("Spawn_Markers", "Collisions", "Markers"):
    cols[cn].hide_render = True
for o in scene.objects:
    if o.name.split(".")[0].startswith(("NPC_", "PlayerSpawn", "Dungeon_Entrance_Link", "GOLEM_PLACEMENT_CENTER", "Spawn_", "COL_")):
        o.hide_render = True
cols["Collisions"].hide_viewport = True

cam = bpy.data.objects.get("CAM_00_Island_Overview")
if cam: scene.camera = cam
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else scene.render.engine
scene.unit_settings.system = "METRIC"; scene.unit_settings.scale_length = 1.0

# walkable-surface extent from the terrain chunks (glTF +Y up -> Blender +Z up)
mn = mathutils.Vector((1e9, 1e9, 1e9)); mx = -mn
for o in cols["Island_Terrain"].all_objects:
    if o.type == "MESH" and o.name.startswith("Terrain_Chunk"):
        for c in o.bound_box:
            w = o.matrix_world @ mathutils.Vector(c); mn = mathutils.Vector(map(min, mn, w)); mx = mathutils.Vector(map(max, mx, w))
stats = dict(objects=len(scene.objects), meshes=len(bpy.data.meshes), materials=len(bpy.data.materials), per_collection=moved, unsorted=other,
             terrain_min=list(mn), terrain_max=list(mx), terrain_size=list(mx - mn))
markers = sorted(o.name for o in scene.objects if o.name.startswith(("NPC_", "PlayerSpawn", "Dungeon_Entrance_Link", "GOLEM", "Spawn_")))
stats["markers"] = markers
print("STATS " + json.dumps(stats))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
print("SAVED", OUT)
