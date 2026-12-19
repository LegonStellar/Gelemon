# Gelemon design spec

Confirmed with the designer on 2026-12-19. Agents follow this; change it only when the designer decides.

## Core loop

1. The player picks an unlocked area. The area decides which creatures spawn on its isometric grid.
2. The player's team (1 to 6 slots) follows the mouse cursor in a loose cluster and fires automatically at the nearest enemy in range.
3. Enemies stand still on grid tiles and never attack. The team cannot be hurt.
4. A defeated enemy:
   - unlocks that creature the first time,
   - gives XP to the same creature (if it is not on the team, the XP is banked and paid when it joins),
   - turns your copy rainbow if the enemy was rainbow,
   - drops the area material of its tier (common -> material 1, uncommon -> 2, rare -> 3).
5. The skill tree is open at any time from the arena (button in the bottom-right corner); the team screen opens from the skill tree (button in the same corner). The X button in the top-right corner, or Esc, goes back one step: team screen -> skill tree -> arena. Leaving the skill tree reloads the arena so team changes take effect. The arena is endless; there are no runs.
6. Gelemon is an **active** incremental: there is **no offline progress**.

## Creatures

- Any fantasy creature, flat vector style, drawn in code (see ART.md).
- 5 main areas x 7 creatures = 35 creatures. Per area: 4 common, 2 uncommon, 1 rare.
- Starter: one common creature of area 1 (`mossling`).
- Level 1 to 100. Each level adds 4 % of base damage, fire rate, range and speed (`StatMath.LEVEL_STEP`).
- 4 attack styles: SINGLE (one shot), SPREAD (fan of shots), PULSE (area burst), BUFF (support). No type chart in v1.
- BUFF creatures (added 2026-12-19):
  - They never attack and deal no damage. While on the team, they constantly boost every attacking creature on the team (every team creature whose style is not BUFF).
  - Each BUFF creature has its own list of stats it boosts, some or all of damage, fire rate, range and speed, with a multiplier for each (for example damage x1.2, range x1.1). The list and values are data in its `CreatureDef`.
  - Several BUFF creatures on the team stack: their multipliers for the same stat multiply together.
  - The boost multiplies the creature's final stat, after level, rainbow and skill boosts.
  - Levels and rainbow make the boost slowly stronger, so upgrading a BUFF creature pays off. They grow only the bonus part of each multiplier (the part above x1), so a boost never drops below x1:
    - Each level adds a small share of the base bonus (`StatMath.BUFF_LEVEL_STEP`, smaller than `LEVEL_STEP`).
    - Rainbow multiplies the bonus by the rainbow factor (1.5x).
    - Example: a base damage x1.20 has a bonus of 0.20. With a 1 % step at level 50 that is 0.20 x 1.49 = 0.298, so x1.298; rainbow makes it x1.447.
  - A BUFF creature takes a team slot and follows the cursor with the team.
- Rainbow: base chance 1 in 200 per spawn. Rainbow enemies have 3x HP. A rainbow team creature has 1.5x stats and keeps its level.

## Areas

| Order | Id | Name (placeholder) | Theme ramp |
| --- | --- | --- | --- |
| 1 | forest | Whisperwood | forest |
| 2 | lagoon | to be named | lagoon |
| 3 | desert | to be named | desert |
| 4 | volcano | to be named | volcano |
| 5 | frost | to be named | frost |
| 6 | rift | The Prism Rift (special) | rift |

- Main areas have 3 materials each (15 total). Enemy HP rises about 2.2x per area (`StatMath.AREA_DIFFICULTY_STEP`).
- Area 6 is special: any of the 35 creatures can spawn there. It is the endgame.
- Areas 2 to 6 are unlocked by skill nodes.

## Team

- 1 slot at the start, up to 6, extra slots bought in the skill tree. No duplicates.

## Skill tree

- Many small, cheap nodes. Early upgrades should arrive every 20 to 60 seconds of play.
- Effect kinds: stat boost (all, one area, one creature), XP rate, material yield, rainbow chance, spawn rate, team slot, area unlock.
- Cost of rank r: `base_cost x cost_growth^r` with cost_growth about 1.15.

## Ending and 100 %

- 100 % = every creature unlocked, every creature rainbow, every skill node at max rank. Creature level is not part of it.
- Once the player reaches the special area, 100 % should take about 1 to 2 hours: the area has boosted XP, rainbow chance and material yield.
- Reaching 100 % shows an ending screen; the player can keep playing.

## Platform and business

- Windows and web exports. Mouse and keyboard.
- No monetization.
- Numbers stay readable (1.2K, 3.4M) via `NumberFormat`; no big-number library.
