---
name: add-area
description: Add a Gelemon area with its 7 creatures and 3 materials as data. Use for tasks P4-1 to P4-4 or any new area.
---

# Add an area

1. Check `docs/DESIGN.md` for the area's id, order and ramp. If the area has no name yet, propose one in your summary and use a placeholder.
2. Create 3 materials in `data/materials/<id>.tres` (copy `leaf_fiber.tres`): `area_id`, `tier` 0/1/2, an `icon_shape`, a `ramp`.
3. Create 7 creatures with the `add-creature` skill: 4 common, 2 uncommon, 1 rare, themed on the area. Any fantasy creature fits.
   - Exactly one of the 7 is a BUFF creature (DESIGN.md, Creatures), with its `buffs` as data like `fernfox.tres`. The other 6 attack. `tests/test_buff_style.gd::test_each_main_area_has_one_buff_creature` checks this.
4. Create `data/areas/<id>.tres` (copy `forest.tres`):
   - `order` 1 to 5, leave `difficulty` unset (0): `AreaDef.enemy_difficulty()` then uses `StatMath.default_area_difficulty(order)` = STEP^(order-1) (STEP is 5.0 since P4-7: 1, 5, 25, 125, 625, and 3125 for the rift)
   - `creature_ids` (7), `material_ids` (3, index = tier), `tile_ramp`
     (the special area lists no creatures and one material: its rift drop, P4-11)
   - leave `xp_boost`, `rainbow_boost` and `yield_boost` at 1: only the special area (rift) has endgame boosts (P4-6, `tests/test_rift.gd` checks it)
   - `grid_size`: arena size in isometric tiles (columns, rows). Default `Vector2i(16, 16)`, which fits a 1280x720 screen at zoom 1. Leave it at the default unless the design asks for a bigger or smaller arena (for example the special area); a bigger grid spreads enemies out, so check spawn pacing with `balance-check` after changing it.
   - `unlock_skill_id`: the skill node that unlocks it (create it with `add-skill-node`, effect kind AREA_UNLOCK, `scope_id` = this area). It costs the **previous** area's rare (tier 2) material (the area with order - 1) and requires only the skill tree's centre node `first_slot` (`GameState.CENTRE_SKILL`), never another area's unlock node. It sits at the root of this area's arm of the star, one hex step from the centre in the arm's direction (see the table in `add-skill-node`), and belongs to this area's arm. Every area sets `unlock_skill_id`, the first area too: its node (`forest_passage`) is owned from the start. `tests/test_skill_star.gd` checks all of this.
5. Set the area's `decorations` dictionary (kind name -> count, see `ArenaDecor.KIND_NAMES` and `forest.tres`) so the arena looks like its place. Reuse kinds where they fit (rock, grass, bush); a new kind (cactus, lava river, ice ...) is a new `Kind` plus a `_draw_*` function in `scripts/view/arena_decor.gd`, drawn with `Palette` ramps only. Keep it sparse: area 1 uses about 6 trees, 4 bushes, 3 rocks, 10 grass, 8 flowers and 1 path on a 16x16 grid, so the field stays open (tall kinds block tiles). Props are only placed where their whole shadow lies on the board. Give the area its own look (P4-9): at least 3 decoration kinds no other area uses (new `Kind`s with `KIND_NAMES`, `SHADOW_RADII`, `SOLID_BOUNDS` and `TALL_MIN_SCALE` entries for solid ones, plus a `_draw_*` function), and set `background` on the `AreaDef` to its own style: add a `_draw_<style>` function and a `STYLES` entry in `scripts/view/arena_background.gd`. Add the area's signature kind to `AreaButton.DECOR_PREFERENCE`. `tests/test_area_looks.gd` checks these.
6. If the area needs a new ramp, add it to `Palette.RAMPS` (4 shades, dark to light) and mention it in your summary.
7. Run the tests and look at the creatures in the game.
