"""Draws the flat art of the interface of Crime County: signs, dots, lane dashes, gauge, glows, symbols, logo, night road.
Everything is white where the game tints it. python3 draw.py -> art/*.png"""
import cairocffi as cairo, math, random, os
import numpy as np
from PIL import Image
pi = math.pi
OUT = "art"
os.makedirs(OUT, exist_ok=True)
def surf(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); c = cairo.Context(s); c.set_antialias(cairo.ANTIALIAS_BEST); return s, c
def arr(s):
    """straight alpha RGBA, with colors bled into the clear pixels so nothing gets a dark edge"""
    w, h = s.get_width(), s.get_height()
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(h, s.get_stride() // 4, 4)[:, :w].astype(np.float32)
    al = a[..., 3:4]; rgb = np.where(al > 0, a[..., 2::-1] * 255 / np.maximum(al, 1), 0)
    return np.concatenate([rgb.clip(0, 255), al], 2)
def save(s, name, white=False):
    a = arr(s)
    if white: a[..., :3] = 255
    Image.fromarray(a.round().astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png")
def col(c, h, a=1): c.set_source_rgba(*(int(h[i:i+2], 16) / 255 for i in (0, 2, 4)), a)
def poly(c, pts, r=0):
    """closed outline with rounded corners"""
    n = len(pts)
    if not r:
        for i, p in enumerate(pts): (c.line_to if i else c.move_to)(*p)
        c.close_path(); return
    for i in range(n):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
        a = math.hypot(p0[0] - p1[0], p0[1] - p1[1]); b = math.hypot(p2[0] - p1[0], p2[1] - p1[1]); q = min(r, a / 2, b / 2)
        s = (p1[0] + (p0[0] - p1[0]) * q / a, p1[1] + (p0[1] - p1[1]) * q / a); e = (p1[0] + (p2[0] - p1[0]) * q / b, p1[1] + (p2[1] - p1[1]) * q / b)
        (c.line_to if i else c.move_to)(*s)
        c.curve_to(s[0] + (p1[0] - s[0]) * .6, s[1] + (p1[1] - s[1]) * .6, e[0] + (p1[0] - e[0]) * .6, e[1] + (p1[1] - e[1]) * .6, *e)
    c.close_path()
def rr(c, x, y, w, h, r): poly(c, [(x, y), (x + w, y), (x + w, y + h), (x, y + h)], r)

# ---------------------------------------------------------------- signs
def tab():
    """a leaning sign. 9-slice: 60 px on both sides stay as they are"""
    s, c = surf(256, 112); k = 30; col(c, "FFFFFF"); poly(c, [(k + 3, 3), (253, 3), (253 - k, 109), (3, 109)], 14); c.fill(); save(s, "tab", True)
def lane():
    """painted dashes, one tile"""
    s, c = surf(128, 32); col(c, "FFFFFF"); poly(c, [(34, 4), (106, 4), (94, 28), (22, 28)], 6); c.fill(); save(s, "lane", True)
def dots():
    s, c = surf(512, 512); col(c, "FFFFFF"); g = 22
    for i in range(-2, 50):
        for j in range(-2, 28):
            x = 512 - (j * g + (i % 2) * g / 2); y = i * g / 2; d = math.hypot((512 - x) / 512, y / 430); r = 8.6 * max(0, 1 - d) ** .8
            if r > .7: c.arc(x, y, r, 0, 2 * pi); c.fill()
    save(s, "dots", True)
def stripes():
    s, c = surf(128, 128); col(c, "FFFFFF")
    for k in (-128, 0, 128): poly(c, [(k, 128), (k + 64, 128), (k + 192, 0), (k + 128, 0)]); c.fill()
    save(s, "stripes", True)
def glow():
    y, x = np.mgrid[0:256, 0:256]; d = np.hypot(x - 127.5, y - 127.5) / 127.5; a = np.clip(1 - d, 0, 1) ** 2.0 * 255
    im = np.full((256, 256, 4), 255, np.uint8); im[..., 3] = a.round(); Image.fromarray(im, "RGBA").save(f"{OUT}/glow.png")
def rays():
    n = 512; y, x = np.mgrid[0:n, 0:n]; u, v = x - n / 2 + .5, y - n / 2 + .5; d = np.hypot(u, v) / (n / 2); t = np.arctan2(v, u)
    w = np.clip(np.sin(t * 14) * d * 40 + .5 + d * 4, 0, 1); a = w * np.clip(1 - d, 0, 1) ** 1.3 * np.clip(d * 6, 0, 1)
    im = np.full((n, n, 4), 255, np.uint8); im[..., 3] = (a * 255).round(); Image.fromarray(im, "RGBA").save(f"{OUT}/rays.png")

# ---------------------------------------------------------------- gauge
A0, SWEEP = 135, 270   # starts at the lower left
def ang(v): return math.radians(A0 + SWEEP * v)
def gauge():
    n = 512; m = n / 2
    s, c = surf(n, n)  # the dial: a dark plate, the track, marks, and the red end
    c.arc(m, m, 250, 0, 2 * pi); g = cairo.RadialGradient(m, m * .8, 20, m, m, 250); g.add_color_stop_rgba(0, .13, .15, .23, .93); g.add_color_stop_rgba(.8, .055, .063, .10, .90); g.add_color_stop_rgba(1, .04, .045, .075, .92); c.set_source(g); c.fill()
    c.set_line_width(5); c.arc(m, m, 246, 0, 2 * pi); col(c, "FFFFFF", .16); c.stroke()
    c.set_line_width(26); c.arc(m, m, 214, ang(0), ang(1)); col(c, "3A425F", .9); c.stroke()
    c.arc(m, m, 214, ang(.85), ang(1)); col(c, "FF3B3F", .75); c.stroke()
    for i in range(0, 41):
        v = i / 40; big = i % 5 == 0; a = ang(v); r1, r2 = 192, 172 if big else 182; c.set_line_width(6 if big else 3); col(c, "FF5A5E" if v >= .85 else "FFFFFF", 1 if big else .45)
        c.move_to(m + r1 * math.cos(a), m + r1 * math.sin(a)); c.line_to(m + r2 * math.cos(a), m + r2 * math.sin(a)); c.stroke()
    save(s, "dial")
    s, c = surf(n, n); c.set_line_width(26); c.arc(m, m, 214, ang(0) - .001, ang(1)); col(c, "FFFFFF"); c.stroke(); save(s, "arc", True)
    s, c = surf(n, n)  # the needle points up, it turns around the middle of the picture
    g = cairo.LinearGradient(m, 30, m, 150); g.add_color_stop_rgba(0, 1, 1, 1, 1); g.add_color_stop_rgba(1, 1, 1, 1, 0); c.set_source(g); poly(c, [(m - 4, 22), (m + 4, 22), (m + 9, 150), (m - 9, 150)], 3); c.fill(); save(s, "needle", True)

# -------------------------------------------------------------- symbols
G = {}
def glyph(f): G[f.__name__] = f; return f
def line(c, pts, w, close=False):
    c.set_line_width(w); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
    for i, p in enumerate(pts): (c.line_to if i else c.move_to)(*p)
    if close: c.close_path()
    c.stroke()
def starpts(r, q=.48, n=5): return [((r if i % 2 == 0 else r * q) * math.sin(i * pi / n), -(r if i % 2 == 0 else r * q) * math.cos(i * pi / n)) for i in range(2 * n)]
def cut(c, f):
    c.save(); c.set_operator(cairo.OPERATOR_CLEAR); f(); c.restore()
@glyph
def left(c): poly(c, [(-46, 0), (4, -42), (4, -18), (44, -18), (44, 18), (4, 18), (4, 42)], 7); c.fill()
@glyph
def right(c): c.scale(-1, 1); left(c)
@glyph
def hazard(c): line(c, [(0, -36), (42, 34), (-42, 34)], 11, True); line(c, [(0, -8), (14, 17), (-14, 17)], 8, True)
def lamp(c):
    c.move_to(2, -34); c.curve_to(52, -30, 52, 30, 2, 34); c.curve_to(-8, 14, -8, -14, 2, -34); c.close_path(); c.fill()
@glyph
def low(c):
    c.translate(4, 0); lamp(c)
    for y in (-27, -9, 9, 27): line(c, [(-14, y - 2), (-44, y + 12)], 8)
@glyph
def high(c):
    c.translate(4, 0); lamp(c)
    for y in (-27, -9, 9, 27): line(c, [(-14, y), (-46, y)], 8)
@glyph
def x(c): line(c, [(-27, -27), (27, 27)], 20); line(c, [(27, -27), (-27, 27)], 20)
@glyph
def back(c): line(c, [(14, -34), (-20, 0), (14, 34)], 18)
@glyph
def check(c): line(c, [(-34, 4), (-10, 28), (36, -26)], 18)
@glyph
def gas(c):
    c.rotate(.12); rr(c, -20, -48, 40, 88, 13); c.fill()
    cut(c, lambda: [line(c, [(-8, y), (8, y)], 6) for y in (-32, -17, -2, 13, 28)])
@glyph
def brake(c):
    rr(c, -42, -30, 84, 46, 13); c.fill(); rr(c, -9, 12, 18, 36, 6); c.fill()
    cut(c, lambda: [line(c, [(x_, -17), (x_, 3)], 6) for x_ in (-24, -8, 8, 24)])
@glyph
def drift(c):
    for d in (-15, 15):
        c.set_line_width(13); c.set_line_cap(cairo.LINE_CAP_BUTT); c.set_dash([11, 5]); c.move_to(-30 + d, 46); c.curve_to(-34 + d, 0, 34 + d, 6, 28 + d, -46); c.stroke()
    c.set_dash([])
@glyph
def nitro(c):
    c.move_to(2, -50); c.curve_to(10, -26, 38, -14, 34, 16); c.curve_to(32, 38, 16, 48, 0, 48); c.curve_to(-18, 48, -34, 36, -34, 14); c.curve_to(-34, -4, -24, -14, -18, -28); c.curve_to(-12, -20, -10, -14, -8, -8); c.curve_to(0, -20, 4, -34, 2, -50); c.fill()
    cut(c, lambda: (c.move_to(2, 0), c.curve_to(12, 12, 18, 18, 14, 30), c.curve_to(10, 40, -12, 40, -14, 28), c.curve_to(-16, 18, -4, 14, 2, 0), c.fill()))
@glyph
def exit(c):
    line(c, [(6, -40), (-34, -40), (-34, 40), (6, 40)], 12); line(c, [(-8, 0), (40, 0)], 13); line(c, [(22, -20), (42, 0), (22, 20)], 13)
@glyph
def siren(c):
    c.move_to(-26, 22); c.line_to(-26, -2); c.curve_to(-26, -34, 26, -34, 26, -2); c.line_to(26, 22); c.close_path(); c.fill(); rr(c, -38, 26, 76, 18, 6); c.fill()
    for a in (-60, -20, 20, 60): t = math.radians(a); line(c, [(38 * math.sin(t), -4 - 38 * math.cos(t)), (48 * math.sin(t), -4 - 48 * math.cos(t))], 7)
@glyph
def horn(c):
    c.move_to(-14, -12); c.curve_to(8, -14, 18, -24, 24, -38); c.line_to(24, 38); c.curve_to(18, 24, 8, 14, -14, 12); c.close_path(); c.fill(); rr(c, -40, -13, 22, 26, 8); c.fill()
    for r in (16, 28):
        c.set_line_width(7); c.set_line_cap(cairo.LINE_CAP_ROUND); c.arc(24, 0, r, -.75, .75); c.stroke()
@glyph
def lock(c):
    rr(c, -34, -8, 68, 52, 11); c.fill(); c.set_line_width(12); c.arc(0, -14, 21, pi, 0); c.stroke(); line(c, [(-21, -14), (-21, 0)], 12); line(c, [(21, -14), (21, 0)], 12)
    cut(c, lambda: (c.arc(0, 14, 7, 0, 2 * pi), c.fill(), rr(c, -3.5, 14, 7, 16, 2), c.fill()))
@glyph
def star(c): poly(c, [(x_, y + 4) for x_, y in starpts(48, .50)], 8); c.fill()
@glyph
def staroff(c): line(c, [(x_, y + 4) for x_, y in starpts(41, .50)], 9, True)
@glyph
def skip(c): poly(c, [(-44, -30), (-4, 0), (-44, 30)], 6); c.fill(); poly(c, [(-6, -30), (34, 0), (-6, 30)], 6); c.fill(); rr(c, 32, -30, 12, 60, 5); c.fill()
@glyph
def power(c): c.set_line_width(13); c.set_line_cap(cairo.LINE_CAP_ROUND); c.arc(0, 4, 34, -pi / 2 + .72, 1.5 * pi - .72); c.stroke(); line(c, [(0, -42), (0, -2)], 13)
@glyph
def plus(c): line(c, [(0, -34), (0, 34)], 18); line(c, [(-34, 0), (34, 0)], 18)
@glyph
def pin(c):
    c.move_to(0, 48); c.curve_to(-14, 24, -34, 10, -34, -14); c.arc(0, -14, 34, pi, 0); c.curve_to(34, 10, 14, 24, 0, 48); c.fill(); cut(c, lambda: (c.arc(0, -14, 13, 0, 2 * pi), c.fill()))
@glyph
def gear(c):
    pts = []
    for i in range(8):
        for da, r in ((-.22, 32), (-.15, 46), (.15, 46), (.22, 32)): a = 2 * pi * i / 8 + da; pts.append((r * math.sin(a), r * math.cos(a)))
    poly(c, pts, 4); c.fill(); cut(c, lambda: (c.arc(0, 0, 14, 0, 2 * pi), c.fill()))
@glyph
def eye(c):
    c.move_to(-48, 0); c.curve_to(-22, -38, 22, -38, 48, 0); c.curve_to(22, 38, -22, 38, -48, 0); c.fill(); cut(c, lambda: (c.arc(0, 0, 19, 0, 2 * pi), c.fill())); c.arc(0, 0, 11, 0, 2 * pi); c.fill()
@glyph
def flag(c):
    line(c, [(-34, -44), (-34, 46)], 10)
    for i in range(4):
        for j in range(3):
            if (i + j) % 2 == 0: c.rectangle(-26 + i * 17, -44 + j * 17, 17.5, 17.5); c.fill()
    c.set_line_width(4); c.rectangle(-26, -44, 68, 51); c.stroke()
@glyph
def people(c):
    for x_, k in ((22, .8), (-14, 1)): cut(c, lambda: (c.arc(x_, -18 * k, 24 * k, 0, 2 * pi), c.fill())) if k == 1 else None; c.arc(x_, -18, 18 * k, 0, 2 * pi); c.fill(); c.move_to(x_ - 32 * k, 40); c.curve_to(x_ - 32 * k, 2, x_ + 32 * k, 2, x_ + 32 * k, 40); c.close_path(); c.fill()
@glyph
def clock(c): c.set_line_width(12); c.arc(0, 0, 40, 0, 2 * pi); c.stroke(); line(c, [(0, -22), (0, 2), (16, 12)], 10)
@glyph
def wrench(c):
    c.rotate(pi / 4); rr(c, -9, -16, 18, 62, 9); c.fill(); c.arc(0, -28, 24, 0, 2 * pi); c.fill(); cut(c, lambda: (c.rectangle(-9, -56, 18, 30), c.fill()))
@glyph
def nav(c): poly(c, [(0, -48), (36, 42), (0, 24), (-36, 42)], 6); c.fill()
@glyph
def dot(c): c.arc(0, 0, 44, 0, 2 * pi); c.fill()
@glyph
def music(c): line(c, [(-20, 32), (-20, -32), (34, -42), (34, 22)], 10); c.save(); c.translate(-30, 32); c.scale(1, .78); c.arc(0, 0, 16, 0, 2 * pi); c.fill(); c.restore(); c.save(); c.translate(24, 22); c.scale(1, .78); c.arc(0, 0, 16, 0, 2 * pi); c.fill(); c.restore()
@glyph
def down(c): line(c, [(-32, -14), (0, 18), (32, -14)], 18)
def glyphs():
    names = list(G); cols = 8; rows = 4; s, c = surf(1024, 512)
    for i, n in enumerate(names):
        q, g = surf(128, 128); g.translate(64, 64); g.set_source_rgba(1, 1, 1, 1); G[n](g); c.set_source_surface(q, i % cols * 128, i // cols * 128); c.paint()
    assert len(names) <= cols * rows, len(names); save(s, "glyphs", True); return names

if __name__ == "__main__":
    for f in (tab, lane, dots, stripes, glow, rays, gauge): f()
    n = glyphs(); open(f"{OUT}/glyphs.txt", "w").write(" ".join(n)); print(len(n), n)
