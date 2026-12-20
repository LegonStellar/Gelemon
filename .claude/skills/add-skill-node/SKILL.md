---
name: add-skill-node
description: Add or change Gelemon skill tree nodes (SkillNodeDef .tres with SkillEffect entries). Use when a task adds upgrades.
---

# Add a skill node

1. Create `data/skills/<id>.tres`, copying the structure of `data/skills/quick_study.tres`.
2. Fields:
   - `tree_position`: **hexagonal axial coordinates** `(q, r)` on the skill tree star (P4-10), centre node `first_slot` at `(0, 0)`. `SkillNodeDef.tree_point()` turns them into canvas units (every neighbour is 1 unit away). Check nothing overlaps (`grep -h tree_position data/skills/*.tres`).
   - `prerequisites`: ids that need rank 1 or more. Every node except the centre has at least one, and each prerequisite is a **neighbour** (one hex step away) so the links draw the snowflake.
   - `cost_material`: a material id of the area whose arm the node is in. `base_cost` small (1 to 20), `cost_growth` 1.1 to 1.2, `max_rank` 1 to 25.
   - `effects`: one or more `SkillEffect` sub-resources. `kind`: 0 STAT_MULT, 1 XP_RATE, 2 MATERIAL_YIELD, 3 RAINBOW_CHANCE, 4 SPAWN_RATE, 5 TEAM_SLOT, 6 AREA_UNLOCK. `scope`: 0 ALL, 1 AREA, 2 CREATURE with `scope_id`. `value_per_rank` small: 0.02 to 0.1 for multipliers. SPAWN_RATE works with scope ALL (global rate) and AREA (only while that area is the current one); the two add up. CREATURE scope does nothing for SPAWN_RATE.
3. Design rule: upgrades are cheap and frequent. Prefer many small nodes with a few ranks over few big ones.
4. Team slots: there are 5 TEAM_SLOT nodes in total (slots 2 to 6), one per area arm: slot 2 forest, 3 lagoon, 4 desert, 5 volcano, 6 frost, each costing its arm's material. The centre node `first_slot` is the first slot; it has no effect (a new game already has 1 slot).
5. **The star (DESIGN.md, Skill tree).** Six arms, one per area, 60 degrees apart. Axial step of each arm's spine:

   | Arm (area order) | Direction | Spine step `S` | Branch steps (the two neighbours of `S`) |
   | --- | --- | --- | --- |
   | forest (1) | down | `(0, 1)` | `(1, 0)` and `(-1, 1)` |
   | lagoon (2) | down-right | `(1, 0)` | `(1, -1)` and `(0, 1)` |
   | desert (3) | down-left | `(-1, 1)` | `(0, 1)` and `(-1, 0)` |
   | volcano (4) | up-right | `(1, -1)` | `(0, -1)` and `(1, 0)` |
   | frost (5) | up-left | `(-1, 0)` | `(-1, 1)` and `(0, -1)` |
   | rift (6) | up | `(0, -1)` | `(-1, 0)` and `(1, -1)` |

   - The arm's unlock node (AREA_UNLOCK, requires only `first_slot`, costs the previous area's rare material) is spine node 1, at `S`. Spine node k is at `k * S` and requires spine node k - 1.
   - A side branch leaves spine node k: its j-th node is at `k * S + j * B` (B = one of the branch steps) and requires the (j - 1)-th node (j = 1 requires spine node k). Put a mirrored branch with the same length on the other branch step.
   - Branches leave every second spine node (forest: k = 3, 5, 7, 9, 11) so rows do not touch. Keep a branch from spine node k at most k - 2 long, so it stays inside the arm's 60-degree wedge and away from the next arm; the outer branches get shorter towards the tip. Copy the forest arm's shape (spine of 13, branch lengths 1, 3, 4, 4, 2 per side = 41 nodes): rotate each forest position by the arm's direction (same k and j, the arm's own S and B).
   - **Arm membership:** a node belongs to the arm of the area of its `cost_material` (an unlock node to the area it unlocks; see `Content.arm_of`). All its prerequisites are in the same arm and lead back to the arm's unlock node. `tests/test_skill_star.gd` checks membership, one-step links, overlaps, the wedge and the forest mirror.
   - Node body colour comes from the arm's area `tile_ramp` (`Palette.SKILL_FILL_SHADE`); nothing to set per node.
6. Run tests (`test_content.gd` checks references, `test_skill_star.gd` the star) and `balance-check`.
