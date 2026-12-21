# Gelemon task plan

Full plan with reasoning: the "Gelemon execution plan" doc. This file is the working copy agents read.

**How to run tasks:** at most 2 agents at a time, one task each, each on its own branch (`task/<ID>-short-name`) and git worktree. A task can start when everything in "Depends on" is merged. Tasks with the same wave can run together; when more than 2 are ready, take them in ID order. Update the Status column in the same pull request.

Status: `done` (in the starter project), `partial` (started in the starter, finish it), `todo`.

## Phase 0: Foundation

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P0-1 | Repo, Godot 4.8 project, folders, `.gitignore`, `CLAUDE.md` | none | 1 | done |
| P0-2 | GdUnit4 installed and running headless (`tools/run_tests.*`); add Phantom Camera only if P2-1 wants it | P0-1 | 2 | done |
| P0-3 | Resource classes and `Content` loader | P0-1 | 2 | done |
| P0-5 | Art rules: `ART.md`, `palette.gd` | P0-1 | 2 | done |
| P0-4 | Project skills in `.claude/skills/` | P0-3, P0-5 | 3 | done |
| P0-6 | GitHub Actions running tests on each pull request (`.github/workflows/tests.yml`, check it passes on GitHub) | P0-2 | 3 | done |

## Phase 1: Core systems

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P1-1 | `EventBus` and `GameState` with tests | P0-3 | 4 | done |
| P1-4 | `NumberFormat` with tests | P0-1 | 4 | done |
| P1-2 | `StatMath` + `Stats` (level, rainbow, skill modifiers) with tests | P1-1 | 5 | done |
| P1-3 | `SaveManager`: autosave, versioned JSON, migration; add tests that save and load a file | P1-1 | 5 | done |
| P1-5 | Headless economy simulator (`tools/simulate.gd`): plays N minutes with a simple bot, reports time between upgrades and time to 100 % | P1-2 | 6 | done |

## Phase 2: Arena vertical slice (area 1)

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P2-1 | Isometric `TileMapLayer` with code-drawn tiles (build a TileSet texture at runtime from Palette), camera pan and zoom | P0-5 | 4 | done |
| P2-2 | `CreatureView`: polish shapes, rainbow shader, hit flash, defeat pop | P0-3, P0-5 | 4 | done |
| P2-3 | Spawner: tier weights, rainbow roll (`Stats.rainbow_chance`), free-tile placement, spawn cap | P1-1, P2-1 | 5 | done |
| P2-4 | Team units: follow cursor, pick nearest target, auto-fire with SINGLE / SPREAD / PULSE, projectiles | P1-2, P2-1 | 6 | done |
| P2-7 | Area 1 content (7 creatures, 3 materials) | P0-4, P2-2 | 5 | done |
| P2-5 | Defeat flow: call `GameState.on_enemy_defeated`, drop pickup animation, enemy removal | P2-3, P2-4 | 7 | done |
| P2-6 | Arena HUD: material counters, damage numbers, unlock and rainbow toasts | P1-4, P2-5 | 8 | done |
| P2-8 | BUFF attack style: support creatures that multiply the team's stats (see DESIGN.md, Creatures) | P1-2, P2-4 | 7 | done |
| P2-9 | Party HUD: column on the left listing team creatures with portrait, attack style icon, level and XP bar | P2-2, P2-8 | 8 | done |
| P2-10 | Board edge: team creatures stay drawn fully on the tiles | P2-4 | 8 | done |
| P2-11 | Arena decorations and background: random per-area props (trees, bushes, rocks, paths, lava river ...) and a drawn background | P2-1, P2-3, P2-7 | 8 | done |
| P2-12 | Material drops fly to their counter in the material HUD (top right) instead of to the team | P2-6, P2-10 | 9 | done |
| P2-13 | Ground anchoring: enemies spawn with their shadow on the tiles; y-sort by the bottom of the shadow | P2-10, P2-11 | 9 | done |

Task notes:

- **P2-6:** material counters sit at the **top right** of the screen. A counter goes up when the drop reaches the team (`MaterialDrop.collected`, from P2-5), not when `GameState` adds the material, so the number moves at the end of the drop animation. On start, area change and `game_loaded`, set the counters straight from `GameState` so they never drift from the real amounts (for example when a drop is cleared before it lands).
- **P2-9:** a HUD element in the arena, separate from the P2-6 HUD:
  - A column down the **left** side of the screen with one square per filled team slot, in slot order. It updates on team change, level-up, rainbow and `game_loaded`.
  - Inside each square: a small `CreatureView` of the creature (rainbow if it is rainbow).
  - **Top right** of the square: a small code-drawn icon for its attack style, one per style: SINGLE, SPREAD, PULSE and BUFF.
  - **Bottom** of the square: a progress bar showing XP toward the next level (`xp / StatMath.xp_to_next(level)`), with the current level number drawn in the middle of the bar. The bar is green.
  - At `StatMath.MAX_LEVEL` (100) the bar is full and solid yellow, with "100" drawn over it.
  - All colours come from `Palette` (add named entries there if needed), and the drawing follows ART.md. Read level and XP from `GameState`, without doing stat math of its own.
- **P2-10:** found in a playtest. Team creatures never leave the board, but at the bottom edge they can be drawn about half a tile past the tiles, so they look like they float. Cause: `Arena.board_polygon()` is the outer edge of the edge tiles' diamonds, and `TeamSquad.clamp_to_board()` lets a unit's position reach that line while its body is drawn around that position. Keep every unit, formation offsets included, far enough inside that its whole body is drawn over tiles: for example, build the board from the edge cells' centres, or shrink it with `Geometry2D.offset_polygon` by a margin from the creature's drawn size. Check all four edges, and add a test that a goal far outside the board ends with the whole unit over tiles. Look at it in the running game.
- **P2-11:** the arena should not sit on a flat near-black colour, and each area should look like its place.
  - **Background:** replace the plain `default_clear_color` look with a background drawn in code behind the board, for example a soft gradient or a pattern in the area's colours. It stays still or moves gently with the camera. This task may change `default_clear_color` in `project.godot`.
  - **Decorations:** props drawn in code (ART.md, `Palette` ramps), placed at random each time an area loads. Forest: trees, bushes, grass tufts, flowers, dirt paths. Later areas get their own: rocks, cacti, a lava river, ice, etc.
  - **Data, not code:** which decorations an area uses, and how many, is data on `AreaDef` (new exported fields) or in a new resource under `data/`. Write area 1's set in this task, and add a step to the `add-area` skill so P4-1 to P4-4 add each area's set.
  - **Spawning:** tall or solid props (trees, rocks, lava, water) block their tile; the Spawner never places an enemy there. Flat ones (paths, grass, flowers) don't block. Keep enough free tiles for the spawn cap. Team units may walk and fly over everything.
  - **Draw order:** tall props y-sort with enemies and team units, so a creature behind a tree is drawn behind it. Flat props draw on the ground, under everything.
  - Use a seeded random number generator so tests can check placement. A new layout on each area load is fine; it does not need to be saved.

