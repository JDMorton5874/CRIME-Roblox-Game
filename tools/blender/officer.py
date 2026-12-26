# What the county's officers wear, modelled in Blender around the normal Roblox body. Sizes in studs as in Roblox (x right,
# y up, the front looks to -z), around the middle of the part it sits on: the head, or the upper body. Uses parts.py.
import bpy, bmesh, json, math, os
from mathutils import Vector, Matrix, Euler
HERE = globals().get("HERE", r"E:\Claude\crime-cops")
exec(open(os.path.join(HERE, "parts.py")).read().split("# ------------------------------------------------------------------ workshop")[0])
SCALE = 4                       # written four times as big, so hundredths are fine enough. The game sizes it back
BLACK, SOFT, NAVY, POUCH, GOLD, DARKGOLD, WHITE = "14161b", "23272f", "1b2338", "0f1116", "e9b83c", "a87a1e", "f3f5f7"
YELLOW_, GLASS, SILVER, BLUE_ = "f2c21a", "10131a", "b9c1cb", "2c56b8"
body = json.load(open(os.path.join(HERE, "body.json")))
B = lambda x, y, z: Vector((x, -z, y))
sin, cos, pi = math.sin, math.cos, math.pi
at = lambda x, y, z, rx=0, ry=0, rz=0: Matrix.Translation(B(x, y, z)) @ Euler((rx, -rz, ry)).to_matrix().to_4x4()

class Kit(Part):
    def b(s, x, y, z, sx, sy, sz, color, bevel=.012, rx=0, ry=0, rz=0, seg=2): return s.box(x, -z, y, sx, sz, sy, color, bevel, (rx, -rz, ry), seg)
    def c(s, x, y, z, r, h, color, axis="Y", seg=16, r2=None, bevel=.01, rx=0, ry=0, rz=0): return s.cyl(x, -z, y, r, h, color, seg, r2, {"Y": "Z", "X": "X", "Z": "Y"}[axis], bevel, (rx, -rz, ry))
    def t(s, pts, r, color, seg=8): return s.tube([B(*p) for p in pts], r, color, seg)
    def ball(s, x, y, z, r, color, sx=1, sy=1, sz=1, seg=14):
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(6, seg // 2), radius=r); s.take(bm, Matrix.Translation(B(x, y, z)) @ Matrix.Diagonal((sx, sz, sy, 1)), color); return s
    def plate(s, m, pts, depth, color, bevel=.012):
        """a flat shape, seen from the front: (right, up) as the officer sees it"""
        bm = bmesh.new(); a = [bm.verts.new(B(x, y, 0)) for x, y in pts]; f = bm.faces.new(a); r = bmesh.ops.extrude_face_region(bm, geom=[f]); up = [v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)]
        for v in up: v.co += B(0, 0, -depth)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel: top = [e for e in bm.edges if all(abs(v.co.y - depth) < 1e-5 for v in e.verts)]; bmesh.ops.bevel(bm, geom=top, offset=bevel, segments=2, affect="EDGES", profile=.6)
        s.take(bm, m, color); return s
    def text(s, m, words, high, color, depth=.022, bold=.014):
        cu = bpy.data.curves.new("txt", "FONT"); cu.body = words; cu.align_x, cu.align_y = "CENTER", "CENTER"; cu.size = 1; cu.extrude = 0; cu.offset = bold; cu.resolution_u = 2; cu.space_character = 1.08
        ob = bpy.data.objects.new("txt", cu); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bm = bmesh.new(); bm.from_mesh(me); bpy.data.objects.remove(ob, do_unlink=True); bpy.data.meshes.remove(me); bpy.data.curves.remove(cu)
        ys = [v.co.y for v in bm.verts]; xs = [v.co.x for v in bm.verts]; k = high / (max(ys) - min(ys)); mx, my = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
        for v in bm.verts: v.co = Vector((-(v.co.x - mx) * k, 0, (v.co.y - my) * k))  # read from the front
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.002 * high); bmesh.ops.dissolve_limit(bm, angle_limit=.09, verts=bm.verts, edges=bm.edges)
        r = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
        for v in r["geom"]:
            if isinstance(v, bmesh.types.BMVert): v.co.y += depth
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); s.take(bm, m, color); return s
    def finish(s, scale=SCALE): bmesh.ops.scale(s.bm, vec=(scale,) * 3, verts=s.bm.verts); return super().finish()

