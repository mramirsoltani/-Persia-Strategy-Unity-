# Worklog — 2026-12-16 — City plots and mining sites

Branch: `feature/core-game-rules`

## Implemented
- Defined 17 empty player construction plots:
  - 5 farm plots.
  - 5 lumberyard plots.
  - 7 military-tent plots.
- Each plot is now restricted to its matching building type in the build menu.
- Defined 15 fixed mining sites:
  - 5 gold mines.
  - 5 silver mines.
  - 5 iron mines.
- Mining sites are arranged in three separate rows/columns beyond the eastern wall approach and are tagged with their mine type and slot number.
- Updated local save/load and online city-layout handling so all three mine types persist.
- Added migration logic that fills missing mining sites when loading older local or server layouts.
- Existing fixed landmark buildings remain fixed; farm/lumber/tent plots remain empty until the player builds on them.

## Not yet completed
- The generated isometric building artwork has not yet been committed as binary image assets or connected to the Godot scene. The available GitHub text-file actions cannot upload PNG/WebP binary bytes directly.
- No Godot editor/runtime is installed in this execution environment, so this change has not been run or visually tested.
- No APK was built.

## Verification
- GitHub file updates succeeded on `feature/core-game-rules`.
- `main` was not changed.
