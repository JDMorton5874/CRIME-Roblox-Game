# Script audit of the 2018 place

Place 1553594427, checked on 22 December 2026 before the rebuild.

The 2018 map held **1,003 scripts** (378 different ones) in 104 loose models. Every one came in with a free model. None of them were in ServerScriptService, so nothing in the old place was "the game's own code".

## Removed as dangerous

| Found | How many | What it did |
|---|---|---|
| "you got owned" virus | 7 scripts, 144 carrier joints | Copied itself into everything in Workspace every 3 seconds, forever |
| "Talking Guests" script | 2 | Copied itself around the place and showed messages to players |
| Spreading fire | 50 scripts, 50 fires | Any part that touched it caught fire and spread it further, until the server lagged out |
| Outside code loader | 1 | The "Go! player" in a car downloaded and ran a model from another account each time a server started. That owner could have changed it to anything |
| Purchase prompts | 3 | Clothing stand that sold another creator's items for Robux inside this game |
| Group-only seat | 1 | Killed any player who sat down and was not in one specific group |
| Environment tampering | 1 | `getfenv`/`setfenv` in a coffee cup tool |
| Plugin leftovers | 1 | Junk data left in Workspace by an old chat plugin |

A second scan after the removal found 0 left.

## Broken or slow, not dangerous

- 285 copies of the same barbed wire damage script.
- 130 scripts running endless loops, 48 of them every 0.03 seconds or faster (flashing lights, colour changes).
- 128 scripts tied to 2018 sound IDs. Most are copyrighted songs that Roblox has since muted.
- Two different car systems that both predate today's physics and script security rules.
- Real car brands and badges (Chrysler, Ford, Tesla), which a public game can be taken down for.

## Where the old version is

Roblox keeps both in the place's version history:

- **Version 6**: the untouched 2018 place. It still contains the viruses.
- **Version 7**: the 2018 map with the dangerous scripts removed.

Nothing from the free models is used in the rebuild.
