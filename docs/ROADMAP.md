# Persia Strategy — Roadmap (Clash of Empires quality, Persian identity)

Target: mobile strategy city-builder / empire war in the quality band of Clash of Empires, with original Persian architecture (not European castle clones).

## North-star loop
1. Build and upgrade a Persian citadel city (courtyard, walls, production belts).
2. Train troops, gather resources, defend.
3. Explore a persistent Earth-scale world map organized by country and city; each city is a player shard with a target capacity of about 2,000 players. March on castles / PvE camps within and between unlocked regions.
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
| D. Earth world map + city shards | Planned redesign | Real-world globe, country → city drill-down, ~2,000 player slots per city shard, auto-open next city at capacity; current parchment map is temporary and will be replaced |
| E. Battle scene | Partial | basic scene |
| F. Android APK CI | Ready when asked | workflow present |

## World map / player population architecture
- The world map is the real Earth, not a fictional parchment continent. First view: rotating/zoomable globe; next level: selectable countries; next level: cities/regions within each country.
- Country and city names are real geographic labels. Player castles are game locations placed inside a city's game region; do not imply that real-world streets or property locations are used.
- Each city is a separate logical shard/realm with a target capacity of approximately 2,000 registered active player accounts. This is a capacity target, not a promise of 2,000 concurrent connections.
- When a city shard reaches its configured capacity, the server provisions/opens the next numbered city instance for new accounts. Existing players remain assigned to their original city unless a controlled transfer feature is later designed.
- City IDs must be stable and globally unique (country_id + city_id / shard_id); player assignment and city capacity must be enforced server-side with atomic allocation to prevent overfilling during simultaneous signups.
- The globe/country/city UI is a hierarchy: Earth → country → city shard → local strategic map → player castle. Zoom level changes representation (globe, country labels, city markers, then local map), not the underlying player identity.
- City names shown in the UI must be backed by a curated geographic dataset; shard suffixes (e.g. City 1, City 2) distinguish game instances when the same real city needs multiple shards.
- The current `world_map_overlay.gd` is only a temporary mock map and is not the intended world-map architecture. Replace it rather than extending the fictional terrain/settlement layout.

## Non-goals for now
- Full MMO backend implementation before the globe/country/city data model and prototype are agreed
- Unity re-activation
- Copying Clash of Empires assets
