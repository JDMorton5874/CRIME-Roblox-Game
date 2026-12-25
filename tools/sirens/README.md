# Sirens

Roblox's licensed library has no American police siren that can be heard, so these are made here, the way a real siren
amplifier does it: a circuit sweeps a square wave between two pitches, an amplifier drives it hard, and a horn speaker on the
roof lets through what a horn speaker can. A few echoes from the house fronts, and every loop goes round without a seam.

| | Slow, from far away | Fast, right behind you |
|---|---|---|
| Police | 680 to 1560 Hz in 4.6 s | 3 times a second |
| Big cars | 560 to 1340 Hz in 5.4 s | 3 times a second |
| Rescue 18 | 400 to 1050 Hz in 6.6 s | 2.4 times a second |

`python3 sirens.py` writes `out/sirens.ogg` (one file, asset 103174081357690) and the places of the loops in it. A sound
recognition model calls the first one "police car (siren)" with 89 percent.