# -------------------------------------------------- cloth that lies on the body
def skin(who, part):
    bm = bmesh.new(); q = body[who][part]; vs = [bm.verts.new(B(*v)) for v in q["v"]]
    for f in q["f"]:
        try: bm.faces.new([vs[i] for i in f])
        except ValueError: pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.004); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def shell(p, who, cuts, keep, off, color, rim=.028, part="UpperTorso", extra=None):
    """the piece of the body between the cuts for which keep(x, y, z) is true, off studs further out, with a rounded rim"""
    bm = skin(who, part)
    for axis, v in cuts:
        n = {"x": B(1, 0, 0), "y": B(0, 1, 0), "z": B(0, 0, 1)}[axis]; bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * v, plane_no=n, dist=.0004)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        if not keep(c.x, c.z, -c.y): kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES"); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.003); bm.normal_update()
    nor = {v: v.normal.copy() for v in bm.verts}
    for v in bm.verts: v.co += nor[v] * (off + (extra(v.co.x, v.co.z, -v.co.y) if extra else 0))
    edge = [e for e in bm.edges if len(e.link_faces) == 1]; out = {}
    for e in edge:
        f = e.link_faces[0]; mid = f.calc_center_median()
        for v in e.verts: d = (v.co - mid); d -= nor[v] * d.dot(nor[v]); out[v] = out.get(v, Vector()) + (d.normalized() if d.length > 1e-6 else d)
    r1 = {v: bm.verts.new(v.co - nor[v] * rim * .5 + (d.normalized() if d.length > 1e-6 else d) * rim * .55) for v, d in out.items()}
    r2 = {v: bm.verts.new(v.co - nor[v] * (off + .015) + (d.normalized() if d.length > 1e-6 else d) * rim * .55) for v, d in out.items()}
    for e in edge:
        l = e.link_faces[0].loops; a, b = e.verts
        for lp in l:
            if lp.edge == e: a, b = lp.vert, lp.link_loop_next.vert
        for x, y in ((None, r1), (r1, r2)):
            try: bm.faces.new((b if x is None else x[b], a if x is None else x[a], y[a], y[b]))
            except ValueError: pass
    p.take(bm, None, color)

def face(who, y, side=-1, part="UpperTorso", x=0):
    """how far out the body is at this height, in front (side -1) or behind"""
    best = 0
    for i, j, k in body[who][part]["f"]:
        v = [body[who][part]["v"][q] for q in (i, j, k)]
        lo, hi = min(q[1] for q in v), max(q[1] for q in v); lx, hx = min(q[0] for q in v), max(q[0] for q in v)
        if lo - .02 <= y <= hi + .02 and lx - .02 <= x <= hx + .02: best = max(best, max(q[2] * side for q in v))
    return best * side
def width(who, y): return max(v[0] for v in body[who]["UpperTorso"]["v"] if abs(v[1] - y) < .35)

from mathutils.bvhtree import BVHTree
def hips(who):
    """upper and lower body together, as they stand, for things that go around both"""
    vs, fs = [], []
    a = Vector(body[who]["UpperTorso"]["at"])
    for part in ("UpperTorso", "LowerTorso"):
        q = body[who][part]; d = Vector(q["at"]) - a; n = len(vs); vs += [B(*(Vector(v) + d)) for v in q["v"]]; fs += [[i + n for i in f] for f in q["f"]]
    return BVHTree.FromPolygons(vs, fs)
