---
name: add-skill-node
description: Add or change Gelemon skill tree nodes (SkillNodeDef .tres with SkillEffect entries). Use when a task adds upgrades.
---

# Add a skill node

1. Create `data/skills/<id>.tres`, copying the structure of `data/skills/quick_study.tres`.
2. Fields:
   - `tree_position`: grid coordinates on the tree canvas; check nearby nodes so nothing overlaps (`grep -h tree_position data/skills/*.tres`).
   - `prerequisites`: ids that need rank 1 or more. Every node except roots has at least one.
   - `cost_material`: a material id of the area the node belongs to. `base_cost` small (1 to 20), `cost_growth` 1.1 to 1.2, `max_rank` 1 to 25.
   - `effects`: one or more `SkillEffect` sub-resources. `kind`: 0 STAT_MULT, 1 XP_RATE, 2 MATERIAL_YIELD, 3 RAINBOW_CHANCE, 4 SPAWN_RATE, 5 TEAM_SLOT, 6 AREA_UNLOCK. `scope`: 0 ALL, 1 AREA, 2 CREATURE with `scope_id`. `value_per_rank` small: 0.02 to 0.1 for multipliers. SPAWN_RATE works with scope ALL (global rate) and AREA (only while that area is the current one); the two add up. CREATURE scope does nothing for SPAWN_RATE.
3. Design rule: upgrades are cheap and frequent. Prefer many small nodes with a few ranks over few big ones.
4. Team slots: there are 5 TEAM_SLOT nodes in total (slots 2 to 6), spread across areas.
5. Run tests (`test_content.gd` checks references) and, once P1-5 exists, `balance-check`.
