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
| **Crashes** | Speed and weight decide who gets thrown, for every car in the county, parked ones too. Bodywork folds, bumpers, doors and wheels come off, trees never break, and a car that takes too much burns and blows up |
| **Events** | Every few minutes one starts for the whole server: Checkpoint Rush, Top Speed, Hold the Lot, Show Off, Big Air |
| **Today** | Three goals a day, with a bonus for all three |
| **Cops** | They see what is in front of them, drive in a line behind you, search when they lose you, and stay in their cars. Only police players arrest in person |
| **Story** | Nine missions with three contacts, rival crews, checkpoints and a retry that takes half a second. A stage gets a little easier after the second failure |
| **Stunts** | Twelve stunt jumps with slow motion and a side camera, five time trials, style combos |
| **Garages** | Drive a stolen car into the box, the gate rolls down behind you |
| **Street crew** | Hot List boosts, blueprints, garage rent, ATMs, parcels, guns, a car-door shield |
| **Police** | Runners to chase, spike strips, tasers, shields, rifles from higher levels, backup. Players up to level 5 are protected |
| **Rescue 18** | Fires, patients, lost hikers, air drops called in with flares |
| **County Works** | Broken stoplights, oil pumps, solar farms, and towing with real trailer physics |
| **Phone** | Shows the next step of whatever you are doing, for every team |
| **Radio** | Four stations with 75 songs that everybody hears at the same moment, and chase music that starts where it gets going |
| **Sound** | Real recordings and simulated engines, a different one for every kind of car. A studio band plays when you win and when you lose |
| **Mastery** | Ten levels for every car, with cash, rent, race parts and a gold plate |
| **Shop** | 6 passes, 4 cash packs, a starter bundle, a party for the whole server, 5 badges |

## Folders

| Folder | What it is |
|---|---|
| `src/shared` | Data and rules both sides use (`ReplicatedStorage.Shared`) |
| `src/server` | Everything that decides something (`ServerScriptService`) |
| `src/client` | Driving, menus, phone, sky, sounds and effects (`StarterPlayerScripts`) |
| `tools` | Builds the map, cars and textures inside Studio (`ServerStorage.BuildTools`) |
| `tools/art` | Blender icons and the map picture |
| `tools/engines`, `tools/stings` | How the sounds were made, and where they come from |
| `tools/upload` | How the scripts get from here into Studio |
| `tests` | Playtest helpers. Not in the place, put them in only for a test |
| `assets` | Mesh ids, icons, sounds and map pictures as uploaded |
| `docs` | Audit of the 2018 place, design notes, code review, records of the last sessions |

The scripts are edited in Roblox Studio and exported here. The map itself lives in the Roblox place.

## Where it stands (25 December 2026, place version 49)

`docs/SESSION-2026-12-25.md` says what was done last, what is half done, what comes next, and which questions are open.
`docs/SESSION-2026-12-24.md` is the long record of the day before, with everything that was tested.

Played in Studio by a test driver that uses the real controls: the opening, all nine missions, the five time trials, the
twelve stunt jumps, all garages, the events, the daily goals, crashes from every side, the shop with Roblox's test
purchases, four phones and tablets, and three players at once on one server. Saving, paying and the economy also have 46
tests outside Roblox.

Also tested with a delay of 161 milliseconds, the way players far away from the server have it.

**Only provable in the published game:** real purchases and real saves. Studio tests do not save while
`workspace.DisableSaving` is on. It has no effect in the live game.

**Only the owner can do this:** publish, make the game public with a new description, and switch `TextChatService.ChatVersion`
away from Legacy.
