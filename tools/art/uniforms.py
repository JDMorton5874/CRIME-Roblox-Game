# uniforms on Roblox's clothing template (585 x 559), painted twice as big
import cairocffi as cairo, numpy as np, cv2, math, sys
S = 2; W, H = 585 * S, 559 * S
OUT = sys.argv[1]
hexa = lambda c, a=1: (*(int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)), a)
# where every side of the body is: x, y, width, height
T = dict(up=(231, 8, 128, 64), front=(231, 74, 128, 128), right=(165, 74, 64, 128), left=(361, 74, 64, 128), back=(427, 74, 128, 128), down=(231, 204, 128, 64))
RA = dict(up=(217, 289, 64, 64), outer=(151, 355, 64, 128), front=(217, 355, 64, 128), inner=(19, 355, 64, 128), back=(85, 355, 64, 128), down=(217, 485, 64, 64))
LA = dict(up=(308, 289, 64, 64), front=(308, 355, 64, 128), outer=(374, 355, 64, 128), back=(440, 355, 64, 128), inner=(506, 355, 64, 128), down=(308, 485, 64, 64))
class Sheet:
    def __init__(s): s.im = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H); s.c = cairo.Context(s.im); s.c.scale(S, S)
    def on(s, box, clip=True):
        c = s.c; c.save(); x, y, w, h = box; c.rectangle(x - 1, y - 1, w + 2, h + 2); c.clip(); c.translate(x, y); return c
    def off(s): s.c.restore()
    def fill(s, box, col, a=1, y0=0, y1=1):
        c = s.on(box); x, y, w, h = box; c.rectangle(-1, h * y0 - (1 if y0 == 0 else 0), w + 2, h * (y1 - y0) + (1 if y0 == 0 else 0) + (1 if y1 == 1 else 0)); c.set_source_rgba(*hexa(col, a)); c.fill(); s.off()
def line(c, pts, col, w=1, a=1, dash=None, close=False, fill=None):
    c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]
    if close: c.close_path()
    if fill: c.set_source_rgba(*hexa(*fill) if isinstance(fill, tuple) else hexa(fill)); (c.fill_preserve if w else c.fill)()
    if w: c.set_source_rgba(*hexa(col, a)); c.set_line_width(w); c.set_dash(dash or []); c.set_line_join(cairo.LINE_JOIN_ROUND); c.stroke()
def grad(c, x0, y0, x1, y1, stops, rect):
    g = cairo.LinearGradient(x0, y0, x1, y1); [g.add_color_stop_rgba(t, *hexa(col, a)) for t, col, a in stops]; c.rectangle(*rect); c.set_source(g); c.fill()
def star(c, x, y, r, col):
    line(c, [(x + math.sin(k * math.pi / 5) * (r if k % 2 == 0 else r * .42), y - math.cos(k * math.pi / 5) * (r if k % 2 == 0 else r * .42)) for k in range(10)], col, 0, close=True, fill=col)
def patch(c, x, y, h):
    """the shoulder patch of the county"""
    w = h * .82; P = [(-.5, -.42), (0, -.5), (.5, -.42), (.46, .1), (.25, .36), (0, .5), (-.25, .36), (-.46, .1)]
    line(c, [(x + a * w, y + b * h) for a, b in P], "e9b83c", 1.3, close=True, fill="14213f"); line(c, [(x + a * w * .8, y + b * h * .8) for a, b in P], "8fa6d8", .5, close=True)
    star(c, x, y - h * .02, h * .24, "e9b83c"); c.select_font_face("sans-serif", weight=cairo.FONT_WEIGHT_BOLD); c.set_font_size(h * .15); c.set_source_rgba(*hexa("ffffff"))
    for word, yy, room in (("POLICE", -h * .26, .7), ("RT 18", h * .27, .4)): e = c.text_extents(word); k = min(1, w * room / e[2]); c.save(); c.translate(x - e[2] * k / 2, y + yy + h * .05); c.scale(k, 1); c.move_to(0, 0); c.show_text(word); c.restore()
def shade(sh, box, side=.16):
    c = sh.on(box); x, y, w, h = box; grad(c, 0, 0, w, 0, [(0, "000000", side), (.22, "000000", 0), (.78, "000000", 0), (1, "000000", side)], (-1, -1, w + 2, h + 2)); sh.off()
