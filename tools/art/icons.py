"""Icons for CRIME: 6 passes, 6 products, 5 badges. One toy-like 3D style, one big object each, readable when small.
Run in Blender: exec(compile(open(path).read(), path, "exec"), {"ONLY": ["Vip"], "HERE": folder})"""
import bpy, math, json, os, random
from mathutils import Vector, Matrix, Euler
HERE = globals().get("HERE") or r"E:\Claude\crime-icons"
ONLY = globals().get("ONLY")
SIZE = globals().get("SIZE") or 1024
pi = math.pi

# ------------------------------------------------------------------ scene
old = bpy.data.scenes.get("CrimeIcons")
if old:
    for o in list(old.objects): bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.scenes.remove(old)
for d in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.lights, bpy.data.cameras):
    for x in list(d):
        if x.users == 0: d.remove(x)
S = bpy.data.scenes.new("CrimeIcons")
R = S.render
R.engine = "BLENDER_EEVEE"
R.resolution_x = R.resolution_y = SIZE
R.image_settings.file_format = "PNG"
R.image_settings.color_mode = "RGB"
S.view_settings.view_transform = "Standard"
try: S.view_settings.look = "None"
except Exception: pass
for k, v in (("taa_render_samples", 64), ("use_raytracing", True), ("use_shadows", True)):
    try: setattr(S.eevee, k, v)
    except Exception: pass