- **P2-12:** found in the P2-10 review. Since P2-10, the squad's cluster `goal` may sit past the board edge (by the largest shadow reach), and drops fly to `team.goal` (`Arena` sets `spawner.pickup_target`), so at the top or bottom edge a drop flies past the creatures and vanishes off the tiles. The designer's choice: drops fly to the material HUD instead.
  - After the hop, settle and linger, each drop flies to **its own material's counter** in the P2-6 HUD at the top right of the screen, and shrinks into it. The target is a screen position, so convert it to world space on every frame of the flight (the camera may pan or zoom mid-flight).
  - The counter still goes up when the drop arrives (`MaterialDrop.collected` / `material_collected`), now at the end of the flight to the HUD. Keep the P2-6 rule that counters are set straight from `GameState` on start, area change and `game_loaded`.
  - Wire it without reaching across nodes: for example `Arena` (which owns both) gives the Spawner a target callable that asks the HUD for a counter's position. If you need a new `EventBus` signal, say so in your report instead of adding it.
  - If a counter is not shown yet (a material not collected before), fly to where it will appear, or to the HUD's corner.
  - Tests: a drop's flight ends at its counter's position, converted to world space; the counter goes up only on arrival. Look at it in the running game, with the camera panned and zoomed.
  - Team formation stays as it is: a lone creature sits on the cursor, 2 or more form a small ring around it.
- **P2-13:** found in a playtest after P2-10 and P2-11. A creature's position is the centre of its body; its shadow is drawn below it (`CreatureView.SHADOW_OFFSET`). Tall props are positioned at their base.
  - **Spawns:** enemies were placed with their body on the tile centre, so on edge tiles (the bottom ones most) the shadow and feet hung off the board. An enemy now stands with its shadow centred on its tile (the body sits up by `SHADOW_OFFSET`), and the Spawner only picks cells where that creature's whole shadow, centred on the tile, lies inside `Arena.board_polygon()` (P2-10's shadow outline, now on `CreatureView`). Enemies are never nudged off their cell, so one enemy per cell, standing on its cell, stays true.
  - **Draw order:** y-sort compared node origins (body centre for creatures, base for props), so a creature in front of a tree could draw behind it, or the other way round. Team units, enemies and tall props now all sort by the bottom of their shadow, the lowest point where they touch the ground. Positions used by gameplay (targeting, shots, pulses, hit flash, damage numbers, drops, the board clamp) keep meaning the body centre.
- **P2-8:** add `BUFF` to `CreatureDef.AttackStyle` and a per-creature list of buffed stats with their multipliers, as data in the `.tres`. The team's buff multiplier lives in `Stats`, combined into the final team stat, and is refreshed when the team changes or a BUFF creature levels up or turns rainbow. The level and rainbow growth of the bonus is a `StatMath` function with `BUFF_LEVEL_STEP` as a new constant; start it at 0.01 (1 % of the base bonus per level), to be tuned in P4-7. BUFF units follow the cursor but never target or fire. Test with a BUFF creature defined in the test suite. At the designer's request, `fernfox` (area 1) was made BUFF (fire rate x1.15, move speed x1.10) and `tools/economy_sim.gd` counts buffs in team DPS and team choice; its values are tuned in P4-7. Which other creatures become BUFF is a later content decision.
- **P2-5:** also fix these issues from the P2-3 + P2-4 integration test:
  - Enemies draw on top of team units and projectiles: the Arena root has no y-sort and `Spawner` is its last child (`scenes/arena/arena.tscn`). Make enemies and team units sort by height together, so whoever is lower on screen draws in front.
  - `scripts/enemy.gd` adds itself to the group with the literal `&"enemies"`; use `Arena.ENEMY_GROUP` (same in `tests/test_spawner.gd`).
  - `scenes/arena/arena.tscn` says `load_steps=4` but has 4 ext_resources plus the scene (should be 5).
  - On `game_loaded` with an unchanged area, `Arena.sync_to_current_area` skips `build()`, so in-flight projectiles and pulse rings are not cleared (the Spawner does clear its enemies). Clear the team effects then too.
  - No test puts a real `Enemy` together with a `TeamUnit`; `test_team_units` only uses `FakeEnemy`. Add one that runs through to defeat.
- **P2-3:** take the spawn timing from `Stats.spawn_interval()` (added in P3-2). Do not add a spawn interval constant of your own. It already applies the SPAWN_RATE skill effects, both global and for the current area, and the minimum interval.

## Phase 3: Meta screens

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P3-1 | Skill tree view: pan and zoom canvas, links, tooltips, buy button, affordable glow | P1-1 | 5 | done |
| P3-2 | Apply remaining `SkillEffect` kinds (SPAWN_RATE in spawner, MATERIAL_YIELD checks) with tests | P1-2 | 6 | done |
| P3-3 | Team screen: collection grid with levels and rainbow badge, slots, drag and drop | P1-1, P2-2 | 5 | done |
| P3-4 | Area select screen with lock state and difficulty | P1-1 | 5 | done |
| P3-5 | Start screen with game menu (New game, Continue/Load from the save) that opens the arena; screen switching (replace `scenes/main`), settings (volume) | P3-1, P3-3, P3-4 | 7 | done |
| P3-6 | About 40 skill nodes for area 1 | P3-1, P3-2 | 7 | done |
| P3-7 | Enemy health bar: shown over an enemy once it is damaged, green / yellow / red by HP left | P2-5 | 8 | done |
| P3-8 | Lower area 1 enemy HP so early fights feel quick; rebalance pacing with the simulator | P1-5, P2-7, P3-6 | 8 | done |
| P3-9 | Skill tree: click a node to buy it, no buy panel; outline colour by state, red blink when unaffordable | P3-1 | 9 | done |
| P3-10 | XP always goes to the creature: no more banked XP for creatures off the team | P1-1, P1-3 | 9 | done |
| P3-11 | Arena framing: tighter team ring, board centred in the space below the area bar | P2-10, P3-5 | 9 | done |