def cloth(sh, box, col, y0=0, y1=1): sh.fill(box, col, 1, y0, y1)
def shirt(name, base, dark, long, combat):
    sh = Sheet(); light = "4a5f96" if not combat else "3a3f4a"; stitch = "8fa0cc" if not combat else "5a606c"
    for b in T.values(): cloth(sh, b, base)
    c = sh.on(T["front"]); w = 128
    grad(c, 0, 0, 0, 128, [(0, "ffffff", .07), (.45, "ffffff", .0), (1, "000000", .22)], (-1, -1, 130, 130))
    if not combat:
        line(c, [(64, 0), (64, 128)], dark, 1.1); line(c, [(58, 6), (58, 128)], stitch, .45, .6, [2, 1.4]); line(c, [(70, 6), (70, 128)], stitch, .45, .6, [2, 1.4])
        for k in range(5): c.arc(64, 34 + k * 21, 1.7, 0, 7); c.set_source_rgba(*hexa("c9d2e6")); c.fill()
        for s_ in (-1, 1):  # pockets with pointed flaps
            x = 64 + s_ * 33; line(c, [(x - 15, 47), (x + 15, 47), (x + 15, 76), (x, 82), (x - 15, 76)], dark, 1, close=True, fill=(light, .22)); line(c, [(x, 58), (x, 79)], dark, .7, .7); line(c, [(x - 13, 49), (x + 13, 49), (x + 13, 74), (x, 79.5), (x - 13, 74)], stitch, .4, .5, [2, 1.4], True)
            line(c, [(x - 16.5, 42), (x + 16.5, 42), (x + 16.5, 52), (x, 58.5), (x - 16.5, 52)], dark, 1, close=True, fill=(base)); line(c, [(x - 15, 43.5), (x + 15, 43.5), (x + 15, 51), (x, 57), (x - 15, 51)], stitch, .4, .6, [2, 1.4], True); c.arc(x, 53, 1.6, 0, 7); c.set_source_rgba(*hexa("e9b83c")); c.fill()
        line(c, [(64, 4), (59, 9), (61.5, 14), (57.5, 62), (64, 71), (70.5, 62), (66.5, 14), (69, 9)], "05070c", .6, close=True, fill="0d1018"); line(c, [(61.5, 14), (66.5, 14)], "2a3040", .7); line(c, [(58.6, 47), (69.4, 47)], "e9b83c", 1.7)  # tie
        for s_ in (-1, 1): line(c, [(64, 3), (64 + s_ * 27, -2), (64 + s_ * 31, 14), (64 + s_ * 13, 19)], dark, 1, close=True, fill=light); line(c, [(64 + s_ * 3, 4.5), (64 + s_ * 14, 16.6), (64 + s_ * 29, 12.6)], stitch, .4, .7, [2, 1.4]); star(c, 64 + s_ * 21, 9.5, 3, "e9b83c")
    else:
        line(c, [(64, 0), (64, 46)], "0a0b0e", 1.6); line(c, [(64, 0), (64, 46)], "8b929e", .5, 1, [1, 1]); c.rectangle(62.6, 40, 2.8, 6); c.set_source_rgba(*hexa("b9c1cb")); c.fill()
        for y in range(56, 128, 9): line(c, [(4, y), (124, y)], "000000", .7, .25)
    line(c, [(6, 122), (40, 117), (64, 122), (90, 117), (122, 122)], "000000", 1.4, .16); line(c, [(18, 104), (44, 100)], "000000", 1.4, .12); line(c, [(84, 101), (112, 105)], "000000", 1.4, .12); sh.off()
    c = sh.on(T["back"]); grad(c, 0, 0, 0, 128, [(0, "ffffff", .06), (.5, "000000", 0), (1, "000000", .22)], (-1, -1, 130, 130)); line(c, [(0, 25), (64, 31), (128, 25)], dark, 1.1); line(c, [(0, 27), (64, 33), (128, 27)], stitch, .4, .6, [2, 1.4])
    if not combat: line(c, [(59, 31), (59, 128)], dark, .8, .7); line(c, [(69, 31), (69, 128)], dark, .8, .7); line(c, [(38, -1), (64, 7), (90, -1)], dark, 1, close=True, fill=light)
    line(c, [(12, 104), (46, 98)], "000000", 1.4, .13); line(c, [(82, 98), (116, 104)], "000000", 1.4, .13); sh.off()
    for k in ("right", "left"): shade(sh, T[k], .12); c = sh.on(T[k]); line(c, [(32, 20), (32, 128)], dark, .9, .8); grad(c, 0, 60, 0, 128, [(0, "000000", 0), (1, "000000", .2)], (-1, 59, 66, 70)); sh.off()
    c = sh.on(T["up"])
    if not combat:
        c.save(); c.translate(64, 38); c.scale(1, .62); c.arc(0, 0, 31, 0, 7); c.restore(); c.set_source_rgba(*hexa(light)); c.fill()
        for s_ in (-1, 1): line(c, [(64 + s_ * 34, 22), (64 + s_ * 63, 22), (64 + s_ * 63, 42), (64 + s_ * 34, 42)], dark, .9, close=True, fill=(light, .5)); c.arc(64 + s_ * 39, 32, 1.7, 0, 7); c.set_source_rgba(*hexa("e9b83c")); c.fill()
    sh.off()
    end = 1 if long else .42
    for arm in (RA, LA):
        for k, b in arm.items():
            if k == "down": 
                if combat: cloth(sh, b, "121317")
                continue
            cloth(sh, b, base, 0, 1 if k == "up" else end)
            if k == "up": continue
            c = sh.on(b); grad(c, 0, 0, 64, 0, [(0, "000000", .13), (.25, "000000", 0), (.75, "000000", 0), (1, "000000", .13)], (-1, -1, 66, 128 * end + 1))
            e = 128 * end
            if long:
                if combat:
                    c.rectangle(-1, 104, 66, 26); c.set_source_rgba(*hexa("121317")); c.fill(); line(c, [(0, 104), (64, 104)], "3a3f4a", 1.2)  # gloves
                    if k == "outer": c.rectangle(10, 52, 44, 24); c.set_source_rgba(*hexa("20242c")); c.fill(); line(c, [(10, 52), (54, 52), (54, 76), (10, 76)], "5a606c", .5, .8, [2, 1.4], True)
                else: line(c, [(0, 92), (64, 92)], dark, 1.1); line(c, [(0, 94), (64, 94)], stitch, .45, .7, [2, 1.4]); c.rectangle(-1, 103.5, 66, 26); c.set_operator(cairo.OPERATOR_CLEAR); c.fill(); c.set_operator(cairo.OPERATOR_OVER); line(c, [(0, 103), (64, 103)], dark, 1.4)
                line(c, [(8, 48), (30, 51), (54, 47)], "000000", 1.3, .2); line(c, [(10, 56), (34, 58), (56, 55)], "000000", 1.3, .15)
            else: line(c, [(0, e - 5), (64, e - 5)], dark, 1); line(c, [(0, e - 3.2), (64, e - 3.2)], stitch, .45, .7, [2, 1.4]); line(c, [(0, e - .5), (64, e - .5)], dark, 1.4)
            if k == "outer": patch(c, 32, 24, 30)
            sh.off()
    save(sh, name)
