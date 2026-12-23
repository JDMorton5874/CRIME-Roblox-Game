# CRIME

An open-county car game for Roblox, rebuilt from a 2018 place. Boost hot cars, lose the cops, fill your garage,
or clock in as police, rescue or tow.

| Folder | What it is |
|---|---|
| `src/shared` | Data and rules both sides use (`ReplicatedStorage.Shared`) |
| `src/server` | Everything that decides something (`ServerScriptService`) |
| `src/client` | Driving, menus, sky and effects (`StarterPlayerScripts`) |
| `tools` | Builds the map, cars and textures inside Studio |
| `tests` | Test helpers, never part of the live game |
| `assets/mesh-ids.json` | Uploaded mesh and texture ids |
| `docs` | 2018 audit and design notes |

The scripts are edited in Roblox Studio and exported here. The map itself lives in the Roblox place.

## Not done yet
- Pass, cash pack and badge ids in `src/shared/Config.luau` are 0, so nothing is for sale.
- No phone test, multi-player test or full code review yet.
- Race medal times are guesses.
- `workspace.DisableSaving` is on: Studio tests do not save. It has no effect in the live game.