Task notes:

- **P3-5:** the game opens on the start screen, not the arena. Choosing New game or Continue moves to the arena (`scenes/arena/arena.tscn`, from P2-1). Continue loads the save through `SaveManager`. Set `run/main_scene` in `project.godot` to the start screen; this task is allowed to make that change.
- **P3-3 and P3-5, screen flow (designer, 2026-12-19):** the team is managed only from the skill tree: arena -> skill tree -> team screen. The arena has no direct way into the team screen.
  - Closing the skill tree (with or without a visit to the team screen) returns to the arena and **reloads** it, so team changes take effect there. Place the team with `TeamSquad.place_at`, so every unit starts clamped by its own shadow (P2-10) and none appears off the tiles.
  - A creature that turns rainbow in the arena does **not** reload anything: it gains the rainbow look and stats in place, where it stands (as `TeamSquad` already does with `refresh()`).
  - Buttons (designer, 2026-12-19): the arena has a button in the bottom-right corner that opens the skill tree. The skill tree has a button in the same bottom-right position that opens the team screen. The skill tree and the team screen each have an X button in the top-right corner, and Esc (the `ui_cancel` action) does the same: team screen -> skill tree, skill tree -> arena (with the reload above).
  - The team screen (P3-3) emits a local `close_requested` signal for its X button and Esc. P3-5 connects to it to return to the skill tree, and adds the skill tree's button that opens the team screen.
  - P3-5 may update `docs/DESIGN.md` Core loop item 5 ("The skill tree and team screen are open at any time") to describe this flow.
- **P3-5 designer changes (2026-12-19):**
  - Area bar: a row of square buttons at the top middle of the arena, one per area in `Content.areas_in_order()`, styled like the team screen's creature cards. Locked areas show the team screen's "?" face; unlocked areas show one tile of the area with a decoration taken from the area's own decoration data. The current area is highlighted. Clicking another unlocked area travels there with `GameState.travel_to` and reloads the arena.
  - The area bar replaced the P3-4 area select screen. The Areas button in the skill tree was removed, and the P3-4 files (`scenes/area_select/`, `scripts/area_select.gd`, `tests/test_area_select.gd`) were deleted.
  - Settings cog: a square button with a drawn cog in the bottom-right corner, right of Skill tree (arena) and right of Team (skill tree). It opens the shared settings panel over the screen. The panel has "Save and return to main menu": on the start screen it saves the settings and closes; in the game it also saves the game through `SaveManager` and returns to the start screen. Esc closes the panel.
  - Autosave is off on the start screen and before New game or Continue (`SaveManager.session_active`). It turns on when a game starts and off again on returning to the main menu.
  - Start screen redesign: the buttons on the left, a little below the middle, with the title drawn in the creature style above them, a big mossling on the right, and a faint, slowly scrolling grid of creatures behind. The grid picks creatures with equal chance from all unlocked areas of the save (area 1 with no save) and rolls rainbow with `Stats.rainbow_chance`.
  - `docs/DESIGN.md` records the player-facing rules in a new Screens section.
- **P3-7 (designer, 2026-12-19):** found in a playtest. Each enemy in the arena gets a health bar.
  - Hidden at full HP. It appears over the creature (above its body) the first time it takes damage, and stays while it is alive.
  - Colour by HP left: green above 50 %, yellow from 10 % to 50 %, red below 10 %. Add named entries to `Palette`; the thresholds are named constants, not inline numbers.
  - Drawn in code following ART.md, sized to the creature, and kept in step with the hit flash and defeat pop (gone when the enemy is defeated). Rainbow enemies use the same bar.
  - Tests: hidden before damage, shown after, the colour at each threshold, removed on defeat. Look at it in the running game.
- **P3-8 (designer, 2026-12-19):** found in a playtest. Area 1 creatures take too long to defeat. Lower HP at the start of the game feels better; each later area has stronger creatures.
  - Designer decisions (2026-12-19, after review) replace the old "about 1 s / 5 to 8 s" target: base HP by tier is common 3, uncommon 6, rare 12 (one-hit commons would never show the P3-7 health bar). Each new area multiplies the previous area's values by 4: `StatMath.AREA_DIFFICULTY_STEP` is 4.0, one named constant, tuned later in P4-7. The rift is the sixth and last area and follows the same step (4^5 = 1024): `AreaDef.difficulty` 0 means "use `StatMath.default_area_difficulty(order)`", and the rift no longer hardcodes it. The add-creature and add-area skills carry the new base HP and step.
  - Faster kills mean faster drops: run the `balance-check` skill before and after. Keep the early-upgrade target (20 to 60 s between upgrades); if it breaks, adjust skill costs or drop amounts in data, not formulas. Report before and after numbers.
  - This task may update `docs/DESIGN.md` to say that the first area's creatures are deliberately quick to defeat and that each area's creatures are stronger than the last.
- **P3-9 (designer, 2026-12-20):** found in the area 1 playtest. The hover tooltip already says what a node does, so the buy panel at the bottom right is not needed.
  - A left click on a node buys one rank immediately, through the same `GameState` call the buy button used. Remove the buy panel and the selection state that only fed it. Panning and zooming the canvas keep working: a drag that pans is not a click.
  - Node outline colour by state: **grey** when it cannot be afforded, **green** when it can, **golden** when at max rank. Add named entries to `Palette`. This replaces the P3-1 "affordable glow". Outlines update as materials change, without reopening the screen.
  - A click on a maxed node does nothing. A click on an unaffordable node does not buy anything and blinks the node red for a moment (a short tween, length as a named constant).
  - Tests: a click buys one rank and spends the cost; the outline colour in each of the three states; a click on a maxed node changes nothing; a click on an unaffordable node changes nothing and starts the blink. Look at it in the running game.
