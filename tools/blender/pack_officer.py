"""parts.txt from Blender -> an rbxmx with the shapes as text, only for the upload into Studio. Same letters as tools/blender/pack.py"""
import sys, json
from xml.sax.saxutils import escape
ABC = "".join(chr(c) for c in range(33, 127) if chr(c) not in '"\\]'); N = len(ABC); assert N == 91
two = lambda n: ABC[n // N] + ABC[n % N]
out = []
for line in open(sys.argv[1]).read().split("\n"):
    name, cols, v, t = line.split("|"); pts = []; tri = []
    for q in v.split(";"): x, y, z = (int(k) + 4000 for k in q.split(",")); assert 0 <= min(x, y, z) and max(x, y, z) < N * N; pts.append(two(x) + two(y) + two(z))
    assert len(pts) < N * N, (name, len(pts))
    for q in t.split(";"): a, b, c, k = (int(k) for k in q.split(",")); tri.append(two(a) + two(b) + two(c) + ABC[k])
    for kind, s in (("c", cols), ("v", "".join(pts)), ("t", "".join(tri))):
        for i in range(0, len(s), 150000): out.append((f"{name}.{kind}.{i // 150000 + 1}", s[i:i + 150000]))
    print(name, len(pts), len(tri))
x = '<roblox version="4"><Item class="Folder"><Properties><string name="Name">CopData</string></Properties>' + "".join(f'<Item class="StringValue"><Properties><string name="Name">{n}</string><string name="Value">{escape(s)}</string></Properties></Item>' for n, s in out) + '</Item></roblox>'
open(sys.argv[2], "w").write(x); print(len(x))