def ring(p, who, prof, color, seg=72, bone=None):
    """a strap around the hips. prof: (how far out, height), from the bottom up"""
    tree = hips(who); bm = bmesh.new(); rings = []; far = []
    lo, hi = min(q[1] for q in prof), max(q[1] for q in prof)
    for k in range(seg):
        a = k * 2 * pi / seg; d = B(sin(a), 0, -cos(a)); best = 0
        for j in range(5):
            hit = tree.ray_cast(d * 3 + B(0, lo + (hi - lo) * j / 4, .0), -d)
            if hit[0]: best = max(best, Vector((hit[0].x, hit[0].y)).length)
        far.append(best)
    far = [max(far[k], (far[k - 1] + far[(k + 1) % seg]) / 2) for k in range(seg)]
    for o, y in prof: rings.append([bm.verts.new(B(sin(k * 2 * pi / seg) * (far[k] + o), y, -cos(k * 2 * pi / seg) * (far[k] + o))) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); p.take(bm, None, color); n = seg // 4
    return far[n], -far[0], far[seg // 2]

# ------------------------------------------------------------- small things
def shield(p, m, h):
    """the badge of the county: a gold shield with a star"""
    w = h * .8; out = [(-.5, .36), (-.34, .5), (-.12, .42), (0, .5), (.12, .42), (.34, .5), (.5, .36), (.44, .05), (.36, -.2), (.2, -.38), (0, -.5), (-.2, -.38), (-.36, -.2), (-.44, .05)]
    p.plate(m, [(x * w, y * h) for x, y in out], h * .1, GOLD, h * .035); p.plate(m @ at(0, h * .02, -h * .09), [(sin(k * pi / 8) * h * .27, cos(k * pi / 8) * h * .27) for k in range(16)], h * .035, BLUE_, h * .012)
    p.plate(m @ at(0, h * .02, -h * .12), [(sin(k * pi / 5) * h * (.235 if k % 2 == 0 else .1), cos(k * pi / 5) * h * (.235 if k % 2 == 0 else .1)) for k in range(10)], h * .04, GOLD, h * .015)
def pouch(p, x, y, z, w, h, d, rz=0, ry=0, color=POUCH, flap=True):
    m = lambda dx, dy, dz: (x + dx * cos(ry) + dz * sin(ry), y + dy, z - dx * sin(ry) + dz * cos(ry))
    p.b(*m(0, 0, 0), w, h, d, color, .025, ry=ry)
    if flap: p.b(*m(0, h * .3, -d * .06), w * 1.05, h * .42, d * 1.04, SOFT, .025, ry=ry); p.c(*m(0, h * .17, -d * .6), .017, .02, SILVER, "Z", 10, bevel=.004, ry=ry)
def mic(p, who, x, y, z, hip, k=1):
    """shoulder microphone with its curly cable"""
    p.b(x, y, z - .05, .17 * k, .24 * k, .1, BLACK, .03 * k); p.b(x, y + .02 * k, z - .105, .11 * k, .1 * k, .02, SOFT, .01)
    for j in range(3): p.b(x, y - .06 * k - j * .022, z - .104, .1 * k, .009, .012, SILVER, 0)
    p.c(x + .05 * k, y + .14 * k, z - .05, .022, .07, BLACK, "Y", 8)
    n = 90; pts = []
    for k in range(n + 1):
        t = k / n; base = Vector((x, y - .12, z - .03)).lerp(Vector(hip), t); bow = sin(t * pi) * .05; a = t * 13 * 2 * pi; pts.append((base.x + cos(a) * .026, base.y, base.z - bow + sin(a) * .02))
    p.t(pts[::2], .011, BLACK, 5)
def belt(p, who):
    lo = min(v[1] for v in body[who]["UpperTorso"]["v"]); y0, y1 = lo + .03, lo + .2; ym = (y0 + y1) / 2
    w, zf, zb = ring(p, who, [(-.02, y0), (.035, y0), (.05, y0 + .02), (.05, y1 - .02), (.035, y1), (-.02, y1)], BLACK); w += .05; zf -= .05; zb += .05
    p.b(0, ym, zf - .012, .25, .2, .05, GOLD, .02); p.b(0, ym, zf - .035, .17, .12, .03, DARKGOLD, .012); p.b(0, ym, zf - .05, .1, .06, .02, GOLD, .01)
    # right side: the holster, empty when the gun is out. Left side: the yellow taser
    hx = w + .045; p.b(hx, ym - .02, -.06, .07, .26, .3, BLACK, .02); p.b(hx + .06, ym - .2, -.08, .13, .42, .27, BLACK, .035); p.b(hx + .06, ym - .43, -.12, .11, .16, .17, BLACK, .03); p.b(hx + .06, ym + .02, -.08, .15, .05, .29, SOFT, .015); p.b(hx + .125, ym - .16, -.08, .02, .16, .16, SOFT, .01)
    p.b(-hx - .05, ym - .13, -.1, .12, .3, .22, BLACK, .03); p.b(-hx - .05, ym + .08, -.02, .09, .2, .13, YELLOW_, .025, rx=.35); p.b(-hx - .05, ym + .02, -.14, .1, .08, .2, YELLOW_, .02)
    # around it: magazines, cuffs, a torch, the radio
    f = w * .52; pouch(p, f, ym - .01, zf - .03, .19, .23, .11); pouch(p, -f, ym - .01, zf - .03, .17, .22, .11); p.b(w * .5, ym, zb + .06, .22, .27, .12, POUCH, .03); p.c(w * .5 - .06, ym + .24, zb + .06, .018, .24, BLACK, "Y", 8); p.b(w * .5 + .03, ym + .14, zb + .06, .1, .05, .08, SOFT, .015)
    p.c(-w * .38, ym - .08, zb + .06, .043, .36, SOFT, "Y", 14); p.c(-w * .38, ym - .27, zb + .06, .056, .09, BLACK, "Y", 14); pouch(p, -w * .72, ym - .01, zb + .045, .18, .2, .1, flap=False)
    p.t([(w * .16, ym - .06, zb + .02), (w * .13, ym - .14, zb + .05), (w * .16, ym - .2, zb + .03), (w * .19, ym - .14, zb + .05), (w * .16, ym - .06, zb + .02)], .008, SILVER, 5); p.b(w * .15, ym - .24, zb + .035, .03, .09, .012, GOLD, .004, rz=.3); p.b(w * .19, ym - .23, zb + .035, .03, .08, .012, SILVER, .004, rz=-.2)
    return ym, w, zf, zb

# --------------------------------------------------------------- the outfits
def spots(who):
    big = who == "Man"; return dict(px=.46 if big else .33, top=.42 if big else .24, half=.72 if big else .52, neck=.3 if big else .24, low=-.6 if big else -.42, arm=-.24 if big else -.12, over=.62 if big else .4)
def Patrol(who):
    p = Kit("Patrol" + who); ym, w, zf, zb = belt(p, who); s = spots(who); z = lambda x, y: face(who, y, -1, x=x) - .012
    shield(p, at(-s["px"], s["top"], z(-s["px"], s["top"]), .06), .27 if who == "Man" else .22)
    p.b(s["px"], s["top"] - .01, z(s["px"], s["top"]) - .008, .3 if who == "Man" else .24, .07, .025, GOLD, .008); p.b(s["px"], s["top"] - .01, z(s["px"], s["top"]) - .022, .24 if who == "Man" else .19, .028, .012, DARKGOLD, .003)
    mic(p, who, s["half"] * .86, s["over"] - .06, z(s["half"] * .8, s["over"] - .1) - .01, (w * .72, ym + .1, zf * .8)); return p.finish()
def carrier(p, who, heavy):
    s = spots(who); X, N, L, A, T = s["half"], s["neck"], s["low"], s["arm"], s["over"]; col = BLACK if heavy else NAVY; off = .1 if heavy else .07
    def on(x, y, z): return y > L and (abs(x) < X or y < A) and not (abs(x) < N and y > T)
    shell(p, who, [("y", L), ("y", A), ("y", T), ("x", X), ("x", -X), ("x", N), ("x", -N)], on, off, col, .035)
    z = lambda x, y: face(who, y, -1, x=x) - off; zb = lambda x, y: face(who, y, 1, x=x) + off
    k = X / .72; mid = (T + L) / 2
    for y in (L + .1, L + .17): p.b(0, y, z(0, y) - .008, X * 1.9, .025, .02, SOFT, .004)
    # the word everybody knows
    for f, zz, ry in ((z, -1, 0), (zb, 1, pi)):
        y = T - .3 if zz < 0 else T - .28; zc = f(0, y); high = .2 * k if zz < 0 else .25 * k
        p.b(0, y, zc + zz * .008, 1.24 * k if zz < 0 else 1.34 * k, high * 1.55, .03, BLACK if not heavy else SOFT, .015); p.text(at(0, y, zc + zz * .022, 0, ry), "POLICE", high, WHITE, .02)
    # pouches, radio, badge, name
    y = L + .27
    for x in (-.4 * k, -.13 * k, .14 * k): pouch(p, x, y, z(x, y) - .05, .24 * k, .33 * k, .13)
    x = .45 * k; p.b(x, y + .02, z(x, y) - .05, .24 * k, .36 * k, .13, POUCH, .025); p.b(x, y + (.26 if who == "Man" else .19) * k, z(x, y) - .055, .17 * k, (.24 if who == "Man" else .1) * k, .1, SOFT, .02)
    if who == "Man": p.c(x - .05 * k, y + .55 * k, z(x, y) - .055, .015, .44 * k, BLACK, "Y", 8); p.c(x + .05 * k, y + .4 * k, z(x, y) - .055, .022, .05, SILVER, "Y", 8)
    by = T - .08; shield(p, at(-X * .62, by, z(-X * .62, by) + .01, .1), .22 * k)
    if who == "Man": p.b(X * .5, by, z(X * .5, by), .28 * k, .07, .03, GOLD, .008)
    for x in (-(N + X) / 2, (N + X) / 2): p.b(x, T + .02, z(x, T) + .03, (X - N) * .82, .1, .06, SOFT, .02); p.b(x, T + .02, zb(x, T) - .03, (X - N) * .82, .1, .06, SOFT, .02)
    by = L + .32
    for x in (-.36 * k, 0, .36 * k): pouch(p, x, by, zb(x, by) + .04, .27 * k, .3 * k, .1, ry=pi, flap=x != 0)
    if heavy:
        w = width(who, 0)
        p.b(0, T + .06, z(0, T) + .05, N * 2.5, .17, .1, BLACK, .04, rx=-.25); p.b(0, T + .1, zb(0, T) - .02, N * 2.6, .2, .1, BLACK, .04, rx=.2)   # neck guard
        p.plate(at(0, L + .02, z(0, L) - .01), [(-.36 * k, .06), (.36 * k, .06), (.34 * k, -.24 * k), (.12 * k, -.42 * k), (-.12 * k, -.42 * k), (-.34 * k, -.24 * k)], .08, BLACK, .025)
        for s_ in (-1, 1):
            p.c(s_ * .47 * k, T - .52, z(s_ * .47 * k, T - .52) - .1, .05, .16, "3f4a35", "Y", 12)
    else: mic(p, who, X * (.84 if who == "Man" else .72), T + (0 if who == "Man" else .1), z(X * .7, T - .05) + (.02 if who == "Man" else .05), (X * .86, L + .4, z(X * .8, L + .4) - .02), 1 if who == "Man" else .72)
def Vest(who): p = Kit("Vest" + who); belt(p, who); carrier(p, who, False); return p.finish()
def Heavy(who): p = Kit("Heavy" + who); belt(p, who); carrier(p, who, True); return p.finish()
def Shoulder():
    """a guard on the upper arm of the heavy ones. Sits on the left, the right one is turned around"""
    p = Kit("Shoulder"); return p.finish()

# ----------------------------------------------------------------- the head
R0 = .598
def round_(p, f, nu, nv, color, thick=.03, inner=BLACK, edge=None, keep=None, closed=False): p.sheet(lambda u, v: B(*f(u, v)), nu, nv, thick, color, inner, keep, edge)
UPCAP = .17
def Cap():
    p = Kit("Cap"); seg = 40
    prof = [(.618, .25, 0), (.63, .27, 0), (.63, .41, 0), (.622, .425, 0), (.66, .45, .12), (.74, .51, .5), (.82, .59, .85), (.845, .635, 1), (.835, .665, 1), (.79, .69, 1), (.6, .72, 1), (.3, .735, 1), (.012, .74, 1)]
    bm = bmesh.new(); rings = []
    for r, y, lift in prof:
        ring = []
        for k in range(seg):
            a = k * 2 * pi / seg; x, z = sin(a) * r, -cos(a) * r; eight = 1 + .018 * cos(8 * a) * lift; x *= eight * (1 + .03 * lift); z *= eight; ring.append(bm.verts.new(B(x, y + lift * (.075 * -z / .8 + .012 * cos(8 * a)), z - lift * .02)))
        rings.append(ring)
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for k in range(seg): f = bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k])); f.material_index = p.ink(BLACK if i < 3 else NAVY)
    bm.faces.new(rings[-1]).material_index = p.ink(NAVY); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); p.take(bm, None, None)
    for a in range(24):  # the braid on the band
        an = a * 2 * pi / 24; p.b(sin(an) * .632, .34, -cos(an) * .632, .085, .075, .012, "2a3350" if a % 2 else "39456b", .004, ry=-an)
    p.t([(sin(k * 2 * pi / 40) * .74 * 1.01, .515 + .5 * .075 * cos(k * 2 * pi / 40) * .92, -cos(k * 2 * pi / 40) * .745) for k in range(41)], .012, BLACK, 6)
    def brim(u, v):
        a = (u - .5) * 2 * R(66); out = .3 * max(0, cos(a * 90 / 66)) ** .55; r = .612 + out * v; return sin(a) * r, .275 - .06 * v * (out / .3) - .03 * v * v * (out / .3), -cos(a) * r
    round_(p, brim, 26, 6, "0b0c10", .022, "0b0c10")
    p.t([(sin((k / 20 - .5) * 2 * R(68)) * .652, .3 - .028 * cos((k / 20 - .5) * pi), -cos((k / 20 - .5) * 2 * R(68)) * .652) for k in range(21)], .017, GOLD, 7)
    for s in (-1, 1): p.ball(sin(R(68)) * .65 * s, .3, -cos(R(68)) * .65, .03, GOLD)
    shield(p, at(0, .53, -.735, -.52), .25); p.c(0, .29, 0, .615, .03, BLACK, "Y", 40, bevel=0)
    bmesh.ops.translate(p.bm, vec=B(0, UPCAP, 0), verts=p.bm.verts); return p.finish()
