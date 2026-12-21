---
name: add-skill-node
description: Add or change Gelemon skill tree nodes (SkillNodeDef .tres with SkillEffect entries). Use when a task adds upgrades.
---

# Add a skill node

1. Create `data/skills/<id>.tres`, copying the structure of `data/skills/forest_might.tres`. **Since P4-14 every arm has a fixed layout (step 6): you change what a position holds, you do not add positions.** A new node changes all six arms the same way.
2. Fields:
   - `tree_position`: **hexagonal axial coordinates** `(q, r)` on the skill tree star (P4-10), centre node `first_slot` at `(0, 0)`. `SkillNodeDef.tree_point()` turns them into canvas units (every neighbour is 1 unit away). Check nothing overlaps (`grep -h tree_position data/skills/*.tres`).
   - `prerequisites`: ids that need rank 1 or more. Every node except the centre has at least one, and each prerequisite is a **neighbour** (one hex step away) so the links draw the snowflake.
   - `cost_material`: a material id of the area whose arm the node is in (see the price rules in step 6). `cost_growth` about 1.15, `max_rank` 1 for most nodes, a few with 2 or 3. `base_cost` follows the P4-7 balance: look at the same position in a neighbouring arm and keep the price order rules (step 6). Common-material nodes of later arms cost hundreds, rare-material nodes stay cheap (1 to 20) so rare drops do not pile up, and area unlocks cost a lot of the previous area's rare material (lagoon 40, desert 130, volcano 245, frost 470, rift 630). Rerun the balance-check skill after any price change.
   - `effects`: one or more `SkillEffect` sub-resources. `kind`: 0 STAT_MULT, 1 XP_RATE, 2 MATERIAL_YIELD, 3 RAINBOW_CHANCE, 4 SPAWN_RATE, 5 TEAM_SLOT, 6 AREA_UNLOCK, 7 SPAWN_LIMIT, 8 BUFF_POWER, 9 RIFT_DROP_CHANCE, 10 RARITY_SHIFT. `scope`: 0 ALL, 1 AREA with `scope_id` = an area id, 2 TIER with `tier` = 0 common, 1 uncommon, 2 rare (`CreatureDef.Tier`). `value_per_rank` small: 0.02 to 0.1 for multipliers, except damage: boosts add up (1 + sum), so since P4-7 each arm's damage values grow about x5 per area to keep up with the area step (forest about +2 %, lagoon about +30 %, desert about +150 %, volcano several hundred %, frost and rift thousands of %). Copy the value at the same position in the same arm.
   - **What each kind can target (P4-12):**

     | Kind | Scopes | Notes |
     | --- | --- | --- |
     | STAT_MULT, XP_RATE, MATERIAL_YIELD | ALL, AREA, TIER | Stat boosts match the team creature's tier or home area; XP and yield match the defeated enemy's tier, or the area being fought in. |
     | SPAWN_RATE | ALL, AREA | AREA applies only while fighting in that area; ALL and AREA add up. TIER does nothing. |
     | RAINBOW_CHANCE, SPAWN_LIMIT, RARITY_SHIFT | ALL only (P4-14) | Other scopes do nothing. RAINBOW_CHANCE: all nodes add up to exactly x2 (1 in 200 -> the 1 in 100 cap, `StatMath.MAX_RAINBOW_CHANCE`). SPAWN_LIMIT: whole extra enemies (1.0); all ranks add up to exactly `MAX_SPAWN_LIMIT - BASE_SPAWN_LIMIT` (+2 per main arm, +5 rift). RARITY_SHIFT: share of the way from 80/17/3 to 50/30/20; all nodes add up to exactly `StatMath.RARITY_SHIFT_FULL`. Change one value and you must rebalance the others. |
     | BUFF_POWER | ALL, AREA | ALL: every BUFF creature; AREA: that area's BUFF creature (matched by its home area). Grows only the bonus part of each boost (x1.15 with +10 % power is x1.165). **Keep it small: 0.01 to 0.03 per rank** (about +2 % of the bonus), because BUFF creatures are already strong. |
     | RIFT_DROP_CHANCE | ALL, TIER | Multiplies the rift drop chance (P4-11), only in the special area; TIER matches the defeated enemy's tier. A rainbow enemy always drops one anyway. |
     | TEAM_SLOT, AREA_UNLOCK | - | AREA_UNLOCK names the area in `scope_id`. |

   - **No single-creature target.** There is no CREATURE scope: boost everyone, an area or a rarity. An AREA-scoped effect always names a real area in `scope_id` (never empty: you are only ever in one area, so "the current area" would be the same as ALL). `tests/test_content.gd` checks both, and that spawn and BUFF kinds never use TIER.
   - Renaming a node changes its id. There is no save versioning (P4-14): a save that owns the old id just loses it on load.
