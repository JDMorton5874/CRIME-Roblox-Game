"""The painted pictures: the Route 18 logo and the night road (title screen, phone wallpaper)."""
import cairocffi as cairo, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from draw import surf, arr, save, col, poly, rr, OUT, pi
F = "/usr/share/fonts/truetype/google-fonts/ofl/montserrat/Montserrat-Italic[wght].ttf"
def font(size, w=900): f = ImageFont.truetype(F, size); f.set_variation_by_axes([w]); return f
def grad(x0, y0, x1, y1, *stops):
    g = cairo.LinearGradient(x0, y0, x1, y1)
    for p, h, *a in stops: g.add_color_stop_rgba(p, *(int(h[i:i+2], 16) / 255 for i in (0, 2, 4)), a[0] if a else 1)
    return g
def text(im, s, xy, f, fill, edge=None, w=0, anchor="mm"): ImageDraw.Draw(im).text(xy, s, font=f, fill=fill, anchor=anchor, stroke_width=w, stroke_fill=edge)

def shape(k=1, dx=512, dy=512):
    p = [(0, -470), (150, -400), (300, -430), (392, -330), (372, -190), (420, -20), (380, 170), (230, 330), (0, 470)]
    p = p + [(-x, y) for x, y in reversed(p[1:-1])]
    return [(dx + x * k, dy + y * k) for x, y in p]
def logo():
    s, c = surf(1024, 1024)
    col(c, "090B16"); poly(c, shape(1.03), 60); c.fill()
    c.set_source(grad(0, 60, 0, 960, (0, "FFF6DF"), (1, "FFC04A"))); poly(c, shape(.985), 58); c.fill()
    col(c, "0C0F1E"); poly(c, shape(.925), 54); c.fill()
    c.save(); poly(c, shape(.895), 52); c.clip()
    c.set_source(grad(0, 80, 0, 950, (0, "2B3264"), (.55, "171B36"), (1, "0E1122"))); c.paint()
    c.set_source(grad(0, 60, 0, 372, (0, "FF7A2E"), (1, "F02D3A"))); c.rectangle(0, 0, 1024, 372); c.fill(); col(c, "FFF1D2"); c.rectangle(0, 372, 1024, 15); c.fill()
    # the road under the number
    col(c, "080A14"); poly(c, [(462, 700), (562, 700), (740, 1024), (284, 1024)]); c.fill()
    for a, b in ((726, 770), (792, 850), (878, 960)):
        w1, w2 = (a - 640) * .040, (b - 640) * .040; col(c, "FFC21F"); poly(c, [(512 - w1, a), (512 + w1, a), (512 + w2, b), (512 - w2, b)], 3); c.fill()
    c.restore()
    im = Image.fromarray(arr(s).round().astype(np.uint8), "RGBA")
    def lay(s_, xy, f, fill, w, edge="#0A0C18", drop=10):
        text(im, s_, (xy[0], xy[1] + drop), f, edge, edge, w); text(im, s_, xy, f, fill, edge, w)
    lay("CRIME", (512, 196), font(150), "#FFFFFF", 12); lay("COUNTY", (512, 312), font(96), "#FFE9B8", 10, drop=8)
    lay("18", (500, 560), font(430), "#FFFFFF", 22, drop=18)
    im.resize((512, 512), Image.LANCZOS).save(f"{OUT}/logo.png")