def hairline(p, name, low, front, color="ffffff", thick=.05, top=.43, waves=.012):
    def f(u, v):
        a = R(front) + u * (2 * pi - 2 * R(front)); back = .5 - .5 * cos(a); y = top + (low(back) - top) * v; r = R0 + thick * (.45 + .55 * min(1, back * 1.7)) * (1 - .55 * v ** 3) * (.55 + .45 * min(1, v * 3)) + waves * sin(a * 23 + 5 * v) * (1 - v * .6)
        return sin(a) * r, y, -cos(a) * r
    round_(p, f, 56, 7, color, .045, color)
def HairShort():
    p = Kit("HairShort"); hairline(p, "", lambda b: .02 - .3 * b ** 1.4, 66); return p.finish()
def HairBun():
    p = Kit("HairBun"); hairline(p, "", lambda b: .0 - .34 * b, 58, thick=.06); p.ball(0, -.02, .75, .2, "ffffff", 1.12, .95, .85, 18); p.t([(sin(k * pi / 8) * .17, -.02 + cos(k * pi / 8) * .15, .665) for k in range(17)], .035, "2b2f38", 7); return p.finish()
def HairTail():
    p = Kit("HairTail"); hairline(p, "", lambda b: .02 - .34 * b, 58, thick=.06); pts = [(0, .03, .62), (0, .06, .8), (0, -.1, .93), (0, -.34, .95), (0, -.58, .88), (0, -.72, .82)]
    p.tube([B(*q) for q in pts], lambda t: .075 + .075 * sin(min(1, t * 1.25) * pi) - .05 * max(0, t - .8) * 4, "ffffff", 12); p.c(0, .055, .715, .085, .07, "2b2f38", "Z", 14, bevel=.02); return p.finish()
