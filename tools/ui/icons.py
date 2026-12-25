"""Interface icons for Crime County: one toy-like 3D style, one object each, clear background, readable at 40 pixels.
Run in Blender: exec(compile(open(path).read(), path, "exec"), {"ONLY": ["Vip"], "HERE": folder})"""
import bpy, math, json, os, random
from mathutils import Vector, Matrix, Euler
HERE = globals().get("HERE") or r"E:\Claude\crime-ui\icons"
ONLY = globals().get("ONLY")
SIZE = globals().get("SIZE") or 512
pi = math.pi

# ------------------------------------------------------------------ scene
old = bpy.data.scenes.get("CrimeUi")
if old:
    for o in list(old.objects): bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.scenes.remove(old)
for d in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.lights, bpy.data.cameras):
    for x in list(d):
        if x.users == 0: d.remove(x)
S = bpy.data.scenes.new("CrimeUi")
R = S.render
R.engine = "BLENDER_EEVEE"
R.resolution_x = R.resolution_y = SIZE
R.image_settings.file_format = "PNG"
R.image_settings.color_mode = "RGBA"; R.film_transparent = True
S.view_settings.view_transform = "Standard"
try: S.view_settings.look = "None"
except Exception: pass
for k, v in (("taa_render_samples", 64), ("use_raytracing", True), ("use_shadows", True)):
    try: setattr(S.eevee, k, v)
    except Exception: pass
W = bpy.data.worlds.get("CrimeUi") or bpy.data.worlds.new("CrimeUi")
S.world = W
W.use_nodes = True
nt = W.node_tree; nt.nodes.clear()
out = nt.nodes.new("ShaderNodeOutputWorld"); bg = nt.nodes.new("ShaderNodeBackground")
tc = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); ramp = nt.nodes.new("ShaderNodeValToRGB")
nt.links.new(tc.outputs["Generated"], sep.inputs[0]); nt.links.new(sep.outputs["Z"], ramp.inputs[0]); nt.links.new(ramp.outputs[0], bg.inputs[0]); nt.links.new(bg.outputs[0], out.inputs[0])
e = ramp.color_ramp.elements
e[0].position, e[0].color = 0.0, (.05, .05, .08, 1)
e[1].position, e[1].color = 0.75, (1, 1, 1, 1)
m = e.new(0.42); m.color = (.25, .28, .36, 1)
bg.inputs[1].default_value = 0.75

