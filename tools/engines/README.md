# Engine sounds

Every engine in the game is made here, from scratch. No recording and no sample library is involved, so the sounds belong
to this game and may be used anywhere: in Roblox, on the web, in videos.

- `gas.c` works out one engine as a gas flow problem: cylinders with pistons, valves and combustion, and every pipe of the
  intake and the exhaust as a one dimensional flow of hot gas in which pressure waves run, bounce and meet. What the mouth
  of the tailpipe does to the air is the sound.
- `garage.py` describes the engines by their real parts (cylinders, firing order, pipes, mufflers), stands a microphone next
  to the car and brings all loops to the same loudness. The balance of the octaves was compared with real recordings.
- `bake.py` renders idle, five loops under power and three rolling without gas for each engine, and packs them into one
  file. `pack/engines.json` says where each loop starts and ends.
- `table.py` turns that into `src/client/Modules/EngineLoops.luau`. The asset ids are in `ids.json`.

    gcc -O3 -march=native -ffast-math -o gas gas.c -lm
    python3 bake.py            # or: python3 bake.py muscle8,twelve
    python3 table.py

A new engine: add it to `ENGINES` in `garage.py`, bake it, upload the .ogg, put its id into `ids.json`, run `table.py`, and
name it in `src/shared/Motors.luau`.
