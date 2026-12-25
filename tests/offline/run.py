"""Runs the real saving, paying and economy code outside Roblox, against a save server that can be told to fail.
   python3 tests/offline/run.py <path to the luau program>"""
import sys, os, subprocess, tempfile
here = os.path.dirname(os.path.abspath(__file__)); repo = os.path.dirname(os.path.dirname(here))
mods = {n: "src/shared/" + n for n in ("Config", "Cars", "Perks", "Teams", "Util", "Mastery")}
mods.update({"S_" + n: "src/server/Services/" + n for n in ("Data", "Economy", "Store", "Away")})
out = [open(os.path.join(here, "world.luau")).read()]
for name, path in mods.items():
    src = open(os.path.join(repo, path + ".luau")).read()
    out.append(f"SOURCE[{name!r}] = function(game, workspace, script, require, task, os, warn, Enum, Color3, Vector3, CFrame, Instance, Random)\n{src}\nend")
out.append(open(os.path.join(here, "tests.luau")).read())
f = tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False); f.write("\n".join(out)); f.close()
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True)
print(r.stdout[-6000:], r.stderr[-3000:].replace(f.name, "all.luau")); os.unlink(f.name)
sys.exit(1 if r.returncode or "FAILED" in r.stdout else 0)
