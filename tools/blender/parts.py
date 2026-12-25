# Workshop things and broken car parts for Crime County, modelled in Blender. 1 unit = 1 stud, Z up, the front looks to -Y.
# Every part becomes one mesh with a colour per face. PAINT is white: the game tints it with the paint of the car.
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, Euler, noise
OUT = globals().get("OUT", r"E:\Claude\crime-models")
PAINT = "ffffff"; INK, COAL, STEEL, CHROME, RUBBER = "1c1e22", "2c2f36", "6c727c", "c4cad2", "191a1c"
RED, BLUE, YELLOW, ORANGE, GREEN, WOOD = "c4242e", "2558c4", "f6bc24", "f07a20", "2f9a56", "b07c48"
rnd = random.Random(18)

class Part:
    def __init__(s, name): s.name, s.bm, s.colors = name, bmesh.new(), []
    def take(s, bm, m, color):
        """moves a piece to its place, gives it one colour, adds it"""
        if m is not None: bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        if m is not None and m.determinant() < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        if color is not None:
            i = s.ink(color)
            for f in bm.faces: f.material_index = i
        me = bpy.data.meshes.new("t"); bm.to_mesh(me); bm.free(); s.bm.from_mesh(me); bpy.data.meshes.remove(me)
    def ink(s, color):
        if color not in s.colors: s.colors.append(color)
        return s.colors.index(color)
    def box(s, x, y, z, sx, sy, sz, color, bevel=.05, rot=None, seg=1):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
        b = min(bevel, min(sx, sy, sz) * .45)
        if b > .004: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=b, segments=seg, affect="EDGES", profile=.5)
        s.take(bm, Matrix.Translation((x, y, z)) @ (Euler(rot).to_matrix().to_4x4() if rot else Matrix()), color); return s
    def cyl(s, x, y, z, r, h, color, seg=16, r2=None, axis="Z", bevel=.04, rot=None):
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
        b = min(bevel, r * .4, h * .4)
        if b > .004: bmesh.ops.bevel(bm, geom=[e for e in bm.edges if any(len(f.verts) > 4 for f in e.link_faces)], offset=b, segments=1, affect="EDGES", profile=.5)
        m = {"Z": Matrix(), "X": Matrix.Rotation(math.pi / 2, 4, "Y"), "Y": Matrix.Rotation(math.pi / 2, 4, "X")}[axis]
        s.take(bm, Matrix.Translation((x, y, z)) @ (Euler(rot).to_matrix().to_4x4() if rot else Matrix()) @ m, color); return s
    def tube(s, pts, r, color, seg=8, cap=True):
        """a bent pipe through points"""
        pts = [Vector(p) for p in pts]; fine = []
        for i in range(len(pts) - 1):           # round corners
            a, b, c, d = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]; n = 1 if len(pts) == 2 else 4
            for k in range(n): t = k / n; fine.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        fine.append(pts[-1]); bm = bmesh.new(); rings = []; up = Vector((0, 0, 1))
        for i, p in enumerate(fine):
            d = (fine[min(i + 1, len(fine) - 1)] - fine[max(i - 1, 0)]).normalized(); side = d.cross(up if abs(d.z) < .92 else Vector((1, 0, 0))).normalized(); u = side.cross(d); rings.append([bm.verts.new(p + (side * math.cos(k * 2 * math.pi / seg) + u * math.sin(k * 2 * math.pi / seg)) * (r(i / (len(fine) - 1)) if callable(r) else r)) for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
        if cap: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); s.take(bm, None, color); return s
    def lathe(s, m, prof, color, seg=20, colors=None):
        """prof: (radius, height) from bottom to top, turned around Z. colors: one per ring"""
        bm = bmesh.new(); rings = [[bm.verts.new((r * math.cos(k * 2 * math.pi / seg), r * math.sin(k * 2 * math.pi / seg), z)) for k in range(seg)] for r, z in prof]
        for j, (a, b) in enumerate(zip(rings, rings[1:])):
            for k in range(seg): f = bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k])); f.material_index = s.ink(colors[j] if colors else color)
        if prof[0][0] > .01: f = bm.faces.new(rings[0][::-1]); f.material_index = s.ink(colors[0] if colors else color)
        if prof[-1][0] > .01: f = bm.faces.new(rings[-1]); f.material_index = s.ink(colors[-1] if colors else color)
        s.take(bm, m, None); return s
    def ring(s, m, prof, color, seg=20):
        """like lathe, but closed in itself: a tyre"""
        bm = bmesh.new(); rings = [[bm.verts.new((r * math.cos(k * 2 * math.pi / seg), r * math.sin(k * 2 * math.pi / seg), z)) for k in range(seg)] for r, z in prof]
        for a, b in zip(rings, rings[1:] + rings[:1]):
            for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); s.take(bm, m, color); return s
    def sheet(s, f, nu, nv, thick, outer, inner=COAL, keep=None, edge=None):
        """bent sheet metal: f(u, v) is the outside. keep(u, v) cuts pieces out"""
        P = [[Vector(f(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]; N = [[None] * (nv + 1) for _ in P]
        for i in range(nu + 1):
            for j in range(nv + 1): a = P[min(i + 1, nu)][j] - P[max(i - 1, 0)][j]; b = P[i][min(j + 1, nv)] - P[i][max(j - 1, 0)]; n = a.cross(b); N[i][j] = n.normalized() if n.length > 1e-6 else Vector((0, 0, 1))
        bm = bmesh.new(); o, q = {}, {}; on = lambda i, j: 0 <= i < nu and 0 <= j < nv and (keep is None or keep((i + .5) / nu, (j + .5) / nv)); A, B, E_ = s.ink(outer), s.ink(inner), s.ink(edge or inner)
        def v(d, i, j, side):
            if (i, j) not in d: d[i, j] = bm.verts.new(P[i][j] - N[i][j] * (thick if side else 0))
            return d[i, j]
        for i in range(nu):
            for j in range(nv):
                if not on(i, j): continue
                c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; bm.faces.new([v(o, *k, 0) for k in c]).material_index = A; bm.faces.new([v(q, *k, 1) for k in c[::-1]]).material_index = B
                for (a, b), out in zip(zip(c, c[1:] + c[:1]), ((i, j - 1), (i + 1, j), (i, j + 1), (i - 1, j))):
                    if not on(*out): bm.faces.new([v(o, *b, 0), v(o, *a, 0), v(q, *a, 1), v(q, *b, 1)]).material_index = E_
        s.take(bm, None, None); return s
    def finish(s):
        old = bpy.data.objects.get(s.name)
        if old: bpy.data.objects.remove(old, do_unlink=True)
        bmesh.ops.triangulate(s.bm, faces=s.bm.faces); me = bpy.data.meshes.new(s.name); s.bm.to_mesh(me); s.bm.free()
        for c in s.colors:
            m = bpy.data.materials.get("cc_" + c)
            if not m: m = bpy.data.materials.new("cc_" + c); m.use_nodes = True; rgb = [((int(c[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (0, 2, 4)]; b = m.node_tree.nodes.get("Principled BSDF"); b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = .45; m.diffuse_color = (*rgb, 1)
            me.materials.append(m)
        ob = bpy.data.objects.new(s.name, me); col().objects.link(ob); return ob
def col():
    c = bpy.data.collections.get("CrimeParts")
    if not c: c = bpy.data.collections.new("CrimeParts"); bpy.context.scene.collection.children.link(c)
    return c
T = lambda x, y, z, rx=0, ry=0, rz=0: Matrix.Translation((x, y, z)) @ Euler((rx, ry, rz)).to_matrix().to_4x4()
R = math.radians

# ------------------------------------------------------------------ workshop
def tyre(p, m, r=1.35, w=.95, hub=.82, rim=True, seg=18, color=RUBBER):
    h = w / 2; p.ring(m, [(hub, -h * .8), (r * .9, -h), (r * .985, -h * .72), (r, -h * .25), (r, h * .25), (r * .985, h * .72), (r * .9, h), (hub, h * .8)], color, seg)
    if rim: p.lathe(m, [(hub, -h * .7), (hub * .93, -h * .62), (hub * .5, -h * .25), (hub * .28, -h * .3), (.01, -h * .32)][::-1], CHROME, seg, None); p.lathe(m, [(.01, h * .1), (hub * .98, h * .1), (hub, h * .7)], STEEL, seg)
def Lift():
    p = Part("Lift")
    for s in (-1, 1):
        x = s * 5.4; p.box(x, 0, .14, 2.8, 3.4, .28, COAL, .06); p.box(x, 0, 7, 1, 1.5, 13.6, BLUE, .12)
        p.box(x - s * .52, 0, 7, .12, .7, 13, INK, 0)                                              # the slot the carriage runs in
        for k in range(5): p.box(x, 0, .75 + k * .52, 1.06, 1.56, .26, YELLOW if k % 2 == 0 else INK, .03)
        p.box(x - s * .45, 0, 5.1, 1.5, 2.1, 1.9, BLUE, .1); p.box(x - s * 1.05, 0, 4.5, .7, 1.7, .6, STEEL, .06)
        for e in (-1, 1):
            a = Vector((x - s * 1.1, e * .5, 4.45)); b = Vector((s * 2.5, e * 3.9, 4.45)); d = b - a; p.box(*(a + b) / 2, d.length, .5, .34, YELLOW, .06, (0, 0, math.atan2(d.y, d.x)))
            p.cyl(b.x, b.y, 4.68, .44, .3, RUBBER, 12); p.cyl(b.x, b.y, 4.35, .22, .5, CHROME, 10)
    p.box(0, 0, 13.55, 11.8, .9, .6, BLUE, .1); p.tube([(-5, .6, 13.2), (-2, .65, 12.6), (2, .65, 12.6), (5, .6, 13.2)], .07, INK, 6)
    p.box(6.15, 0, 5.4, .5, 1.1, 1.9, CHROME, .06); p.cyl(6.43, -.2, 5.9, .16, .14, GREEN, 10, axis="X"); p.cyl(6.43, .2, 5.9, .16, .14, RED, 10, axis="X"); p.cyl(6.25, 0, 3.4, .42, 1.7, COAL, 12); p.tube([(6.2, .2, 4.2), (6.4, .3, 4.6), (6.2, .2, 5)], .08, INK, 6); return p.finish()
def ToolCabinet():
    p = Part("ToolCabinet"); p.box(0, 0, 2.75, 4.8, 2.3, 4.3, RED, .1)
    for k, h in enumerate((.95, .75, .75, .55, .55)):
        z = .98 + sum((.95, .75, .75, .55, .55)[:k]) + h / 2; p.box(0, -1.17, z, 4.4, .1, h - .09, "a81c26", .03); p.box(0, -1.27, z + h * .24, 3.9, .13, .13, CHROME, .04)
    p.box(0, 0, 4.98, 4.9, 2.4, .16, RUBBER, .04); p.box(0, .15, 5.85, 4.6, 1.9, 1.5, RED, .1)
    for k in range(3): p.box(0, -.83, 5.38 + k * .42, 4.2, .1, .35, "a81c26", .03); p.box(0, -.92, 5.48 + k * .42, 3.7, .11, .1, CHROME, .03)
    for x in (-1.9, 1.9):
        for y in (-.8, .8): p.cyl(x, y, .32, .32, .3, RUBBER, 12, axis="X"); p.box(x, y, .58, .4, .4, .2, STEEL, .03)
    p.tube([(2.45, -.7, 4.1), (2.8, -.7, 4.1), (2.8, .7, 4.1), (2.45, .7, 4.1)], .08, CHROME, 6)
    p.box(-1.2, -.2, 6.68, 1.5, .28, .16, CHROME, .03, (0, 0, .5)); p.cyl(1.1, .1, 6.85, .3, .5, "3a78c8", 12); p.cyl(1.1, .1, 7.15, .12, .2, INK, 8); return p.finish()
def TireRack():
    p = Part("TireRack")
    for x in (-4.6, 4.6):
        for y in (-1, 1): p.box(x, y, 3.9, .24, .24, 7.8, ORANGE, .03)
        for z in (.7, 4.3, 7.6): p.box(x, 0, z, .2, 2, .2, ORANGE, .03)
    for z in (.7, 4.3):
        for y in (-.72, .72): p.box(0, y, z, 9.2, .2, .26, STEEL, .03)
        for k in range(6): tyre(p, T(-3.75 + k * 1.5 + rnd.uniform(-.08, .08), 0, z + 1.42, 0, math.pi / 2, rnd.uniform(-.04, .04)), 1.42, 1.02, .84, k % 3 == 1, 16)
    return p.finish()
def TireStack():
    p = Part("TireStack")
    for k in range(4): tyre(p, T(rnd.uniform(-.12, .12), rnd.uniform(-.12, .12), .52 + k * 1.02, 0, 0, rnd.uniform(0, 3)), 1.5, 1, .86, False, 18)
    tyre(p, T(2.15, -.1, 1.36, 0, math.pi / 2 - .3, .1), 1.42, .95, .84, True, 18); return p.finish()
def Workbench():
    p = Part("Workbench"); p.box(0, 0, 3.35, 9.6, 2.9, .34, WOOD, .06); p.box(0, -1.4, 3.1, 9.6, .16, .5, STEEL, .03)
    for x in (-4.4, 0, 4.4):
        for y in (-1.15, 1.15): p.box(x, y, 1.6, .3, .3, 3.2, STEEL, .03)
    p.box(0, 0, .7, 9.2, 2.5, .16, STEEL, .03); p.box(0, 1.5, 6.3, 9.6, .18, 4.4, "313846", .04)
    for x, c in ((-3.4, "3a78c8"), (-1.9, RED), (-.5, "e8e6de")): p.box(x, .1, 1.45, 1.2, 1.5, 1.3, c, .06)
    p.cyl(2.2, 0, 1.45, .55, 1.3, GREEN, 14); p.cyl(3.5, .2, 1.3, .45, 1, ORANGE, 14)
    # a vise
    p.box(-3.6, -.9, 3.75, 1, 1, .5, "3a78c8", .06); p.box(-3.6, -1.25, 4.25, 1.1, .34, .6, "3a78c8", .05); p.box(-3.6, -.65, 4.25, 1.1, .34, .6, "3a78c8", .05); p.cyl(-3.6, -1.7, 4.1, .1, .9, CHROME, 8, axis="Y"); p.cyl(-3.6, -2.05, 4.1, .06, .9, CHROME, 8, axis="X")
    # what hangs on the wall
    y = 1.36
    for k in range(5): h = .9 + k * .22; x = -4.1 + k * .5; p.box(x, y, 7.6 - h / 2, .15, .1, h, CHROME, .02); p.cyl(x, y, 7.65, .2, .12, CHROME, 8, axis="Y"); p.cyl(x, y, 7.55 - h, .17, .12, CHROME, 8, axis="Y")
    p.box(-.9, y, 6.9, .16, .12, 1.7, WOOD, .03); p.box(-.9, y, 7.85, .95, .22, .34, STEEL, .05)
    for k, c in enumerate((RED, YELLOW, "3a78c8", GREEN)): p.cyl(.1 + k * .42, y, 7.7, .13, .55, c, 8); p.cyl(.1 + k * .42, y, 7.1, .045, .8, CHROME, 6)
    p.box(2.9, y, 7.2, 2.1, .07, .55, CHROME, .02, (0, .22, 0)); p.box(4.05, y, 6.95, .6, .16, .85, ORANGE, .06); p.ring(T(3.2, y - .02, 5.6, math.pi / 2), [(.42, -.07), (.56, -.07), (.56, .07), (.42, .07)], RED, 16)
    p.box(1.4, 0, 3.72, 1.7, 1.2, .4, RED, .05); p.box(1.4, 0, 3.98, 1.5, .3, .12, INK, .03); p.cyl(3.4, -.2, 3.95, .28, .9, "e8e6de", 12); p.cyl(4, .2, 3.85, .32, .65, "3a78c8", 12); p.box(0, -.6, 3.58, 1.2, .2, .1, CHROME, .02, (0, 0, .4)); return p.finish()
def EngineStand():
    p = Part("EngineStand"); g = "8d939c"
    p.box(0, 0, 3.3, 1.9, 3.2, 1.7, g, .1); p.box(0, .1, 2.3, 1.5, 2.8, .7, COAL, .14); p.box(0, 0, 4.35, 1.1, 2.4, .5, CHROME, .08); p.cyl(0, 0, 4.95, .95, .55, CHROME, 18, bevel=.1); p.cyl(0, 0, 5.28, .12, .16, STEEL, 8)
    for s in (-1, 1):
        p.box(s * 1.05, 0, 3.95, .95, 3.1, 1.15, g, .08, (0, s * R(45), 0)); p.box(s * 1.45, 0, 4.4, .75, 2.9, .5, RED, .14, (0, s * R(45), 0), 2)
        for k in range(4): yy = -1.1 + k * .74; p.tube([(s * 1.35, yy, 3.5), (s * 1.85, yy, 3.3), (s * 1.8, yy * .45 + .5, 2.7), (s * 1.65, 1.3, 2.3)], .13, "b48a5a", 6); p.cyl(s * 1.72, yy, 4.05, .07, .3, INK, 6, axis="X")
    p.cyl(0, -1.75, 2.75, .62, .28, INK, 16, axis="Y"); p.cyl(0, -1.75, 4.05, .42, .28, STEEL, 14, axis="Y"); p.cyl(-.95, -1.7, 3.5, .34, .4, CHROME, 12, axis="Y"); p.cyl(0, 1.75, 3, .95, .3, STEEL, 18, axis="Y")
    p.tube([(0, 1.9, 3), (0, 3, 3), (0, 3, 1.6), (0, 3, .5)], .2, ORANGE, 8); p.box(0, 3, .5, 3.6, .4, .4, ORANGE, .05); p.box(0, .9, .5, .4, 4.6, .4, ORANGE, .05); p.box(0, -1.3, .5, 2.2, .4, .4, ORANGE, .05)
    for x, y in ((-1.7, 3), (1.7, 3), (-1, -1.3), (1, -1.3)): p.cyl(x, y, .24, .24, .22, RUBBER, 10, axis="X")
    return p.finish()
def Barrel():
    p = Part("Barrel"); c = "2f6cb4"; prof = [(1.02, 0), (1.08, .1), (1.08, .2), (1, .28), (1, 1.05), (1.07, 1.14), (1.07, 1.26), (1, 1.35), (1, 2.15), (1.07, 2.24), (1.07, 2.36), (1, 2.45), (1, 3.2), (1.08, 3.28), (1.08, 3.4), (.98, 3.42), (.96, 3.3)]
    p.lathe(None, prof, c, 18, [c] * 14 + ["d8dce2"] * 2); p.cyl(.45, 0, 3.34, .17, .12, CHROME, 8); p.box(0, -1.0, 1.75, .9, .06, .7, YELLOW, .01); return p.finish()
def FloorJack():
    p = Part("FloorJack")
    for s in (-1, 1): p.box(s * .75, 0, .55, .22, 3.9, .5, RED, .06); p.cyl(s * .75, -1.8, .4, .4, .3, STEEL, 12, axis="X"); p.cyl(s * .75, 1.7, .28, .28, .22, STEEL, 10, axis="X")
    p.box(0, .9, .62, 1.4, 1.2, .55, RED, .06); p.box(0, -.7, .95, .5, 2.6, .34, INK, .05, (R(-14), 0, 0)); p.cyl(0, -1.85, 1.35, .42, .2, STEEL, 12); p.tube([(0, 1.6, .9), (0, 3.2, 3.2), (0, 3.7, 3.9)], .11, INK, 7); p.cyl(0, 3.55, 3.7, .17, .8, RED, 8, rot=(R(-35), 0, 0)); return p.finish()
def WorkLight():
    p = Part("WorkLight")
    for k in range(3): a = k * 2 * math.pi / 3 + .5; p.tube([(0, 0, 2.6), (math.cos(a) * 1.5, math.sin(a) * 1.5, .06)], .09, YELLOW, 6); p.cyl(math.cos(a) * 1.5, math.sin(a) * 1.5, .1, .16, .16, RUBBER, 8)
    p.cyl(0, 0, 4, .11, 3.4, YELLOW, 8); p.box(0, 0, 5.75, 3.2, .16, .16, YELLOW, .03)
    for s in (-1, 1): p.box(s * 1.05, -.1, 6.4, 1.5, .55, 1.15, INK, .08, (R(-12), 0, 0)); p.box(s * 1.05, -.4, 6.34, 1.24, .1, .9, "fff2c4", .03, (R(-12), 0, 0))
    return p.finish()
def Bollard():
    p = Part("Bollard"); p.lathe(None, [(.5, 0), (.5, .9), (.5, 1.4), (.5, 1.9), (.5, 2.4), (.5, 2.9), (.47, 3.2), (.32, 3.42), (.01, 3.48)], YELLOW, 14, [YELLOW, INK, YELLOW, INK, YELLOW, YELLOW, YELLOW, YELLOW]); p.cyl(0, 0, .1, .8, .2, COAL, 14); return p.finish()
def Shutter():      # a closed roller door, 14 wide and 14 high
    p = Part("Shutter"); c = "a8aeb8"; n = 22; h = 13.2 / n
    for k in range(n): p.box(0, 0, .75 + (k + .5) * h, 13.4, .34, h - .03, c if k % 2 else "9ba2ad", .1)
    p.box(0, -.06, .42, 13.5, .55, .7, COAL, .06)
    for k in range(9): p.box(-6 + k * 1.5, -.36, .42, .62, .06, .5, YELLOW, 0, (0, .5, 0))
    for s in (-1, 1): p.box(s * 6.95, 0, 7, .55, .9, 14, COAL, .06)
    p.box(0, .1, 14.3, 14.6, 1.5, 1, COAL, .1); p.box(5.2, -.9, 14.3, 1.1, .5, .7, YELLOW, .06)
    for x in (-3.4, 0, 3.4): p.box(x, -.16, 9.5, 2.2, .2, .62, "24282f", .05)
    p.box(4.4, -.24, 1.35, 1, .16, .24, INK, .04); return p.finish()
def GatePost():     # black and yellow, as wide as a car should stay away from
    p = Part("GatePost"); w = 1.5; n = 15; H = 17.; bm = bmesh.new(); rings = []
    for k in range(n + 1):
        z = H * k / n; t = .55 if 0 < k < n else 0; rings.append([bm.verts.new((sx * w / 2, sy * w / 2, z + sx * t)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for k in range(n):
        for i in range(4): bm.faces.new((rings[k][i], rings[k][(i + 1) % 4], rings[k + 1][(i + 1) % 4], rings[k + 1][i])).material_index = p.ink(YELLOW if k % 2 == 0 else INK)
    bm.faces.new(rings[-1]).material_index = p.ink(YELLOW); bm.faces.new(rings[0][::-1]).material_index = p.ink(YELLOW); p.take(bm, None, None); p.box(0, 0, .5, 2.3, 2.3, 1, "b8bcc4", .12); return p.finish()
def PartsShelf():
    p = Part("PartsShelf")
    for x in (-4, 4):
        for y in (-1.1, 1.1): p.box(x, y, 4.2, .22, .22, 8.4, "3a78c8", .03)
    for z in (.5, 2.7, 4.9, 7.1): p.box(0, 0, z, 8.2, 2.5, .16, STEEL, .03)
    cols = [WOOD, "c49058", "3a78c8", RED, "e8e6de", COAL, ORANGE, GREEN]
    for z in (.58, 2.78, 4.98, 7.18):
        x = -3.7
        while x < 3.1:
            w = rnd.uniform(.9, 1.9); h = rnd.uniform(.6, 1.7)
            if rnd.random() < .8: p.box(x + w / 2, rnd.uniform(-.15, .15), z + h / 2, w - .12, rnd.uniform(1.4, 2.1), h, rnd.choice(cols), .05)
            else: p.cyl(x + w / 2, 0, z + h / 2, w * .42, h, rnd.choice(cols), 12)
            x += w + .08
    return p.finish()

# ------------------------------------------------------------------ wreckage
def crumple(v, amp, scale, seed):     # sheet metal does not wobble, it folds: big flat pieces and sharp creases
    q = Vector(v) * scale + Vector((seed, seed * 1.7, -seed)); a = noise.noise(q); b = noise.noise(q * 2.3 + Vector((5, 1, 2))); return Vector((0, 0, 1)) * ((abs(a) * 1.7 - .4) * amp + (abs(b) - .22) * amp * .45)
def Bumper():       # torn off on one side
    p = Part("Bumper")
    def f(u, v):
        x = (u - .5) * 7.2; bend = 1.5 * max(0, u - .62) ** 1.5 * 4; y = -(1.25 - (abs(u - .5) * 2) ** 3.2 * 1.35) - math.sin(v * math.pi) * .28 + bend * .5; z = v * 1.25 + bend + .16 * math.sin(u * 23) * (u > .55); d = crumple((x, v * 2, 0), .28, .75, 3); return (x - bend * .25, y + d.z * .9, z)
    keep = lambda u, v: not (u > .9 and v > .55 + (u - .9) * 1.5) and not (.36 < u < .64 and .3 < v < .62)
    p.sheet(f, 26, 8, .1, PAINT, COAL, keep)
    for k in range(3): y = -1.18; p.box(0, y + .1, .48 + k * .13, 2, .06, .05, INK, 0)
    p.box(-2.7, -.72, .55, .9, .3, .32, "f2f0e4", .05, (0, 0, .5)); p.tube([(-3.1, .1, .6), (-1.5, -.7, .55), (1.4, -.75, .6), (2.6, -.1, 1.3)], .1, STEEL, 6); return p.finish()
def Hood():         # buckled in the middle, like after a wall
    p = Part("Hood")
    def f(u, v):
        x, y = (u - .5) * 6, (v - .5) * 5.2; ridge = 1.35 * math.exp(-((v - .52 - .1 * (u - .5)) / .16) ** 2) - .35 * math.exp(-((v - .28) / .1) ** 2); w = 1 - (abs(u - .5) * 2) ** 4 * .35; return (x * (1 - .05 * ridge), y * (1 - .16 * v), .35 * (1 - (abs(u - .5) * 2) ** 2) + ridge * w + crumple((x, y, 0), .34, .62, 9).z)
    p.sheet(f, 18, 16, .12, PAINT, COAL)
    g = lambda u, v: Vector((f(u, v)[0], f(u, v)[1], min(f(u, v)[2], .75) - .62))
    for u in (.16, .5, .84): p.tube([g(u, t / 5) for t in range(6)], .12, INK, 5)
    p.tube([g(.12, .06), g(.5, .05), g(.88, .06)], .12, INK, 5); p.box(-2.4, 2.35, -.1, .5, .7, .4, STEEL, .04); p.box(2.4, 2.35, -.1, .5, .7, .4, STEEL, .04); return p.finish()
def Door():
    p = Part("Door"); dent = lambda x, z: -.5 * math.exp(-((x - .3) ** 2 / 1.5 + (z - 1.2) ** 2 / .7))
    def f(u, v): x, z = (u - .5) * 4.4, v * 2.5; return (x + (.22 * v if u < .5 else -.1 * v), -.36 * math.sin(min(1, v * 1.25) * math.pi * .55) - dent(x, z) + crumple((x, z, 1), .2, .8, 21).z * .8, z)
    p.sheet(f, 14, 9, .12, PAINT, COAL)
    p.box(0, .62, 1.3, 3.8, .3, 2.1, "343841", .1); p.box(.2, .84, 1.5, 2.2, .28, .3, INK, .06); p.box(-1.2, .82, .55, 1.1, .2, .6, INK, .06)
    p.tube([(-2.1, -.05, 2.45), (-1.7, .1, 3.5), (-.6, .22, 4.05), (1.0, .2, 4.1), (1.7, .05, 3.4), (2.05, -.05, 2.45)], .13, PAINT, 6); p.box(1.55, -.5, 1.95, .85, .16, .2, CHROME, .05); return p.finish()
def Fender():
    p = Part("Fender")
    def f(u, v): x, z = (u - .5) * 4.6, v * 2.3; return (x, -.55 * math.sin(v * math.pi * .5) - .1 - .5 * math.exp(-((u - .78) / .13) ** 2) + crumple((x, z, 4), .5, .72, 31).z, z + .35 * max(0, u - .7) * 3)
    p.sheet(f, 18, 10, .11, PAINT, COAL, lambda u, v: ((u - .44) * 4.6) ** 2 + (v * 2.3 + .15) ** 2 > 1.5 ** 2); p.box(1.7, -.25, 1.6, .8, .5, .6, "f0a838", .08, (0, .3, .2)); return p.finish()
def Muffler():
    p = Part("Muffler"); p.tube([(-3.6, .1, .35), (-2.6, .2, .5), (-1.9, -.05, .55), (-1.2, 0, .55)], .16, "9a7b5e", 8); p.lathe(T(-1.3, 0, .55, 0, math.pi / 2), [(.2, 0), (.5, .12), (.62, .3), (.62, 1.9), (.5, 2.08), (.2, 2.2)], "a4a29c", 14); p.tube([(.8, 0, .55), (1.4, 0, .6), (1.9, .35, .9), (2.6, .4, .85)], .19, CHROME, 8, True); p.box(-.2, 0, 1.25, .5, .12, .4, STEEL, .02); return p.finish()
def Wheel():        # off the car, with a rim that is not round any more
    p = Part("Wheel"); r, h = 1.42, .52; p.ring(None, [(.9, -h * .8), (r * .9, -h), (r * .985, -h * .72), (r, -h * .25), (r, h * .25), (r * .985, h * .72), (r * .9, h), (.9, h * .8)], RUBBER, 20)
    p.ring(T(0, 0, .02, .05, .06), [(.78, -h * .75), (.94, -h * .82), (.94, h * .82), (.78, h * .75)], CHROME, 20); p.cyl(0, 0, .16, .27, .34, CHROME, 12)
    for k in range(5): a = k * 2 * math.pi / 5; p.box(math.cos(a) * .52, math.sin(a) * .52, .2 + (.12 if k == 2 else 0), .78, .24, .16, CHROME, .05, (0, (.28 if k == 2 else .06), a))
    p.cyl(0, 0, -.25, .42, .3, "5c6068", 12); return p.finish()
def Mirror():
    p = Part("Mirror"); p.box(0, 0, .45, 1.1, .6, .72, PAINT, .2, None, 2); p.box(0, .29, .45, .92, .08, .54, "a8c4d4", .03); p.box(-.7, .05, .3, .6, .24, .22, INK, .05, (0, .35, 0)); p.tube([(-.95, .05, .2), (-1.2, .15, .05), (-1.3, .0, -.15)], .045, RED, 5); return p.finish()
def Grille():
    p = Part("Grille"); f = lambda x: .25 * math.sin(x * 1.4) + .1 * x * x * .4
    for z in (0, .95): p.tube([(x, f(x), z + .12 * math.sin(x * 2 + z * 3)) for x in (-1.7, -.9, 0, .9, 1.7)], .09, CHROME, 6)
    for k in range(9): x = -1.55 + k * .39; p.box(x, f(x), .48, .1, .2, .95, INK, .02, (0, rnd.uniform(-.25, .25), 0))
    return p.finish()
def Shard(name, pts, seed, bend):
    p = Part(name); a, b, c, d = (Vector((x, y, 0)) for x, y in pts)
    def f(u, v): q = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v; return (q.x, q.y, bend * math.sin(u * 2.4 + v) + crumple(q, .3, .9, seed).z)
    p.sheet(f, 6, 5, .08, PAINT, COAL); return p.finish()
def ShardA(): return Shard("ShardA", ((-1.1, -.5), (.9, -.7), (1.2, .1), (-.6, .55)), 41, .35)
def ShardB(): return Shard("ShardB", ((-.7, -.6), (.6, -.3), (.35, .8), (-.4, .5)), 47, -.3)
def ShardC(): return Shard("ShardC", ((-1.5, -.2), (1.4, -.35), (1.5, .15), (-1.2, .3)), 53, .5)
ALL = [Lift, ToolCabinet, TireRack, TireStack, Workbench, EngineStand, Barrel, FloorJack, WorkLight, Bollard, Shutter, GatePost, PartsShelf, Bumper, Hood, Door, Fender, Muffler, Wheel, Mirror, Grille, ShardA, ShardB, ShardC]

def write(obs, path):
    """points as hundredths of a stud, turned to Roblox: x, z, -y. Triangles: three points and a colour"""
    out = []
    for ob in obs:
        me = ob.data; cols = [m.name[3:] for m in me.materials]; v = ";".join(f"{round(p.co.x * 100)},{round(p.co.z * 100)},{round(-p.co.y * 100)}" for p in me.vertices); t = ";".join(f"{a.vertices[0] + 1},{a.vertices[1] + 1},{a.vertices[2] + 1},{a.material_index + 1}" for a in me.polygons); out.append(f"{ob.name}|{','.join(cols)}|{v}|{t}")
    open(path, "w").write("\n".join(out)); return {o.name: len(o.data.polygons) for o in obs}
def shoot(obs, path, cols=6, size=230):
    """all of them on one sheet"""
    sc = bpy.data.scenes.get("PartsShot") or bpy.data.scenes.new("PartsShot"); rows = math.ceil(len(obs) / cols)
    for o in list(sc.collection.objects): sc.collection.objects.unlink(o)
    keep = []
    for i, ob in enumerate(obs):
        bb = [Vector(c) for c in ob.bound_box]; lo = Vector(min(c[k] for c in bb) for k in range(3)); hi = Vector(max(c[k] for c in bb) for k in range(3)); s = 1.75 / max((hi - lo).length * .62, .01); q = bpy.data.objects.new("shot", ob.data); q.matrix_world = Matrix.Translation((i % cols * 2.4, 0, -(i // cols) * 2.4)) @ Euler((R(22), 0, R(-32))).to_matrix().to_4x4() @ Matrix.Scale(s, 4) @ Matrix.Translation(-(lo + hi) / 2); sc.collection.objects.link(q); keep.append(q)
    cam = bpy.data.objects.new("shotcam", bpy.data.cameras.new("shotcam")); cam.data.type = "ORTHO"; cam.data.ortho_scale = max(cols, rows) * 2.4; cam.location = ((cols - 1) * 1.2, -30, -(rows - 1) * 1.2); cam.rotation_euler = (math.pi / 2, 0, 0); sc.collection.objects.link(cam); sc.camera = cam; keep.append(cam)
    for e, rot in ((3.4, (R(50), R(12), R(-28))), (1.2, (R(70), 0, R(120)))): l = bpy.data.objects.new("shotsun", bpy.data.lights.new("shotsun", "SUN")); l.data.energy = e; l.rotation_euler = rot; sc.collection.objects.link(l); keep.append(l)
    if not sc.world: sc.world = bpy.data.worlds.new("shotworld"); sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg: bg.inputs[0].default_value = (.32, .36, .44, 1); bg.inputs[1].default_value = 1
    sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x, sc.render.resolution_y = cols * size, rows * size; sc.render.filepath = path; sc.render.image_settings.file_format = "JPEG"; bpy.ops.render.render(write_still=True, scene=sc.name)
    for q in keep: bpy.data.objects.remove(q, do_unlink=True)
