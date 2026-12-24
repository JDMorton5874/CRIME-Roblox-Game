# From this repository into Studio

Studio is where the game is saved, this repository is where the scripts are written. They meet like this:

1. `tools/upload/pack.sh` checks that every name is defined, compiles what changed, and writes one model file.
2. Upload that file over the helper model (an ordinary private Roblox model that belongs to the owner).
3. In Studio, Edit mode, no playtest running: `_G.pull(<id of the helper model>, "<some text that is new in this upload>")`.
   `_G.pull` comes from `tests/loader.luau`, which has to be run once after every start of Studio. It never overwrites a
   script that somebody changed in Studio in the meantime.
4. `tools/upload/landed.sh` remembers what Studio holds now.
5. Test. The test tools wait in `ServerStorage._Tests`.
6. `_G.clean()` takes them out again. After that, ServerStorage holds only `BuildTools` and `MeshIds`. Save the place, commit.

After a pause run `tools/upload/fresh.sh` first: it takes the last commit as what Studio holds. The luau programs come from
the releases of github.com/luau-lang/luau and belong into `$WORK/luau`.
