"""Packs every changed script into one model file. Each script carries a checksum of what Studio should hold right now,
so nothing that was changed in Studio in the meantime can be overwritten. push.py <repo> <base> <out.rbxmx> [dirs]"""
import sys, os, filecmp
from xml.sax.saxutils import escape
repo, base, out = sys.argv[1:4]; dirs = sys.argv[4:] or ["src"]
def norm(s): return s.rstrip("\n") + "\n"
def sumof(s):
    b = s.encode(); h = 5381
    for c in b: h = (h * 33 + c) % 4294967296
    return f"{len(b)}:{h}"
items = []; names = []
for d in dirs:
    for r, _, fs in os.walk(os.path.join(repo, d)):
        for f in fs:
            if not f.endswith(".luau"): continue
            p = os.path.join(r, f); rel = os.path.relpath(p, repo); q = os.path.join(base, rel)
            new = norm(open(p).read()); old = norm(open(q).read()) if os.path.exists(q) else None
            if new == old: continue
            names.append(rel)
            items.append(f'<Item class="ModuleScript"><Properties><string name="Name">{escape(rel)}</string><ProtectedString name="Source">{escape(new)}</ProtectedString></Properties>'
                         f'<Item class="StringValue"><Properties><string name="Name">Base</string><string name="Value">{sumof(old) if old else "new"}</string></Properties></Item></Item>')
open(out, "w").write('<roblox version="4"><Item class="Folder"><Properties><string name="Name">Push</string></Properties>' + "".join(items) + "</Item></roblox>")
print(len(names), "\n".join(names))
