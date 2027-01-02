"""Blender 4.3, metres. Run after bake_tyres.py. See ASSETS.md."""
import bpy
from mathutils import Vector
from math import cos, sin, pi, tau
from pathlib import Path
import sys
import json
import struct

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build/wheels"
ART = ROOT / "project/art/vehicles"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
parts = bpy.data.collections.new("KX81 • parts for export")
scene.collection.children.link(parts)
studio = bpy.data.collections.new("Studio • excluded from GLB")
scene.collection.children.link(studio)


def rgb(code):
    return tuple(((c/255.0+.055)/1.055)**2.4 if c > 10 else c/3294.6
                 for c in bytes.fromhex(code)) + (1,)


def material(name, metallic, roughness, color=None, tyre=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = True
    nt = mat.node_tree
    bs = nt.nodes.get("Principled BSDF")
    bs.inputs["Metallic"].default_value = metallic
    bs.inputs["Roughness"].default_value = roughness
    if tyre:
        for i, suffix in enumerate(("rubber", "normal")):
            node = nt.nodes.new("ShaderNodeTexImage")
            node.location = (-690, 350-i*360)
            tex = bpy.data.images.load(str(OUT / f"{tyre}_{suffix}.png"))
            node.image = tex
            tex.name = f"KX81_{tyre}_{suffix}"
            if i:
                tex.colorspace_settings.name = 'Non-Color'
                nmap = nt.nodes.new("ShaderNodeNormalMap")
                nmap.location = (-310, -30)
                nt.links.new(node.outputs[0], nmap.inputs["Color"])
                nt.links.new(nmap.outputs[0], bs.inputs["Normal"])
            else:
                nt.links.new(node.outputs[0], bs.inputs["Base Color"])
            tex.pack()
    elif color:
        bs.inputs["Base Color"].default_value = rgb(color)
        mat.diffuse_color = rgb(color)
    else:
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Finish"
        attr.location = (-380, 220)
        nt.links.new(attr.outputs[0], bs.inputs["Base Color"])
    return mat


class Part:
    def __init__(self):
        self.verts, self.faces, self.colors, self.uv = [], [], [], []

    def add(self, xyz, color, uv=None):
        self.verts.append(tuple(c*.001 for c in xyz))
        self.colors.append(color)
        self.uv.append(uv)
        return len(self.verts)-1

    def join(self, a, b, wrap=True):
        for i in range(len(a) - int(not wrap)):
            j = (i+1) % len(a)
            self.faces.append((a[i], b[i], b[j], a[j]))

    def lathe(self, profile, steps=64, centre=(0, 0), closed=False, tyre=False):
        # X outward. Starting on the visible face, progress towards the lip.
        rings = []
        for x, radius, shade in profile:
            row = []
            for j in range(steps+int(tyre)):
                a = tau*j/steps
                uv = (1-2*j/steps, 1-shade/512.0) if tyre else None
                row.append(self.add((x, centre[0]+radius*cos(a), centre[1]+radius*sin(a)),
                                    None if tyre else shade, uv))
            rings.append(row)
        for k in range(len(rings)-int(not closed)):
            self.join(rings[k], rings[(k+1) % len(rings)], not tyre)
        if not closed and not tyre:
            self.faces.extend([tuple(rings[0]), tuple(reversed(rings[-1]))])

    def finish(self, name, mat):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        mesh.update()
        if self.colors[0]:
            col = mesh.color_attributes.new(name='Finish', type='BYTE_COLOR', domain='POINT')
            for p, c in zip(col.data, self.colors):
                p.color = rgb(c)
        if self.uv[0]:
            uv = mesh.uv_layers.new(name="Casing")
            for loop in mesh.loops:
                uv.data[loop.index].uv = self.uv[loop.vertex_index]
        for p in mesh.polygons:
            p.use_smooth = len(p.vertices) == 4
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(name, mesh)
        parts.objects.link(obj)
        print("KX81", name, len(mesh.vertices), "points", len(mesh.loop_triangles), "triangles")
        return obj


POLISH, INOX, DARK, BLACK = "e2e6ec", "959eac", "393d47", "15171c"


def spoke(m, axis, sign, kind, face, flank, edge):
    # A closed tapered section with rolled shoulders, a milled face and a
    # changing offset. Rake is measured around X. Paired forks on the OEM rim.
    if kind == 'steel':
        sections = [(63, 78, 14, .082), (85, 89, 13, .088), (123, 107, 11, .117),
                    (178, 121, 9, .177), (226, 125, 11, .191), (248, 122, 15, .195)]
    elif kind == 'bronze':
        sections = [(64, 78, 29, 0), (81, 82, 34, .002), (108, 95, 30, .019),
                    (163, 117, 23, .048), (208, 126, 24, .056),
                    (228, 126, 28, .056), (247, 119, 34, .056)]
    else:
        sections = [(66, 79, 17, 0), (90, 86, 15, .033), (125, 105, 13, .097),
                    (176, 119, 11, .178), (216, 128, 12, .226),
                    (233, 128, 15, .239), (250, 122, 19, .244)]
    rows = []
    for radius, x, w, rake in sections:
        a = axis+sign*rake*(1.58 if kind == 'silver' else 1.0)
        back = max(81 if radius >= 155 else 45, x-32)
        bevel = min(4.0, w*.22)
        # Traversed from the trailing wall to the face, then inboard.
        section = [(x-10, -w, flank), (x-5, -w, flank), (x-1, -w+bevel, edge),
                   (x, -w+bevel+1, face)]
        if kind == "bronze":
            section.extend([(x+.6, -.48*w, face), (x-1.2, -.33*w, face),
                            (x-1.2, .33*w, face), (x+.6, .48*w, face)])
        if kind == "silver":
            section.extend([(x+1, -.10*w, edge), (x-1, .05*w, face)])
        section += [(x-1.5, w-bevel, face), (x-4, w-1, edge), (x-7, w, flank),
                    (back+4, w-2, flank), (back, w-5, DARK),
                    (back, -w+5, DARK), (back+4, -w+2, flank)]
        row = [m.add((depth, radius*cos(a)-t*sin(a), radius*sin(a)+t*cos(a)), shade)
               for depth, t, shade in section]
        if rows:
            m.join(rows[-1], row)
        rows.append(row)
    m.faces.extend([tuple(rows[0]), tuple(reversed(rows[-1]))])


def rim(kind, face, flank, edge, rough):
    m = Part()
    lip = POLISH if kind == "silver" else edge
    m.lathe([(-113, 239, DARK), (-92, 238, DARK), (55, 237, DARK),
             (78, 236, flank), (91, 235, flank), (107, 235, face),
             (115, 238, face), (117, 241, flank), (118, 244, DARK),
             (121, 245, flank), (128, 246, lip), (131, 248, lip),
             (132, 250, lip), (132, 257, lip), (131, 259, lip),
             (128, 261, face), (124, 262, face), (118, 262, DARK),
             (117, 267, flank), (113, 268, DARK), (-114, 268, DARK),
             (-117, 264, INOX), (-117, 243, INOX)], closed=True)
    # Dished hub, a thin diamond-cut edge around the cap and a black ceramic inset.
    m.lathe([(86, 20, BLACK), (86, 26, BLACK), (85, 28, DARK), (85, 29, INOX),
             (86, 30, POLISH), (86, 32, POLISH), (84, 33, BLACK), (82, 34, DARK),
             (82, 36, face), (82, 65, face), (81, 69, edge), (78, 73, face),
             (74, 75, flank), (61, 76, flank), (43, 70, DARK), (39, 61, DARK)], 40)
    # Original two-piece inset emblem.
    for side in (-1, 1):
        p = [m.add((86.6, y+z*.42+side*6, z), POLISH if side < 0 else edge)
             for y, z in [(-3.5, -12), (3.5, -12), (3.5, 12), (-3.5, 12)]]
        m.faces.append(tuple(p))
    for j in range(5):
        a = tau*j/5+pi/2
        centre = (54*cos(a), 54*sin(a))
        m.lathe([(82.4, 9, BLACK), (82.5, 13, BLACK), (83.6, 14, flank),
                 (83.7, 15, edge), (81, 16, face), (79, 12, flank)], 12, centre)
        m.lathe([(91, 6, DARK), (91.4, 7, INOX), (91.4, 9, POLISH),
                 (89, 11, INOX), (83, 11, DARK), (82, 10, DARK)], 6, centre)
    if kind == "steel":
        for i in range(7):
            for side in (-1, 1):
                spoke(m, pi/2 + i*tau/7, side, kind, face, flank, edge)
    else:
        n = 6 if kind == "bronze" else 10
        for i in range(n):
            spoke(m, pi/2 + i*tau/n, 1, kind, face, flank, edge)
    return m.finish("Rim_"+kind, material("Forged_"+kind, .81, rough))


def tyre(kind):
    # Coordinates in mm and corresponding rows in the flattened tread map.
    half = [(101, 260, 510), (117, 262, 502), (121, 268, 496),
            (122, 274, 490), (124, 288, 475), (123, 301, 462),
            (120, 311, 450), (116, 321, 437), (108, 328, 422),
            (99, 332, 404), (88, 335, 384), (72, 340, 366),
            (53, 347, 342)]
    m = Part()
    m.lathe(half + [(-x, r, 512-y) for x, r, y in reversed(half)], 72, tyre=True)
    return m.finish("Tyre_"+kind, material("Radial_"+kind, 0, .71, tyre=kind))


def rotor():
    m = Part()
    steel, machined = "56585a", "787b7c"
    m.lathe([(41, 66, DARK), (41, 80, DARK), (40, 87, INOX), (32, 101, DARK),
             (30, 113, BLACK), (29, 120, DARK), (28, 126, steel),
             (28, 132, machined), (28, 141, steel), (28, 145, machined),
             (28, 158, steel), (28, 172, machined), (28, 178, steel),
             (28, 190, machined), (28, 202, steel), (27, 206, INOX),
             (20, 206, DARK), (19, 196, BLACK), (7, 196, BLACK),
             (6, 206, DARK), (0, 206, steel), (-1, 200, steel),
             (-1, 115, DARK), (-19, 72, DARK)], 48)
    # Face recesses, four per swept cooling row. No transparent decals.
    for k in range(20):
        for j in range(4):
            r, a = 141+17*j, k*tau/20+.039*j
            m.faces.append(tuple(m.add((28.45, r*cos(a)+3.35*cos(i*tau/7),
                                       r*sin(a)+3.35*sin(i*tau/7)), BLACK)
                                 for i in range(7)))
    return m.finish("Brake_Rotor", material("Ventilated", .56, .47))


rims = [rim("steel", "a6afba", "454b57", "d6dce2", .305),
        rim("bronze", "c38b51", "755032", "e7bb86", .265),
        rim("silver", "c5ced8", "595d6c", "f1f4fd", .215)]
tyres = [tyre(kind) for kind in ("factory", "grip", "slick")]
rotor()
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(ART / "KX81-Wheels.glb"), use_selection=True,
                          export_format='GLB', export_yup=True, export_animations=False,
                          export_cameras=False, export_lights=False, export_tangents=False)