# -------------------------------------------------------------- materials
def srgb(h):
    if isinstance(h, str): h = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple((c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in h[:3]) + (1,)
cache = {}
def mat(color, rough=.32, metal=0, glow=0, coat=.4):
    key = (str(color), rough, metal, glow, coat)
    if key in cache: return cache[key]
    m = bpy.data.materials.new("ci"); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    c = srgb(color)
    b.inputs["Base Color"].default_value = c
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if "Coat Weight" in b.inputs: b.inputs["Coat Weight"].default_value = coat
    if glow:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = glow
    cache[key] = m
    return m
GOLD = lambda: mat("FFBE1C", .3, .45, .1, .6)
STEEL = lambda: mat("D5DAE2", .22, 1)
WHITE = lambda: mat("F6F7FA", .35)
INK = lambda: mat("15171D", .4)

# ---------------------------------------------------------------- shapes
group = None
def add(o, m=None, loc=(0, 0, 0), rot=(0, 0, 0), smooth=True):
    S.collection.objects.link(o)
    o.location, o.rotation_euler = loc, rot
    if m: o.data.materials.append(m)
    if smooth and o.type == "MESH":
        for p in o.data.polygons: p.use_smooth = True
    o.parent = group
    return o
def bev(o, w, seg=4):
    if w:
        b = o.modifiers.new("b", "BEVEL"); b.width, b.segments, b.limit_method, b.angle_limit = w, seg, "ANGLE", math.radians(35)
        n = o.modifiers.new("n", "WEIGHTED_NORMAL"); n.keep_sharp = True
    return o
def box(size, loc=(0, 0, 0), m=None, b=.03, rot=(0, 0, 0)):
    x, y, z = (s / 2 for s in size)
    me = bpy.data.meshes.new("box")
    me.from_pydata([(a * x, c * y, d * z) for a in (-1, 1) for c in (-1, 1) for d in (-1, 1)], [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    return bev(add(bpy.data.objects.new("box", me), m, loc, rot), b)
def lathe(profile, m, loc=(0, 0, 0), rot=(0, 0, 0), n=64, b=0):
    """spins (radius, height) points around Z"""
    v, f = [], []
    k = len(profile)
    for i in range(n):
        a = 2 * pi * i / n
        for r, z in profile: v.append((r * math.cos(a), r * math.sin(a), z))
    for i in range(n):
        j = (i + 1) % n
        for q in range(k - 1): f.append((i * k + q, j * k + q, j * k + q + 1, i * k + q + 1))
    me = bpy.data.meshes.new("lathe"); me.from_pydata(v, [], f); me.validate(); 
    o = add(bpy.data.objects.new("lathe", me), m, loc, rot)
    w = o.modifiers.new("w", "WELD"); w.merge_threshold = .0005
    e = o.modifiers.new("e", "EDGE_SPLIT"); e.split_angle = math.radians(38)
    return o
def cyl(r, h, loc=(0, 0, 0), m=None, rot=(0, 0, 0), b=.02, n=64):
    b = min(b, r * .45, h * .45)
    arc = [(r - b + b * math.sin(t), h / 2 - b + b * math.cos(t)) for t in [i * pi / 8 for i in range(5)]]
    return lathe([(0, h / 2)] + arc + [(x, -z) for x, z in reversed(arc)] + [(0, -h / 2)], m, loc, rot, n)
def ball(r, loc, m, squash=1):
    return lathe([(r * math.sin(t), r * squash * math.cos(t)) for t in [i * pi / 24 for i in range(25)]], m, loc)
def ring(R0, r, loc=(0, 0, 0), m=None, rot=(0, 0, 0), n=96):
    return lathe([(R0 + r * math.cos(t), r * math.sin(t)) for t in [i * 2 * pi / 20 for i in range(21)]], m, loc, rot, n)
def plate(pts, depth, m, loc=(0, 0, 0), b=.03, rot=(0, 0, 0), holes=()):
    """a flat shape seen from the front (x, z), with soft edges"""
    c = bpy.data.curves.new("plate", "CURVE"); c.dimensions, c.fill_mode = "2D", "BOTH"
    for ps in [pts] + list(holes):
        s = c.splines.new("POLY"); s.points.add(len(ps) - 1); s.use_cyclic_u = True
        for q, (x, z) in zip(s.points, ps): q.co = (x, z, 0, 1)
    c.extrude, c.bevel_depth, c.bevel_resolution = max(depth / 2 - b, .001), b, 4
    c.offset = -b
    o = bpy.data.objects.new("plate", c); c.materials.append(m)
    S.collection.objects.link(o)
    o.matrix_basis = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Rotation(pi / 2, 4, "X")
    o.parent = group
    return o
FONT = None
for p in (r"C:\Windows\Fonts\impact.ttf", r"C:\Windows\Fonts\ariblk.ttf"):
    if os.path.exists(p) and not FONT: FONT = bpy.data.fonts.load(p, check_existing=True)
def text(s, size, depth, m, loc=(0, 0, 0), b=.015, rot=(0, 0, 0)):
    c = bpy.data.curves.new("text", "FONT"); c.body, c.size, c.align_x, c.align_y = s, size, "CENTER", "CENTER"
    if FONT: c.font = FONT
    c.extrude, c.bevel_depth, c.bevel_resolution = depth / 2, b, 3
    o = bpy.data.objects.new("text", c); c.materials.append(m); S.collection.objects.link(o)
    o.matrix_basis = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Rotation(pi / 2, 4, "X")
    o.parent = group
    return o
def star(r, inner=.45, n=5, turn=0):
    return [((r if i % 2 == 0 else r * inner) * math.sin(i * pi / n + turn), (r if i % 2 == 0 else r * inner) * math.cos(i * pi / n + turn)) for i in range(2 * n)]
def rounded(w, h, r, n=8):
    return [(sx * (w / 2 - r) + r * math.cos(a), sz * (h / 2 - r) + r * math.sin(a)) for sx, sz, a0 in ((1, 1, 0), (-1, 1, pi / 2), (-1, -1, pi), (1, -1, 1.5 * pi)) for a in [a0 + i * pi / 2 / n for i in range(n + 1)]]
def curve(pts, n=12):
    """smooth closed outline through a few points"""
    out, k = [], len(pts)
    for i in range(k):
        p0, p1, p2, p3 = (Vector(pts[(i + d) % k]) for d in (-1, 0, 1, 2))
        for j in range(n):
            t = j / n
            q = .5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)
            out.append((q.x, q.y))
    return out
def grp(loc=(0, 0, 0), rot=(0, 0, 0), scale=1, parent=None):
    global group
    o = bpy.data.objects.new("grp", None); S.collection.objects.link(o)
    o.location, o.rotation_euler, o.scale = loc, [math.radians(a) for a in rot], (scale,) * 3
    o.parent = parent
    group = o
    return o

# ----------------------------------------------------------------- stage
def stage(tilt=(0, 0, 0), scale=1, loc=(0, 0, 0)):
    """an empty scene with three lamps. Everything that follows is tilted together"""
    global group
    for o in list(S.objects): bpy.data.objects.remove(o, do_unlink=True)
    cache.clear(); group = None
    cam = bpy.data.cameras.new("cam"); cam.lens = 85; cam.sensor_width = 36
    c = bpy.data.objects.new("cam", cam); S.collection.objects.link(c); c.location = (0, -5.2, 0); c.rotation_euler = (pi / 2, 0, 0); S.camera = c
    def lamp(loc, power, size, col=(1, 1, 1)):
        l = bpy.data.lights.new("l", "AREA"); l.energy, l.size, l.color = power, size, col
        o = bpy.data.objects.new("l", l); S.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    lamp((-2.2, -3.4, 3.0), 170, 1.8)
    lamp((3.0, -2.6, .6), 60, 2.2, (.8, .9, 1))
    lamp((0, -6.5, 1.2), 150, 4.5)
    lamp((1.4, 1.4, 2.6), 150, 1.0)
    lamp((-2.6, .9, -.6), 90, 1.2, (.75, .85, 1))
    return grp(loc, tilt, scale)

# ----------------------------------------------------------------- parts
def coin(loc, r=.2, rot=(90, 0, 0)):
    g = group; q = grp(loc, rot, r / .2, g)
    cyl(.2, .06, (0, 0, 0), GOLD(), b=.012); ring(.165, .012, (0, 0, .03), mat("FFE07A", .3, .3, .12)); ring(.165, .012, (0, 0, -.03), mat("FFE07A", .3, .3, .12))
    s = plate(star(.105), .03, mat("FFF0B0", .3, .2, .15), (0, 0, 0), .008); s.matrix_basis = Matrix.Translation((0, 0, .035))
    globals()["group"] = g
    return q
def bundle(loc, rot=(0, 0, 0), k=1, band="FFFFFF"):
    """a strapped stack of bills lying flat: 1.2 wide, .58 deep, .24 high"""
    g = group; grp(loc, rot, k, g)
    rng = random.Random(str(loc))
    green, dark, pale = mat("3FBF62", .55, coat=0), mat("1E8A45", .55, coat=0), mat("B9F2C4", .55, coat=0)
    for i in range(8):
        box((1.2 + rng.uniform(-.012, .012), .58 + rng.uniform(-.012, .012), .024), (rng.uniform(-.008, .008), rng.uniform(-.008, .008), -.108 + i * .031), pale if i % 2 else green, .006)
    top = .126
    box((1.2, .58, .02), (0, 0, top), green, .008)
    for w, d in ((1.08, .47),):
        for y in (-d / 2, d / 2): box((w, .018, .01), (0, y, top + .012), dark, 0)
        for x in (-w / 2, w / 2): box((.018, d, .01), (x, 0, top + .012), dark, 0)
    for x in (-.4, .4): cyl(.07, .012, (x, 0, top + .012), dark, b=.003, n=24)
    b = mat(band, .4)
    box((.3, .62, .3), (0, 0, .008), b, .02)
    cyl(.085, .02, (0, 0, .162), GOLD(), b=.006, n=32)
    globals()["group"] = g
def wheel(r, w, loc, axis=(0, 90, 0), spokes=6, rim=None):
    g = group; grp(loc, axis, 1, g)
    lathe([(r * .62, -w / 2), (r * .93, -w / 2), (r, -w / 2 + .12 * r), (r, w / 2 - .12 * r), (r * .93, w / 2), (r * .62, w / 2)], mat("16171B", .7, coat=0))
    c = rim or STEEL()
    lathe([(r * .66, -w * .5), (r * .62, -w * .44), (r * .58, 0), (r * .62, w * .44), (r * .66, w * .5)], c)
    for s in (-1, 1):
        cyl(r * .16, .04 * r, (0, 0, s * w * .36), c, b=.01 * r, n=24)
        for i in range(spokes):
            a = 2 * pi * i / spokes
            box((r * .56, r * .15, r * .1), (math.cos(a) * r * .34, math.sin(a) * r * .34, s * w * .34), c, .02 * r, (0, 0, a))
    cyl(r * .6, w * .3, (0, 0, 0), INK(), b=0, n=32)
    globals()["group"] = g
def nottu(k, rot, loc, paint):
    """the real Notturna from the game"""
    g = group; grp(loc, rot, k, g)
    look = {"Body": mat(paint, .55, .1, coat=.12), "Glass": mat("0B0E14", .05, .2, coat=1), "Trim": INK(), "Cabin": INK(), "Accent": mat("1B1D23", .3), "Metal": STEEL(), "LensR": mat("B30F14", .15), "Lens": mat("DDE8F4", .1),
            "LightF": mat("FFFFFF", .3, 0, 1.2), "LightD": mat("CFEFFF", .3, 0, 1.2), "LightR": mat("FF2222", .3, 0, 3), "LightW": WHITE(), "BlinkL": mat("FF9A2A", .3), "BlinkR": mat("FF9A2A", .3)}
    for p in json.load(open(r"E:\Claude\crime-icons\notturna.json")):
        me = bpy.data.meshes.new(p["name"]); me.from_pydata([(x, z, y) for x, y, z in p["v"]], [], [(a, c, b) for a, b, c in p["f"]]); me.validate()
        o = add(bpy.data.objects.new(p["name"], me), look.get(p["name"], INK()))
        w = o.modifiers.new("w", "WELD"); w.merge_threshold = .004
        e = o.modifiers.new("e", "EDGE_SPLIT"); e.split_angle = math.radians(32)
    for x in (-3.75, 3.75):
        for z in (-6.2, 5.7): wheel(1.56, 1.2, (x, z, -.335), spokes=10, rim=mat("2A2D35", .25, 1))
    globals()["group"] = g

# ----------------------------------------------------------------- icons
def sub(loc=(0, 0, 0), rot=(0, 0, 0), k=1):
    return grp(loc, rot, k, BASE)
def Hot():
    outer = curve([(0, .98), (.20, .60), (.44, .36), (.62, .02), (.60, -.42), (.36, -.78), (0, -.90), (-.36, -.78), (-.60, -.42), (-.60, .0), (-.44, .24), (-.34, .48), (-.16, .28)], 8)
    plate(outer, .30, mat("F0371C", .3, 0, .25), (0, .06, 0), .09)
    plate([(x * .70 + .02, z * .66 - .20) for x, z in outer], .26, mat("FF8A1E", .3, 0, .6), (0, -.12, 0), .07)
    plate([(-x * .40, z * .40 - .42) for x, z in outer], .22, mat("FFE15A", .3, 0, 1.3), (0, -.28, 0), .05)
def Missions():
    f, p = mat("E8A838", .55, coat=.1), mat("F8F6EC", .7, coat=0)
    plate(rounded(1.5, 1.1, .07), .05, mat("C98A22", .55, coat=.1), (0, .10, .02), .02); plate([(-.70, .52), (-.15, .52), (-.05, .70), (-.62, .70)], .05, mat("C98A22", .55, coat=.1), (0, .10, 0), .02)
    b = plate(rounded(1.2, 1.0, .03), .02, p, (.04, .03, .16), .006, (0, .05, 0)); plate(rounded(1.2, 1.0, .03), .02, p, (-.02, .0, .12), .006, (0, -.03, 0))
    for i in range(3): box((.8 - i * .12, .02, .05), (-.08 - i * .06, -.02, .46 - i * .13), mat("9AA3B2", .6, coat=0), .008)
    plate(rounded(1.56, .86, .08), .07, f, (0, -.10, -.18), .03)
    r = mat("D8202C", .35, coat=.6)
    cyl(.29, .05, (.30, -.17, -.20), r, (pi / 2, 0, 0), .015); plate(star(.17, .46), .04, mat("FFF4DC", .4), (.30, -.21, -.205), .01)
    box((.42, .03, .07), (-.36, -.15, -.08), mat("8A5A10", .6, coat=0), .01); box((.30, .03, .07), (-.42, -.15, -.24), mat("8A5A10", .6, coat=0), .01)
def Today():
    plate(rounded(1.42, 1.36, .16), .24, mat("F7F8FB", .4), (0, 0, -.06), .06)
    plate(rounded(1.42, .42, .15), .27, mat("F03A3E", .28, coat=.8), (0, -.005, .42), .06)
    for x in (-.38, .38): cyl(.065, .34, (x, -.06, .68), STEEL(), (0, 0, 0), .03, 24)
    plate([(-.38, -.24), (-.24, -.10), (-.08, -.26), (.30, .14), (.44, .0), (-.08, -.54)], .12, mat("22B455", .3, coat=.6), (0, -.17, .02), .03)
def Garage():
    sub((0, 0, -.02), (14, 0, 0), 1.0); nottu(.128, (0, 0, 32), (0, 0, 0), "E11F26")
def Jobs():
    case, edge = mat("7A3F1D", .42, coat=.5), mat("5A2C12", .5)
    for i, (x, r) in enumerate(((-.30, -10), (.02, 3), (.34, 12))):
        g = plate(rounded(.62, .5, .03), .04, mat("49C76C", .55, coat=0), (x, .02 + i * .04, .52), .01, (0, math.radians(r), 0)); plate(rounded(.50, .38, .03), .05, mat("BDF3C8", .55, coat=0), (x, .015 + i * .04, .52), .006, (0, math.radians(r), 0))
    box((1.62, .44, .98), (0, 0, -.22), case, .10); box((1.66, .46, .10), (0, 0, .02), edge, .03)
    for x in (-.52, .52): box((.13, .50, 1.00), (x, 0, -.22), edge, .03); box((.18, .10, .20), (x, -.24, .02), GOLD(), .03)
    box((.32, .10, .24), (0, -.24, .0), GOLD(), .04); cyl(.045, .05, (0, -.30, .0), INK(), (pi / 2, 0, 0), .008, 20)
def Mechanic():
    st = mat("C9D0DB", .24, .9)
    sub((0, .06, 0), (0, 42, 0))
    pts = [(-.13, -.62), (.13, -.62), (.13, .30), (.34, .46), (.36, .82), (.17, .94), (.17, .62), (0, .52), (-.17, .62), (-.17, .94), (-.36, .82), (-.34, .46), (-.13, .30)]
    plate(pts, .17, st, (0, 0, 0), .045); cyl(.23, .17, (0, 0, -.72), st, (pi / 2, 0, 0), .04); cyl(.10, .19, (0, -.005, -.72), INK(), (pi / 2, 0, 0), .01, 6)
    sub((0, -.18, 0), (0, -42, 0))
    lathe([(0, .95), (.05, .95), (.06, .88), (.06, .05), (0, .05)], st, n=24); box((.17, .045, .13), (0, 0, .90), st, .01)
    lathe([(0, .10), (.12, .10), (.15, .03), (.12, -.05), (.17, -.13), (.17, -.80), (.12, -.90), (0, -.90)], mat("F0371C", .28, coat=.8), n=10)
    ring(.165, .02, (0, 0, -.18), mat("FFC21F", .3)); ring(.165, .02, (0, 0, -.74), mat("FFC21F", .3))
def Mastery():
    lathe([(0, .80), (.56, .80), (.60, .76), (.58, .60), (.50, .22), (.30, -.06), (.12, -.16), (.09, -.30), (.13, -.42), (.30, -.50), (.30, -.56), (0, -.56)], GOLD())
    lathe([(0, .74), (.50, .80), (.48, .55), (.30, .15), (0, .05)], mat("D98E10", .4, .4))
    for s in (-1, 1): ring(.24, .055, (s * .62, 0, .42), GOLD(), (pi / 2, 0, 0))
    box((.86, .58, .24), (0, 0, -.70), mat("2B2F3A", .35, coat=.6), .05); box((.46, .05, .12), (0, -.30, -.70), GOLD(), .015)
    plate(star(.25, .46), .09, mat("FFF3C4", .3, .2, .3), (0, -.52, .40), .02)
def LayLow():
    can = mat("9A3DF0", .24, .1, coat=1)
    sub((-.18, 0, -.10), (0, -14, 0))
    lathe([(0, .52), (.34, .52), (.40, .46), (.40, -.76), (.36, -.80), (0, -.80)], can); lathe([(.40, .20), (.412, .18), (.412, -.42), (.40, -.44)], mat("F6F7FA", .35))
    lathe([(0, .62), (.26, .62), (.33, .52), (.36, .50)], STEEL()); lathe([(0, .90), (.12, .90), (.14, .86), (.14, .62), (0, .62)], mat("F6F7FA", .35), n=32); cyl(.03, .05, (.12, -.05, .80), INK(), (pi / 2, 0, 0), .005, 12)
    plate(star(.20, .5), .05, can, (0, -.40, -.12), .012)
    sub((0, 0, 0), (0, 0, 0))
    for x, z, r, c in ((.40, .74, .15, "FF4FA3"), (.62, .60, .20, "FF7FBE"), (.64, .88, .15, "FFB3D8"), (.86, .74, .13, "FF4FA3")): ball(r, (x, -.02, z), mat(c, .5, 0, .35))
def Kit():
    main, dark = mat("2F8F5B", .5, coat=.2), mat("1E6A41", .5, coat=.2)
    plate(rounded(1.18, 1.44, .36), .52, main, (0, 0, -.02), .14); ring(.17, .05, (0, .02, .78), dark, (pi / 2, 0, 0))
    plate(rounded(.86, .60, .14), .20, dark, (0, -.28, -.36), .06); box((.80, .06, .04), (0, -.40, -.20), mat("FFC21F", .3), .01); box((.07, .05, .14), (.24, -.42, -.27), GOLD(), .012)
    plate(rounded(.70, .36, .10), .10, dark, (0, -.26, .36), .04)
    for s in (-1, 1): box((.13, .20, .80), (s * .66, -.05, -.22), dark, .06)
def Map():
    cols = ("BFE8A0", "8FD07A", "BFE8A0")
    for i in range(3):
        x = (i - 1) * .52; r = (.34, -.34, .34)[i]
        sub((x, 0, -.14), (0, 0, math.degrees(r)))
        box((.56, .04, 1.16), (0, 0, 0), mat(cols[i], .7, coat=0), .01)
        box((.58, .045, .13), (0, -.004, (.16, -.02, .10)[i]), mat("F3E9D0", .7, coat=0), .004, (0, (.35, -.2, .3)[i], 0)); box((.10, .045, 1.17), ((-.08, .06, .02)[i], -.004, 0), mat("62B8F0", .6, coat=0), .004, (0, (.2, .1, -.15)[i], 0))
    sub((.14, -.42, .30), (0, 0, 0))
    r_ = mat("F0262E", .2, coat=1)
    lathe([(0, .62), (.16, .60), (.29, .50), (.34, .34), (.30, .18), (.16, -.08), (.03, -.36), (0, -.38)], r_, n=48); ball(.14, (0, -.24, .34), WHITE())
def Teams():
    pts = curve([(0, .94), (.24, .76), (.60, .80), (.72, .46), (.68, .02), (.48, -.46), (0, -.94), (-.48, -.46), (-.68, .02), (-.72, .46), (-.60, .80), (-.24, .76)], 6)
    plate(pts, .18, GOLD(), (0, 0, 0), .06); plate([(x * .82, z * .82) for x, z in pts], .12, mat("1F4FC4", .28, .2, coat=1), (0, -.07, 0), .025)
    plate(star(.50, .46), .14, mat("FFD24A", .26, .4, .12), (0, -.17, .06), .035); cyl(.15, .08, (0, -.27, .06), mat("F6F7FA", .35), (pi / 2, 0, 0), .02)
def Shop():
    bag = mat("FF3D8B", .32, coat=.7)
    v = [(-.62, -.28, -.78), (.62, -.28, -.78), (.62, .28, -.78), (-.62, .28, -.78), (-.54, -.24, .42), (.54, -.24, .42), (.54, .24, .42), (-.54, .24, .42)]
    me = bpy.data.meshes.new("bag"); me.from_pydata(v, [], [(0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)]); bev(add(bpy.data.objects.new("bag", me), bag), .05)
    box((1.12, .52, .10), (0, 0, .40), mat("D61F6C", .35, coat=.6), .03)
    for y in (-.17, .17):
        t = lathe([(.27 + .035 * math.cos(q), .035 * math.sin(q)) for q in [i * 2 * pi / 12 for i in range(13)]], WHITE(), (0, y, .46), (pi / 2, 0, 0), 48)
    d = mat("5FE4FF", .08, .1, .25, 1)
    gem = [(-.30, .10), (-.17, .26), (.17, .26), (.30, .10), (0, -.30)]
    plate(gem, .10, d, (0, -.34, -.18), .025); plate([(-.12, .09), (-.07, .20), (.07, .20), (.12, .09), (0, -.2)], .10, mat("D6FAFF", .08, 0, .5, 1), (0, -.38, -.18), .02)
def More():
    for x, z, c in ((-.42, .42, "FF5A3C"), (.42, .42, "FFC21F"), (-.42, -.42, "2FB7FF"), (.42, -.42, "39D06E")): plate(rounded(.72, .72, .18), .34, mat(c, .26, coat=.9), (x, 0, z), .10)
def RadioIcon():
    body, dark = mat("FFB52E", .28, coat=.8), mat("1B1E27", .4)
    box((1.7, .42, .92), (0, 0, -.12), body, .11); box((1.54, .1, .76), (0, -.19, -.12), dark, .06)
    for x in (-.49, .49):
        cyl(.32, .1, (x, -.25, -.16), STEEL(), (pi / 2, 0, 0), .02); lathe([(0, -.03), (.09, -.03), (.12, -.05), (.25, .045), (.265, .045)], mat("30343F", .55), (x, -.3, -.16), (pi / 2, 0, 0)); ball(.09, (x, -.3, -.16), mat("FF3D8B", .25, coat=1))
    box((.32, .06, .22), (0, -.25, .06), mat("5FE4FF", .4, 0, 1.4), .02)
    for i in range(3): box((.08, .07, .07), (-.11 + i * .11, -.25, -.26), (mat("FF4B4B", .3), WHITE(), WHITE())[i], .015)
    for x in (-.64, .64): box((.09, .12, .3), (x, .03, .42), dark, .03)
    box((1.37, .12, .1), (0, .03, .58), dark, .045)
    cyl(.02, .62, (.60, .12, .82), STEEL(), (0, .5, 0), .005, 16); ball(.045, (.75, .12, 1.09), mat("FF4B4B", .2))
def Dispatch():
    b, d = mat("FFB52E", .34, coat=.7), mat("23262F", .5)
    box((.94, .40, 1.30), (0, 0, -.26), b, .13); box((.76, .06, .98), (0, -.19, -.30), mat("30343F", .45), .08)
    cyl(.085, .74, (-.28, .02, .70), d, (0, 0, 0), .035, 24); cyl(.115, .16, (-.28, .02, .42), mat("F0262E", .3), (0, 0, 0), .025, 24); cyl(.115, .15, (.22, .02, .43), d, (0, 0, 0), .03, 24)
    box((.60, .05, .28), (0, -.225, .0), mat("7CFFB0", .4, 0, 1.0), .03)
    for i in range(4): box((.56, .04, .04), (0, -.225, -.25 - i * .095), mat("AEB6C4", .5), .01)
    for i in range(3): cyl(.055, .05, (-.19 + i * .19, -.225, -.68), (mat("F0262E", .3), WHITE(), WHITE())[i], (pi / 2, 0, 0), .015, 20)
    box((.07, .20, .42), (-.50, -.02, -.02), mat("F0262E", .3), .03)
def Backup():
    lathe([(0, -.42), (.70, -.42), (.76, -.48), (.76, -.70), (.70, -.76), (0, -.76)], mat("2B2F3A", .35, coat=.6)); ring(.70, .04, (0, 0, -.44), STEEL())
    lathe([(0, .42), (.20, .40), (.36, .30), (.45, .12), (.48, -.10), (.50, -.42), (0, -.42)], mat("2F7BFF", .1, 0, .9, 1)); ball(.20, (0, -.34, .02), mat("DDEBFF", .2, 0, 3), 1.2)
    y = mat("FFE15A", .4, 0, 1.2)
    for a in (-62, -31, 0, 31, 62): plate(rounded(.10, .28, .05), .08, y, (.86 * math.sin(math.radians(a)), .05, .02 + .82 * math.cos(math.radians(a))), .03, (0, math.radians(a), 0))
def Messages():
    a, b = mat("39D06E", .26, coat=.9), mat("F6F7FA", .35)
    p = rounded(1.24, .84, .28); plate(p, .30, a, (-.14, .08, .20), .09); plate([(-.52, -.10), (-.10, -.10), (-.56, -.44)], .24, a, (-.14, .08, -.02), .05)
    plate(rounded(.92, .62, .22), .28, b, (.34, -.22, -.38), .08); plate([(.10, -.52), (.44, -.52), (.56, -.86)], .20, b, (.22, -.22, -.04), .04)
    for i in range(3): ball(.065, (.10 + i * .24, -.40, -.38), mat("39D06E", .3))
def Cash():
    sub((0, 0, -.30), (30, 0, 0)); bundle((0, 0, 0), (0, 0, 20), 1.18, "FFB52E")
    sub((.02, .02, .06), (30, 0, 0)); bundle((0, 0, 0), (0, 0, -12), 1.18, "FFB52E")
def Print():
    sub((0, .06, .05), (0, -10, 0)); bl, w = mat("1E63D8", .5, coat=.3), mat("CFE4FF", .5, 0, .2)
    box((1.36, .05, 1.16), (0, 0, 0), bl, .02)
    for i in range(5): box((1.30, .052, .012), (0, 0, -.46 + i * .23), mat("3F82F0", .5), 0); box((.012, .052, 1.10), (-.52 + i * .26, 0, 0), mat("3F82F0", .5), 0)
    car = [(-.46, -.12), (-.46, .04), (-.26, .08), (-.10, .24), (.18, .24), (.34, .08), (.46, .04), (.46, -.12)]
    plate(car, .06, w, (0, -.01, .06), .012); plate([(x * .84, z * .74 + .012) for x, z in car], .07, bl, (0, -.012, .06), .01)
    for x in (-.24, .26): ring(.10, .022, (x, -.03, -.06), w, (pi / 2, 0, 0), 32)
    cyl(.13, 1.46, (0, -.06, -.60), mat("2F7BFF", .4, coat=.4), (0, pi / 2, 0), .03); cyl(.07, 1.48, (0, -.06, -.60), mat("9CC4FF", .5), (0, pi / 2, 0), .01)
def Lock():
    lathe([(.36 + .095 * math.cos(q), .095 * math.sin(q)) for q in [i * 2 * pi / 16 for i in range(17)]], STEEL(), (0, .02, .30), (pi / 2, 0, 0), 64)
    for s in (-1, 1): cyl(.095, .34, (s * .36, .02, .16), STEEL(), (0, 0, 0), .01, 24)
    box((1.16, .42, .92), (0, 0, -.34), GOLD(), .13); cyl(.13, .08, (0, -.21, -.26), INK(), (pi / 2, 0, 0), .02); plate([(-.055, .0), (.055, .0), (.09, -.26), (-.09, -.26)], .08, INK(), (0, -.21, -.30), .012)
def Star():
    plate(star(.96, .50), .30, GOLD(), (0, 0, -.06), .10); plate(star(.62, .50), .20, mat("FFE27A", .26, .2, .25), (0, -.12, -.05), .05)
def Settings():
    n, pts = 9, []
    for i in range(n):
        for da, r in ((-.21, .62), (-.13, .88), (.13, .88), (.21, .62)): a = 2 * pi * i / n + da; pts.append((r * math.sin(a), r * math.cos(a)))
    hole = [(.27 * math.cos(-i * 2 * pi / 32), .27 * math.sin(-i * 2 * pi / 32)) for i in range(32)]
    plate(pts, .28, mat("8C97AA", .3, .5, coat=.6), (0, 0, 0), .06, holes=[hole]); ring(.44, .05, (0, -.14, 0), mat("C9D0DB", .25, .8), (pi / 2, 0, 0)); ring(.27, .045, (0, -.12, 0), mat("FFB52E", .3, .3), (pi / 2, 0, 0))
def Daily():
    r_, g_ = mat("E8232F", .28, coat=.8), GOLD()
    box((1.20, 1.0, .82), (0, 0, -.38), r_, .06); box((1.34, 1.14, .28), (0, 0, .12), mat("FF3B45", .28, coat=.8), .06); box((.24, 1.16, 1.12), (0, 0, -.24), g_, .03); box((1.36, .24, .30), (0, 0, .12), g_, .03)
    for s in (-1, 1): o = ring(.20, .075, (s * .24, -.04, .44), g_, (pi / 2, 0, 0)); o.scale = (1.35, 1, 1); o.rotation_euler = (pi / 2, s * .45, 0)
    ball(.12, (0, -.10, .36), g_)
def Race():
    for s in (-1, 1):
        sub((s * .10, s * .05, -.02), (0, s * 24, 0))
        cyl(.045, 1.9, (0, 0, 0), STEEL(), (0, 0, 0), .02, 20); ball(.075, (0, 0, .97), GOLD())
        for i in range(4):
            for j in range(3):
                box((.235, .05, .235), (s * (.16 + i * .23), -.03 * math.sin(i * 1.3), .80 - j * .23), WHITE() if (i + j) % 2 else INK(), .008, (0, 0, .22 * math.cos(i * 1.3) * s))
def Codes():
    t = mat("FFB52E", .4, coat=.4)
    sub((0, 0, 0), (0, -16, 0)); n = 10
    def side(sx): return [(sx * (.86 - .15 * math.cos(q)), .17 * math.sin(q) * sx) for q in [(-.5 + i / n) * pi for i in range(n + 1)]]
    pts = [(-.86, .46), (.86, .46)] + [(.86 - .16 * math.cos(q), .16 * math.sin(q)) for q in [pi / 2 - i * pi / n for i in range(n + 1)]] + [(.86, -.46), (-.86, -.46)] + [(-.86 + .16 * math.cos(q), .16 * math.sin(q)) for q in [-pi / 2 + i * pi / n for i in range(n + 1)]]
    plate(pts, .13, t, (0, 0, 0), .035); plate(star(.25, .48), .06, mat("FFF4DC", .4), (-.22, -.08, 0), .015)
    for i in range(5): box((.035, .05, .10), (.38, -.06, -.34 + i * .17), mat("B5730A", .6), .01)
def Parcel():
    c = mat("C98D52", .7, coat=0)
    box((1.24, 1.10, 1.02), (0, 0, -.04), c, .03); box((.26, 1.13, 1.05), (0, 0, -.04), mat("E9C48F", .5, coat=.2), .02); box((.34, .03, .24), (.36, -.56, -.30), WHITE(), .01)
    for i in range(3): box((.24 - i * .05, .02, .03), (.36, -.58, -.24 - i * .06), INK(), .003)
def Watch():
    cyl(.72, .26, (0, 0, -.12), STEEL(), (pi / 2, 0, 0), .07); cyl(.58, .27, (0, -.01, -.12), mat("FBFBF6", .4), (pi / 2, 0, 0), .02); cyl(.10, .22, (0, 0, .70), STEEL(), (0, 0, 0), .03, 24); box((.26, .20, .12), (0, 0, .86), mat("F0262E", .3), .04)
    for i in range(12): a = i * pi / 6; box((.05 if i % 3 else .08, .02, .10 if i % 3 else .16), (.47 * math.sin(a), -.15, -.12 + .47 * math.cos(a)), INK(), .005, (0, a, 0))
    box((.07, .04, .46), (.13, -.17, .06), mat("F0262E", .3), .015, (0, .62, 0)); cyl(.07, .06, (0, -.18, -.12), INK(), (pi / 2, 0, 0), .015, 24)
def Key():
    sub((0, 0, 0), (0, 38, 0)); st = mat("DDE3EC", .30, .45, .06)
    ring(.30, .075, (0, .02, .62), GOLD(), (pi / 2, 0, 0)); plate(rounded(.70, .74, .22), .26, mat("3B4252", .32, coat=.8), (0, 0, .14), .08); cyl(.13, .06, (0, -.14, .27), mat("F0262E", .3), (pi / 2, 0, 0), .02); cyl(.13, .06, (0, -.14, -.04), mat("39D06E", .3), (pi / 2, 0, 0), .02)
    plate([(-.12, 0), (.12, 0), (.12, -.84), (0, -.99), (-.12, -.84)], .11, st, (0, 0, -.12), .025); box((.05, .13, .66), (-.02, 0, -.52), mat("AEB6C4", .4, .4), .01)
    for i, d in enumerate((.13, .08, .15, .09)): box((d, .10, .10), (.12 + d / 2 - .02, 0, -.38 - i * .155), st, .015)
def Target():
    for i, (r, c) in enumerate(((.88, "F0262E"), (.68, "F6F7FA"), (.48, "F0262E"), (.28, "F6F7FA"), (.12, "F0262E"))): cyl(r, .12, (0, .10 - i * .05, 0), mat(c, .32, coat=.7), (pi / 2, 0, 0), .025)
def Home():
    w_ = mat("FFF1D6", .5); box((1.10, .80, .80), (0, .05, -.36), w_, .03); plate([(-.84, .0), (.84, .0), (0, .72)], .98, mat("E2503E", .4), (0, .02, .02), .05)
    box((.62, .06, .56), (0, -.36, -.48), mat("8C97AA", .4, .4), .02)
    for i in range(3): box((.56, .04, .02), (0, -.40, -.62 + i * .16), INK(), .003)
    box((.62, .03, .10), (0, -.40, -.12), mat("FFC21F", .4, 0, .6), .01)
def Wheel():
    d = mat("3B4252", .36, coat=.7); ring(.72, .135, (0, 0, 0), d, (pi / 2, 0, 0)); cyl(.27, .20, (0, -.02, 0), mat("4A5265", .34, coat=.6), (pi / 2, 0, 0), .05)
    for a in (90, 210, 330): box((.52, .10, .17), (.42 * math.cos(math.radians(a - 180)), .0, .42 * math.sin(math.radians(a - 180))), mat("DDE3EC", .3, .5, .05), .03, (0, -math.radians(a - 180), 0))
    cyl(.15, .06, (0, -.13, 0), mat("F0262E", .25, coat=1), (pi / 2, 0, 0), .02); plate(star(.10, .5), .03, WHITE(), (0, -.17, 0), .006)
def Cuffs():
    st = mat("DDE3EC", .2, .9)
    for s in (-1, 1):
        ring(.38, .085, (s * .46, 0, -.18 * s), st, (pi / 2, 0, .0)); box((.26, .16, .30), (s * .46 - s * .02, -.0, -.18 * s + .36), st, .04); cyl(.045, .05, (s * .46, -.09, -.18 * s + .38), INK(), (pi / 2, 0, 0), .008, 16)
    for i in range(3): ring(.085, .03, (-.12 + i * .12, 0, .46 - i * .20), GOLD(), (pi / 2 if i % 2 else .35, 0, .5))
def Repair():
    st = STEEL(); box((1.30, .56, .70), (0, 0, -.34), mat("F0262E", .3, coat=.8), .08); box((1.34, .60, .14), (0, 0, -.02), mat("C41820", .3, coat=.8), .04); box((.24, .06, .20), (0, -.32, -.10), GOLD(), .03)
    for s in (-1, 1): box((.09, .12, .34), (s * .34, 0, .20), INK(), .03)
    box((.78, .14, .12), (0, 0, .38), INK(), .05); box((.70, .04, .06), (0, -.30, -.46), mat("F6F7FA", .4), .01)

def Medic():
    g = mat("22B455", .3, coat=.8)
    box((1.56, .54, 1.10), (0, 0, -.14), mat("F6F7FA", .32, coat=.6), .16); box((1.58, .56, .08), (0, 0, .10), mat("C9D0DB", .4), .02)
    for s in (-1, 1): box((.10, .14, .26), (s * .30, 0, .52), mat("30343F", .4), .03)
    box((.70, .16, .12), (0, 0, .64), mat("30343F", .4), .05); cyl(.36, .08, (0, -.27, -.14), g, (pi / 2, 0, 0), .025)
    box((.46, .08, .15), (0, -.32, -.14), WHITE(), .02); box((.15, .08, .46), (0, -.32, -.14), WHITE(), .02)
def cab(paint, glass="22303F"):
    box((.62, .84, .62), (-.66, 0, .10), paint, .10); box((.30, .76, .34), (-.90, 0, .22), mat(glass, .08, .1, coat=1), .05); box((.36, .88, .26), (-.60, 0, .24), mat(glass, .08, .1, coat=1), .04)
    box((.40, .86, .34), (-1.02, 0, -.20), paint, .09); box((.05, .62, .16), (-1.22, 0, -.20), mat("DDE3EC", .3, .5), .02)
    for y in (-.30, .30): cyl(.075, .05, (-1.225, y, -.14), mat("FFF6D0", .3, 0, 2.5), (0, pi / 2, 0), .01, 20)
def Truck():
    y = mat("FFB21E", .28, coat=.8); d = mat("30343F", .4)
    cab(y); box((1.46, .84, .20), (.34, 0, -.28), d, .04); box((1.30, .80, .10), (.44, 0, -.13), y, .03)
    for q in (-.18, .18): box((1.30, .09, .10), (.42, q, .22), d, .02, (0, -.62, 0))
    cyl(.10, .50, (.92, 0, .60), STEEL(), (pi / 2, 0, 0), .02, 24); cyl(.018, .52, (1.00, 0, .32), STEEL(), (0, 0, 0), 0, 10); ring(.09, .032, (1.00, 0, -.0), mat("F0262E", .3), (pi / 2, 0, 0), 32)
    box((.22, .50, .10), (-.62, 0, .48), mat("FF8A1E", .2, 0, 1.6), .04)
    for x in (-.86, .30, .80): wheel(.27, .92, (x, 0, -.44), (90, 0, 0), 6, mat("DDE3EC", .3, .5, .05))
def Engine():
    r_ = mat("E8232F", .26, coat=.9); w_ = mat("F6F7FA", .35)
    cab(r_); box((1.52, .86, .78), (.36, 0, .06), r_, .07); box((1.54, .88, .10), (.36, 0, -.10), w_, .01)
    for x in (.0, .42, .84): box((.32, .88, .30), (x, 0, .16), mat("C9D0DB", .35, .5), .02)
    for q in (-.16, .16): box((1.60, .05, .06), (.30, q, .56), mat("DDE3EC", .3, .5, .05), .01)
    for i in range(7): box((.04, .34, .05), (-.36 + i * .22, 0, .56), mat("DDE3EC", .3, .5, .05), .01)
    for q, c in ((-.2, "2F7BFF"), (.2, "FF3B45")): ball(.10, (-.64, q, .46), mat(c, .2, 0, 1.8), 1.0)
    for x in (-.86, .34, .82): wheel(.27, .94, (x, 0, -.44), (90, 0, 0), 6, mat("DDE3EC", .3, .5, .05))
def Signal():
    box((.86, .30, 1.80), (0, .06, 0), mat("FFC21F", .32, coat=.7), .12); box((.72, .34, 1.66), (0, 0, 0), mat("2B2F3A", .4, coat=.4), .10)
    for i, c in enumerate(("FF3B3B", "FFB52E", "39E07A")):
        z = .52 - i * .52; cyl(.205, .10, (0, -.17, z), mat(c, .2, 0, (2.2, .5, .5)[i]), (pi / 2, 0, 0), .04, 40)
        hood = lathe([(.225, -.16), (.245, -.16), (.245, .10), (.225, .10)], mat("2B2F3A", .4), (0, -.22, z), (pi / 2, 0, 0), 40)
def Nitro():
    b = mat("1E7BFF", .22, .1, coat=1)
    lathe([(0, .52), (.10, .52), (.26, .46), (.37, .34), (.40, .18), (.40, -.70), (.36, -.82), (.24, -.88), (0, -.88)], b); lathe([(.401, .12), (.412, .10), (.412, -.46), (.401, -.48)], mat("F6F7FA", .35))
    cyl(.10, .20, (0, 0, .60), STEEL(), (0, 0, 0), .02, 24); cyl(.17, .10, (0, 0, .74), mat("F0262E", .3), (0, 0, 0), .03, 10); cyl(.045, .34, (.18, 0, .60), STEEL(), (0, pi / 2, 0), .01, 16)
    pts = curve([(0, .24), (.09, .08), (.14, -.04), (.10, -.18), (0, -.24), (-.10, -.18), (-.14, -.04), (-.06, .02)], 6)
    plate(pts, .05, mat("FF7A1E", .3, 0, .6), (0, -.41, -.18), .012); plate([(x * .5, z * .5 - .08) for x, z in pts], .05, mat("FFE15A", .3, 0, 1.0), (0, -.44, -.18), .01)
def PhoneIcon():
    plate(rounded(.98, 1.80, .20), .18, mat("23262F", .3, .2, coat=.9), (0, 0, 0), .06); plate(rounded(.84, 1.64, .14), .06, mat("2A6BFF", .25, 0, .55, 1), (0, -.075, 0), .01); box((.26, .03, .06), (0, -.115, .72), INK(), .02)
    cols = ("FF5A3C", "FFC21F", "39D06E", "B45CFF", "5FE4FF", "FF4FA3")
    for i, c in enumerate(cols): plate(rounded(.22, .22, .06), .05, mat(c, .3, 0, .25), (-.26 + i % 3 * .26, -.12, .16 - i // 3 * .29), .015)
    plate(rounded(.68, .30, .07), .04, mat("F6F7FA", .4, 0, .25), (0, -.115, .47), .01); plate(rounded(.60, .14, .06), .04, mat("F6F7FA", .4, 0, .2), (0, -.115, -.64), .01)
def Door():
    box((1.06, .16, 1.76), (-.22, .10, 0), mat("30343F", .5), .04); box((.86, .20, 1.60), (-.22, .06, -.03), mat("FFF3C4", .4, 0, 1.2), .01)
    sub((-.66, -.02, 0), (0, 0, -52)); box((.86, .09, 1.60), (.43, 0, -.03), mat("2F7BFF", .32, coat=.7), .03); box((.56, .11, .52), (.43, 0, .34), mat("1E5AD0", .35), .03); ball(.07, (.74, -.08, -.10), GOLD())
    sub((.46, -.60, -.16), (0, 0, 0)); plate([(-.42, .13), (.06, .13), (.06, .34), (.50, 0), (.06, -.34), (.06, -.13), (-.42, -.13)], .16, mat("39D06E", .26, 0, .15, .9), (0, 0, 0), .05)
def Horn():
    br = mat("FFC21F", .24, .5, .08, .8)
    sub((-.10, 0, 0), (0, 72, 0)); lathe([(.09, -.50), (.10, -.10), (.13, .22), (.22, .52), (.42, .80), (.62, .92), (.66, .95), (.60, .96), (.38, .86), (.18, .58), (.0, .40)], br); ball(.30, (0, 0, -.74), mat("2B2F3A", .5, coat=.3), 1.1); cyl(.13, .14, (0, 0, -.48), br, (0, 0, 0), .03, 32)
def medal(c, rib, n):
    for s in (-1, 1): plate([(s * .12, .10), (s * .46, .10), (s * .74, .96), (s * .36, .96)], .06, mat(rib if s < 0 else "F6F7FA", .5), (0, .06 - s * .03, 0), .012)
    m = mat(c, .26, .55, .1, .6); cyl(.58, .16, (0, -.06, -.36), m, (pi / 2, 0, 0), .05); ring(.47, .035, (0, -.15, -.36), m, (pi / 2, 0, 0)); text(str(n), .72, .08, mat("FFFFFF", .4, 0, .15), (0, -.17, -.36), .012)
def Gold(): medal("FFBE1C", "E8232F", 1)
def Silver(): medal("C9D2DF", "2F7BFF", 2)
def Bronze(): medal("D9803A", "22B455", 3)
def Check():
    cyl(.92, .22, (0, .06, 0), mat("22B455", .28, coat=.9), (pi / 2, 0, 0), .08); ring(.80, .05, (0, -.06, 0), mat("5FE08C", .3, 0, .2), (pi / 2, 0, 0))
    plate([(-.52, .02), (-.34, .20), (-.10, -.04), (.36, .44), (.54, .26), (-.10, -.42)], .18, WHITE(), (0, -.14, -.02), .05)
def Alert():
    tri = curve([(0, .92), (.16, .80), (.90, -.52), (.84, -.74), (.66, -.78), (-.66, -.78), (-.84, -.74), (-.90, -.52), (-.16, .80)], 6)
    plate(tri, .24, mat("FFC21F", .28, 0, .1, .8), (0, 0, 0), .08); plate([(x * .84, z * .84 - .02) for x, z in tri], .10, mat("FFD75A", .3, 0, .15), (0, -.10, 0), .03)
    plate([(-.12, .42), (.12, .42), (.075, -.20), (-.075, -.20)], .10, INK(), (0, -.17, 0), .02); cyl(.105, .10, (0, -.17, -.42), INK(), (pi / 2, 0, 0), .02, 28)
def Atm():
    box((1.20, .74, 1.70), (0, 0, -.02), mat("2F6BE0", .32, coat=.7), .10); box((1.0, .10, .24), (0, -.36, .64), mat("FFC21F", .3, 0, .4), .03); box((.92, .06, .46), (0, -.37, .24), mat("7CFFE0", .3, 0, 1.1), .03)
    box((1.0, .16, .10), (0, -.42, -.10), mat("1E3F8A", .4), .02)
    for i in range(6): box((.11, .05, .09), (-.30 + i % 3 * .15, -.46, -.24 - i // 3 * .13), WHITE(), .015)
    box((.62, .08, .10), (0, -.38, -.52), INK(), .01); sub((.0, -.52, -.62), (28, 0, 0)); box((.52, .04, .40), (0, 0, 0), mat("49C76C", .5, coat=0), .01); cyl(.10, .05, (0, 0, 0), mat("BDF3C8", .5, coat=0), (pi / 2, 0, 0), .005, 24)
    sub((0, 0, 0)); box((.10, .06, .18), (.32, -.38, -.28), mat("F0262E", .3, 0, .4), .02)

TILT = dict(Garage=((0, 0, 0), .94), Jobs=((8, 0, -16), .92), Missions=((0, 0, 8), 1.0), Today=((4, 0, -14), .98), Mastery=((8, 0, 0), .96), Kit=((6, 0, -18), .98), Map=((10, 0, 0), .98), Teams=((0, 0, -14), .94), Shop=((6, 0, -20), .98), More=((6, 0, -14), .98),
            RadioIcon=((8, 0, -14), .90), Dispatch=((6, 0, -18), .90, (.02, 0, -.06)), Backup=((14, 0, 0), .98, (0, 0, .02)), Messages=((4, 0, -10), 1.0), Cash=((0, 0, 0), 1.06), Print=((4, 0, -12), .98), Lock=((6, 0, -16), .98), Star=((4, 0, -12), .98), Settings=((4, 0, -18), 1.0),
            Daily=((16, 0, -26), .82), Race=((0, 0, 0), .78), Codes=((0, 0, -10), .98), Parcel=((18, 0, -30), .82), Watch=((4, 0, -12), 1.0), Key=((0, 0, -12), .92), Target=((4, 0, -18), 1.0), Home=((12, 0, -26), .96), Wheel=((6, 0, -10), 1.0), Cuffs=((8, 0, 0), 1.04), Repair=((14, 0, -22), 1.0),
            Medic=((8, 0, -18), .94), Truck=((16, 0, 42), .78, (.04, 0, -.02)), Engine=((16, 0, 42), .78, (.0, 0, -.06)), Signal=((4, 0, -18), .92), Nitro=((4, -22, -8), .96), PhoneIcon=((4, -8, -18), .94), Door=((4, 0, 0), .90), Horn=((0, -20, 0), .92), Gold=((0, 0, -10), .98), Silver=((0, 0, -10), .98), Bronze=((0, 0, -10), .98), Check=((4, 0, -12), .98), Alert=((4, 0, -12), .98), Atm=((8, 0, -24), .92),
            Hot=((0, 0, -12), 1.0), Mechanic=((0, 0, 0), .94), LayLow=((4, 0, -8), .98))
ALL = {k: globals()[k] for k in "Hot Missions Today Garage Jobs Mechanic Mastery LayLow Kit Map Teams Shop More RadioIcon Dispatch Backup Messages Cash Print Lock Star Settings Daily Race Codes Parcel Watch Key Target Home Wheel Cuffs Repair Medic Truck Engine Signal Nitro PhoneIcon Door Horn Gold Silver Bronze Check Alert Atm".split()}
os.makedirs(HERE, exist_ok=True)
done = []
for name, fn in ALL.items():
    if ONLY and name not in ONLY: continue
    t = TILT.get(name, ((0, 0, 0), 1))
    BASE = stage(*t); grp((0, 0, 0), (0, 0, 0), 1, BASE); fn()
    R.filepath = os.path.join(HERE, name + ".png"); bpy.ops.render.render(write_still=True, scene=S.name); done.append(name)
result = {"done": done}
