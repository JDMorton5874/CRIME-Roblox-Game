# Crime County: Route 18

An open-county car game for Roblox, rebuilt from a 2018 place called CRIME. Boost hot cars, lose the cops and fill
your garage, or clock in as police, rescue or county works.

## What is in it

| | |
|---|---|
| **County** | 4,600 x 3,040 studs: a city, suburbs, docks, a mountain road, a big desert with a second town, one ring highway |
| **Cars** | 22 cars and trucks from six invented brands, with real lamps, indicators and high beam, five-speed gearboxes and tyre grip |
| **First minute** | A police chase that starts at 80 mph and ends with a slow-motion jump over the highway |
| **Driving** | Arcade, not a simulator: weight you can feel, drifts that need speed and carry momentum, cars that climb kerbs and low rocks, slipstream, a perfect start on GO, flips and barrel rolls in the air |
| **Crashes** | Speed and weight decide who gets thrown. Sparks, glass, spins, dents, and lamps, benches, hydrants and street trees that snap off |
| **Events** | Every few minutes one starts for the whole server: Checkpoint Rush, Top Speed, Hold the Lot, Show Off, Big Air |
| **Today** | Three goals a day, with a bonus for all three |
| **Story** | Nine missions with three contacts, rival crews, checkpoints and a retry that takes half a second. A stage gets a little easier after the second failure |
| **Stunts** | Twelve stunt jumps with slow motion and a side camera, five time trials, style combos |
| **Street crew** | Hot List boosts, blueprints, garage rent, ATMs, parcels, guns, a car-door shield |
| **Police** | Runners to chase, spike strips, tasers, shields, rifles from higher levels, backup. Players up to level 5 are protected |
| **Rescue 18** | Fires, patients, lost hikers, air drops called in with flares |
| **County Works** | Broken stoplights, oil pumps, solar farms, and towing with real trailer physics |
| **Phone** | Shows the next step of whatever you are doing, for every team |
| **Shop** | 3 passes, 3 cash packs, 5 badges |

## Folders

| Folder | What it is |
|---|---|
| `src/shared` | Data and rules both sides use (`ReplicatedStorage.Shared`) |
| `src/server` | Everything that decides something (`ServerScriptService`) |
| `src/client` | Driving, menus, phone, sky, sounds and effects (`StarterPlayerScripts`) |
| `tools` | Builds the map, cars and textures inside Studio (`ServerStorage.BuildTools`) |
| `tools/art` | Blender icons, engine sounds and the map picture |
| `tests` | Playtest helpers. Not in the place, put them in only for a test |
| `assets` | Mesh ids, icons, sounds and map pictures as uploaded |
| `docs` | Audit of the 2018 place, design notes, code review |

The scripts are edited in Roblox Studio and exported here. The map itself lives in the Roblox place.

## Where it stands (23 December 2026, place version 38)

Played in Studio by a test bot that uses the real controls: the opening, the nine missions, the five time trials, the
twelve stunt jumps at two speeds, all five events, the daily goals, crashes from the front, the side and behind, and a
search of the whole map for holes and places to get stuck.

The bot passed eight missions in one go and Rush Hour in an earlier version. In the latest one it does the first two
stages and then keeps parking at a watched paint shop. It was moved to the start of the ramp in missions with a jump and
helped out of the stars, so how hard the escapes are for a person is still a guess.

**Not tested yet**
- Two or more real players at once, and with that Hold the Lot, rankings and crashes between players.
- Phones and tablets: the layout is built for touch but nobody has held it.
- Real purchases, and saving in the live game. Studio tests do not save while `workspace.DisableSaving` is on. It has
  no effect in the live game.
- Dents while playing. They were checked in edit mode only, see below.

**Only the owner can do this**
- Game Settings, Security, "Allow Mesh / Image APIs": without it cars crash the same way but do not get dents.
- `TextChatService.ChatVersion` is still Legacy and can only be switched by hand in Studio.