# All three tyres share a carcass. Reuse identical glTF streams, including
# their indices and UVs, instead of keeping multiple copies in the GLB.
def deduplicate(path):
    src = path.read_bytes()
    size = struct.unpack_from("<I", src, 12)[0]
    doc = json.loads(src[20:20+size])
    buf = src[28+size:]
    blocks, offsets = bytearray(), {}
    for v in doc["bufferViews"]:
        start = v.get("byteOffset", 0)
        raw = buf[start:start+v["byteLength"]]
        if raw not in offsets:
            offsets[raw] = len(blocks)
            blocks.extend(raw)
            blocks.extend(bytes(-len(blocks) % 4))
        v["byteOffset"] = offsets[raw]
    doc["buffers"][0]["byteLength"] = len(blocks)
    meta = json.dumps(doc, separators=(",", ":")).encode("utf8")
    meta += b" " * (-len(meta) % 4)
    path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28+len(meta)+len(blocks),
                                 len(meta), b"JSON") + meta +
                     struct.pack("<I4s", len(blocks), b"BIN\0") + blocks)


deduplicate(ART / "KX81-Wheels.glb")


def show_caliper():
    # The actual front right stationary caliper from the owner's existing car.
    src = (ART / "Narek-KX81-v5.glb").read_bytes()
    size = struct.unpack_from("<I", src, 12)[0]
    doc = json.loads(src[20:20+size])
    n = next(n for n in doc["nodes"] if n["name"] == "Wheel_FR__Brake_Caliper")
    primitive = doc["meshes"][n["mesh"]]["primitives"][0]

    def stream(idx):
        a = doc["accessors"][idx]
        v = doc["bufferViews"][a["bufferView"]]
        offset = size+28+v.get("byteOffset", 0)+a.get("byteOffset", 0)
        fmt = "<"+{5126: "3f", 5123: "H", 5125: "I"}[a["componentType"]]
        stride = v.get("byteStride", struct.calcsize(fmt))
        return [struct.unpack_from(fmt, src, offset+i*stride) for i in range(a["count"])]

    pts = [(x, -z, y) for x, y, z in stream(primitive["attributes"]["POSITION"])]
    ids = [i[0] for i in stream(primitive["indices"])]
    m = bpy.data.meshes.new("Stationary")
    m.from_pydata(pts, [], [ids[i:i+3] for i in range(0, len(ids), 3)])
    data = doc["materials"][primitive["material"]]["pbrMetallicRoughness"]
    mat = material("Caliper", data.get("metallicFactor", 1),
                   data.get("roughnessFactor", 1), "913224")
    mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = data["baseColorFactor"]
    m.materials.append(mat)
    studio.objects.link(bpy.data.objects.new("Caliper • reference", m))


