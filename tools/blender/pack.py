"""parts.txt from Blender -> tools/BlendA.luau, BlendB.luau. python3 tools/blender/pack.py parts.txt"""
import sys
ABC = "".join(chr(c) for c in range(33, 127) if chr(c) not in '"\\]'); N = len(ABC); assert N == 91
two = lambda n: ABC[n // N] + ABC[n % N]
items = []
for line in open(sys.argv[1]).read().split("\n"):
    name, cols, v, t = line.split("|"); used = {}; pts = []; tri = []
    for q in v.split(";"): x, y, z = (int(k) + 4000 for k in q.split(",")); assert 0 <= min(x, y, z) and max(x, y, z) < N * N; pts.append(two(x) + two(y) + two(z))
    for q in t.split(";"): a, b, c, k = (int(k) for k in q.split(",")); tri.append(two(a) + two(b) + two(c) + ABC[k])
    items.append((name, cols, "".join(pts), "".join(tri)))
out = [[], []]; size = [0, 0]
for it in sorted(items, key=lambda i: -len(i[2]) - len(i[3])): k = size.index(min(size)); out[k].append(it); size[k] += len(it[2]) + len(it[3])
for k, name in enumerate(("BlendA", "BlendB")):
    s = "-- Made by tools/blender/pack.py from tools/blender/parts.py. Points in hundredths of a stud and triangles, two letters a number\nreturn {\n"
    for n, c, v, t in sorted(out[k]): s += f'\t{n} = {{ "{c}", [==[{v}]==], [==[{t}]==] }},\n'
    s += "}\n"; assert len(s) < 199000, len(s); open(f"tools/{name}.luau", "w").write(s); print(name, len(s), " ".join(i[0] for i in out[k]))