def Shades():
    p = Kit("Shades"); y0, r = .265, .632
    def lens(s):
        def f(u, v):
            t = u * 2 * pi; rad = v; cx = R(23); wx = R(15.5) * (1 - .12 * sin(t)); hy = .115 * (1 + .12 * -sin(t) * (1 if cos(t) * s < 0 else .7)); a = s * cx + cos(t) * wx * rad; return sin(a) * r, y0 + sin(t) * hy * rad, -cos(a) * r
        return f
    for s in (-1, 1):
        f = lens(s); bm = bmesh.new(); mid = bm.verts.new(B(*f(0, 0))); ring = [bm.verts.new(B(*f(k / 24, 1))) for k in range(24)]; half = [bm.verts.new(B(*f(k / 24, .55))) for k in range(24)]
        for k in range(24): j = (k + 1) % 24; bm.faces.new((mid, half[k], half[j])); bm.faces.new((half[k], ring[k], ring[j], half[j]))
        for q in bm.faces: q.material_index = p.ink(GLASS)
        bm.normal_update()
        for q in bm.faces:
            c = q.calc_center_median()
            if q.normal.dot(Vector((c.x, c.y, 0))) < 0: q.normal_flip()
        p.take(bm, None, None); p.t([f(k / 24, 1.02) for k in range(25)], .012, GOLD, 6)
        a0 = s * R(38.5); p.t([(sin(a0 + s * R(k * 11)) * (r + .012), y0 + .05 - max(0, k - 4) * .03, -cos(a0 + s * R(k * 11)) * (r + .012)) for k in range(7)], .011, GOLD, 6)
    p.t([(sin(R(q)) * (r + .012), y0 + .05 + .012 * cos(R(q * 9)), -cos(R(q)) * (r + .012)) for q in (-9, -4, 0, 4, 9)], .011, GOLD, 6); return p.finish()
