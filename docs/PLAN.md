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
- **P3-6 and P4-5:** include SPAWN_RATE nodes of both kinds: some speed up spawning in the current area only (AREA scope), others speed up the global rate (ALL scope).

**Milestone: playable slice.** The designer plays area 1 and writes feedback before Phase 4 starts. Playtest 2026-12-20: feedback is in P3-9 to P3-11. The milestone is done when those three are merged.

## Phase 4: Content and balance

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P4-1 | Area 2 (lagoon): 7 creatures, 3 materials | milestone | 9 | done |
| P4-2 | Area 3 (desert): 7 creatures, 3 materials | milestone | 9 | done |
| P4-3 | Area 4 (volcano): 7 creatures, 3 materials | milestone | 9 | done |
| P4-4 | Area 5 (frost): 7 creatures, 3 materials | milestone | 10 | todo |
| P4-5 | About 100 more skill nodes: area unlocks, area boosts, global boosts; every area's materials get a use | P4-1 to P4-4 | 10 | todo |
| P4-6 | Special area 6 (rift): spawns all 35 creatures, endgame boosts, completion bar, ending screen at 100 % | P4-1 to P4-4 | 11 | todo |
| P4-7 | Balance pass with the simulator: early upgrades every 20 to 60 s, rift to 100 % in about 1 to 2 hours | P4-5, P4-6 | 12 | todo |
| P4-8 | Skill tree material display: icons instead of names, a 3 x N grid in the corner with one row per area whose materials were collected | P3-9 | 9 | todo |
| P4-9 | Area looks: new decoration kinds for each area and a background drawn for each area | P4-1 to P4-4 | 11 | todo |


Task notes:

- **Designer decisions (2026-12-20), after the P4-1 and P4-2 reports:**
  - **One BUFF creature per area:** every main area has exactly one BUFF creature (DESIGN.md, Creatures): forest `fernfox`, lagoon `tidesinger`, desert `mirageling`. P4-3 and P4-4 pick one of their own (the `add-area` skill says so), and `tests/test_buff_style.gd::test_each_main_area_has_one_buff_creature` checks it.
  - **Names:** the placeholder area and creature names from P4-1 and P4-2 ("Azure Lagoon", "Sunscar Dunes", ...) are fine for now.
- **P4-5:** owns every skill node that uses the new areas' materials. Create new nodes and edit the existing ones.
  - **Area unlocks:** the node that unlocks an area costs the **previous** area's materials, preferably its rare (tier 2) material, and requires the previous area's unlock node, so areas open in order: forest -> lagoon -> desert -> volcano -> frost -> rift. Set `unlock_skill_id` on every area.
  - **Fix the P4-1 review findings:** the lagoon has no unlock node and no `unlock_skill_id`, so it can never be reached; and no node costs `tide_pearl`, `sea_glass` or `abyss_coral`. Check the same for every area: each of the 15 main materials is the cost of some nodes.
  - **Fix the P4-2 review findings:**
    - `dune_passage` (desert unlock) costs heartwood and requires only `elder_blessing`, so the desert can be opened straight from the forest, skipping the lagoon. Make it cost a lagoon material (preferably `abyss_coral`) and require the lagoon unlock node.
    - No node costs `dune_grit`, `scarab_shell` or `sunstone`, so desert drops have no use. Add desert-cost nodes for each of the three.
  - **Temporary unlocks from P4-3 and P4-4 (designer, 2026-12-20):** both areas were made in parallel, so their unlock nodes are stand-ins that stay until this task:
    - `volcano_passage` costs 20 `sunstone` and requires `dune_passage`. That already follows the rule; retune the cost.
    - `frost_passage` costs 20 `sunstone` and requires `dune_passage`, so the frost can be opened from the desert, skipping the volcano (P4-4 review finding). Make it cost a volcano material (preferably `magma_core`) and require `volcano_passage`.
    - The rift's unlock costs a frost material (preferably `aurora_shard`) and requires `frost_passage`; coordinate with P4-6 if it is running.
  - **Correct the unlock tests:** `tests/test_area_desert.gd`, `tests/test_area_volcano.gd` and `tests/test_area_frost.gd` hardcode each unlock node's cost material and prerequisite (`test_area_frost.gd` checks for `dune_passage`, which is wrong). Replace those checks with one chain test that takes the areas from `Content.areas_in_order()`: for every area after the first, its unlock node has AREA_UNLOCK for that area, requires the unlock node of the area with order - 1 (none for the lagoon, which follows the forest's skill nodes), and costs a material of that area. Keep the per-area tests for everything else.
  - Run `balance-check` and report the numbers.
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

## Phase 5: Polish and release

| ID | Task | Depends on | Wave | Status |
| --- | --- | --- | --- | --- |
| P5-1 | Sound effects and music from approved free sources, each in `credits.json` | P4-7 | 13 | todo |
| P5-2 | Credits screen and `CREDITS.md` generated from `credits.json`, plus Godot's license | P0-5 | 13 | todo |
| P5-3 | First-time hints: move, first unlock, first skill, first team change | P4-7 | 13 | todo |
| P5-4 | Windows and web export presets, itch.io page draft (publishing waits for the designer) | P4-7 | 13 | todo |
| P5-5 | Bug bash: full playthrough of all 6 areas, fix list, regression tests | P5-1, P5-3 | 14 | todo |
