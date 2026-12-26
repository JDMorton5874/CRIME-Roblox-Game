> Early plan. The game has changed since: see the README and `src/shared/Config.luau` for what is real.

# CRIME: design contract

Working title only. The name lives in one place (`Config.GameName`) so it can change late.

**Pitch:** Boost rare cars off the street, or out of other players' garages, outrun the cops, and build the wildest garage in the county. Or take the badge and bring them back.

## What the research said (22 Dec 2026)

| Finding | What we do with it |
|---|---|
| ER:LC doubled its map this year, runs 60-player servers and just added GPS arrows on the road | Match the GPS arrows. Do not compete on roleplay depth or server size |
| ER:LC's own notes say its dispatch calls were repetitive | Calls are cars that run, so every call is a chase with a different route |
| The original Vehicle Simulator was deleted from Roblox on 3 July 2026. Fans are playing copies of the 2018 version | Bring back its best ideas: pick 1 of 3 starters, parachute crates, class-based pay, quarter-mile drags |
| Vehicle Simulator faded because of thin content and slow updates | Content is data (one table row plus one mesh per car), so updates are cheap |
| Patrol Sim launched in September 2026 and holds 30k+ players with 12-player servers | NPC suspects and NPC cops, so a server with one player is still fun |
| "Steal a ..." games are the biggest loop on Roblox in 2026 | Garages can be robbed, but the getaway is a real drive |
| Driving Empire holds the real car licences | Six original brands. No real names, badges or copied bodies |
| Roblox bans realistic crime instructions. New games open to 16+ first, then all ages after review | Cartoon gadgets, no guns, no blood, no gambling. Aim for the Mild label |

## Pillars

1. The car is the star.
2. It works alone. One player on a server gets cops, runners, garages to rob and races.
3. You never lose a car you own.
4. Every chase is a real drive. No teleport escapes, no dice rolls.

## First five minutes

| Time | Player sees | Player does | Player wins |
|---|---|---|---|
| 0:00 | Three starter cars on turntables | Picks one | A car |
| 0:03 | Already on the coast highway at 80 mph, two police cars behind | Steers, full gas | |
| 0:15 | A ramp on the road | Jumps, slow motion | "Clean getaway", $2,500 |
| 0:25 | Marlow calls, arrows to a glowing hot car in Old Town | Boosts it (3 easy taps) | A faster car |
| 1:00 | Alarm, one star, one cop behind | Runs, breaks line of sight | "Heat lost" |
| 1:50 | The Chop Dock | Delivers | $25,000 and blueprint 1 of 3 |
| 2:20 | Own garage with empty bays | Parks a car on display | Rent starts |
| 3:00 | The Hot List, the dealer, a crate falling | Free roam | |
| 5:00 | Enough cash for car two | Buys it | Second car |

## Core loops

**Driver:** drive for cash, boost Hot List cars, deliver, collect blueprints, build cars, display them, earn rent, buy and upgrade, boost harder cars.

**Police:** clock in, take a call or spot heat on radar, chase, bust, earn rank and faster cruisers.

### Hot List
- 5 wanted cars on the server at all times, tiers 1 to 5. Each has a search circle, a payout, and a timer.
- Boosting is a needle game with a cartoon "Clicker" gadget. Three hits. Harder tiers move faster.
- Boosted cars go to one of three drop-offs, never the nearest one. The drop-off will not open while a cop is within 120 studs.
- Payout is cash and one blueprint. 3 to 5 blueprints build that car for good.
- Some carry a rare finish (Chrome, Gold, Neon, Holo), which raises rent.

### Garage
- 12 garages on Garage Row, one per player. Unclaimed ones are run by NPC owners with random cars, so there is always something to rob.
- 8 bays, 4 open at the start. Cars on display earn rent every minute while their owner is in the game. Offline nobody earns anything, except with the pass Offline Rent: the full rent, up to 8 hours each time.
- **Robbing a garage:** hold to boost a displayed car, 3 stars, drive it to a drop-off.
- **What the owner loses:** nothing permanent. The car comes back after 2 minutes with a small insurance payout. Stopping the thief pays a bonus.
- Lock: 90 seconds shut, 4 minute cooldown. New players (first 30 minutes) and starter cars cannot be robbed.

### Heat (0 to 5 stars)
| Stars | NPC response |
|---|---|
| 1 | 1 cruiser |
| 2 | 2 cruisers |
| 3 | 3 cruisers, one tries to get ahead |
| 4 | 3 cruisers and a helicopter spotlight |
| 5 | 4 heavy units and the helicopter |

Lose it by staying out of sight, or drive into a respray shop (closed while a cop can see you). Busted means: the hot car is gone, a fine capped at 5% of cash, back at the station in 5 seconds.

### Everything else
- **Style combo:** drift, near miss, air, top speed. Banks to cash when it ends cleanly, lost on a crash.
- **Airdrop crates:** parachute, smoke, first one there gets it.
- **Five time trials:** Route 18, Switchback, Quarter Mile, Downtown Dash, Rattlesnake Rally. Bronze, silver, gold.
- **Courier job:** a legal way to earn, five stops against a clock.
- **Daily reward and codes.**

