# Persia Strategy — Roadmap (Clash of Empires quality, Persian identity)

Target: mobile strategy city-builder / empire war in the quality band of Clash of Empires, with original Persian architecture (not European castle clones).

## North-star loop
1. Build and upgrade a Persian citadel city (courtyard, walls, production belts).
2. Train troops, gather resources, defend.
3. March on the world map against other castles / PvE camps.
4. Progress building levels 1–18 with visible material eras (wood → brick → cut stone → glazed tile / dome).

## Quality bar
- Readable silhouette from phone camera distance (Clash-like readability).
- Distinct Persian language: turquoise dome, iwan, howz, kashi band, thick curtain wall.
- No copied third-party game meshes or trademarks.
- APK only after explicit user request; never claim untested builds as ready.

## Active track (godot-migration)
| Phase | Status | Notes |
|-------|--------|-------|
| A. Courtyard + wall + citadel procedural | In progress | city_3d.gd step 1 |
| B. GLB set for key buildings | Next | tools/generate_persian_buildings.py |
| C. Economy tick + build/upgrade UX | Partial | exists; polish needed |
| D. World map targets + march | Partial | UI list only |
| E. Battle scene | Partial | basic scene |
| F. Android APK CI | Ready when asked | workflow present |

## Non-goals for now
- Full MMO backend
- Unity re-activation
- Copying Clash of Empires assets
