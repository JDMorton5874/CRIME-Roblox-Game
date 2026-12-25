# The jingles and the menu sounds

Every sound for winning, losing, money and menus was composed for this game and is played by one small funk band:
drums, bass, wah guitar, Rhodes, two trumpets, two tenor saxophones, trombone and tuba. There is no generic Roblox sound
in the game, and nothing uploaded by another player.

`python3 songs.py` plays all of them into `out/`, `python3 make.py` turns them into what the game loads.
`studio.py` is the mixing desk (picking the right recording for a note, amp, wah, rooms, tape, master), `band.py` is who
plays and how, `songs.py` is the score. `ear.py` lets a sound recognition model say what it hears, `chroma.py` checks the
chords and the tuning. `ids.json` has the uploaded files.

## Where the instruments come from

All of them are recordings of real instruments that were given to the public domain (CC0 1.0): free to use in anything
that makes money, on Roblox and everywhere else, with no credit needed. Thank you anyway:

| Instruments | Library |
|---|---|
| Trumpet, trombone, French horn, tuba, upright piano, chains | Versilian Studios Chamber Orchestra 2, Community Edition (github.com/sgossner/VSCO-2-CE) |
| Tenor saxophone, vibraphone, glockenspiel, chimes, marimba, bass drum, timpani, claps, cowbell, tambourine, triangle, anvil, brake drum | Versilian Community Sample Library (github.com/sgossner/VCSL) |
| Drum kit | Virtuosity Drums (github.com/sfzinstruments/virtuosity_drums) |
| Bass and guitar | Karoryfer Black And Blue Basses, Black And Green Guitars (github.com/sfzinstruments) |
| Electric piano | jRhodes3d by Jeff Learman (github.com/sfzinstruments/jlearman.jRhodes3d) |

The cell door, the coins, the cash register, the car keys, the nitrous and the other real things are recordings by Pro
Sound Effects from Roblox's own licensed library. Their ids are in `src/client/Modules/Takes.luau`. They may be used in
games on Roblox, also in ones that earn money, but not outside of Roblox.
