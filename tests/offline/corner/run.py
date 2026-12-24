"""Drives one computer car around a block with the game's own path planner and tire formulas, outside Roblox.
   python3 tests/offline/corner/run.py <path to the luau program>"""
import os, re, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__)); shared = os.path.join(here, "..", "..", "..", "src", "shared")
def read(*p): return open(os.path.join(*p)).read()
util = re.sub(r"^local .*game:GetService.*$", "", read(shared, "Util.luau"), flags=re.M)
path = read(shared, "Path.luau").replace("local Roads = require(script.Parent.Roads)\n", "local Roads = {}\n").replace("local Util = require(script.Parent.Util)\n", "local Util = UTIL\n")
ch = read(shared, "Chassis.luau")
tire = ch[ch.index("-- One axle: dir is"):ch.index("--[[\n	k: how sharp")]
src = read(here, "head.luau") + "UTIL = (function() " + util + "\nend)()\nPATH = (function() " + path + "\nend)()\nlocal ZERO = Vector3.zero\n" + tire + read(here, "block.luau")
f = tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False); f.write(src); f.close()
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); os.unlink(f.name)
print(r.stdout[-7000:], r.stderr[-1500:]); sys.exit(r.returncode)