def pants(name, base, dark, combat):
    sh = Sheet(); stitch = "6b7694" if not combat else "555b67"
    for b in T.values(): cloth(sh, b, base)
    c = sh.on(T["front"]); line(c, [(64, 96), (64, 128)], dark, 1.2); sh.off()
    for leg in (RA, LA):
        for k, b in leg.items():
            cloth(sh, b, base)
            if k == "up": continue
            if k == "down": cloth(sh, b, "0b0c10"); continue
            c = sh.on(b); grad(c, 0, 0, 64, 0, [(0, "000000", .15), (.3, "000000", 0), (.7, "000000", 0), (1, "000000", .15)], (-1, -1, 66, 130))
            if k in ("front", "back") and not combat: line(c, [(32, 0), (32, 88)], "ffffff", .9, .1); line(c, [(33, 0), (33, 88)], "000000", .9, .25)
            if k == "outer":
                if combat: line(c, [(12, 34), (52, 34), (52, 66), (12, 66)], dark, 1, close=True, fill=("2a2e38")); line(c, [(11, 32), (53, 32), (53, 43), (11, 43)], dark, 1, close=True, fill=("30353f")); line(c, [(13, 45), (51, 45), (51, 64), (13, 64)], stitch, .4, .7, [2, 1.4], True)
                else: c.rectangle(27, -1, 10, 90); c.set_source_rgba(*hexa("e9b83c")); c.fill(); c.rectangle(29.5, -1, 5, 90); c.set_source_rgba(*hexa("14213f")); c.fill()
            if combat and k == "front": line(c, [(10, 60), (54, 60), (54, 80), (10, 80)], dark, 1, close=True, fill=("0f1116")); line(c, [(16, 64), (48, 64), (48, 76), (16, 76)], "2f343e", .8, close=True)
            for y in (56, 82): line(c, [(8, y), (30, y + 2), (56, y - 1)], "000000", 1.3, .2)
            c.rectangle(-1, 88, 66, 42); c.set_source_rgba(*hexa("0e0f13")); c.fill(); line(c, [(0, 88.5), (64, 88.5)], "2b2f38", 1.4)  # boots
            if k == "front":
                for q in range(4): line(c, [(24, 92 + q * 5), (40, 95 + q * 5)], "4a505c", .8); line(c, [(40, 92 + q * 5), (24, 95 + q * 5)], "4a505c", .8)
            grad(c, 0, 108, 0, 128, [(0, "ffffff", 0), (.4, "ffffff", .13), (1, "ffffff", 0)], (-1, 108, 66, 22)); line(c, [(0, 122), (64, 122)], "2b2f38", 1); sh.off()
    save(sh, name)
def save(sh, name):
    a = np.ndarray((H, W, 4), np.uint8, sh.im.get_data()).copy(); rng = np.random.default_rng(18); n = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), .8) * 9 + ((np.indices((H, W)).sum(0) % 4 < 2) * 2 - 1) * 1.1
    al = a[..., 3:4].astype(np.float32) / 255; a[..., :3] = np.clip(a[..., :3] + n[..., None] * al, 0, a[..., 3:4]).astype(np.uint8)
    out = a.copy(); m = a[..., 3] > 0; out[m, :3] = np.clip(a[m, :3].astype(np.float32) * 255 / a[m, 3:4], 0, 255); cv2.imwrite(f"{OUT}/{name}.png", out); print(name, out.shape)
shirt("ShirtShort", "24345f", "131c36", False, False)
shirt("ShirtLong", "24345f", "131c36", True, False)
shirt("ShirtCombat", "23272f", "121419", True, True)
pants("PantsPatrol", "1a233c", "0d1322", False)
pants("PantsCombat", "20242c", "101216", True)
