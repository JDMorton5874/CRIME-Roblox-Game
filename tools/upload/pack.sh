#!/bin/bash
# Packs every script that changed since the last upload, plus the test tools, into one model file.
# WORK holds the luau programs and a copy of what Studio has right now, OUT is where the file goes
cd "$(dirname "$0")/../.." || exit 1
WORK=${WORK:-/home/claude/work}; OUT=${OUT:-/mnt/user-data/outputs/crime-code}
tests/offline/names.sh "$WORK/luau/luau-analyze" || exit 1
for f in $(git ls-files -m -o --exclude-standard | grep luau$); do "$WORK/luau/luau-compile" --null "$f" >/dev/null || exit 1; done
mkdir -p "$OUT"
python3 tools/upload/push.py . "$WORK/base_v28" "$OUT/push.rbxmx" src tools
python3 - "$OUT/push.rbxmx" <<'P'
import sys
from xml.sax.saxutils import escape
def item(cls, name, path):
    return f'<Item class="{cls}"><Properties><string name="Name">{name}</string><bool name="Disabled">true</bool><ProtectedString name="Source">{escape(open(path).read())}</ProtectedString></Properties></Item>'
t = '<Item class="Folder"><Properties><string name="Name">_Tests</string></Properties>' + item("Script", "TestServer", "tests/TestServer.server.luau") + item("LocalScript", "TestBot", "tests/TestBot.client.luau") + item("Script", "Multi", "tests/Multi.server.luau") + item("LocalScript", "MultiClient", "tests/MultiClient.client.luau") + item("ModuleScript", "Lab", "tests/Lab.luau") + item("ModuleScript", "Loader", "tests/loader.luau") + '</Item>'
q = sys.argv[1]; x = open(q).read(); open(q, "w").write(x.replace("</roblox>", t + "</roblox>"))
P
rm -rf "$WORK/base_next"; mkdir -p "$WORK/base_next"; cp -r src tools "$WORK/base_next/"