- **P3-10 (designer, 2026-12-20):** found in the area 1 playtest. The team screen showed creatures off the team at level 1 until they joined, because their XP was banked (DESIGN.md Core loop item 4). The designer's choice: no banking. A defeated enemy's XP goes straight to that creature, on the team or not, and it levels up as normal.
  - `GameState.add_xp` no longer checks `is_on_team`; `set_team_slot` no longer pays banked XP. Remove `banked_xp` from the creature entry.
  - Save migration: bump the save version in `SaveManager`. Loading an older save pays any `banked_xp` into that creature (levelling it up) and drops the field. Add a test that loads an old-version save with banked XP and checks the level and XP after.
  - `creature_leveled` and `xp_changed` now fire for creatures off the team too. Check that their listeners (team screen, party HUD, `TeamSquad`, `Stats` buff refresh) handle a creature that is not on the team, and that the team screen shows the new level without a team change.
  - If `tools/economy_sim.gd` models banking, update it the same way and run the `balance-check` skill; report before and after.
  - This task may update `docs/DESIGN.md` Core loop item 4 to remove the banking rule.
- **P3-11 (designer, 2026-12-20):** found in the area 1 playtest.
  - **Team ring:** `TeamSquad.CLUSTER_RADIUS` goes from 40 to 28. Update the tests that depend on it and check in the running game that the larger area 1 creatures still read as separate units, at all four board edges.
  - **Board placement:** the area bar (P3-5) covers the top of the screen, so the board looks too high. The camera now centres the board in the free part of the screen below the area bar, not in the whole viewport, on area load, reload and travel (`ArenaCamera.reset_view`). The pan limits use the same free area, so the board can still be panned fully into view and never hides under the bar. Get the bar's height from the HUD through `Arena` (it owns both); do not hardcode it. It must still work after a window resize.
  - Tests: after `reset_view`, the board's screen centre is the centre of the free area below the bar; the pan limits keep every board edge reachable. Look at it in the running game, at more than one window size.
