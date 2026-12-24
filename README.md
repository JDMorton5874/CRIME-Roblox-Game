# Crime County: Route 18

An open-county car game for Roblox, rebuilt from a 2018 place called CRIME. Boost hot cars, lose the cops and fill
your garage, or clock in as police, rescue or county works.

## What is in it

| | |
|---|---|
| **County** | 4,600 x 3,040 studs: a city, suburbs, docks, a mountain road, a big desert with a second town, one ring highway |
| **Cars** | 22 cars and trucks from six invented brands, with real lamps, indicators and high beam, five-speed gearboxes and tyre grip |
| **Driving** | Arcade, not a simulator: cars bite and stop hard, the handbrake throws the tail out and the gas holds the slide, slipstream behind other cars, a perfect start on GO, flips and barrel rolls in the air |
| **Story** | Eight missions with three contacts, stages that escalate, checkpoints and a retry that takes half a second |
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

## Where it stands (23 December 2026, place version 28)

Played through from start to finish in Studio, by a test bot driving with the real controls: the first mission with a
knock-out in the middle, deliveries, a police chase with spikes and a bust, a car fire, a patient to the clinic, a tow
job, stoplight and oil pump repairs, an ATM, an air drop and all five time trials.

**Not tested yet**
- Two or more real players at once. The review found and fixed several problems that only show then.
- Phones and tablets: the layout is built for touch but nobody has held it.
- Real purchases, and saving in the live game. Studio tests do not save while `workspace.DisableSaving` is on. It has
  no effect in the live game.

**Open**
- `TextChatService.ChatVersion` is still Legacy and can only be switched by hand in Studio.
- Uploaded sounds were still in Roblox's review at the time of writing.
