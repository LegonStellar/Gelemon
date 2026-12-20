---
name: add-creature
description: Add a new Gelemon creature as data (CreatureDef .tres with a code-drawn recipe). Use when a task adds or changes creatures.
---

# Add a creature

1. Pick an id: lowercase, one word or snake_case, unique (`grep -r 'id = &"<id>"' data/creatures`).
2. Create `data/creatures/<id>.tres`. Copy the structure of `data/creatures/mossling.tres` exactly (an `ext_resource` for each script, one `sub_resource` for the `CreatureRecipe`, then `[resource]`). Change the `ext_resource` ids if you like but keep them consistent inside the file.
3. Fill the fields:
   - `area_id`: the area's id. `tier`: 0 common, 1 uncommon, 2 rare. `attack_style`: 0 SINGLE, 1 SPREAD, 2 PULSE, 3 BUFF. A BUFF creature also sets `buffs` (stat -> base multiplier, e.g. `buffs = Dictionary[StringName, float]({&"damage": 1.2})`; stats from `Stats.TEAM_STATS`).
   - Base stats, scaled from the area-1 numbers (base hp by tier: common 3, uncommon 6, rare 12, the same in every area; damage 0.7 to 2.0; fire_rate 0.7 to 1.5; attack_range 120 to 190; move_speed 95 to 150). Do not multiply by area difficulty; `AreaDef.enemy_difficulty()` does that (STEP per area), so new creatures in every area keep the base HP above.
   - Recipe: `body_shape` (0 BLOB, 1 DROP, 2 ORB, 3 SPIKY, 4 LONG), `size` 0.8 to 1.3 (rares bigger), `ramp` from `Palette.RAMPS` (usually the area ramp), `eye_count` 1 to 3, at most 2 `accessories` that `creature_view.gd` knows (leaf, horns, flame, crystal, mushroom_cap, wings).
   - Make it look different from every creature in the same area: vary shape, size, eyes or accessories.
4. Add the id to the area's `creature_ids` in `data/areas/<area>.tres`. An area holds exactly 4 common, 2 uncommon, 1 rare.
5. A new accessory or body shape means changing `scripts/view/creature_view.gd` and `CreatureRecipe`: keep the ART.md rules (outline, light from top left, Palette colours only).
6. Run the tests: `tests/test_content.gd` checks tiers, references, ramps and file names. Run the game and look at the creature.