def aim(obj, pos, target=(0, 0, 0)):
    obj.location = pos
    obj.rotation_euler = (Vector(target)-Vector(pos)).to_track_quat("-Z", "Y").to_euler()


def softbox(name, pos, w, h, watts, tint):
    light = bpy.data.lights.new(name, type="AREA")
    light.shape = 'RECTANGLE'
    light.size, light.size_y = w, h
    light.energy, light.color = watts, tint
    obj = bpy.data.objects.new(name, light)
    studio.objects.link(obj)
    aim(obj, pos)


def select_set(index):
    for j, pair in enumerate(zip(rims, tyres)):
        for obj in pair:
            obj.hide_render = obj.hide_viewport = (j != index)


show_caliper()
ground = bpy.data.meshes.new("Studio floor")
ground.from_pydata([(x, y, -.347) for x, y in ((-250, -250), (250, -250), (250, 250), (-250, 250))],
                   [], [(0, 1, 2, 3)])
ground.materials.append(material("Graphite floor", .14, .46, "494c53"))
studio.objects.link(bpy.data.objects.new("Floor", ground))
scene.world = bpy.data.worlds.new("Charcoal")
scene.world.color = (.155, .173, .22)
cam = bpy.data.objects.new("Product 85", bpy.data.cameras.new("Perspective"))
studio.objects.link(cam)
cam.data.lens = 85
aim(cam, (1.75, -1.11, .55), (0, 0, -.006))
scene.camera = cam
softbox("Large key", (1.05, .9, 1.35), 1.6, .52, 64, (1, .94, .84))
softbox("Strip", (.72, -1.3, .58), .27, 1.6, 50, (.85, .93, 1))
softbox("Kicker", (-.6, .57, .91), .4, 1.6, 74, (.63, .77, 1))
softbox("Ceiling", (-.18, -.21, 1.1), .82, 1.4, 24, (1, 1, 1))
softbox("Edge", (1.2, .56, -.127), .3, .68, 8, (1, .84, .66))
scene.render.engine = 'CYCLES'
scene.cycles.samples = 256
scene.cycles.adaptive_threshold = .018
scene.cycles.sample_clamp_indirect = 4.0
scene.view_settings.exposure = -.65
scene.cycles.max_bounces = 3
scene.cycles.use_denoising = False
scene.render.resolution_x = scene.render.resolution_y = 1280
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = "//KX81.png"
select_set(1)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "KX81-Wheels.blend"), compress=True)
if "--proof" in sys.argv:
    scene.render.resolution_percentage = 50
    scene.cycles.samples = 6
if "--render" in sys.argv:
    for k in (1, 0, 2):
        select_set(k)
        scene.render.filepath = str(OUT / f"{rims[k].name}-{tyres[k].name}.png")
        bpy.ops.render.render(write_still=True)