- **P3-6 and P4-5:** include SPAWN_RATE nodes of both kinds: some speed up spawning in one named area only (AREA scope with that area's id), others speed up the global rate (ALL scope).

**Milestone: playable slice.** The designer plays area 1 and writes feedback before Phase 4 starts. Playtest 2026-12-20: feedback is in P3-9 to P3-11. The milestone is done when those three are merged.

## Phase 4: Content and balance

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P4-1 | Area 2 (lagoon): 7 creatures, 3 materials | milestone | 9 | done |
| P4-2 | Area 3 (desert): 7 creatures, 3 materials | milestone | 9 | done |
| P4-3 | Area 4 (volcano): 7 creatures, 3 materials | milestone | 9 | done |
| P4-4 | Area 5 (frost): 7 creatures, 3 materials | milestone | 10 | done |
| P4-5 | Fill the star's area arms: about 40 nodes in each of the lagoon, desert, volcano and frost arms (area and global boosts, team slots 3 to 6); every area's materials get a use | P4-10, P4-12 | 10 | done |
| P4-6 | Special area 6 (rift): spawns all 35 creatures, endgame boosts, completion bar, ending screen at 100 % | P4-1 to P4-4 | 11 | done |
| P4-7 | Balance pass with the simulator: tune numbers only to meet the Balance targets in DESIGN.md | P4-14 | 13 | done |
| P4-8 | Skill tree material display: icons instead of names, a 3 x N grid in the corner with one row per area whose materials were collected | P3-9 | 9 | done |
| P4-9 | Area looks: new decoration kinds for each area and a background drawn for each area | P4-1 to P4-4 | 11 | done |
| P4-10 | Skill tree star: centre node and forest unlock owned at the start, 6 area arms, unlock nodes linked to the centre, nodes filled in their area's colour, snowflake layout | P3-9, P4-1 to P4-4 | 10 | done |
| P4-11 | Rift drop and the rift arm: a rare extra drop in the rift that pays for about 40 final upgrades, one or more for every game stat | P4-6, P4-10, P4-12 | 12 | done |
| P4-12 | Skill effects: no single-creature target (tier scope instead), a spawn limit effect, a BUFF power effect; area scope always names an area | P1-2 | 9 | done |
| P4-13 | Creature variety: new body shapes, eye styles, mouths, markings and accessories so every creature has its own silhouette and face | P4-1 to P4-4 | 11 | done |
| P4-14 | Skill tree rework: radially symmetric arms, price order by distance and material, area > rarity > global chains, team slots 2 to 6 in the main arms, global enemy limit to 20 and rainbow to 1 in 100, rarity mix upgrade to 50/30/20, rift drop upgrades, no save versioning | P4-5, P4-11, P4-12 | 12 | done |


Task notes:

- **Designer decisions (2026-12-20), after the P4-1 and P4-2 reports:**
  - **One BUFF creature per area:** every main area has exactly one BUFF creature (DESIGN.md, Creatures): forest `fernfox`, lagoon `tidesinger`, desert `mirageling`. P4-3 and P4-4 pick one of their own (the `add-area` skill says so), and `tests/test_buff_style.gd::test_each_main_area_has_one_buff_creature` checks it.
  - **Names:** the placeholder area and creature names from P4-1 and P4-2 ("Azure Lagoon", "Sunscar Dunes", ...) are fine for now.
- **Skill tree star (designer, 2026-12-20):** the skill tree becomes a six-armed star that looks like a snowflake. P4-10 builds the structure and the unlock nodes, P4-5 fills the four new area arms, P4-11 adds the rift drop and fills the rift arm. DESIGN.md, Skill tree, has the rules. Designer answers:
  - Areas still open in order, but only through their **cost**: each area unlock node costs the previous area's rare material and requires only the centre node. The earlier rule "requires the previous area's unlock node" is dropped, so no link crosses between arms.
  - About **40 nodes in every arm** (about 240 in all). The forest arm keeps its current nodes.
  - Team slots 2 to 6: one per area arm (slot 2 in the forest arm, slot 3 lagoon, slot 4 desert, slot 5 volcano, slot 6 frost), each costing its arm's material.
  - Node body filled in its area's main colour; the P3-9 outline still shows the state (grey, green, gold).
  - The rift drop falls only in the rift, with a chance by tier, and a rainbow enemy always drops one.
- **P4-10 (designer, 2026-12-20):** the skill tree's structure and look.
  - **Centre:** a node for the first team slot, at the centre of the star. A new game owns it from the start (rank 1, nothing to buy).
  - **Forest unlock:** a new AREA_UNLOCK node for the forest, directly below the centre and requiring it. A new game owns it too, so the game starts with exactly these 2 nodes. Set `forest.tres` `unlock_skill_id` to it. The current forest root (`forest_might`) and everything under it now hang below this node. `second_slot` (team slot 2) goes in the forest arm.
  - **Arms**, 60 degrees apart, each starting at its area's unlock node next to the centre: forest **down**, lagoon **down-right**, desert **down-left**, volcano **up-right**, frost **up-left**, rift **up**.
  - **Area unlock nodes:** every one requires only the centre node, and costs the previous area's rare material: lagoon `heartwood`, desert `abyss_coral`, volcano `sunstone`, frost `magma_core`, rift `aurora_shard`. Create the missing lagoon and rift unlock nodes, move `dune_passage`, `volcano_passage` and `frost_passage` to these costs and prerequisites, and set `unlock_skill_id` on every area. This fixes the P4-1, P4-2 and P4-4 review findings about unlocks (the lagoon could never be reached; the desert and frost could skip an area).
  - **Which arm a node belongs to:** a node that costs an area's material belongs to that area's arm, and its chain of prerequisites leads back to that area's unlock node. An unlock node belongs to the arm of the area it unlocks (it sits at the arm's root even though it costs the previous area's material). Add a test for both rules over all of `Content.skills`.
  - **Colours:** each node's body is filled in its arm's area main colour (forest green, lagoon blue, desert sand, volcano red, frost ice, rift prism). Take it from the area's ramp, or add named entries to `Palette`. The centre node gets a neutral colour. The P3-9 outline still shows the state: grey when unaffordable, green when affordable, gold at max rank.
  - **Snowflake layout:** each arm has a spine running straight out from the centre, with side branches that leave the spine at 60 degrees, mirrored on both sides and shorter towards the tip, like a snowflake. The six arms look alike, so the whole tree looks balanced. Lay out the current forest nodes this way. 60-degree directions don't fit whole-number square-grid positions, so you may change `SkillNodeDef.tree_position` (for example to hexagonal axial coordinates converted to screen space, or to floats). If you change it, convert every `.tres` and update the `add-skill-node` skill. The canvas's pan and zoom limits must fit the whole star.
  - **Saves:** bump the save version. Loading an older save grants the 2 start nodes.
  - **Tests:** a new game owns exactly the centre and forest unlock nodes; every area unlock node requires only the centre and costs the rare material of the area with order - 1 (taken from `Content.areas_in_order()`, no literal ids); the arm rules above; an old save gets the start nodes. Replace the hardcoded unlock checks in `tests/test_area_desert.gd`, `tests/test_area_volcano.gd` and `tests/test_area_frost.gd` (which check for `dune_passage`) with these. Look at the tree in the running game.
  - Update the `add-area` and `add-skill-node` skills to these rules.
- **P4-5 (designer, 2026-12-20):** fill the lagoon, desert, volcano and frost arms of the P4-10 star, about 40 nodes each, in the snowflake shape.
  - Each arm has boosts for its own area (AREA scope), global boosts (ALL scope), tier boosts, and its team slot (slot 3 lagoon, slot 4 desert, slot 5 volcano, slot 6 frost). Use every effect kind, including the P4-12 ones: spawn limit (all or this area), BUFF power (all or this area's BUFF creature, small values), and XP rate and rainbow chance by tier. Costs use that area's 3 materials, cheap at the root and dearer towards the tip.
  - Every one of the 15 main materials is the cost of some nodes. This fixes the P4-1 and P4-2 review findings about unused materials (`tide_pearl`, `sea_glass`, `abyss_coral`, `dune_grit`, `scarab_shell`, `sunstone`); the same goes for the volcano and frost materials.
  - Keep the P4-10 rules: every node's chain of prerequisites leads to its arm's unlock node, and the arm tests stay green.
  - Run `balance-check` and report the numbers.
- **P4-11 (designer, 2026-12-20):** the rift drop and the final upgrades.
  - **Rift drop:** a new material (placeholder name, for example "Prism Shard"), drawn with its own icon. It falls **only in the rift**, alongside the normal drop. Chance by the enemy's tier: common 2 %, uncommon 5 %, rare 10 % (named constants, tuned in P4-7). A rainbow enemy always drops one. It flies to its HUD counter like other drops.
  - **Rift arm:** about 40 nodes in the up arm, all costing the rift drop, behind the rift unlock node. These are the final upgrades: big boosts for every game stat, for example team damage, fire rate, range and move speed, spawn rate, spawn limit, rainbow chance, rift drop chance, XP rate, material yield and BUFF power. Add the `SkillEffect` kind for rift drop chance, applied through `Stats`; the other kinds come from P4-12.
  - **Material grid (P4-8):** the rift drop gets its own row with one square, shown once it is collected. Make it the rift area's only `material_ids` entry in `data/areas/rift.tres` (not a separate field), so the grid's per-area rows (`grid_material_ids()` in `scripts/skill_tree.gd`) pick it up with no grid code change. Add a test that the rift row shows exactly one square once the drop is collected.
  - 100 % still means every node at max rank, so the rift arm is part of it. Run `balance-check` and report the numbers.
- **P4-6:** in the rift, an enemy's normal drop is the material of its home area at its tier. The rift drop is P4-11.
  - **Designer, 2026-12-20:** the completion bar shows only in the rift (a last morale boost to finish the game), not in other areas or the skill tree. The ending screen shows once, when 100 % is first reached; loading a completed save does not show it again. AREA scope has two meanings. Effects on enemies, defeats and spawns (XP rate, material yield, rainbow chance, spawn rate, spawn limit) check the area being fought in: in the rift, a forest node does not boost defeats of forest creatures, and a rift node boosts every rift enemy. Effects on the player's team creatures (stat boosts, BUFF power) check the team creature's home area, wherever it fights, so team stats do not change when the player travels.
- **P4-12 (designer, 2026-12-20):** what skill effects can target. Change `SkillEffect`, `Stats` and `StatMath`, and update the `add-skill-node` skill.
  - **No single-creature target:** remove the CREATURE scope from `SkillEffect.Scope` and from `Stats`. Add a TIER scope instead (common, uncommon, rare, matching `CreatureDef.Tier`). Every creature-related kind (stat boost, XP rate, material yield, rainbow chance) can use ALL, AREA or TIER, so levelling and finding rare rainbows gets a little easier for a whole rarity.
  - **Convert the 7 forest `*_bond` nodes** (`mossling_bond`, `sproutkin_bond`, `fernfox_bond`, `barkbeetle_bond`, `glowcap_bond`, `thornback_bond`, `elderwisp_bond`), which boost one creature each today. Give them TIER or AREA scope (for example a stat boost for all common creatures), rename them to fit, and keep their place in the tree and their costs. Renaming changes ids, so a save that owns a renamed node must keep its ranks: map the old id to the new one in the save migration, and bump the save version.
  - Add a test over `Content.skills` that no effect has a creature scope.
  - **Area scope always names an area:** you are only ever in one area, so a boost for "the current area" would be the same as ALL. Every AREA-scoped effect has a non-empty `scope_id` naming one area. Add a test over `Content.skills` for that.
  - **Spawn limit:** a new kind that raises the most enemies on the board at once (the Spawner's spawn cap), ALL scope or AREA scope (only while fighting in that area). Take the cap from `Stats`, not a constant in the Spawner; keep enough free tiles (P2-11).
  - **BUFF power:** a new kind that strengthens BUFF creatures' boosts, ALL scope (every BUFF creature) or AREA scope (that area's BUFF creature). It grows only the bonus part of each multiplier, like levels and rainbow do (DESIGN.md, Creatures), so a boost never drops below x1. BUFF creatures are already strong, so keep values small (for example +2 % of the bonus per rank) and say so in the `add-skill-node` skill. Refresh the team buff when it changes.
  - Count the new kinds in `tools/economy_sim.gd` where it models these stats, and run `balance-check`; report before and after.
  - Tests: TIER scope matches only creatures of that tier; spawn limit raises the cap in its scope only; BUFF power grows the bonus part and leaves x1 boosts at x1; an old save with a `*_bond` node keeps its ranks under the new id; the data tests above.
- **P4-8 (designer, 2026-12-20):** the skill tree screen lists materials as names in text. Show them with icons instead.
  - **Corner grid:** replace the text list in the skill tree's corner with a grid of 3 columns and one row per area, rows in area order and columns by material tier (common, uncommon, rare). Each square shows the material's icon (`MaterialView`, the same drawing as the arena HUD), then ":", then the amount (`NumberFormat.short`), for example `<icon>: 1.2K`.
  - **Rows appear as the player goes:** an area's row is shown once any of its materials has been collected. On area 1 the grid has one row; collecting the first area 2 material adds a second row. Once a row is shown, all 3 squares in it are shown, at 0 for materials not collected yet. A row never disappears: `GameState.materials` keeps a material's key after it is spent down to 0, so "has a key" means "was collected". Rows update as materials change, without reopening the screen.
  - **Tooltips:** where a node's tooltip names its cost material, show the material's icon instead of its name.
  - Colours from `Palette`, drawing per ART.md. Tests: one row with only area 1 materials, a second row after an area 2 material is added, a row stays after its materials are spent to 0, a square shows the right amount. Look at it in the running game.
  - DESIGN.md, Screens, Skill tree, already describes this.
- **P4-9 (designer, 2026-12-20):** every area so far reuses the forest's decoration kinds (rock, grass, bush, path), and the background is the same banded pattern in each area's colours (`ArenaBackground`). Give each area its own look.
  - **Decorations:** add new kinds in `scripts/view/arena_decor.gd` (a `Kind`, a `KIND_NAMES` entry and a `_draw_*` function each), drawn in code with `Palette` ramps per ART.md, and set each area's `decorations` in its `.tres`. Ideas, not a fixed list:
    - Forest: keep what it has; a mushroom or a fallen log is welcome.
    - Lagoon: water pools, reeds, lily pads, shells, coral.
    - Desert: cacti, sandstone rocks, bones, dry shrubs, dune ridges.
    - Volcano: a lava river or lava pools, basalt pillars, ash vents, charred trees, cracked ground.
    - Frost: ice spikes, frozen pines, snow drifts, icy patches.
    - Rift: crystals, floating shards, glowing cracks.
  - Keep the P2-11 and P2-13 rules: tall or solid kinds (water, lava, cacti, pillars, ice, crystals) block their tile and y-sort by the bottom of their shadow; flat kinds (paths, cracks, icy patches, lily pads) draw on the ground and don't block. Props only go where their whole shadow lies on the board, and enough tiles stay free for the spawn cap. A multi-tile kind (a lava river) blocks every tile it covers.
  - **Area bar:** it shows one decoration from each area's own data (P3-5), so every new kind must also read well at that small size.
  - **Background:** each area gets its own drawn background instead of the same banded pattern in different colours, for example sea waves for the lagoon, dunes and heat haze for the desert, smoke and drifting embers for the volcano, snowfall or an aurora for the frost, and a starfield or prism light for the rift. Which background an area uses is data on `AreaDef` (a new exported field), not a match on the area id. It stays still or moves gently with the camera, as now.
  - Update the `add-area` skill so a new area adds its own decoration kinds and background. P4-6 owns the rift's gameplay; this task only changes its decorations and background.
  - Tests: every kind in each area's `decorations` exists in `KIND_NAMES`; blocking kinds block their tiles (a multi-tile kind blocks all of them); each area loads its own background. Look at every area in the running game.
- **P4-13 (designer, 2026-12-20):** in the temporary gallery screen (`scenes/gallery/gallery.tscn`, every creature and material by area) the creatures feel too similar. Today a recipe has only 5 body shapes, 6 small accessories and one eye style, and almost every creature takes its whole colour from its area's ramp, so within an area creatures differ mostly by shape, and across areas several are the same recipe in another colour (`snowmite`, `cindermite` and `dunemite` are all a small 2-eyed BLOB with no accessory; `sandpup`, `icicle` and `ashpup` are all 2-eyed DROPs; `scarabel` and `pyrobeetle` are SPIKY with horns). Give every creature its own look.
  - **New recipe parts** in `CreatureRecipe` and `scripts/view/creature_view.gd`, each reused by several creatures (ART.md: a new look is a new part, not a one-off). Ideas, not a fixed list:
    - Body shapes: for example a serpent or worm, a round bird with a beak, a four-legged body, a flat ray or jelly, a tall cone or tower.
    - Eyes: styles beyond the current round eye, for example sleepy, angry, big single eye, beady, cute sparkle, closed happy arcs.
    - Mouths: none, smile, fangs, beak, open "o", tusks.
    - Markings: spots, stripes, a belly patch, a face mask, in a second shade or a second ramp.
    - Limbs and extras: feet or stubby legs, a tail, ears, fins, antennae, larger and more varied versions of the current accessories.
    - Colour: an optional accent ramp for markings and accessories, so creatures in one area are not all one colour. Colours still come only from `Palette` ramps (ART.md); add ramps there if needed.
  - **Redo every recipe** in `data/creatures/` with the new parts. Keep each creature's name, area, tier, stats and attack style; only the look changes. Rares should look grander than commons in their area (size, more parts), and each BUFF creature should read as a support creature.
  - **ART.md:** its creature line ("1 to 3 eyes, at most 2 accessories") may change with this task, if the new parts need more room. Say what changed and why in the summary.
  - **Fit:** update `CreatureView`'s `EXTENT_*` constants if new parts reach further, and check every place that draws a creature still fits: arena, party HUD, team cards, area bar, start screen wall and the big start screen mossling.
  - **Tests:** every recipe uses only known parts; within each area no two creatures share the same body shape and accessories; no two creatures in the game share the same recipe apart from ramp and size; every new part is used by at least 2 creatures; drawing every creature stays within the `EXTENT_*` box. Look at all 35 in the gallery screen and in the running game, and add before and after gallery screenshots to the pull request.
  - The gallery screen is a temporary tool; this task may keep it or delete it, and should say which.
- **P4-7, spawn limit (designer, 2026-12-20):** found in review after P4-11. `StatMath.MAX_SPAWN_LIMIT` (12) is a temporary clamp; it should be balanced up, not used to hide ranks. Today the rift's SPAWN_LIMIT nodes (`rift_crowd` 3, `rift_horde` 2, `rift_swarm` 3) give +8 over `BASE_SPAWN_LIMIT` (5), so the last rank bought does nothing, and P4-5's global spawn limit nodes add more on top.
  - Raise `MAX_SPAWN_LIMIT` (or remove the clamp) so that every SPAWN_LIMIT rank a player can own at once, in any area (ALL nodes plus that area's AREA nodes), raises the limit. Re-check that enough tiles stay free at the new maximum (`ArenaDecor.max_blocked`, P2-11), and tune the node ranks if the board can't hold it.
  - Add a test over `Content.skills`: for every area, the sum of all SPAWN_LIMIT ranks that apply there stays within `MAX_SPAWN_LIMIT - BASE_SPAWN_LIMIT`.
  - Done in P4-14: the spawn limit is global only, `MAX_SPAWN_LIMIT` is 20 and the tree's SPAWN_LIMIT ranks add up to exactly +15 (`tests/test_skill_arms.gd`). P4-7 keeps these caps.
- **P4-14 (designer, 2026-12-21):** the skill tree's structure, effect types and caps; no pacing. The rules are in DESIGN.md, Skill tree (radial and mirror symmetry, price order, boost chains, spawn limit, rainbow, rarity, rift drop), Team (slot placement), Areas (spawn mix, rift drop base chances), Creatures (rainbow cap), Saving (no versioning) and Balance targets (for P4-7). `tests/test_skill_arms.gd` checks the tree against those rules. Costs and boost values are placeholders that only follow the ordering rules; P4-7 tunes them.

## Phase 5: Polish and release

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P5-1 | Sound effects and music from approved free sources, each in `credits.json` | P4-7 | 13 | done |
| P5-2 | Credits screen and `CREDITS.md` generated from `credits.json`, plus Godot's license | P0-5 | 13 | done |
| P5-3 | First-time hints: move, first unlock, first skill, first team change | P4-7 | 13 | done |
| P5-4 | Windows and web export presets, itch.io page draft (publishing waits for the designer) | P4-7 | 13 | done |
| P5-5 | Bug bash: full playthrough of all 6 areas, fix list, regression tests | P5-1, P5-3 | 14 | done |
| P5-6 | Start screen lag: find what makes the title screen stutter and fix it | P3-5 | 13 | done |
| P5-7 | Credits screen fixes: license text in a RichTextLabel, keyboard focus kept inside the overlay | P5-2 | 13 | done |
| P5-8 | Arena creature drawing: draw creatures once into shared textures (DrawingBake) instead of redrawing every CreatureView each frame | P5-6 | 13 | done |
| P5-9 | Skill tree nav buttons stay above the node tooltip; team screen hover stats pane | P5-5 | 15 | done |

Task notes:

- **P5-6 (designer, 2026-12-20):** found in a playtest. The start (title) screen lags.
  - Measure first, then fix: find the cause with the profiler or frame-time logging before changing code. Likely places to look, not a diagnosis: the scrolling creature grid behind the menu (`scripts/view/creature_wall.gd`: how many `CreatureView`s it keeps, whether it redraws them every frame, rainbow shader instances), the title art (`scripts/view/title_art.gd`) and the big mossling in `scripts/start_screen.gd`.
  - Keep the look described in P3-5 (title in the creature style, big mossling, faint slowly scrolling grid with rainbow rolls). If the fix needs a visible change, say so in the report instead of making it.
  - Report frame times before and after, on the same window size.
  - Tests: a test that guards the cause found (for example, the grid keeps a bounded number of views, or does not redraw unchanged views each frame). Look at the start screen in the running game.
  - **Strong lead from code review (2026-12-20):** since P4-13, `scripts/view/creature_view.gd` rebuilds the whole creature every frame. `_process` calls `queue_redraw()` each frame, and `_paint()` recomputes the body points, lit pieces, up to 6 `Geometry2D.intersect_polygons` calls for markings, spine edge scans and serpent ribbons from the recipe, even though none of it depends on `_time` (wobble goes through `draw_set_transform`). Fix: compute these once when `creature` is set (and again only when the recipe, size or rainbow state changes), and have `_paint()` only draw the cached polygons. This helps every screen with many views (start screen wall, gallery, team screen, arena). The creature drawing must look exactly the same: compare before and after in the gallery screen. Add a test that a view's cached geometry is built once, not on every frame.
- **P5-5 (bug bash, 2026-12-21):** a scripted playthrough of all 6 areas through the real screens (`tests/test_playthrough.gd`: defeat every creature through the arena's defeat flow, buy each arm by clicking its nodes, fill the team on the team screen, travel with the area bar, run the arena live, reach 100 % and the ending, save, return to the menu and load), plus the same run in a real window with screenshots of every screen per area. No script errors in either. Fix list:
  - **Fixed: a save could leave the arena without a board or a team.** `GameState.from_dict` took `current_area` and `unlocked_areas` as they were, so a current area that is not unlocked or not known made `Arena.build` fail ("unknown area", no tiles, nothing spawns). Creature ids the game no longer has stayed in the collection and the team, where `TeamSquad` skipped them, so the team could be empty. Now unknown area and creature ids are dropped, the starter area is always unlocked and so is every area whose unlock node is owned, the current area falls back to the starter area, team slots keep only known, unlocked, non-repeated creatures, `team_slots` and levels are clamped, and an empty team gets the starter back. Tests: `tests/test_bug_bash.gd`.
  - **Fixed: the skill tree's material grid was drawn straight over the nodes** and their names in the top-left corner, so neither could be read once the view moved. The grid now sits on a see-through panel (`Palette.UI_PANEL_ALPHA`), hidden while nothing is collected. Test: `tests/test_bug_bash.gd`.
  - **Checked, not changed:** XP written to the save loses its last digit or so (JSON keeps about 15 significant digits, and Godot's parser does not always read back the 17-digit form exactly). It changes nothing in play; the playthrough compares XP with a tolerance.
  - **Checked, not changed:** travelling with the area bar builds the old arena once more for the new area (it listens to `area_changed`) before Main replaces it. Tile textures are cached, so the cost is small; left as is.
- **P5-9 (designer, 2026-12-21):** two playtest annoyances.
  - **Skill tree:** a node's hover tooltip can land on the Team button (bottom right), and the button is then hard to click. The screen buttons (the nav row with Team and the cog, and the X) must always draw and take clicks above the tooltip, and a node tooltip must not stay shown over them. The tooltip itself keeps working as before (follows the cursor, clamped to the screen).
  - **Team screen:** a pane in the top-right corner shows the stats of the creature under the mouse, collection cards and team slots alike: name, level, rarity and rainbow, and the stats it brings. It stays visible but blank when no creature is hovered, so the layout does not jump. Numbers from `Stats`, colours from `Palette`, numbers formatted with `NumberFormat`.
  - **Done:** `scripts/skill_tree.gd` moves the tooltip before the X button and the nav row in the tree (so they draw above it and win the GUI pick) and sets the tooltip and everything in it to `MOUSE_FILTER_IGNORE` (its VBox used to catch clicks). While the cursor is over a screen button the tooltip hides, and it comes back if the cursor returns to the still-hovered node. `scripts/team_screen.gd` puts the hint, slots and count in a left column and a fixed-size stats pane (`STATS_PANE_SIZE`) on the right, under and right-aligned with the X. Each card's built-in `mouse_entered`/`mouse_exited` fills or clears it (no new signal); it refreshes with the cards (level up, rainbow, team change). An attacker shows its final team stats (`Stats.team_stat`, so the team's BUFF boost is included while it is on the team); a BUFF creature shows its own boost per stat (`Stats.buff_multiplier_of` for it alone); an undiscovered card shows its tooltip ("Not discovered yet"); empty and locked slots leave it blank. Tests: `tests/test_skill_tree_view.gd` (buttons after the tooltip, tooltip ignores the mouse, the control picked at the Team and X button centres with the tooltip over them is the button; `buttons_contain` covers the X and the nav row, not the canvas) and `tests/test_team_screen.gd` (hover fills name and `Stats` values, exit clears, slots and live refresh, BUFF and locked cards, pane under the X). Headless test runs cannot route real mouse events through the viewport, so the click test walks the tree with Godot's picking rules (last drawn first, `MOUSE_FILTER_IGNORE` skipped) instead.
  - **Follow-up (review and designer, 2026-12-21):** the pane is now `STATS_PANE_CARDS` (6) collection cards wide (`TeamCard.SIZE` and `GAP`, `TeamScreen.stats_pane_size()`), still right-aligned under the X, and truly fixed: its contents sit in a plain clipping `Control` (labels `clip_text`) sized for the fullest case, so a rainbow attacker on the team or a BUFF creature never grows it or moves the grid. Its left side holds a big live `CreatureView` of the hovered creature (rainbow included), fitted into the CreatureView extent box by `PartySlot.fit_in` (the general form of `portrait_fit`); it is hidden when nothing is hovered and an undiscovered creature shows a dark "?" face instead. Fire rate and multipliers keep two decimals through the new `NumberFormat.precise` and `NumberFormat.multiplier` (x1.12 and x1.15 used to both read x1.1). Scrolling the collection with the wheel rechecks which card is under the cursor (`recheck_hover`), so the pane no longer shows the card that scrolled away. The skill tree's tooltip near the corner buttons was judged fine (the player can pan the tree). Tests: `tests/test_number_format.gd` (precise, multiplier) and `tests/test_team_screen.gd` (precision, width from card constants, same pane size for blank / attacker / rainbow on-team attacker / BUFF, big view follows hover and hides undiscovered creatures, scroll recheck).
- **P5-7 (code review, 2026-12-20):** two follow-ups to P5-2 on the credits screen.
  - **Hitch on open:** `scripts/credits_screen.gd` puts Godot's license, copyright list and every third-party license text (`Engine.get_copyright_info()`, `get_license_info()`, about 100 KB) into one autowrap `Label`, which shapes all of it at once and again on every resize. Show this text in a `RichTextLabel` (or a read-only `TextEdit`), or build it lazily behind a "Show licenses" toggle. Opening the screen should not freeze.
  - **Focus leaks behind the overlay:** P5-2 grabs focus on the X button, but Tab or the arrow keys still move focus to the start menu buttons behind the dim, and Enter then runs New game, Continue or Quit with the credits still open. While the credits are open, keep focus inside the panel (for example set the menu buttons' `focus_mode` to `FOCUS_NONE` or disable them, and restore them in `close_credits`; or set the X button's focus neighbours and next/previous to itself).
  - Tests: the license text is not in a plain autowrap `Label`; with the credits open, `ui_focus_next`, `ui_down` and Tab never move focus out of the credits screen, and menu buttons cannot be activated; after closing, the menu works and focus is on the Credits button. Look at it in the running game.
