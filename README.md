# Lift Inc.

<p align="center">
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.uk.md">Українська</a>
</p>

<p align="center">
  <img src="preview.png" alt="Lift Inc." width="240">
</p>

<p align="center">
  <a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3865687849"><img src="https://img.shields.io/badge/Steam_Workshop-Subscribe-2a475e?style=for-the-badge" alt="Steam Workshop: Subscribe"></a>
</p>

## Makes the elevators on the map work

A mod for Project Zomboid (Build 42, made with 42.23.0). Stand in front of any elevator door on the map and ride to another floor. It works in single player and multiplayer, and needs no other mod.

## How to use
- Face the elevator doors. **Interact** (E) chooses one floor up, **Shift + Interact** one floor down. Press several times to go further; after the top floor comes the lowest.
- The ride starts one second after the last press. Choose the current floor or walk away to cancel.
- The ground floor is 1 (this is Kentucky, USA) and the basements are B1, B2 and so on. Floors where the elevator does not stop keep their number, so the dial can skip some.
- The elevator needs power from the grid or a generator.

## Sandbox options
| Option | Default |
|---|---|
| Seconds until the Elevator Comes (after the floor is chosen) | 0.5 |
| Seconds per Floor | 0.1 |
| Seconds until You Get Out (after it has arrived) | 0.5 |
| Elevators Need Power | on |

## Good to know
- Everyone rides alone, with what they carry. You can't ride while dragging a corpse.
- The bell rings once on the way up and twice on the way down. Other players nearby hear the elevator, zombies don't.
- You hear the doors, but they stay closed on the map.
- With a controller, the Interact button opens the dial and goes up, the D-pad goes up and down, and B cancels. Split screen works too.
- On some floors a few elevators open on the other side of the shaft, or one square further along the wall. If a floor has doors on both sides, you get out on the side that the other floors use.
- Servers: keep `AntiCheatNoClip` at 4 (disabled, the game's default). If it is on, it refuses rides, and a player who keeps trying can be kicked. The other anti-cheat options can stay on.
- Use only one elevator mod at a time, otherwise two mods react to the same key.

## Development
- `lua tests/run.lua` runs the stand-alone tests.
- `tools/dial.py` makes the pictures of the dial and `tools/icon.py` the icon.
- Nothing in this repository comes from the game's files; the other sounds are played from the game.

## Credits
The bell is ["ding 1.wav"](https://freesound.org/people/organicmanpl/sounds/149270/) by organicmanpl, under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Thank you, organicmanpl, for giving it away freely!

Licence: [MIT](LICENSE), except for the pictures: [LICENSE-ARTWORK.md](LICENSE-ARTWORK.md).

---

- [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3865687849)
- Workshop ID: `3865687849`
- Mod ID: `LiftInc`
