"""Writes src/client/Modules/EngineLoops.luau from pack/engines.json and ids.json."""
import json, os, sys
here = os.path.dirname(os.path.abspath(__file__)); pack = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "pack")
book, ids = json.load(open(os.path.join(pack, "engines.json"))), json.load(open(os.path.join(here, "ids.json")))
LOUD = dict(four=.8, sport4=.95, six=.85, rally6=1, flat6=1, cruiser8=.9, muscle8=1.05, blown8=1.1, italian8=1.05, twelve=1.05, diesel=1, volt=.5, turbo=1, blower=1)
o = ['--[[', '\tEngineLoops: where each loop is in the sound file of its engine. Written by tools/engines/table.py, do not edit by hand.',
     '\t{ start, stop, the revs it was made at }. low and red are idle and red line.', ']]', 'return {']
for n, b in book.items():
    f = lambda l: f"{{ {l['start']}, {l['stop']}, {l['rpm']} }}"
    idle = [l for l in b["loops"] if l["tag"] == "idle"]; on = [l for l in b["loops"] if l["load"] > .5]; off = [l for l in b["loops"] if l["tag"].startswith("off")]
    low, red = (b["idle"], b["red"]) if "idle" in b else (900, 6600)
    o.append(f"\t{n} = {{")
    o.append(f"\t\tid = {ids.get(n, 0)}, low = {low}, red = {red}, loud = {LOUD[n]},")
    if idle: o.append(f"\t\tidle = {f(idle[0])},")
    o.append("\t\ton = { " + ", ".join(map(f, on)) + " },")
    if off: o.append("\t\toff = { " + ", ".join(map(f, off)) + " },")
    o.append("\t},")
o.append("}"); open(os.path.join(here, "../../src/client/Modules/EngineLoops.luau"), "w").write("\n".join(o) + "\n"); print(len(book), "engines")