## Cars

Six invented brands. Each takes a broad idea from the car world (heritage muscle, tuner culture, precision, wedge exotics, EV light graphics, work trucks) and has its own light signature, so you can tell the brand at night.

| Brand | Idea | Light signature |
|---|---|---|
| Harlan | American muscle | Full-width segmented bar |
| Hoshi | Japanese tuner | Star-point corner lamps |
| Kessler | German precision | Stacked twin blades |
| Serafino | Italian exotic | Swept arrowheads |
| Ohmic | EV tech | Dot grid |
| Oxley | Trucks and off-road | Tall brackets with amber markers |

Launch list (class): Hoshi Pocket D, Harlan Regent '18 D, Oxley Grit D, Hoshi Kitsune C, Kessler K5 C, Oxley Warden C, Harlan Vandal B, Ohmic Slab B, Hoshi Raiju B, Kessler Spektra A, Ohmic Zero A, Serafino Falce A, Serafino Eclisse S, Harlan Widowmaker S, and the Fort 18 Rhino, which only exists on the Hot List.

The Regent '18 is the nod to the 2018 map. Police versions reuse five bodies with a livery, light bar and push bar.

## Map: the county

About 3,000 x 2,900 studs, one ring highway (Route 18, for 2018).

- **Downtown:** 5 x 4 blocks. Bank, police HQ, hospital, towers, car meet plaza with a DJ stage.
- **Old Town:** the 2018 map's lot, club and coffee shop, rebuilt.
- **Garage Row:** 12 player garages on one street.
- **Palm Strip:** beach road, motels, exotic showroom.
- **Maple Heights:** suburbs, driveways with cars.
- **Rustport:** docks, cranes, containers. Reached by a suspension bridge.
- **Switchback:** mountain road to a lookout tower (the tower is also from 2018).
- **Dustbowl:** desert, airstrip, Fort 18 army base (from 2018).

Day and night cycle, 20 minutes. Nights are the showpiece.

## Look

Road signs and licence plates in the world: green for directions, amber for actions. Red and blue only ever mean police.
Menus are dark glass with neon edges, heavy slanted titles and painted icons (`Ui.luau`, `Art.luau`, made in Blender with
`tools/art`). The phone is where everything starts.

## Technical contract

- Client drives its own car (raycast suspension, one physics assembly). The server checks distance, speed and position before paying anything.
- Remotes carry intent, never amounts. Every remote is type checked and rate limited.
- NPC cars are server-side guided bodies on the road graph. Budget: 14 traffic, 8 police.
- Saves: one key per user ID, `UpdateAsync`, session lock, no save after a failed load. Studio tests run with `DisableSaving`.
- Sold for Robux: only what the owner approved, with the ids in `Config.luau`.
- Budgets: under 18k parts, streaming on, under 200 instances per car.
- 12 players per server.

## Left out on purpose

Jail roleplay, houses, boats, trading, mafia groups. (Guns, fire and medics were on this list and are now in the game.)

## Driving feel (added 23 December 2026)

The owner wants GTA 4 and 5, not a simulator: control at high speed, freedom for stunts, missions that keep moving.

- All numbers are in `Config.Feel`. Grip, engine and brakes are multipliers on top of each car's own values.
- The steering never asks for much more than the tyres can give, so a tap at 180 mph turns the car about 4 degrees.
- A slide holds the angle the player asks for. The handbrake starts it, the gas keeps it, letting go ends it.
- Gravity is 0.42 while flying, because 196 studs per second squared is almost five times too strong for cars of this size.
- Slow motion on stunt jumps scales speed by the pace and gravity by its square, so the flight path stays the same.
- Speed protects from being caught: above 80 mph the bust bar fills at a quarter of the rate.
- Every mission stage is a checkpoint. Stars belong to the checkpoint, so failing does not clear them.
- Drifts start above 42 mph and end below 27. The car keeps sliding the way it was going (momentum) while the nose points
  into the corner, and tyre friction eats speed the whole time. A drift cannot start from standing.
- Weight shows: the body leans in corners, dives under braking and squats under power, the camera lags a little.
- Kerbs, steps up to 2 studs, sand ramps and flat rocks can be driven over. Steps of 3 studs and more stop the car.

## Crashes

- The speed both cars had along the line of impact is shared out by mass, like two billiard balls that lose some energy.
  A hit off the centre turns into spin. A scrape along a wall costs little speed.
- Damage grows with the square of the speed change, the way real energy does. A tree or a pole goes in deep and narrow, a
  wall wide and flat, a car in between.
- Dents bend the body mesh (`Crash.luau`, EditableMesh). They need "Allow Mesh / Image APIs" and are skipped without it.
- Bumpers, doors, hoods, mirrors, lamps and wheels come off (`Wreck.luau`, modeled in Blender), in the color of the car, from
  both cars. Everything that lies around belongs to the collision group "Loose": it touches the ground and nothing else.