def Helmet():
    p = Kit("Helmet")
    def edge(a): b = .5 - .5 * cos(a); side = max(0, sin(a) ** 2); return .27 * (1 - b) ** 2 - .19 * b - .16 * side ** 2 * (1 - b * .4)
    def f(u, v):
        a = u * 2 * pi; y = .74 + (edge(a) - .74) * (1 - cos(min(v, 1) * pi / 2)); k = math.sqrt(max(0, 1 - max(0, (y - .12) / .625) ** 2.3)); r = .69 * k + .012 * v; bump = .03 * max(0, abs(sin(a)) - .75) * 4 * max(0, 1 - abs(y - .02) / .2)
        return sin(a) * (r + bump), y, -cos(a) * (r + .015)
    round_(p, f, 44, 14, NAVY, .035, BLACK, BLACK)
    for s in (-1, 1): p.b(s * .72, .16, .02, .035, .075, .56, BLACK, .015); p.b(s * .735, .16, -.16, .03, .05, .09, SOFT, .01); p.t([(s * .66, -.02, -.2), (s * .615, -.38, -.24), (s * .42, -.66, -.36), (0, -.73, -.42)], .02, BLACK, 6)
    p.b(0, .47, -.63, .2, .17, .05, BLACK, .02, rx=-.42); p.b(0, .47, -.665, .1, .1, .03, SOFT, .01, rx=-.42)
    # goggles pushed up on the front
    p.t([(sin(R(q)) * .715, .33, -cos(R(q)) * .715) for q in range(-90, 91, 10)], .035, BLACK, 6)
    def gog(u, v): a = (u - .5) * 2 * R(33); return sin(a) * .765, .27 + .2 * v, -cos(a) * (.765 - .05 * v)
    round_(p, gog, 14, 4, "1c2a3f", .06, BLACK, BLACK); p.t([(sin(R(33) * q) * .772, .27 if k == 0 else .47, -cos(R(33) * q) * (.772 if k == 0 else .72)) for k, q in [(0, -1), (0, -.5), (0, 0), (0, .5), (0, 1), (1, 1), (1, .5), (1, 0), (1, -.5), (1, -1), (0, -1)]], .024, SOFT, 6)
    p.text(at(0, .16, .7, -.12, pi), "POLICE", .13, WHITE, .02); bmesh.ops.translate(p.bm, vec=B(0, .1, 0), verts=p.bm.verts); return p.finish()
ALL = [lambda: Patrol("Man"), lambda: Vest("Man"), lambda: Heavy("Man"), lambda: Patrol("Woman"), lambda: Vest("Woman"), lambda: Heavy("Woman"), Cap, Helmet, HairShort, HairBun, HairTail, Shades]

def write_roblox(obs, path):
    """points as hundredths of a stud: x, z, -y"""
    out = []
    for ob in obs: me = ob.data; cols = [m.name[3:] for m in me.materials]; v = ";".join(f"{round(p.co.x * 100)},{round(p.co.z * 100)},{round(-p.co.y * 100)}" for p in me.vertices); t = ";".join(f"{a.vertices[0] + 1},{a.vertices[1] + 1},{a.vertices[2] + 1},{a.material_index + 1}" for a in me.polygons); out.append(f"{ob.name}|{','.join(cols)}|{v}|{t}")
    open(path, "w").write("\n".join(out)); return {o.name: len(o.data.polygons) for o in obs}
