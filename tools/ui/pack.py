"""Packs the rendered icons into sheets of 6 x 6 cells of 170 px, every icon as big as its cell allows."""
import numpy as np, os, json
from PIL import Image
SRC = "/mnt/user-data/uploads/Claude/crime-ui/icons/"
A = "Hot Missions Today Garage Jobs Mechanic Mastery LayLow Kit Map Teams Shop More Radio Dispatch Backup Messages Cash Print Lock Star Settings Daily Race Codes Parcel Watch Key Target Home Wheel Cuffs Repair Medic Truck Engine".split()
B = "Signal Nitro Phone Door Horn Gold Silver Bronze Check Alert Atm".split()
FILE = {"Radio": "RadioIcon", "Phone": "PhoneIcon"}
def bleed(a):
    """colors run out into the clear pixels, so scaling in the game never shows a dark edge"""
    rgb, al = a[..., :3].copy(), a[..., 3]; known = al > 0.02
    for _ in range(6):
        s = np.zeros_like(rgb); n = np.zeros(al.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            k = np.roll(known, (dy, dx), (0, 1)); s += np.roll(rgb, (dy, dx), (0, 1)) * k[..., None]; n += k
        new = ~known & (n > 0); rgb[new] = s[new] / n[new][:, None]; known |= new
    return np.concatenate([rgb, al[..., None]], 2)
def cell(name, size=170, m=5):
    im = np.asarray(Image.open(SRC + FILE.get(name, name) + ".png").convert("RGBA")).astype(np.float32) / 255
    ys, xs = np.where(im[..., 3] > .04); im = im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    pm = im.copy(); pm[..., :3] *= im[..., 3:]   # scaled with the alpha multiplied in
    k = (size - 2 * m) / max(im.shape[:2]); w, h = max(1, round(im.shape[1] * k)), max(1, round(im.shape[0] * k))
    q = np.stack([np.asarray(Image.fromarray(pm[..., i]).resize((w, h), Image.LANCZOS)) for i in range(4)], 2).clip(0, 1)
    q[..., :3] = np.where(q[..., 3:] > .004, q[..., :3] / np.maximum(q[..., 3:], .004), 0).clip(0, 1)
    out = np.zeros((size, size, 4), np.float32); y, x = (size - h) // 2, (size - w) // 2; out[y:y + h, x:x + w] = q
    return bleed(out)
def sheet(names, file):
    S = np.zeros((1024, 1024, 4), np.float32)
    for i, n in enumerate(names): y, x = i // 6 * 170, i % 6 * 170; S[y:y + 170, x:x + 170] = cell(n)
    Image.fromarray((S * 255).round().astype(np.uint8), "RGBA").save(file)
sheet(A, "art/icons1.png"); sheet(B, "art/icons2.png"); json.dump({"a": A, "b": B}, open("art/icons.json", "w")); print(len(A), len(B))
W = Image.new("RGB", (2048, 1024), (22, 25, 38)); 
for i, f in enumerate(("icons1", "icons2")): p = Image.open(f"art/{f}.png"); W.paste(p, (i * 1024, 0), p)
W.resize((1536, 768), Image.LANCZOS).save("icon_sheets.png")