- Street furniture gives way (`Smash.luau`), on the player's own device only. **Trees never break and always stop you.**
- Cars smoke, then burn, then blow up, and that takes a lot of abuse.
- Going down: the body is a double with real physics. Out through the windshield only head first above 100 mph. In an
  explosion the driver stays in the seat. No blood, no gore.

## Garages

- A box on the floor with arrows that run where the car has to go, a lit gate, a sign with the distance. Anywhere under the
  roof counts once the car stands still. The gate rolls down behind you, then a short scene shows the workshop.
- Red while cops are close: they would see where the cars go.

## Sound

- Nothing generic, nothing from random uploads, nothing that costs money: Roblox's licensed libraries (Pro Sound Effects,
  APM, Monstercat), recordings in the public domain, or made here.
- Engines come from a simulation of the gas in the pipes, a set for every kind of engine. Shifting is a short cut of the gas
  and a lower note, never a pop.
- Winning and losing is one real band (`tools/stings/README.md`). Good news lands on the hits of the music. Before bad news,
  whatever is on the radio slows down and dies.
- Four radio stations that are on the air all the time, and chase music that starts where the song gets going
  (`Stations.luau`, `Radio.luau`).
- Menus stay quiet: one small click.

## Together, and from far away

- Riding along is a seat worth having: the driver's camera, the driver's radio and chase music, shooting out of the window, and
  the same crashes. Cops chase the car a wanted player sits in, whoever drives it. One button gets you out, also at speed.
- The driver's device works out his own car and the computer cars next to it. The server sees all of that a moment late, so
  every rule that compares places allows for the delay (`Vehicles.behind`, `Late.luau`), and computer drivers plan for where
  things will be when a command arrives.
- When a computer car changes hands it goes on from where it is on the screen. Nothing may jump.
- A place that was given to somebody stays taken until the car is there.

## On foot (added 25 December 2026)

- **Aiming**: in third person the crosshair is the mouse cursor. The character turns to it with both hands on the gun, the legs go
  where he walks (`Stance.luau`), the camera looks over the right shoulder, the right mouse button gets closer. A red cross shows
  when something is in the way. In first person, in a car, on phones and with a controller the crosshair sits in the middle.
  What the crosshair is on is what gets hit (`Guns.aimed`).
- **Officers** (`Officers.luau`): cruisers follow a car and nobody gets out. When the wanted player is on foot they stop close by and
  the officer runs after him. Within 6.5 studs the arrest bar fills in about two and a half seconds. Being watched alone never
  fills it more than half on foot.
  One or two stars: they only want to catch you, and they are a little slower than you. From three stars on they have guns: they
  shout first, shoot in bursts, miss more while you run. The closest one goes for you, the others cover him, unless you shoot.
  A hit makes him let go for half a second. They jump out of the way of cars, most of the time.
  When you drive off they run back to their car and the chase goes on. An officer who is gone leaves an empty car behind.
- **How they look** (`Uniforms.luau`, `tools/CopKit.luau`, `tools/blender/officer.py`, `tools/art/uniforms.py`): a normal Roblox body and
  head, our own uniform pictures, gear from Blender. Shirt and cap, then a vest at three stars, helmet and plates at four.
- **Made for a Teen rating**: no blood, no pain, no bodies. An officer falls over, says OOF and is gone in a cloud with stars, his cap
  stays for a moment (`Puff.luau`). No cash for it, every second one brings another star.
- **Players only play our own songs to others**: the Car Radio pass picks from the 75 songs of the stations. Typing in any audio id
  counts as sharing media and can make a game 16+.

## Coming back

- Events (`Events.luau`): the first after 100 seconds, then every 150 to 230 seconds. Nobody signs up, driving is
  taking part. Medals alone, places on top of that with two or more. Hold the Lot needs two drivers.
- Today (`Goals.luau`, `Dailies.luau`): three goals per day and a bonus.
- Missions: after two failures at the same stage every further try gives 12 percent more time, one star and one rival
  less, and more patience from the bomb, three times at most.
- Mission cars and target cars never share a parking spot: `room()` in `Missions.luau`, `HotList.clear`.

## The coast

- `tools/MapCoast.luau` builds the beach, the pier with its ferris wheel and the line of buoys. The invisible barrier
  is at the buoys, the sea goes on far behind it.
- `tools/MapCheck.luau` looks for floorless spots, places without a way out and anything reachable below the ground.

## Off the road (added 25 December 2026)

Every car climbs hills up to 38 degrees, cars made for dirt up to 46: before the nose reaches a slope the car leans back and turns
around its rear wheels, and keeps the speed it has. Steeper ground is a wall. Dirt, sand and grass hold a street tire at about 60 mph.

**Off-road tires** take both limits away. They cost 10 percent of the car's price (at least $1,500), belong to that one car, and go on and off
for free. No drag on loose ground, 8 percent more grip there than on the road, slopes up to 62 degrees, rocks up to 4.4 studs. They do nothing on
asphalt, good or bad. The rubber is one shape for all cars (`tools/KnobKit.luau`), laid over the wheels by `Cars.knobs`. Somebody who fights
through dirt for five seconds on street tires hears about them once per visit.