W = bpy.data.worlds.get("CrimeIcons") or bpy.data.worlds.new("CrimeIcons")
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
def stage(inner, outer, rim, rays=16):
    global group
    for o in list(S.objects): bpy.data.objects.remove(o, do_unlink=True)
    cache.clear(); group = None
    cam = bpy.data.cameras.new("cam"); cam.lens = 85; cam.sensor_width = 36
    c = bpy.data.objects.new("cam", cam); S.collection.objects.link(c); c.location = (0, -5.2, 0); c.rotation_euler = (pi / 2, 0, 0); S.camera = c
    def lamp(loc, power, size, col=(1, 1, 1)):
        l = bpy.data.lights.new("l", "AREA"); l.energy, l.size, l.color = power, size, col
        o = bpy.data.objects.new("l", l); S.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    lamp((-2.2, -3.4, 3.0), 150, 1.8)
    lamp((3.0, -2.6, .6), 60, 2.2, (.8, .9, 1))
    lamp((0, -6.5, 1.2), 150, 4.5)
    lamp((1.4, 1.0, 2.6), 120, 1.0)
    lamp((-2.6, .7, -.6), 70, 1.2)
    # a glowing backdrop with soft sun rays
    me = bpy.data.meshes.new("bg"); me.from_pydata([(-3, 0, -3), (3, 0, -3), (3, 0, 3), (-3, 0, 3)], [], [(0, 1, 2, 3)])
    o = bpy.data.objects.new("bg", me); S.collection.objects.link(o); o.location = (0, 1.5, 0)
    m = bpy.data.materials.new("bg"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    N = nt.nodes.new; L = nt.links.new
    tc, sp = N("ShaderNodeTexCoord"), N("ShaderNodeSeparateXYZ"); L(tc.outputs["Object"], sp.inputs[0])
    def math_(op, a, b=None, clamp=False):
        n = N("ShaderNodeMath"); n.operation, n.use_clamp = op, clamp
        for i, q in enumerate((a, b)):
            if q is None: continue
            if isinstance(q, (int, float)): n.inputs[i].default_value = q
            else: L(q, n.inputs[i])
        return n.outputs[0]
    x, z = sp.outputs["X"], sp.outputs["Z"]
    r = math_("SQRT", math_("ADD", math_("MULTIPLY", x, x), math_("MULTIPLY", z, z)))
    a = math_("ARCTAN2", z, x)
    ray = math_("MULTIPLY", math_("GREATER_THAN", math_("SINE", math_("MULTIPLY", a, rays)), 0), .16)
    t = math_("SUBTRACT", math_("DIVIDE", r, 1.55), ray, True)
    ramp = N("ShaderNodeValToRGB"); L(t, ramp.inputs[0])
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = srgb(inner), srgb(outer)
    em, mo, df, mx = N("ShaderNodeEmission"), N("ShaderNodeOutputMaterial"), N("ShaderNodeBsdfDiffuse"), N("ShaderNodeMixShader")
    L(ramp.outputs[0], em.inputs[0]); L(ramp.outputs[0], df.inputs[0]); mx.inputs[0].default_value = .22
    L(em.outputs[0], mx.inputs[1]); L(df.outputs[0], mx.inputs[2]); L(mx.outputs[0], mo.inputs[0])
    me.materials.append(m)
    ring(1.135, .062, (0, .62, 0), mat("FFC02A", .28, .5, .08) if rim == "FFB81F" else mat(rim, .3), (pi / 2, 0, 0))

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
    for p in json.load(open(os.path.join(HERE, "notturna.json"))):
        me = bpy.data.meshes.new(p["name"]); me.from_pydata([(x, z, y) for x, y, z in p["v"]], [], [(a, c, b) for a, b, c in p["f"]]); me.validate()
        o = add(bpy.data.objects.new(p["name"], me), look.get(p["name"], INK()))
        w = o.modifiers.new("w", "WELD"); w.merge_threshold = .004
        e = o.modifiers.new("e", "EDGE_SPLIT"); e.split_angle = math.radians(32)
    for x in (-3.75, 3.75):
        for z in (-6.2, 5.7): wheel(1.56, 1.2, (x, z, -.335), spokes=10, rim=mat("2A2D35", .25, 1))
    globals()["group"] = g

# ----------------------------------------------------------------- icons
def Vip():
    stage("C98BFF", "4A12A8", "FFB81F", 14)
    grp((0, 0, -.06), (17, 0, 0), 1.0)
    n, peaks = 140, 7
    v, f = [], []
    for i in range(n):
        a = 2 * pi * i / n - pi / 2
        t = abs(((i / n * peaks + .5) % 1) - .5) * 2           # 1 in a valley, 0 at a peak
        top = -.02 + .52 * (1 - t) ** 1.15
        for r, z in ((.62, -.42), (.68 + .1 * max(0, top), top)): v.append((r * math.cos(a), r * math.sin(a), z))
    for i in range(n): j = (i + 1) % n; f.append((i * 2, j * 2, j * 2 + 1, i * 2 + 1))
    me = bpy.data.meshes.new("crown"); me.from_pydata(v, [], f)
    o = add(bpy.data.objects.new("crown", me), GOLD()); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .07; s.offset = 0; bev(o, .018, 3)
    ring(.64, .062, (0, 0, -.42), mat("FFCF45", .26, .45, .1)); ring(.645, .03, (0, 0, -.2), mat("FFCF45", .26, .45, .1))
    for k in range(peaks):
        a = 2 * pi * k / peaks - pi / 2
        ball(.085, (.735 * math.cos(a), .735 * math.sin(a), .56), mat(("FF3B5C", "35C8FF")[k % 2], .08, .1, coat=1))
        b = a + pi / peaks
        for ang, c, r in ((a, "35C8FF", .075), (b, "FF3B5C", .06)):
            ball(r, (.665 * math.cos(ang), .665 * math.sin(ang), -.31), mat(c, .06, .1, coat=1))
    lathe([(.58 * math.sin(t), -.1 + .42 * math.cos(t)) for t in [i * pi / 2 / 16 for i in range(17)]], mat("B3123C", .7, coat=0))
def moon(r, bite, off, turn=0, n=40):
    """a crescent: a circle with a bite out of it. off: how far the bite sits from the middle"""
    # where the two circles meet
    x = (off * off + r * r - bite * bite) / (2 * off); y = math.sqrt(max(r * r - x * x, 0))
    a, c = math.atan2(y, x), math.atan2(y, x - off)
    outer = [(r * math.cos(a + (2 * pi - 2 * a) * i / n), r * math.sin(a + (2 * pi - 2 * a) * i / n)) for i in range(n + 1)]
    inner = [(off + bite * math.cos(-c - (2 * pi - 2 * c) * i / n), bite * math.sin(-c - (2 * pi - 2 * c) * i / n)) for i in range(1, n)]
    return [(px * math.cos(turn) - pz * math.sin(turn), px * math.sin(turn) + pz * math.cos(turn)) for px, pz in outer + inner]
def Rent():
    """Offline Rent: the garage at night, everybody sleeps, the coins still come in"""
    stage("7FA2FF", "141A63", "FFFFFF", 16)
    grp((.5, .5, .52), (0, 0, 0), 1)
    plate(moon(.48, .37, .25, math.radians(150)), .18, mat("FFD75A", .3, .1, .35), (0, 0, 0), .045)
    grp((0, 0, 0), (0, 0, 0))
    for x, z, r in ((.36, .62, .09), (-.9, .16, .07), (.93, .04, .06)): plate(star(r, .42, 4), .05, mat("FFF6C9", .3, 0, 1.6), (x, .35, z), .008)
    for x, z, k, t in ((-.6, .5, .52, -.16), (-.27, .77, .38, .1)): text("Z", k, .08, mat("FFFFFF", .35, 0, .25), (x, -.3, z), .02, (0, t, 0))
    grp((-.1, .15, -.2), (12, 0, -24), .7)
    wall, trim = mat("FFF1D6", .5), mat("E2503E", .4)
    for x in (-.62, .62): box((.24, .9, .95), (x, 0, -.12), wall, .03)
    box((1.48, .9, .26), (0, 0, .46), wall, .03)
    box((1.48, .06, .95), (0, .42, -.12), mat("6B5B4C", .7), .0)
    box((1.0, .9, .05), (0, 0, -.57), mat("8A8F99", .7), .0)
    plate([(-.92, .56), (.92, .56), (0, 1.06)], 1.08, trim, (0, 0, 0), .035)
    for i in range(6): box((.98, .06, .15), (0, -.41, .27 - i * .155), mat("DDE3EC", .35), .025)   # the door is down
    for x in (-.24, 0, .24): box((.17, .05, .085), (x, -.445, .115), mat("FFD45E", .3, 0, 3.2), .015)  # but there is light behind it
    ball(.055, (0, -.58, .72), mat("FFE58A", .3, 0, 5))
    grp((0, 0, 0), (0, 0, 0))
    coin((-.5, -.75, -.52), .27, (82, 0, 14)); coin((.42, -.8, -.46), .32, (80, 0, -16)); coin((-.06, -.95, -.64), .22, (78, 0, 0))
def Radio():
    stage("FFD0F0", "E0267F", "FFFFFF", 18)
    grp((.04, 0, -.14), (10, 0, -16), .9)
    body, dark = mat("29C5F0", .28, coat=.8), mat("1B1E27", .4)
    box((1.6, .42, .86), (0, 0, 0), body, .1)
    box((1.48, .1, .74), (0, -.19, 0), dark, .06)
    for x in (-.47, .47):
        cyl(.31, .1, (x, -.25, -.04), STEEL(), (pi / 2, 0, 0), .02)
        lathe([(0, -.03), (.09, -.03), (.12, -.05), (.25, .045), (.265, .045)], mat("30343F", .55), (x, -.3, -.04), (pi / 2, 0, 0))
        ball(.085, (x, -.3, -.04), mat("FFCB2E", .25, coat=1))
    box((.3, .06, .22), (0, -.25, .16), mat("FFE36B", .4, 0, 1.6), .02)
    for i, h in enumerate((.07, .13, .1, .16, .08)): box((.035, .03, h), (-.1 + i * .05, -.29, .075 + h / 2), mat("E0267F", .4), .004)
    for i in range(3): box((.075, .07, .06), (-.1 + i * .1, -.25, -.14), (mat("FF4B4B", .3), WHITE(), WHITE())[i], .015)
    for x in (-.62, .62): box((.09, .12, .3), (x, .03, .54), dark, .03)
    box((1.33, .12, .1), (0, .03, .7), dark, .045)
    cyl(.018, .8, (.72, .12, .78), STEEL(), (0, .5, 0), .005, 16); ball(.04, (.915, .12, 1.13), mat("FF4B4B", .2))
    grp((-.5, -.55, .42), (0, 12, 10), .95)
    y = mat("FFC21F", .25, coat=1)
    for x, z in ((-.17, -.2), (.17, -.13)):
        b = ball(.105, (x, 0, z), y, .8); b.rotation_euler = (0, -.35, 0)
        box((.045, .06, .5), (x + .08, 0, z + .25), y, .015)
    plate([(-.115, .24), (.275, .31), (.275, .43), (-.115, .36)], .07, y, (0, 0, 0), .012)
def Cash1():
    stage("F3FFB0", "3E9E2E", "FFFFFF", 12)
    grp((0, 0, .05), (52, 0, 0), 1.0)
    bundle((0, 0, 0), (0, 0, 24), 1.24, "FFB52E")
    grp()
    coin((-.52, -.55, -.5), .24, (70, 0, 20)); coin((.6, -.45, -.45), .2, (62, 0, -25))
def Cash2():
    stage("9ADBFF", "1557C0", "FFB81F", 16)
    grp((0, .05, -.22), (24, 0, -20), .9)
    shell, inn = mat("8A4B24", .5, coat=.3), mat("3A1E10", .8, coat=0)
    box((1.55, 1.0, .06), (0, 0, -.38), shell, .02)
    for y in (-.48, .48): box((1.55, .06, .52), (0, y, -.14), shell, .02)
    for x in (-.75, .75): box((.06, 1.0, .52), (x, 0, -.14), shell, .02)
    for x in (-.5, .5):
        box((.12, .03, .54), (x, -.515, -.14), GOLD(), .012)
    box((.26, .06, .2), (0, -.53, .02), GOLD(), .03); cyl(.04, .04, (0, -.565, .02), INK(), (pi / 2, 0, 0), .005, 20)
    g = group
    lid = grp((0, .5, .12), (-68, 0, 0), 1, g)
    box((1.55, 1.0, .06), (0, .5, .2), shell, .02); box((1.55, .06, .24), (0, 1.0, .1), shell, .02)
    for x in (-.75, .75): box((.06, 1.0, .24), (x, .5, .1), shell, .02)
    box((1.42, .92, .02), (0, .5, .16), inn, 0)
    for x in (-.5, .5): box((.12, 1.02, .03), (x, .5, .235), GOLD(), .012)
    globals()["group"] = g
    for i, x in enumerate((-.47, 0, .47)): bundle((x, -.02, .05), (0, 0, 90), .72, ("FFFFFF", "FFB52E", "FF5A5A")[i])
    for i, x in enumerate((-.24, .25)): bundle((x, -.03, .24), (0, 0, 90 + (-9, 12)[i]), .72, ("FF5A5A", "FFFFFF")[i])
    bundle((0, -.05, .43), (0, 0, 14), .72, "FFB52E")
    grp()
    coin((-.66, -.75, -.62), .19, (68, 0, 20)); coin((.55, -.85, -.66), .22, (70, 0, -15)); coin((.22, -.95, -.74), .16, (60, 0, 5))
def Cash3():
    stage("FFF0A0", "E07A00", "FFFFFF", 20)
    grp((.02, .1, .1), (13, 0, -36), .74)
    navy, grey = mat("27406E", .28, .3, coat=.8), mat("C9D0DB", .3, .4)
    box((.95, 1.5, 1.05), (0, .34, .12), navy, .07)          # the safe on wheels
    box((.93, .72, .72), (0, -.78, -.05), navy, .1); box((.93, .5, .34), (0, -1.18, -.24), navy, .09)
    box((.78, .1, .3), (0, -1.12, .14), mat("0E141F", .08, coat=1), .03, (-.35, 0, 0))
    for x in (-.475, .475): box((.03, .36, .24), (x, -.78, .12), mat("0E141F", .08, coat=1), .012)
    box((1.0, 1.54, .1), (0, .34, -.36), grey, .02); box((1.0, 1.54, .07), (0, .34, .3), mat("FFC21F", .3), .015)
    box((1.02, .1, .16), (0, -1.45, -.38), grey, .035)
    for x in (-.33, .33): cyl(.1, .06, (x, -1.44, -.2), mat("FFFFFF", .2, 0, 3), (pi / 2, 0, 0), .015, 32)
    for i in range(4): box((.3, .03, .025), (0, -1.44, -.28 + i * .05), INK(), 0)
    for x in (-.5, .5):
        s = plate(curve([(-.2, .2), (0, .25), (.2, .2), (.18, -.05), (0, -.26), (-.18, -.05)]), .05, GOLD(), (x, .36, .0), .012); s.matrix_basis = Matrix.Translation((x, .36, .02)) @ Matrix.Rotation(pi / 2, 4, "Z") @ Matrix.Rotation(pi / 2, 4, "X")
    for y in (-.88, .75):
        for x in (-.44, .44): wheel(.27, .2, (x, y, -.52), spokes=6, rim=grey)
    grp((0, -.6, -.62), (22, 0, 0), 1)
    bundle((-.5, 0, -.02), (0, 0, 12), .52, "FFFFFF"); bundle((-.46, .05, .12), (0, 0, -8), .52, "FF5A5A"); bundle((.32, -.2, -.02), (0, 0, -20), .52, "FFB52E")
    for i, (x, y, z, a) in enumerate(((.62, .1, 0, 6), (.76, .0, .0, 10), (.68, .06, .13, -6))):
        q = box((.12, .42, .13), (x, y, z), mat("FFC21F", .24, .5, .1), .02, (0, 0, a / 57))
def Custom():
    stage("B8FFF1", "0E8C9C", "FFFFFF", 16)
    grp((-.06, 0, -.16), (10, 0, 0), 1.0); grp((0, 0, 0), (0, 14, 0), 1.0, group)
    lathe([(0, -.62), (.3, -.62), (.33, -.59), (.33, .3), (.3, .36), (.2, .47), (.17, .5), (.17, .53), (0, .53)], STEEL())
    for i, c in enumerate(("FF3B5C", "FF9F1C", "FFE03B", "35D07F", "35A8FF", "9B5CFF")):
        z = -.5 + i * .125
        lathe([(.337, z), (.342, z + .01), (.342, z + .115), (.337, z + .125)], mat(c, .22, coat=1))
    cyl(.1, .14, (0, 0, .6), WHITE(), b=.02); cyl(.028, .05, (.1, 0, .62), INK(), (0, pi / 2, 0), .005, 20)
    # what comes out of it: gold, chrome and neon
    for x, z, r, m in ((.42, .66, .1, GOLD()), (.6, .78, .13, mat("FF4FB0", .2, 0, .5, 1)), (.62, .55, .11, STEEL()), (.8, .68, .12, mat("35C8FF", .2, 0, .5, 1)), (.52, .9, .07, mat("9B5CFF", .2, 0, .4, 1)), (.78, .9, .08, GOLD())): ball(r, (x, -.1, z), m)
def Mastery():
    stage("FFE59A", "D4650A", "FFFFFF", 20)
    grp((0, 0, .02), (14, -16, 0), 1.0)
    ring(.66, .095, (0, 0, 0), mat("1B1E27", .45, coat=.6), (pi / 2, 0, 0))
    for a in (90, 210, 330):
        t = math.radians(a); box((.48, .07, .15), (.36 * math.cos(t), 0, .36 * math.sin(t)), STEEL(), .025, (0, -t, 0))
    cyl(.27, .16, (0, -.03, 0), mat("23262F", .35, coat=.8), (pi / 2, 0, 0), .04)
    plate(star(.2, .5), .07, GOLD(), (0, -.14, 0), .02)
    box((.12, .21, .21), (0, 0, .66), mat("FF3B4E", .3, coat=1), .03)
    grp((.5, -.42, -.52), (0, 8, 0), 1.0)
    text("x2", .62, .12, mat("FFFFFF", .3), (0, 0, 0), .025); text("x2", .62, .1, mat("B3123C", .4), (.03, .07, -.03), .03)
def Valet():
    stage("FFC9C9", "9E1030", "FFB81F", 18)
    grp((0, .05, -.3), (16, 0, 0), 1.0)
    cyl(.72, .1, (0, 0, -.3), mat("23262F", .35, coat=.6), b=.03); cyl(.66, .06, (0, 0, -.23), GOLD(), b=.02)
    lathe([(.6 * math.sin(t), -.2 + .52 * math.cos(t)) for t in [i * pi / 2 / 20 for i in range(21)]], GOLD())
    ring(.6, .03, (0, 0, -.19), mat("FFE07A", .3, .3, .12)); cyl(.05, .1, (0, 0, .35), STEEL(), b=.01, n=24); ball(.09, (0, 0, .43), STEEL(), .7)
    grp((.02, -.72, .1), (0, 58, 0), .62)
    fob = curve([(-.3, .82), (0, .88), (.3, .82), (.36, .5), (.31, .08), (0, .0), (-.31, .08), (-.36, .5)], 8)
    plate(fob, .22, mat("FF3B4E", .28, coat=1), (0, 0, 0), .07)
    for c, z in (("FFFFFF", .62), ("FFFFFF", .38)): plate([(x, q + z) for x, q in rounded(.32, .15, .06)], .07, mat(c, .3, coat=.8), (0, -.13, 0), .02)
    box((.24, .16, .14), (0, 0, -.02), STEEL(), .03)
    plate([(-.09, -.05), (-.09, -.72), (0, -.82), (.09, -.74), (.09, -.64), (.045, -.6), (.045, -.54), (.09, -.5), (.09, -.4), (.05, -.36), (.05, -.28), (.09, -.23), (.09, -.05)], .08, STEEL(), (0, 0, 0), .012)
def Cash4():
    stage("BFF7C8", "0F6B3A", "FFB81F", 20)
    grp((.02, .1, .04), (8, 0, -20), .98)
    grey, dark = mat("AEB7C4", .28, .85), mat("4A5160", .35, .7)
    cyl(.8, .2, (0, 0, 0), grey, (pi / 2, 0, 0), .05, 96); ring(.7, .035, (0, -.1, 0), STEEL(), (pi / 2, 0, 0)); cyl(.58, .06, (0, -.11, 0), dark, (pi / 2, 0, 0), .02, 96)
    for i in range(12):
        a = 2 * pi * i / 12; cyl(.045, .06, (.7 * math.cos(a), -.12, .7 * math.sin(a)), GOLD(), (pi / 2, 0, 0), .012, 24)
    ring(.3, .04, (0, -.26, 0), GOLD(), (pi / 2, 0, 0)); cyl(.1, .22, (0, -.2, 0), GOLD(), (pi / 2, 0, 0), .02, 32)
    for i in range(5):
        a = 2 * pi * i / 5 + pi / 2; box((.42, .055, .06), (.21 * math.cos(a), -.26, .21 * math.sin(a)), GOLD(), .02, (0, -a, 0)); ball(.065, (.43 * math.cos(a), -.26, .43 * math.sin(a)), GOLD())
    grp((0, -.55, -.62), (20, 0, 0), 1)
    bundle((-.44, 0, 0), (0, 0, 14), .56, "FFB52E"); bundle((.4, -.04, 0), (0, 0, -16), .56, "FFFFFF"); bundle((-.02, -.12, .12), (0, 0, 4), .56, "FF5A5A")
    grp(); coin((-.72, -.75, -.42), .15, (76, 0, 14)); coin((.76, -.72, -.44), .17, (76, 0, -14))
def Party():
    stage("FFC4F2", "6A12B8", "FFFFFF", 24)
    grp((-.08, 0, .1), (12, 0, 18), 1.0)
    cyl(.012, .5, (0, 0, .82), STEEL(), b=.002, n=12); cyl(.1, .09, (0, 0, .62), GOLD(), b=.02, n=32); ball(.565, (0, 0, .03), mat("3A3F4C", .4, .6))
    tints = [STEEL(), mat("E9EDF4", .12, .9), mat("FF7AD0", .12, .7, .15), mat("6FD6FF", .12, .7, .15), mat("FFE07A", .12, .7, .15)]
    rng = random.Random(18)
    for i in range(1, 15):
        t = pi * i / 15; n = max(6, int(30 * math.sin(t)))
        for k in range(n):
            a = 2 * pi * k / n
            if math.sin(a) > .35: continue                      # nobody sees the back
            p = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
            o = box((.105, .105, .02), p * .575 + Vector((0, 0, .03)), tints[0 if rng.random() < .45 else rng.randrange(5)], .006); o.rotation_euler = p.to_track_quat("Z", "Y").to_euler()
    grp((.46, -.62, -.5), (0, 8, 0), 1.0)
    text("x2", .66, .12, mat("FFE03B", .3, .1, .15), (0, 0, 0), .025); text("x2", .66, .1, mat("6A12B8", .4), (.03, .07, -.03), .03)
def Starter():
    stage("BDE3FF", "1B5FD0", "FFB81F", 18)
    grp((0, .05, -.24), (18, 0, -26), .92)
    red, gold = mat("FF3B4E", .3, coat=.9), GOLD()
    box((1.0, 1.0, .72), (0, 0, -.16), red, .05); box((1.1, 1.1, .2), (0, 0, .28), mat("FF5566", .28, coat=1), .05)
    for r in (0, pi / 2): box((.2, 1.02, .73), (0, 0, -.16), gold, .012, (0, 0, r)); box((.2, 1.12, .21), (0, 0, .28), gold, .012, (0, 0, r))
    for s in (-1, 1):
        o = ring(.17, .055, (s * .19, 0, .5), gold, (pi / 2, 0, 0), 48); o.scale = (1.25, 1, .85); o.rotation_euler = (pi / 2, 0, s * .5)
    ball(.09, (0, 0, .42), gold)
    grp((.44, -.72, -.34), (0, 38, 0), .5)
    fob = curve([(-.3, .82), (0, .88), (.3, .82), (.36, .5), (.31, .08), (0, .0), (-.31, .08), (-.36, .5)], 8)
    plate(fob, .22, mat("1B1E27", .3, coat=1), (0, 0, 0), .07); plate([(x, q + .62) for x, q in rounded(.32, .15, .06)], .07, mat("FFC21F", .3, coat=.8), (0, -.13, 0), .02)
    box((.24, .16, .14), (0, 0, -.02), STEEL(), .03); plate([(-.09, -.05), (-.09, -.72), (0, -.82), (.09, -.74), (.09, -.6), (.045, -.55), (.09, -.5), (.09, -.36), (.05, -.3), (.09, -.23), (.09, -.05)], .08, STEEL(), (0, 0, 0), .012)
    grp(); coin((-.62, -.7, -.6), .19, (72, 0, 16)); coin((-.3, -.85, -.7), .15, (68, 0, -8))
def Welcome():
    stage("FFE9A8", "FF6B35", "FFFFFF", 22)
    grp((0, .25, -.78), (0, 0, 0), 1.0)
    ball(.62, (.12, .1, -.3), mat("FFE3A1", .8, coat=0), .72)
    # palm behind the sign
    grp((.3, .2, -.66), (0, -1, 0), .92)
    bark, leaf = mat("9C6B3E", .7, coat=0), mat("23A455", .45)
    for i in range(9): lathe([(.075 - i * .004, 0), (.09 - i * .004, .15), (.0, .16)], bark, (.012 * i * i * .35, 0, i * .15), n=20)
    top = (.34, 0, 1.38)
    for k in range(8):
        a = 2 * pi * k / 8 + .3
        g = group; grp(top, (0, 0, math.degrees(a)), 1, g)
        v, f = [], []
        for i in range(9):
            t = i / 8; x = t * .72; z = .22 * math.sin(t * 2.2) - .42 * t * t; w = .13 * math.sin(pi * min(1, t * .92 + .06)) + .004
            v += [(x, -w, z - w * .55), (x, 0, z), (x, w, z - w * .55)]
        for i in range(8):
            q = i * 3; f += [(q, q + 3, q + 4, q + 1), (q + 1, q + 4, q + 5, q + 2)]
        me = bpy.data.meshes.new("leaf"); me.from_pydata(v, [], f); o = add(bpy.data.objects.new("leaf", me), leaf); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .025
        globals()["group"] = g
    for x, y in ((.0, -.08), (.07, .03), (-.06, .04)): ball(.06, (top[0] + x, y, top[2] - .05), mat("6B3F1F", .5))
    # the road and the sign
    grp((-.24, -.25, 0), (0, 0, 14), .86)
    cyl(.05, 1.0, (0, .08, -.5), mat("E3E8F0", .35, .2), (0, 0, 0), .01, 24)
    pts = [(-.52, .5), (-.3, .56), (0, .5), (.3, .56), (.52, .5), (.6, .28), (.56, .02), (.42, -.26), (.2, -.46), (0, -.58), (-.2, -.46), (-.42, -.26), (-.56, .02), (-.6, .28)]
    sh = curve(pts, 8)
    plate(sh, .1, WHITE(), (0, 0, .1), .02)
    plate([(x * .9, z * .9) for x, z in sh], .1, mat("0B7A4B", .35), (0, -.03, .1), .015)
    text("18", .82, .06, WHITE(), (0, -.1, .09), .02)
def FirstBoost():
    stage("FFB4A2", "C2182B", "FFB81F", 16)
    grp((-.04, 0, .04), (0, 42, -14), 1.02)
    fob = curve([(-.3, .82), (0, .88), (.3, .82), (.36, .5), (.31, .08), (0, .0), (-.31, .08), (-.36, .5)], 8)
    plate(fob, .24, mat("1B1E27", .32, coat=.9), (0, 0, 0), .07)
    plate([(x * .8, (z - .45) * .84 + .45) for x, z in fob], .05, mat("2B303D", .4), (0, -.125, 0), .015)
    for i, (c, z) in enumerate((("FF3B4E", .66), ("F6F7FA", .44), ("F6F7FA", .24))):
        plate([(x, q + z) for x, q in rounded(.34, .15, .06)], .07, mat(c, .3, coat=.8), (0, -.15, 0), .02)
    box((.24, .16, .14), (0, 0, -.02), STEEL(), .03)
    blade = [(-.09, -.05), (-.09, -.82), (0, -.92), (.09, -.84), (.09, -.74), (.045, -.7), (.045, -.64), (.09, -.6), (.09, -.5), (.05, -.46), (.05, -.38), (.09, -.33), (.09, -.05)]
    plate(blade, .075, STEEL(), (0, 0, 0), .012); box((.02, .09, .66), (-.03, 0, -.4), mat("8F98A6", .3, 1), .004)
    ring(.13, .028, (0, 0, .98), STEEL(), (pi / 2, 0, .5))
    grp((-.52, -.45, .42), (0, -8, 0), .74)
    bolt = [(.1, .62), (-.34, -.06), (-.05, -.06), (-.14, -.62), (.34, .12), (.05, .12), (.3, .62)]
    plate(bolt, .14, mat("FFD21F", .25, coat=1, glow=.25), (0, 0, 0), .03)
def FiveStar():
    stage("6FA8FF", "14104E", "FFFFFF", 12)
    group_ = grp((0, 0, -.4), (12, 0, 0), 1.0)
    box((1.5, .5, .12), (0, 0, -.2), mat("23262F", .35), .04); box((1.36, .42, .08), (0, 0, -.11), STEEL(), .02)
    for x, c in ((-.44, "FF1F3A"), (.44, "2478FF")):
        o = box((.58, .4, .34), (x, 0, .1), mat(c, .12, 0, 1.4, coat=1), .1)
        for i in range(3): box((.012, .41, .28), (x - .15 + i * .15, 0, .1), mat("FFFFFF", .3, 0, .6), 0)
    box((.24, .38, .26), (0, 0, .06), mat("E9EDF4", .3), .05)
    grp()
    for i in range(5):
        a = math.radians(-62 + i * 31)
        r = .74; k = (1, 1.12, 1.3, 1.12, 1)[i]
        x, z = r * math.sin(a), -.28 + r * math.cos(a) * 1.02
        plate(star(.215 * k, .5), .13, GOLD(), (x, -.35, z), .03, (0, a * .55, 0))
def OnDuty():
    stage("D9F0FF", "2F6FB5", "FFB81F", 16)
    grp((0, 0, 0), (0, 0, -14), 1.0)
    pts = curve([(0, .92), (.24, .74), (.6, .78), (.7, .46), (.66, .02), (.46, -.46), (0, -.92), (-.46, -.46), (-.66, .02), (-.7, .46), (-.6, .78), (-.24, .74)], 6)
    plate(pts, .16, GOLD(), (0, 0, 0), .05)
    plate([(x * .84, z * .84) for x, z in pts], .1, mat("173E8F", .3, .2, coat=1), (0, -.06, 0), .02)
    cyl(.42, .1, (0, -.12, .06), GOLD(), (pi / 2, 0, 0), .025)
    cyl(.34, .1, (0, -.15, .06), mat("F6F7FA", .35), (pi / 2, 0, 0), .015)
    plate(star(.3, .46), .12, mat("FFBE1C", .28, .4, .12), (0, -.21, .055), .025)
    for x in (-.36, .36): plate([(q[0] + x, q[1] + .62) for q in star(.09, .46)], .06, mat("FFE07A", .3, .3, .12), (0, -.1, 0), .012)
    for i in range(3): box((.34 - i * .1, .05, .045), (0, -.12, -.46 - i * .1), GOLD(), .012)
def ClassS():
    stage("5CF2FF", "3A0A6E", "FFB81F", 18)
    grp((0, .45, .33), (0, 0, 0), 1.0)
    text("S", 1.95, .22, GOLD(), (0, 0, -.02), .035)
    grp((0, -.35, -.36), (12, 0, 0), 1.0)
    nottu(.096, (0, 0, 34), (0, 0, 0), "8A2BFF")

ALL = dict(Vip=Vip, Custom=Custom, Rent=Rent, Mastery=Mastery, Valet=Valet, Radio=Radio, Cash1=Cash1, Cash2=Cash2, Cash3=Cash3, Cash4=Cash4, Party=Party, Starter=Starter, Welcome=Welcome, FirstBoost=FirstBoost, FiveStar=FiveStar, OnDuty=OnDuty, ClassS=ClassS)
done = []
for name, fn in ALL.items():
    if ONLY and name not in ONLY: continue
    fn()
    R.filepath = os.path.join(HERE, name + ".png")
    bpy.ops.render.render(write_still=True, scene=S.name)
    done.append(name)
result = {"done": done, "font": FONT.name if FONT else None}
