# Worklog — 2026-12-16 — Military tent training

Branch: `feature/core-game-rules`

## Rules added
- Initial training queue capacity: 90 troops.
- Each castle level gained adds 10 queue places.
- Each military-tent level gained adds 5 queue places.
- Per-unit training time:
  - Troop level 1: 5 seconds.
  - Troop level 2: 10 seconds.
  - Troop level 3: 20 seconds.
  - Troop level 4 onward: +10 seconds per level, capped at 150 seconds.
- Every military-tent upgrade subtracts 300 seconds (5 minutes) from the total duration of a training queue. The discount is calculated from the sum of tent levels above level 1.
- The queue capacity is calculated from castle level and all placed military tent levels.

## Prototype implementation
- Military tent selection opens troop-level selection and amount selection.
- Supports queueing 1, 10, or the current maximum capacity.
- The countdown runs in real time, completes the queued troops, refreshes the HUD, and saves local state.
- Training queue state is persisted in the local city save.
- Military tent upgrades now expose the stated +5 capacity and -5 minute queue-duration effects.
- Online training remains disabled until an authoritative server queue API exists; no client-only online troop grants are made.

## Important boundaries
- This is local prototype behavior, not server-authoritative multiplayer training.
- No Godot runtime/editor is available here, so the GDScript has not been executed or Android-tested.
- The generated building art sheet is not yet committed or connected as individual in-game assets. Existing GLB loading remains supported through `Godot/assets/models/<building>.glb`; the generated concept images are not GLB models and must be sliced/optimized and imported as separate sprite textures or replaced by real GLB assets before visual integration.
- No APK was built.
