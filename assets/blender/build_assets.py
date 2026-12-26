#!/usr/bin/env python3
"""The Living Roads — generalized landscape architecture assets, Blender -> GLB.
Fictionalized regions only; no culturally specific / ceremonial content.
Real-world scale (1 unit = 1 m), origin at ground centre per asset, +Y up in glTF.
Run: blender -b --python build_assets.py
"""
import bpy, math, os, random, json
from mathutils import Vector, Euler

ROOT = os.path.expanduser("~/workspace/living-roads")
TEX = os.path.join(ROOT, "assets/textures")
OUT = os.path.join(ROOT, "assets/blender")
SHOT = os.path.join(ROOT, "screenshots/blender_beauty.png")
os.makedirs(OUT, exist_ok=True); os.makedirs(os.path.dirname(SHOT), exist_ok=True)
rng = random.Random(20261226)

# ---------- clean scene ----------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'; scene.unit_settings.scale_length = 1.0

# ---------- materials ----------
MATS = {}
def mat(name, tex=None, color=(1,1,1,1), rough=0.85, metallic=0.0, emission=None, e_strength=0.0, bump=0.35):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    if emission:
        for key in ("Emission Color", "Emission"):
            if key in bsdf.inputs: bsdf.inputs[key].default_value = emission; break
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = e_strength
    if tex:
        path = os.path.join(TEX, tex + ".png")
        img = bpy.data.images.load(path)
        node = m.node_tree.nodes.new("ShaderNodeTexImage"); node.image = img
        node.extension = 'REPEAT'
        # tint via multiply so one texture serves several colourways
        if color != (1,1,1,1):
            mix = m.node_tree.nodes.new("ShaderNodeMixRGB"); mix.blend_type = 'MULTIPLY'
            mix.inputs[0].default_value = 1.0; mix.inputs[2].default_value = color
            m.node_tree.links.new(node.outputs["Color"], mix.inputs[1])
            m.node_tree.links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            m.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        bpath = os.path.join(TEX, tex + "_bump.png")
        if os.path.exists(bpath) and bump > 0:
            bimg = bpy.data.images.load(bpath); bimg.colorspace_settings.name = 'Non-Color'
            bnode = m.node_tree.nodes.new("ShaderNodeTexImage"); bnode.image = bimg
            bnode.extension = 'REPEAT'
            bumpn = m.node_tree.nodes.new("ShaderNodeBump")
            bumpn.inputs["Strength"].default_value = bump
            bumpn.inputs["Distance"].default_value = 0.06
            m.node_tree.links.new(bnode.outputs["Color"], bumpn.inputs["Height"])
            m.node_tree.links.new(bumpn.outputs["Normal"], bsdf.inputs["Normal"])
    MATS[name] = m
    return m

M = {
 'log':      mat("LogWall", "log_bark", rough=0.9),
 'plank':    mat("WoodPlanks", "wood_planks", rough=0.85),
 'plank_dk': mat("WoodDark", "wood_planks", color=(0.62,0.52,0.44,1), rough=0.9),
 'beam':     mat("TimberBeam", "log_bark", color=(0.7,0.6,0.52,1), rough=0.9),
 'shingle':  mat("Shingles", "shingles", rough=0.95),
 'stone':    mat("StoneWall", "stone_wall", rough=0.95),
 'limestone':mat("Limestone", "limestone", rough=0.9),
 'plaster':  mat("Plaster", "plaster", rough=0.92),
 'plaster_warm': mat("PlasterWarm", "plaster", color=(1.0,0.88,0.74,1), rough=0.92),
 'plaster_rose': mat("PlasterRose", "plaster", color=(0.96,0.78,0.68,1), rough=0.92),
 'thatch':   mat("Thatch", "thatch", rough=1.0),
 'tile':     mat("RoofTile", "roof_tile", rough=0.8),
 'canvas':   mat("CanvasCream", "canvas", rough=0.95),
 'canvas_terra': mat("CanvasTerracotta", "canvas", color=(0.86,0.48,0.34,1), rough=0.95),
 'canvas_teal':  mat("CanvasTeal", "canvas", color=(0.36,0.62,0.60,1), rough=0.95),
 'canvas_ochre': mat("CanvasOchre", "canvas", color=(0.92,0.72,0.38,1), rough=0.95),
 'grass':    mat("Grass", "grass", rough=1.0),
 'grass_dry':mat("GrassDry", "grass", color=(1.05,0.98,0.62,1), rough=1.0),
 'dirt':     mat("Dirt", "dirt", rough=1.0),
 'pine':     mat("PineFoliage", "foliage_pine", rough=1.0, bump=0.15),
 'pine_lt':  mat("PineFoliageLight", "foliage_pine", color=(1.15,1.2,1.0,1), rough=1.0, bump=0.15),
 'broad':    mat("Broadleaf", "foliage_broad", rough=1.0, bump=0.15),
 'broad_lt': mat("BroadleafLight", "foliage_broad", color=(1.18,1.15,0.9,1), rough=1.0, bump=0.15),
 'bark':     mat("Bark", "log_bark", color=(0.66,0.58,0.5,1), rough=1.0),
 'rock':     mat("Rock", "stone_wall", color=(0.82,0.84,0.88,1), rough=0.98),
 'snow':     mat("Snow", None, color=(0.93,0.95,0.99,1), rough=0.65),
 'peak':     mat("PeakRock", "stone_wall", color=(0.62,0.66,0.74,1), rough=1.0),
 'window':   mat("WindowWarm", None, color=(1.0,0.72,0.34,1), rough=0.4,
                 emission=(1.0,0.58,0.20,1), e_strength=2.6),
 'window_dark': mat("WindowDark", None, color=(0.16,0.20,0.26,1), rough=0.25, metallic=0.1),
 'door':     mat("DoorWood", "wood_planks", color=(0.55,0.44,0.36,1), rough=0.9),
 'iron':     mat("Iron", None, color=(0.22,0.22,0.24,1), rough=0.5, metallic=0.85),
 'cloak':    mat("TravelerCloak", "cloth", color=(0.72,0.86,0.80,1), rough=0.98),
 'cloth_brown': mat("ClothBrown", "cloth", rough=0.98),
 'skin':     mat("Skin", None, color=(0.78,0.58,0.44,1), rough=0.65),
 'hat':      mat("HatStraw", "thatch", color=(1.05,0.95,0.72,1), rough=0.95),
 'pack':     mat("PackCanvas", "canvas", color=(0.62,0.58,0.44,1), rough=0.95),
 'agave':    mat("AgaveLeaf", "foliage_broad", color=(0.62,0.92,0.88,1), rough=0.8, bump=0.1),
 'tuft':     mat("GrassTuft", "grass", color=(1.1,1.02,0.66,1), rough=1.0, bump=0.1),
 'lantern':  mat("LanternGlow", None, color=(1.0,0.8,0.45,1), rough=0.35,
                 emission=(1.0,0.66,0.26,1), e_strength=4.0),
 'barrel':   mat("BarrelWood", "wood_planks", color=(0.8,0.7,0.6,1), rough=0.9),
}