3. Design rule: upgrades are cheap and frequent. Prefer many small nodes with a few ranks over few big ones.
4. **Rift arm (P4-11):** every node behind `rift_passage` costs the rift drop (`prism_shard`, the rift area's only `material_ids` entry, `Content.rift_drop_id()`). These are the final upgrades, so values are bigger than elsewhere (for example +25 % damage per rank), but BUFF_POWER stays at most 0.04 per rank. It holds the rift drop chance upgrades. `tests/test_rift_drop.gd` checks that the arm costs the rift drop and boosts every game stat.
5. Team slots: there are 5 TEAM_SLOT nodes in total (slots 2 to 6), one per main arm at spine node 7: slot 2 forest, 3 lagoon, 4 desert, 5 volcano, 6 frost, each costing its arm's uncommon material and each pricier than the last. The rift arm has none (a BUFF power node sits there). The centre node `first_slot` is the first slot; it has no effect (a new game already has 1 slot).
6. **The star (DESIGN.md, Skill tree).** Six arms, one per area, 60 degrees apart. Axial step of each arm's spine:

   | Arm (area order) | Direction | Spine step `S` | Branch steps (the two neighbours of `S`) |
   | --- | --- | --- | --- |
   | forest (1) | down | `(0, 1)` | `(1, 0)` and `(-1, 1)` |
   | lagoon (2) | down-right | `(1, 0)` | `(1, -1)` and `(0, 1)` |
   | desert (3) | down-left | `(-1, 1)` | `(0, 1)` and `(-1, 0)` |
   | volcano (4) | up-right | `(1, -1)` | `(0, -1)` and `(1, 0)` |
   | frost (5) | up-left | `(-1, 0)` | `(-1, 1)` and `(0, -1)` |
   | rift (6) | up | `(0, -1)` | `(-1, 0)` and `(1, -1)` |

   - The arm's unlock node (AREA_UNLOCK, requires only `first_slot`, costs the previous area's rare material) is spine node 1, at `S`. Spine node k is at `k * S` and requires spine node k - 1.
   - A side branch leaves spine node k: its j-th node is at `k * S + j * B` (B = one of the branch steps) and requires the (j - 1)-th node (j = 1 requires spine node k). Every node has exactly one prerequisite.
   - **The layout is fixed (P4-14):** a spine of 13, branches from k = 3, 5, 7, 9, 11 of lengths 1, 3, 4, 4, 2 on both sides = 41 nodes, the same in every arm (the forest arm turned by 60 degrees). Each branch has a mirror twin of the same type: same scope, and the same global-only kind or both game-stat boosts (STAT_MULT, XP_RATE, MATERIAL_YIELD, SPAWN_RATE, BUFF_POWER), so twins may boost different stats.
   - **Prices:** along every prerequisite path (after the unlock node), (material tier, first-rank cost) strictly rises. Main arms: common material on spine 2 to 5 and the k = 3 branch, uncommon from spine 6, rare from spine 10 and the outer branch ends. A higher material counts as pricier even with a lower number.
   - **Chains:** a rarity (TIER) boost requires the same boost for the arm's area, and a global (ALL) boost requires the same boost for a rarity (for SPAWN_RATE and BUFF_POWER, for the area). In the rift arm team stats start at rarity and BUFF power is global only.
   - Content by position (main arms): spine 2 to 6 and 8, 9 area stat boosts and area spawn rate, 7 the team slot, 10 an all-stats area boost, 11 and 12 rainbow, 13 spawn limit (2 ranks); branches k = 3 area XP / yield, k = 5 damage / fire rate chains, k = 7 XP / yield chains then rarity, k = 9 range / speed chains then rarity, k = 11 spawn rate / BUFF power chains. The rift arm puts its own content at the same positions.
   - **Arm membership:** a node belongs to the arm of the area of its `cost_material` (an unlock node to the area it unlocks; see `Content.arm_of`). All its prerequisites are in the same arm and lead back to the arm's unlock node. `tests/test_skill_star.gd` checks membership, one-step links, overlaps and the wedge; `tests/test_skill_arms.gd` checks symmetry, prices, chains, team slots and the caps (P4-14).
   - Node body colour comes from the arm's area `tile_ramp` (`Palette.SKILL_FILL_SHADE`); nothing to set per node.
7. Run tests (`test_content.gd` checks references, `test_skill_star.gd` the star) and `balance-check`.
