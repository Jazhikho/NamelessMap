# Expedition HQ — GDD (working)

## Locked decisions (Day 0)
- Content lives in GDScript `const` tables (`Scripts/Content/GameContent.gd`).
- No JSON/.tres pipeline; no Python build tooling.
- No new Systems created; build on existing stable systems.

## Pass 5 final — Option B (micro + polish + balance)
- **Micro terrain**: 8×8 WFC sub-tiles per macro cell, lazy-generated on draw, cached per session.
  Seed per cell: `(world_seed * 31337 + macro_index * 7919)` — identical on load from save v2 (macro reveal only).
- **Map UX**: Grid lines, map border, per-tile color noise, dashed hover path preview (idle selected team → frontier), white reveal flash on End Day (End Day never locked).
- **Audio**: None this pass.
- **Economy** (tuning target ~30–50 days to chart 16×8): supplies cap 120; start 120/100/120; stipend 18; hire 60; buy +20/−25; drain 3+2.5/team; morale drain 3+2/idle; arrival +3; completion +20.
- **Log**: Non-blocking `LogPanel`; day headers; separators on restart and new world after full chart.
- **HQ**: Green End Day label; budget bar display max 300.

## Pass 3+4 — Frontier exploration + mobile teams
- HQ tile auto-charted at world gen (cheapest terrain nearest center).
- Only **FRONTIER** cells (uncharted, adjacent to charted) are explorable.
- Teams start at HQ; budget hires more (max 6). Dijkstra through charted land + final frontier step.
- Travel speed 1 day/tile-cost; partial progress carries between days.
- 16 reveal events, biome-flavored.
- Save v2: world_seed, macro reveals, HQ, team paths — micro regenerated from seed.

## Stats
- supplies, morale, budget. Collapse when supplies≤0 OR morale≤0. Budget never causes collapse.

## Biomes (6)
plains, forest, mountain, water, desert, swamp — adjacency + move costs in `GameContent`.