# ---------- collections / offsets ----------
COLS = {}
OFFSETS = {
 'hub_northern': Vector((-23, 2.5, 0)),
 'hub_mesoamerican': Vector((0, 3.5, 0)),
 'hub_andean': Vector((23, 2.5, 0)),
 'traveler': Vector((-7.5, -5.2, 0)),
 'props': Vector((9.5, -6.0, 0)),
 'beauty_only': Vector((0, 0, 0)),
}
for name in OFFSETS:
    c = bpy.data.collections.new(name); scene.collection.children.link(c); COLS[name] = c
CUR = ['hub_northern']
def use(name): CUR[0] = name
def P(x, y, z):  # local -> world (beauty layout) coords
    o = OFFSETS[CUR[0]]; return (x + o.x, y + o.y, z + o.z)

def link(obj, material=None, bevel=0.0, smooth=False):
    COLS[CUR[0]].objects.link(obj)
    if material: obj.data.materials.append(material)
    if smooth:
        for p in obj.data.polygons: p.use_smooth = True
    if bevel > 0:
        mod = obj.modifiers.new("bev", 'BEVEL')
        mod.width = bevel; mod.segments = 2; mod.limit_method = 'ANGLE'
    return obj

# ---------- primitives ----------
def box(name, loc, dims, material, rot=(0,0,0), bevel=0.025, uv_scale=2.2):
    """Box with per-face world-ish UVs (texture repeats every ~uv_scale metres)."""
    dx, dy, dz = [d/2 for d in dims]
    verts = [(-dx,-dy,-dz),(dx,-dy,-dz),(dx,dy,-dz),(-dx,dy,-dz),
             (-dx,-dy,dz),(dx,-dy,dz),(dx,dy,dz),(-dx,dy,dz)]
    faces = [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    face_dims = [(dims[0],dims[1]),(dims[0],dims[1]),(dims[0],dims[2]),
                 (dims[1],dims[2]),(dims[0],dims[2]),(dims[1],dims[2])]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces); mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    for poly, (fu, fv) in zip(mesh.polygons, face_dims):
        for li in poly.loop_indices:
            co = verts[mesh.loops[li].vertex_index]
            # pick the two varying axes for this face
            axes = [i for i in range(3)]
            n = poly.normal
            drop = max(range(3), key=lambda i: abs(n[i]))
            axes.remove(drop)
            uv.data[li].uv = ((co[axes[0]] + fu/2) / uv_scale,
                              (co[axes[1]] + fv/2) / uv_scale)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = P(*loc); obj.rotation_euler = Euler(rot)
    bw = min(bevel, min(dims) * 0.32) if bevel else 0
    return link(obj, material, bevel=bw)

def cyl(name, loc, radius, depth, material, rot=(0,0,0), verts=14, r2=None, smooth=True):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius,
        radius2=radius if r2 is None else r2, depth=depth,
        location=P(*loc), rotation=rot)
    obj = bpy.context.active_object; obj.name = name
    for c in list(obj.users_collection): c.objects.unlink(obj)
    # scale UVs so bark/plank texture density is roughly metric
    uv = obj.data.uv_layers.active
    if uv:
        su = max(1.0, 2*math.pi*radius/2.2); sv = max(0.4, depth/2.2)
        for d in uv.data: d.uv = (d.uv[0]*su, d.uv[1]*sv)
    return link(obj, material, smooth=smooth)

def cone(name, loc, radius, depth, material, verts=12, jitter=0.0, smooth=False):
    obj = cyl(name, loc, radius, depth, material, verts=verts, r2=0.02, smooth=smooth)
    if jitter:
        for v in obj.data.vertices:
            if v.co.z > -depth/2 + 0.01:
                v.co.x += rng.uniform(-jitter, jitter)
                v.co.y += rng.uniform(-jitter, jitter)
                v.co.z += rng.uniform(-jitter*0.5, jitter*0.5)
    return obj

def sphere(name, loc, radius, material, scale=(1,1,1), jitter=0.0, subdiv=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=P(*loc))
    obj = bpy.context.active_object; obj.name = name
    for c in list(obj.users_collection): c.objects.unlink(obj)
    obj.scale = scale
    if jitter:
        for v in obj.data.vertices:
            n = v.co.normalized()
            v.co += n * rng.uniform(-jitter, jitter) * radius
    uv = obj.data.uv_layers.active
    if uv:
        s = max(1.0, 2*radius/1.6)
        for d in uv.data: d.uv = (d.uv[0]*s, d.uv[1]*s)
    return link(obj, material, smooth=True)