def night(w, h, hy, name, road=True, seed=4, dash=False):
    """dusk over the county: town on the left, mesas on the right, the road straight ahead. hy = height of the horizon"""
    rng = random.Random(seed); s, c = surf(w, h); m = w * .5; k = h / 576
    c.set_source(grad(0, 0, 0, hy, (0, "0A0C1F"), (.40, "1B1746"), (.68, "4A1F66"), (.86, "B0365F"), (.95, "FF7A4A"), (1, "FFC06A"))); c.paint()
    for _ in range(int(w * h / 3600)):
        x, y = rng.random() * w, rng.random() ** 1.5 * hy * .66; col(c, "FFFFFF", rng.uniform(.25, .95) * (1 - y / hy)); c.arc(x, y, rng.uniform(.5, 1.5) * max(k, .8), 0, 2 * pi); c.fill()
    def mesa(pts, a, b): c.set_source(grad(0, hy - 130 * k, 0, hy, (0, a), (1, b))); c.move_to(pts[0][0], hy + 2); [c.line_to(x, y) for x, y in pts]; c.line_to(pts[-1][0], hy + 2); c.close_path(); c.fill()
    def table(x, w1, w2, t):  # a flat topped mountain
        return [(x - w2, hy), (x - w1 * 1.12, hy - t * .45), (x - w1, hy - t), (x + w1 * .95, hy - t * .985), (x + w1 * 1.1, hy - t * .5), (x + w2, hy)]
    mesa(table(w * .30, 90 * k, 210 * k, 58 * k), "5E2A66", "9A3A62"); mesa(table(w * .72, 120 * k, 260 * k, 92 * k), "522562", "8E3560"); mesa(table(w * .95, 80 * k, 200 * k, 66 * k), "46205A", "7A2F5C")
    # town
    x = -6.0
    while x < w * .40:
        b = rng.uniform(16, 34) * k; t = rng.uniform(26, 112) * k * (1 - .55 * x / (w * .40)); c.set_source(grad(0, hy - t, 0, hy, (0, "17132E"), (1, "2A1A3C"))); c.rectangle(x, hy - t, b + 1, t + 2); c.fill()
        g = 6.2 * k
        for i in range(int((b - 4 * k) / g)):
            for j in range(int((t - 6 * k) / (g * 1.25))):
                if rng.random() < .42: col(c, rng.choice(("FFD98A", "FFC46B", "FFE9BE", "8FD8FF")), rng.uniform(.45, .95)); c.rectangle(x + 3.4 * k + i * g, hy - t + 5 * k + j * g * 1.25, 2.7 * k, 3.5 * k); c.fill()
        x += b + rng.choice((0, 0, 3, 7)) * k
    # desert floor
    c.set_source(grad(0, hy, 0, h, (0, "5B2A4B"), (.18, "2B1B38"), (1, "0B0C1A"))); c.rectangle(0, hy, w, h - hy); c.fill()
    for _ in range(26):
        d = rng.random(); y = hy + (h - hy) * d ** 1.6; q = 2 + 30 * k * d; x = rng.choice((rng.uniform(-.05, .5 - .17 - d * .28), rng.uniform(.5 + .17 + d * .28, 1.05))) * w; col(c, "120E24", .8); c.save(); c.translate(x, y); c.scale(1, .42); c.arc(0, 0, q, pi, 0); c.fill(); c.restore()
    # cactuses
    for x, d in ((.86, .20), (.10, .30), (.965, .52)):
        y = hy + (h - hy) * d; q = (h - hy) * (.10 + d * .75); col(c, "0D0B1C"); c.set_line_cap(cairo.LINE_CAP_ROUND); X = x * w; c.set_line_width(q * .15); c.move_to(X, y); c.line_to(X, y - q); c.stroke(); c.set_line_width(q * .11)
        for sd, a, b in ((-1, .38, .72), (1, .52, .86)): c.move_to(X, y - q * a); c.line_to(X + sd * q * .22, y - q * a); c.line_to(X + sd * q * .22, y - q * b); c.stroke()
    if road:
        b, t = w * .47, w * .006
        c.set_source(grad(0, hy, 0, h, (0, "3A2742"), (.12, "1C1A2C"), (1, "11131F"))); poly(c, [(m - t, hy), (m + t, hy), (m + b, h), (m - b, h)]); c.fill()
        for sd in (-1, 1): c.set_source(grad(0, hy, 0, h, (0, "FFE9C8", .5), (1, "FFFFFF", .85))); poly(c, [(m + sd * t * .93, hy), (m + sd * t * .97, hy), (m + sd * b * .93, h), (m + sd * b * .885, h)]); c.fill()
        if dash:
            z = 1.0
            while z < 60:
                y1, y2 = hy + (h - hy) / z, hy + (h - hy) / (z + .32); q1, q2 = b * .035 / z, b * .035 / (z + .32); col(c, "FFC21F", min(1, 1.25 - z / 30)); poly(c, [(m - q1, y1), (m + q1, y1), (m + q2, y2), (m - q2, y2)]); c.fill(); z += .78
    # light over the horizon, only a breath of it on the ground
    for y0, y1, a in ((0, hy, 1), (hy, h, .30)):
        g = cairo.RadialGradient(m, hy, 0, m, hy, w * .46); g.add_color_stop_rgba(0, 1, .74, .44, .60 * a); g.add_color_stop_rgba(.25, 1, .56, .40, .34 * a); g.add_color_stop_rgba(.6, 1, .38, .40, .10 * a); g.add_color_stop_rgba(1, 1, .3, .4, 0)
        c.save(); c.rectangle(0, y0, w, y1 - y0); c.clip(); c.set_source(g); c.translate(0, hy * .72); c.scale(1, .28); c.paint(); c.restore()
    im = Image.fromarray(arr(s).round().astype(np.uint8), "RGBA").convert("RGB"); im.save(f"{OUT}/{name}.png")
if __name__ == "__main__":
    logo(); night(1024, 576, 300, "road"); night(512, 896, 500, "wall", seed=9, dash=True)