def roof_prism(name, loc, w, d, h, material, rot_z=0.0, uv_scale=2.0):
    """Pitched roof: ridge along local X. loc = centre of eaves plane."""
    hw, hd = w/2, d/2
    verts = [(-hw,-hd,0),(hw,-hd,0),(hw,hd,0),(-hw,hd,0),(-hw,0,h),(hw,0,h)]
    faces = [(0,1,5,4),(3,7-3,5,2) if False else (2,3,4,5),(0,4,3),(1,2,5),(0,3,2,1)]
    mesh = bpy.data.meshes.new(name); mesh.from_pydata(verts, [], faces); mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    slope = math.hypot(hd, h)
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = verts[mesh.loops[li].vertex_index]
            uv.data[li].uv = ((co[0]+hw)/uv_scale, (co[1]+hd+co[2])/uv_scale if slope else 0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = P(*loc); obj.rotation_euler = Euler((0,0,rot_z))
    return link(obj, material)

def disc(name, loc, radius, depth, material, verts=40):
    return cyl(name, loc, radius, depth, material, verts=verts, smooth=False)

def rot2(x, y, a):
    return (x*math.cos(a)-y*math.sin(a), x*math.sin(a)+y*math.cos(a))

# ---------- shared builders ----------
def pine(x, y, s=1.0, z0=0.0):
    cyl("PineTrunk", (x, y, z0+1.1*s), 0.16*s, 2.2*s, M['bark'], verts=10, r2=0.10*s)
    layers = [(1.55, 2.6, 2.6), (1.25, 2.3, 3.9), (0.92, 2.0, 5.1), (0.55, 1.7, 6.2)]
    for i, (r, h, z) in enumerate(layers):
        cone("PineFoliage", (x+rng.uniform(-0.06,0.06), y+rng.uniform(-0.06,0.06), z0+z*s),
             r*s, h*s, M['pine'] if i % 2 == 0 else M['pine_lt'], verts=11, jitter=0.14*s)

def broadleaf(x, y, s=1.0, z0=0.0):
    cyl("TreeTrunk", (x, y, z0+1.2*s), 0.20*s, 2.4*s, M['bark'], verts=10, r2=0.12*s)
    for a in (0.6, 2.4, 4.2):
        bx, by = x+math.cos(a)*0.55*s, y+math.sin(a)*0.55*s
        cyl("TreeBranch", (bx, by, z0+2.7*s), 0.07*s, 1.5*s, M['bark'], verts=8,
            rot=(math.sin(a)*0.7, -math.cos(a)*0.7, 0), r2=0.04*s)
    sphere("Canopy", (x, y, z0+3.9*s), 1.65*s, M['broad'], scale=(1.1,1.0,0.85), jitter=0.16)
    sphere("Canopy", (x+1.0*s, y+0.4*s, z0+3.3*s), 1.05*s, M['broad_lt'], scale=(1,1,0.85), jitter=0.16)
    sphere("Canopy", (x-0.95*s, y-0.35*s, z0+3.45*s), 0.95*s, M['broad_lt'], scale=(1,1,0.85), jitter=0.16)

def rock(x, y, s=1.0, z0=0.0):
    o = sphere("Rock", (x, y, z0+0.28*s), 0.55*s, M['rock'],
               scale=(1.15, 0.9, 0.62), jitter=0.22, subdiv=2)
    o.rotation_euler = Euler((0, 0, rng.uniform(0, 6.28)))
    return o

def bush(x, y, s=1.0, z0=0.0, matkey='broad'):
    sphere("Bush", (x, y, z0+0.42*s), 0.62*s, M[matkey], scale=(1.15,1.0,0.72), jitter=0.18)
    sphere("Bush", (x+0.45*s, y+0.15*s, z0+0.34*s), 0.42*s, M['broad_lt'], scale=(1,1,0.75), jitter=0.18)

def crate(x, y, z, s=0.62, rot=0.0):
    box("Crate", (x, y, z+s/2), (s, s, s), M['plank'], rot=(0,0,rot), bevel=0.02)
    for dz in (-s/2+0.05, s/2-0.05):
        box("CrateBatten", (x, y, z+s/2+dz), (s+0.03, s+0.03, 0.09), M['plank_dk'], rot=(0,0,rot), bevel=0.01)

def barrel(x, y, z=0.0):
    cyl("Barrel", (x, y, z+0.45), 0.31, 0.9, M['barrel'], verts=14, r2=0.31)
    for dz in (0.16, 0.74):
        cyl("BarrelHoop", (x, y, z+dz), 0.325, 0.06, M['iron'], verts=14)

def window_unit(cx, cy, cz, rot_z, w=0.62, h=0.8, warm=True):
    # frame + emissive pane, offset in facing direction (-Y local before rot)
    fx, fy = rot2(0, -0.03, rot_z)
    box("WindowFrame", (cx+fx, cy+fy, cz), (w+0.14, 0.07, h+0.14), M['plank_dk'], rot=(0,0,rot_z), bevel=0.015)
    px, py = rot2(0, -0.075, rot_z)
    box("WindowPane", (cx+px, cy+py, cz), (w, 0.04, h), M['window'] if warm else M['window_dark'],
        rot=(0,0,rot_z), bevel=0.005)
    mx, my = rot2(0, -0.10, rot_z)
    box("WindowMullionV", (cx+mx, cy+my, cz), (0.045, 0.03, h), M['plank_dk'], rot=(0,0,rot_z), bevel=0.005)
    box("WindowMullionH", (cx+mx, cy+my, cz), (w, 0.03, 0.045), M['plank_dk'], rot=(0,0,rot_z), bevel=0.005)

def door_unit(cx, cy, rot_z, w=0.92, h=2.05, z0=0.0):
    fx, fy = rot2(0, -0.04, rot_z)
    box("DoorFrame", (cx+fx, cy+fy, z0+h/2), (w+0.18, 0.09, h+0.1), M['beam'], rot=(0,0,rot_z), bevel=0.02)
    px, py = rot2(0, -0.09, rot_z)
    box("Door", (cx+px, cy+py, z0+h/2), (w, 0.06, h), M['door'], rot=(0,0,rot_z), bevel=0.015)
    hx, hy = rot2(w/2-0.14, -0.15, rot_z)
    sphere("DoorKnob", (cx+hx, cy+hy, z0+1.02), 0.045, M['iron'], subdiv=1)

# ============================================================ HUB 1: NORTHERN
use('hub_northern')
disc("ClearingGround", (0, 0, -0.09), 10.5, 0.18, M['grass'], verts=44)
disc("DirtCentre", (0, -0.5, 0.012), 4.6, 0.05, M['dirt'], verts=36)

def cabin(cx, cy, rot_z, w=4.6, d=3.8, wall_h=2.6, roof_mat='shingle'):
    def L(lx, ly): 
        rx, ry = rot2(lx, ly, rot_z); return (cx+rx, cy+ry)
    # stone footing + log walls
    box("CabinFooting", (*L(0,0), 0.22), (w+0.25, d+0.25, 0.44), M['stone'], rot=(0,0,rot_z))
    box("CabinWalls", (*L(0,0), 0.44+wall_h/2), (w, d, wall_h), M['log'], rot=(0,0,rot_z), uv_scale=2.6)
    # corner posts + top plate beams (timber framing read)
    for sx in (-1,1):
        for sy in (-1,1):
            box("CornerPost", (*L(sx*(w/2-0.02), sy*(d/2-0.02)), 0.44+wall_h/2),
                (0.24,0.24,wall_h+0.06), M['beam'], rot=(0,0,rot_z))
    for sy in (-1,1):
        box("TopPlate", (*L(0, sy*(d/2+0.02)), 0.44+wall_h-0.08), (w+0.15,0.16,0.2), M['beam'], rot=(0,0,rot_z))
    # log ends protruding at corners (front)
    for i in range(5):
        z = 0.75 + i*0.48
        for sx in (-1,1):
            px, py = L(sx*(w/2+0.08), -d/2+0.1)
            cyl("LogEnd", (px, py, z), 0.13, 0.34, M['beam'], verts=10,
                rot=(math.pi/2, 0, rot_z))
    # gable infill + roof
    roof_prism("CabinGable", (*L(0,0), 0.44+wall_h), w-0.1, d-0.1, 1.55, M['plank'], rot_z=rot_z)
    roof_prism("CabinRoof", (*L(0,0), 0.44+wall_h+0.10), w+0.95, d+1.05, 1.72, M[roof_mat], rot_z=rot_z)
    # ridge beam
    box("RidgeBeam", (*L(0,0), 0.44+wall_h+1.86), (w+1.0, 0.16, 0.14), M['beam'], rot=(0,0,rot_z))
    # stone chimney
    chx, chy = L(w*0.27, 0.35)
    box("Chimney", (chx, chy, 0.44+wall_h+1.55), (0.62,0.62,2.3), M['stone'], rot=(0,0,rot_z))
    box("ChimneyCap", (chx, chy, 0.44+wall_h+2.74), (0.8,0.8,0.14), M['rock'], rot=(0,0,rot_z))
    # door + windows on front (-Y local)
    dx, dy = L(-w*0.24, -d/2)
    door_unit(dx, dy, rot_z, z0=0.44)
    for lx in (w*0.26,):
        wx, wy = L(lx, -d/2); window_unit(wx, wy, 1.95, rot_z)
    wx, wy = L(w/2, 0.4); window_unit(wx, wy, 1.95, rot_z+math.pi/2)
    # porch step + lantern by door
    sx, sy = L(-w*0.24, -d/2-0.55)
    box("PorchStep", (sx, sy, 0.16), (1.5, 0.95, 0.32), M['plank'], rot=(0,0,rot_z))
    lx2, ly2 = L(-w*0.24+0.85, -d/2-0.18)
    box("PorchLantern", (lx2, ly2, 2.25), (0.17,0.17,0.26), M['lantern'], rot=(0,0,rot_z), bevel=0.01)
    box("PorchLanternCap", (lx2, ly2, 2.44), (0.24,0.24,0.07), M['iron'], rot=(0,0,rot_z), bevel=0.01)

cabin(-4.6, 3.4, 0.5)
cabin(4.8, 3.1, -0.55, w=4.0, d=3.4, wall_h=2.45)
cabin(-5.4, -3.2, 2.65, w=3.8, d=3.2, wall_h=2.4)
cabin(0.4, 6.6, 0.06, w=5.2, d=4.0, wall_h=2.75)
# woodpile
for row in range(3):
    for i in range(6-row):
        cyl("Firewood", (3.1+i*0.30+row*0.15, -2.6, 0.17+row*0.27), 0.145, 1.15, M['bark'],
            verts=10, rot=(math.pi/2, 0, 0.15))
box("ChoppingBlock", (2.2, -3.3, 0.24), (0.55,0.55,0.48), M['beam'], bevel=0.04)
# split-rail fence arc (front-left)
for i in range(6):
    a = math.radians(205 + i*13)
    x, y = math.cos(a)*8.6, math.sin(a)*8.6
    cyl("FencePost", (x, y, 0.55), 0.07, 1.1, M['beam'], verts=8)
    a2 = math.radians(205 + (i+0.5)*13)
    mx, my = math.cos(a2)*8.6, math.sin(a2)*8.6
    for z in (0.45, 0.85):
        box("FenceRail", (mx, my, z), (2.05, 0.09, 0.14), M['plank_dk'], rot=(0,0,a2+math.pi/2))
for (x,y,s) in [(-8.6,3.6,1.15),(-7.4,6.4,0.9),(8.7,4.4,1.25),(7.8,-0.6,0.95),
                (-8.9,-1.2,1.0),(6.2,7.0,0.85),(-2.8,8.6,1.05),(8.9,-4.6,0.8)]:
    pine(x, y, s)
for (x,y,s) in [(-2.6,-4.6,1.1),(5.8,-4.9,0.8),(-7.6,0.6,0.7),(2.9,0.8,0.55)]:
    rock(x, y, s)
for i in range(6):  # stepping-stone path to centre
    disc("PathStone", (-0.4+i*0.15, -7.6+i*1.05, 0.035), 0.42, 0.07, M['rock'], verts=9)
bush(-3.2, 1.2, 0.9, matkey='pine'); bush(3.6, 5.4, 0.8, matkey='pine')
crate(6.4, -2.2, 0); barrel(7.1, -1.5)

# ============================================================ HUB 2: MESOAMERICAN CROSSROADS (generalized)
use('hub_mesoamerican')
disc("PlazaGround", (0, 0, -0.09), 11.0, 0.18, M['grass_dry'], verts=44)
disc("StonePlaza", (0, 0, 0.03), 7.6, 0.12, M['limestone'], verts=44)
disc("PlazaInnerRing", (0, 0, 0.10), 2.1, 0.06, M['dirt'], verts=32)
cyl("PlazaCentrePost", (0, 0, 1.5), 0.11, 3.0, M['beam'], verts=10)
box("PlazaLantern", (0, 0, 3.15), (0.34,0.34,0.44), M['lantern'], bevel=0.02)
cone("PlazaLanternCap", (0, 0, 3.55), 0.36, 0.36, M['tile'], verts=4)

def flat_building(cx, cy, rot_z, w, d, h, wall='plaster'):
    def L(lx, ly):
        rx, ry = rot2(lx, ly, rot_z); return (cx+rx, cy+ry)
    box("BuildingBase", (*L(0,0), 0.18), (w+0.3, d+0.3, 0.36), M['limestone'], rot=(0,0,rot_z))
    box("BuildingWalls", (*L(0,0), 0.36+h/2), (w, d, h), M[wall], rot=(0,0,rot_z), uv_scale=3.0)
    # parapet rim + roof slab
    box("RoofSlab", (*L(0,0), 0.36+h+0.07), (w+0.24, d+0.24, 0.14), M['limestone'], rot=(0,0,rot_z))
    for sy in (-1,1):
        box("Parapet", (*L(0, sy*(d/2+0.02)), 0.36+h+0.38), (w+0.24, 0.2, 0.5), M[wall], rot=(0,0,rot_z))
    for sx in (-1,1):
        box("Parapet", (*L(sx*(w/2+0.02), 0), 0.36+h+0.38), (0.2, d+0.24, 0.5), M[wall], rot=(0,0,rot_z))
    # corner pilasters (limestone trim)
    for sx in (-1,1):
        for sy in (-1,1):
            box("Pilaster", (*L(sx*(w/2-0.05), sy*(d/2-0.05)), 0.36+h/2),
                (0.34,0.34,h), M['limestone'], rot=(0,0,rot_z))
    # awning slab over front + door/windows
    box("FrontAwning", (*L(0, -d/2-0.55), 0.36+h-0.55), (w*0.8, 1.25, 0.09), M['tile'],
        rot=(0.32, 0, rot_z))
    dx, dy = L(-w*0.22, -d/2); door_unit(dx, dy, rot_z, z0=0.36)
    for lx in (w*0.24,):
        wx, wy = L(lx, -d/2); window_unit(wx, wy, 0.36+h*0.58, rot_z, warm=(h > 3.0))
    wx, wy = L(w/2, 0.2); window_unit(wx, wy, 0.36+h*0.58, rot_z+math.pi/2, warm=False)

flat_building(-5.6, 4.6, 0.62, 5.4, 4.2, 3.4, 'plaster')
flat_building(5.8, 4.4, -0.6, 4.8, 4.0, 2.9, 'plaster_warm')
flat_building(-6.2, -3.6, 2.5, 4.4, 3.6, 2.7, 'plaster_rose')
flat_building(0.2, 7.6, 0.03, 6.2, 4.4, 3.9, 'plaster')
flat_building(6.6, -3.4, -2.45, 4.0, 3.4, 2.6, 'plaster_warm')

def stall(cx, cy, rot_z, canvas='canvas_terra'):
    def L(lx, ly):
        rx, ry = rot2(lx, ly, rot_z); return (cx+rx, cy+ry)
    for sx in (-1,1):
        for sy in (-1,1):
            px, py = L(sx*1.25, sy*0.8)
            cyl("StallPost", (px, py, 1.15), 0.055, 2.3, M['beam'], verts=8)
    box("StallCounter", (*L(0, -0.35), 0.55), (2.7, 1.0, 0.12), M['plank'], rot=(0,0,rot_z))
    box("StallCounterBody", (*L(0, -0.35), 0.27), (2.55, 0.85, 0.5), M['plank_dk'], rot=(0,0,rot_z))
    box("StallAwning", (*L(0, 0), 2.48), (3.1, 2.15, 0.06), M[canvas], rot=(0.30, 0, rot_z), bevel=0.01)
    box("StallAwningValance", (*L(0, -1.06), 2.18), (3.1, 0.05, 0.34), M[canvas], rot=(0,0,rot_z), bevel=0.01)
    # plain goods: sacks, pots, crates (no symbols)
    for i, lx in enumerate((-0.85, -0.15, 0.6)):
        gx, gy = L(lx, -0.35)
        sphere("GoodsSack", (gx, gy, 0.82), 0.27, M['pack'], scale=(1,1,0.85), jitter=0.08, subdiv=2)
    gx, gy = L(1.05, -0.35)
    cyl("ClayPot", (gx, gy, 0.82), 0.17, 0.42, M['tile'], verts=12, r2=0.11)
    gx, gy = L(1.65, 0.5); crate(gx, gy, 0.09, 0.6, rot_z+0.2)
    gx, gy = L(-1.7, 0.4); barrel(gx, gy, 0.09)

stall(-3.4, -1.6, 0.35, 'canvas_terra')
stall(3.6, -1.4, -0.3, 'canvas_teal')
stall(0.2, -4.6, 0.05, 'canvas_ochre')

def agave(x, y, s=1.0, z0=0.0):
    for i in range(11):
        a = i/11*math.pi*2
        lx, ly = x+math.cos(a)*0.34*s, y+math.sin(a)*0.34*s
        o = cone("AgaveLeaf", (lx, ly, z0+0.34*s), 0.13*s, 0.95*s, M['agave'], verts=6)
        o.rotation_euler = Euler((math.sin(a)*0.85, -math.cos(a)*0.85, 0))
        o.scale = (1.0, 0.45, 1.0)
    cone("AgaveHeart", (x, y, z0+0.42*s), 0.2*s, 0.8*s, M['agave'], verts=8)

broadleaf(-9.2, 1.8, 1.1); broadleaf(9.4, 1.2, 1.0); broadleaf(-3.4, 9.4, 0.9); broadleaf(8.8, -6.4, 0.85)
for (x,y,s) in [(-8.4,-4.8,1.0),(8.2,6.8,0.85),(-4.9,-6.8,0.8),(5.2,-6.6,0.95),(-9.6,-1.4,0.75)]:
    agave(x, y, s)
crate(-1.8, 3.4, 0.09); crate(-1.8, 3.4, 0.72, 0.52, 0.3); barrel(-0.9, 3.7, 0.09); barrel(2.4, 3.2, 0.09)
for (x,y,s) in [(-8.8,6.6,0.8),(9.0,-2.6,0.7)]:
    rock(x, y, s)
bush(-7.8, -6.6, 0.9); bush(7.6, 7.4, 0.85)

# ============================================================ HUB 3: ANDEAN HIGHLAND (generalized)
use('hub_andean')
disc("HighlandGround", (0, 0, -0.09), 11.0, 0.18, M['grass_dry'], verts=44)
# stepped agricultural terraces (back, +Y): stone retaining walls, grass treads
for i in range(4):
    w = 17.5 - i*2.6; y = 4.6 + i*1.85; top = 0.85 + i*0.85
    box("TerraceRetainingWall", (0, y, top/2), (w, 0.55, top), M['stone'], uv_scale=2.6)
    box("TerraceTread", (0, y+0.95, top-0.07), (w, 1.95, 0.16), M['grass'] if i % 2 == 0 else M['grass_dry'])
    for j in range(int(w//2.2)):  # crop-row mounds, plain geometry
        mx = -w/2 + 1.2 + j*2.2
        sphere("CropMound", (mx, y+0.95, top+0.10), 0.34, M['broad'], scale=(1.5,0.8,0.5), jitter=0.1, subdiv=1)
# terraced stone path zig-zag up the front of the terraces
for i in range(9):
    x = -3.6 + i*0.9; y = 3.1 + i*0.62; z = 0.18 + i*0.34
    box("TerraceStep", (x, y, z), (1.15, 0.85, 0.22), M['limestone'], rot=(0,0,0.12 if i%2 else -0.08))

def stone_house(cx, cy, rot_z, w=4.2, d=3.4, wall_h=2.5, roof='thatch', z0=0.0):
    def L(lx, ly):
        rx, ry = rot2(lx, ly, rot_z); return (cx+rx, cy+ry)
    box("HouseWalls", (*L(0,0), z0+wall_h/2), (w, d, wall_h), M['stone'], rot=(0,0,rot_z), uv_scale=2.4)
    roof_prism("HouseGable", (*L(0,0), z0+wall_h), w-0.15, d-0.15, 1.35, M['plaster'], rot_z=rot_z)
    roof_prism("HouseRoof", (*L(0,0), z0+wall_h+0.08), w+0.9, d+1.0, 1.55, M[roof], rot_z=rot_z)
    box("RidgeBeam", (*L(0,0), z0+wall_h+1.68), (w+0.95, 0.15, 0.13), M['beam'], rot=(0,0,rot_z))
    dx, dy = L(-w*0.22, -d/2); door_unit(dx, dy, rot_z, z0=z0)
    wx, wy = L(w*0.26, -d/2); window_unit(wx, wy, z0+1.7, rot_z)
    wx, wy = L(-w/2, 0.3); window_unit(wx, wy, z0+1.7, rot_z-math.pi/2, warm=False)
    sx, sy = L(-w*0.22, -d/2-0.5)
    box("HouseStep", (sx, sy, z0+0.11), (1.4, 0.9, 0.22), M['limestone'], rot=(0,0,rot_z))

stone_house(-5.2, -1.8, 0.45, roof='thatch')
stone_house(5.4, -1.4, -0.5, w=3.8, d=3.1, wall_h=2.35, roof='tile')
stone_house(-0.6, -5.6, 0.08, w=4.8, d=3.6, wall_h=2.6, roof='thatch')
stone_house(6.8, 2.6, -1.15, w=3.4, d=2.9, wall_h=2.25, roof='thatch', z0=0.85)
# dry-stone field walls
for i in range(5):
    box("FieldWall", (-8.4+i*0.15, -5.8+i*1.55, 0.42), (0.5, 1.6, 0.84), M['stone'], rot=(0,0,0.1))
for i in range(4):
    box("FieldWall", (8.6-i*0.1, -6.2+i*1.55, 0.42), (0.5, 1.6, 0.84), M['stone'], rot=(0,0,-0.08))

def grass_tuft(x, y, s=1.0, z0=0.0):
    for i in range(5):
        a = rng.uniform(0, 6.28)
        o = cone("GrassTuft", (x+math.cos(a)*0.09*s, y+math.sin(a)*0.09*s, z0+0.26*s),
                 0.09*s, 0.55*s, M['tuft'], verts=6)
        o.rotation_euler = Euler((math.sin(a)*0.35, -math.cos(a)*0.35, 0))

for _ in range(46):
    a = rng.uniform(0, 6.28); r = rng.uniform(3.2, 10.2)
    x, y = math.cos(a)*r, math.sin(a)*r - 1.0
    if y < 4.2: grass_tuft(x, y, rng.uniform(0.8, 1.5))
for (x,y,s) in [(-8.2,1.4,1.2),(8.4,0.4,1.0),(-3.4,-8.6,0.85),(4.2,-8.2,0.75),(-9.0,-3.4,0.8)]:
    rock(x, y, s)
bush(-7.6, -7.4, 0.8); bush(7.8, -7.8, 0.75)
crate(2.6, -3.4, 0); barrel(3.3, -2.8)
# distant peaks (separate named objects, back corners of the diorama)
for name, (x, y, r, h) in {"Peak_West": (-9.5, 10.5, 5.2, 10.5), "Peak_East": (9.8, 11.0, 6.0, 12.5)}.items():
    o = cone(name, (x, y, h/2-0.2), r, h, M['peak'], verts=9, jitter=r*0.07)
    cone(name+"_Snowcap", (x, y, h-0.2-h*0.16), r*0.34, h*0.34, M['snow'], verts=9, jitter=r*0.03)

# ============================================================ TRAVELER (~1.75 m)
use('traveler')
# boots + legs under cloak hem
for sx in (-1, 1):
    box("TravelerBoot", (sx*0.13, -0.05, 0.07), (0.15, 0.34, 0.14), M['cloth_brown'], bevel=0.03)
    cyl("TravelerLeg", (sx*0.13, 0.0, 0.34), 0.085, 0.55, M['cloth_brown'], verts=10)
# cloak: tapered cone with hem flare + shoulder cape
cloak = cone("TravelerCloak", (0, 0.02, 0.92), 0.46, 1.32, M['cloak'], verts=18, jitter=0.015, smooth=True)
cloak.scale = (1.0, 0.82, 1.0)
cape = cone("TravelerCape", (0, 0.01, 1.42), 0.34, 0.42, M['cloak'], verts=18, smooth=True)
cape.scale = (1.05, 0.85, 1.0)
cyl("TravelerBelt", (0, 0.01, 1.08), 0.30, 0.09, M['cloth_brown'], verts=16)
sphere("TravelerHead", (0, -0.01, 1.62), 0.135, M['skin'], scale=(0.92, 0.98, 1.08), subdiv=3)
# wide-brim hat
disc("TravelerHatBrim", (0, -0.01, 1.735), 0.30, 0.03, M['hat'], verts=22)
hat_top = sphere("TravelerHatCrown", (0, -0.01, 1.76), 0.155, M['hat'], scale=(1,1,0.72), subdiv=2)
cyl("TravelerHatBand", (0, -0.01, 1.745), 0.16, 0.05, M['cloth_brown'], verts=18)
# arms: sleeves angled down-forward; right hand holds staff
for sx, nm in ((-1, "TravelerArm_L"), (1, "TravelerArm_R")):
    cyl(nm, (sx*0.34, -0.10, 1.16), 0.085, 0.62, M['cloak'], verts=10,
        rot=(0.45, sx*0.38, 0), r2=0.065)
    sphere(nm+"_Hand", (sx*0.45, -0.24, 0.92), 0.062, M['skin'], subdiv=2)
# backpack + bedroll (back, +Y)
box("TravelerBackpack", (0, 0.30, 1.18), (0.46, 0.26, 0.62), M['pack'], bevel=0.07)
box("TravelerPackFlap", (0, 0.40, 1.38), (0.48, 0.08, 0.30), M['cloth_brown'], bevel=0.03)
cyl("TravelerBedroll", (0, 0.32, 1.58), 0.115, 0.58, M['canvas_terra'], verts=14, rot=(0, math.pi/2, 0))
for sx in (-1, 1):
    cyl("TravelerStrap", (sx*0.17, -0.16, 1.32), 0.035, 0.5, M['cloth_brown'], verts=8, rot=(0.25, 0, sx*0.15))
# staff in right hand, planted ahead
cyl("TravelerStaff", (0.52, -0.34, 0.85), 0.028, 1.78, M['beam'], verts=9, rot=(0.10, -0.06, 0), r2=0.022)
sphere("TravelerStaffKnob", (0.47, -0.43, 1.73), 0.05, M['beam'], subdiv=2)
# satchel at left hip
box("TravelerSatchel", (-0.40, -0.02, 0.98), (0.16, 0.34, 0.36), M['pack'], bevel=0.04)

# scale traveler so hat top lands ~1.76 m (staff slightly taller)
_off = OFFSETS['traveler']
for _o in list(COLS['traveler'].objects):
    _local = _o.location - _off
    _o.location = _off + _local * 0.94
    _o.scale = tuple(s * 0.94 for s in _o.scale)

# ============================================================ PROPS (named, spread for picking)
use('props')
# signpost (blank boards) at local x=-6
cyl("Signpost_Post", (-6, 0, 1.25), 0.075, 2.5, M['beam'], verts=10, r2=0.06)
cone("Signpost_Cap", (-6, 0, 2.62), 0.16, 0.24, M['plank_dk'], verts=4)
for i, (z, a, ln) in enumerate([(2.15, 0.35, 1.25), (1.78, -2.75, 1.1), (1.42, 1.15, 0.95)]):
    bx, by = -6+math.cos(a)*ln*0.36, math.sin(a)*ln*0.36
    box(f"Signpost_Board_{i+1}", (bx, by, z), (ln, 0.05, 0.26), M['plank'], rot=(0,0,a), bevel=0.015)
rock(-6.45, 0.35, 0.55); rock(-5.6, -0.3, 0.45)
# lantern post at x=-3
cyl("LanternPost_Post", (-3, 0, 1.5), 0.07, 3.0, M['iron'], verts=10)
disc("LanternPost_Base", (-3, 0, 0.14), 0.30, 0.28, M['stone'], verts=12)
box("LanternPost_Arm", (-2.72, 0, 2.95), (0.62, 0.07, 0.07), M['iron'], bevel=0.01)
box("LanternPost_Lamp", (-2.48, 0, 2.62), (0.30,0.30,0.42), M['lantern'], bevel=0.02)
cone("LanternPost_Cap", (-2.48, 0, 2.95), 0.30, 0.26, M['iron'], verts=4)
# bridge segment at x=0.5: arched plank deck, rails, stone abutments (spans local X)
for sx in (-1, 1):
    box("Bridge_Abutment", (0.5+sx*2.35, 0, 0.55), (0.9, 2.5, 1.1), M['stone'])
for i in range(11):
    t = i/10; x = 0.5 - 2.1 + t*4.2
    z = 1.02 + math.sin(t*math.pi)*0.55
    ang = math.cos(t*math.pi)*0.42
    box("Bridge_DeckPlank", (x, 0, z), (0.46, 2.3, 0.11), M['plank'], rot=(0, -ang, 0), bevel=0.02)
    if i % 2 == 0:
        for sy in (-1, 1):
            cyl("Bridge_RailPost", (x, sy*1.05, z+0.42), 0.05, 0.85, M['beam'], verts=8)
for sy in (-1, 1):
    for i in range(5):
        t = (i+0.5)/5; x = 0.5 - 2.1 + t*4.2
        z = 1.02 + math.sin(t*math.pi)*0.55 + 0.86
        ang = math.cos(t*math.pi)*0.42
        box("Bridge_Rail", (x, sy*1.05, z), (0.92, 0.08, 0.1), M['beam'], rot=(0, -ang, 0), bevel=0.015)
# boulders + bushes at x=4.5..7
b1 = rock(4.6, 0.2, 1.7); b1.name = "Boulder_Large"
b2 = rock(5.9, -0.5, 1.15); b2.name = "Boulder_Medium"
b3 = rock(6.8, 0.45, 0.8); b3.name = "Boulder_Small"
bush(4.4, -1.5, 1.15); bush(6.2, 1.5, 0.95); bush(7.4, -1.2, 0.8)

# ============================================================ BEAUTY SCENE
use('beauty_only')
# terrain plane + road strip running past the three hubs
box("Terrain", (0, 4, -0.28), (95, 55, 0.5), M['grass'], bevel=0.0, uv_scale=7.0)
box("RoadStrip", (0, -6.4, -0.015), (95, 4.6, 0.06), M['dirt'], bevel=0.0, uv_scale=4.0)
for x in range(-44, 45, 4):  # road edge stones
    rock(x+rng.uniform(-0.5,0.5), -8.9, rng.uniform(0.35,0.6), z0=-0.05)
    rock(x+rng.uniform(-0.5,0.5), -3.9, rng.uniform(0.35,0.6), z0=-0.05)
for x in (-36, -31, 31, 36, -14, 14):  # backdrop pines between hubs
    pine(x, 9.5+rng.uniform(-1,2), rng.uniform(1.2,1.6), z0=-0.05)
for x in (-16, 16):
    broadleaf(x, -10.5, 1.05, z0=-0.05)
# distant ridge silhouettes
for i, (x, y, r, h) in enumerate([(-34, 26, 17, 13), (-8, 30, 20, 16), (18, 28, 18, 14), (40, 24, 15, 11)]):
    cone("DistantRidge", (x, y, h/2-0.5), r, h, M['peak'], verts=9, jitter=r*0.05)
    cone("DistantRidgeSnow", (x, y, h-0.5-h*0.15), r*0.32, h*0.32, M['snow'], verts=9, jitter=r*0.02)

# world: golden-hour gradient + light haze volume
world = bpy.data.worlds.new("GoldenHour"); scene.world = world; world.use_nodes = True
wn = world.node_tree.nodes; wl = world.node_tree.links
bg = wn["Background"]
texcoord = wn.new("ShaderNodeTexCoord")
grad = wn.new("ShaderNodeTexGradient"); grad.gradient_type = 'LINEAR'
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.42
ramp.color_ramp.elements[0].color = (0.98, 0.62, 0.34, 1)   # warm horizon
ramp.color_ramp.elements[1].position = 0.72
ramp.color_ramp.elements[1].color = (0.36, 0.52, 0.78, 1)   # zenith
wl.new(texcoord.outputs["Generated"], grad.inputs["Vector"])
wl.new(grad.outputs["Color"], ramp.inputs["Fac"])
wl.new(ramp.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 0.85
vol = wn.new("ShaderNodeVolumeScatter")
vol.inputs["Color"].default_value = (1.0, 0.82, 0.62, 1)
vol.inputs["Density"].default_value = 0.006
wl.new(vol.outputs["Volume"], wn["World Output"].inputs["Volume"])

# sun low from the west + warm fill
sun_data = bpy.data.lights.new("Sun", 'SUN')
sun_data.energy = 4.2; sun_data.color = (1.0, 0.72, 0.46); sun_data.angle = 0.06
sun = bpy.data.objects.new("Sun", sun_data)
sun.rotation_euler = Euler((math.radians(68), math.radians(-18), math.radians(-128)))
COLS['beauty_only'].objects.link(sun)
fill_data = bpy.data.lights.new("Fill", 'SUN')
fill_data.energy = 0.55; fill_data.color = (0.62, 0.72, 0.95)
fill = bpy.data.objects.new("Fill", fill_data)
fill.rotation_euler = Euler((math.radians(55), 0, math.radians(40)))
COLS['beauty_only'].objects.link(fill)

cam_data = bpy.data.cameras.new("Cam"); cam_data.lens = 30
cam = bpy.data.objects.new("Cam", cam_data)
cam.location = (0, -46, 15.5)
cam.rotation_euler = Euler((math.radians(76), 0, 0))
COLS['beauty_only'].objects.link(cam); scene.camera = cam

# ---------- join hub geometry by material (few Godot draw calls; peaks stay separate) ----------
def join_by_material(coll_name, keep_prefixes=()):
    groups = {}
    for o in list(COLS[coll_name].objects):
        if o.type != 'MESH' or o.name.startswith(keep_prefixes):
            continue
        key = o.data.materials[0].name if o.data.materials else "None"
        groups.setdefault(key, []).append(o)
    for key, objs in groups.items():
        if len(objs) < 2:
            objs[0].name = f"{coll_name}_{key}"
            continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.convert(target='MESH')   # apply bevels etc.
        bpy.ops.object.join()
        joined = bpy.context.active_object
        joined.name = f"{coll_name}_{key}"
    print("JOINED", coll_name, "->", len(COLS[coll_name].objects), "objects")

for _hub in ('hub_northern', 'hub_mesoamerican', 'hub_andean'):
    join_by_material(_hub, keep_prefixes=('Peak_',))

# ---------- export GLBs (shift to origin, export, shift back) ----------
def tri_count(objs):
    dg = bpy.context.evaluated_depsgraph_get(); total = 0
    for o in objs:
        if o.type != 'MESH': continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh(); me.calc_loop_triangles()
        total += len(me.loop_triangles); ev.to_mesh_clear()
    return total

report = {}
for name in ('hub_northern', 'hub_mesoamerican', 'hub_andean', 'traveler', 'props'):
    objs = list(COLS[name].objects)
    off = OFFSETS[name]
    for o in objs: o.location = o.location - off
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_apply=True, export_yup=True)
    # bounds in local (export) space
    mins = [1e9]*3; maxs = [-1e9]*3
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        if o.type != 'MESH': continue
        ev = o.evaluated_get(dg)
        for corner in ev.bound_box:
            w = ev.matrix_world @ Vector(corner)
            for i in range(3):
                mins[i] = min(mins[i], w[i]); maxs[i] = max(maxs[i], w[i])
    report[name] = {
        "file": path, "bytes": os.path.getsize(path), "objects": len(objs),
        "triangles": tri_count(objs),
        "bounds_m": {"min": [round(v,2) for v in mins], "max": [round(v,2) for v in maxs],
                     "size": [round(maxs[i]-mins[i],2) for i in range(3)]},
        "object_names_sample": sorted({o.name for o in objs})[:24],
    }
    for o in objs: o.location = o.location + off
    print("EXPORTED", name, report[name]["bytes"], "bytes", report[name]["triangles"], "tris")

with open(os.path.join(OUT, "asset_report.json"), "w") as f:
    json.dump(report, f, indent=2)

# ---------- beauty render (Eevee if EGL present, else Cycles CPU fallback) ----------
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "living_roads_assets.blend"))
import ctypes.util
scene.render.resolution_x = 1280; scene.render.resolution_y = 720
scene.render.resolution_percentage = 100
if ctypes.util.find_library("EGL"):
    scene.render.engine = 'BLENDER_EEVEE'
    scene.eevee.taa_render_samples = 64
    print("RENDER ENGINE: Eevee")
else:
    # This VM has no libEGL / Vulkan ICD, so Eevee aborts headless.
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.cycles.device = 'CPU'
    scene.cycles.max_bounces = 4
    scene.cycles.volume_bounces = 0
    # world volume scatter is very slow on CPU; thin it right down (haze hint only)
    for n in world.node_tree.nodes:
        if n.type == 'VOLUME_SCATTER':
            n.inputs["Density"].default_value = 0.0  # CPU volume too slow; haze from world gradient
    print("RENDER ENGINE: Cycles CPU fallback (no libEGL on this VM)")
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.render.filepath = SHOT
scene.render.image_settings.file_format = 'PNG'
bpy.ops.render.render(write_still=True)
print("RENDERED", SHOT, os.path.getsize(SHOT))
print("DONE")
