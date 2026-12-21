# Gelemon design spec

Confirmed with the designer on 2026-12-19. Agents follow this; change it only when the designer decides.

## Core loop

1. The player picks an unlocked area from the area bar at the top of the arena. The area decides which creatures spawn on its isometric grid.
2. The player's team (1 to 6 slots) follows the mouse cursor in a loose cluster and fires automatically at the nearest enemy in range.
3. Enemies stand still on grid tiles and never attack. The team cannot be hurt.
4. A defeated enemy:
   - unlocks that creature the first time,
   - gives XP to the same creature, on the team or not, and it levels up as normal,
   - turns your copy rainbow if the enemy was rainbow,
   - drops the area material of its tier (common -> material 1, uncommon -> 2, rare -> 3).
5. The skill tree is open at any time from the arena, and the team screen opens from the skill tree (see Screens). The arena is endless; there are no runs.
6. Gelemon is an **active** incremental: there is **no offline progress**.

## Creatures

- Any fantasy creature, flat vector style, drawn in code (see ART.md).
- 5 main areas x 7 creatures = 35 creatures. Per area: 4 common, 2 uncommon, 1 rare.
- Each main area has exactly one BUFF creature, each with its own pair of boosted stats: forest `fernfox` (fire rate, move speed), lagoon `tidesinger` (damage, range), desert `mirageling` (range, fire rate), volcano `ignisprite` (damage, fire rate), frost `snowsprite` (damage, move speed). Its other creatures attack.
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
- Rainbow: base chance 1 in 200 per spawn, capped at 1 in 100 (every rainbow upgrade owned; the cap holds everywhere, the special area's rainbow boost included). The special area starts at about 1 in 180 (rainbow boost x1.11): its boost sets the starting chance, and the rainbow upgrades move every area's chance linearly to the cap, so every rainbow upgrade counts everywhere, the special area included, until all are owned. Rainbow enemies have 3x HP. A rainbow team creature has 1.5x stats and keeps its level.

## Areas

| Order | Id | Name (placeholder) | Theme ramp |
| --- | --- | --- | --- |
| 1 | forest | Whisperwood | forest |
| 2 | lagoon | to be named | lagoon |
| 3 | desert | to be named | desert |
| 4 | volcano | to be named | volcano |
| 5 | frost | to be named | frost |
| 6 | rift | The Prism Rift (special) | rift |

- Main areas have 3 materials each (15 total). Enemy HP rises 5x per area (`StatMath.AREA_DIFFICULTY_STEP`, tuned in P4-7, see Balance targets): each new area multiplies all of the previous area's values by 5.
- Base HP by tier, the same for creatures of every area: common 3, uncommon 6, rare 12. The area's difficulty (5^(order-1)) makes them tougher, so area 1 is deliberately quick to defeat (the starting team does about 1 damage per hit) and each area's creatures are stronger than the last.
- The rift is the sixth and, for now, last area. It follows the same step: its difficulty is 5^5 = 3125, taken from the constant (not stored in its data), so retuning the step moves it too.
- Area 6 is special: any of the 35 creatures can spawn there. It is the endgame.
- Each area looks like its place: its own decorations on the board (trees in the forest, cacti in the desert, lava in the volcano, ice in the frost ...) and its own drawn background behind it.
- Areas 2 to 6 are unlocked by skill nodes, in order. The node that unlocks an area costs the rare material of the area before it, so it can only be bought after playing that area. Every area unlock node hangs straight off the centre of the skill tree (see Skill tree).
- The rift drop: in the rift only, each defeated enemy may also drop a rift drop, alongside its normal material. The base chances (2 % common, 5 % uncommon, 10 % rare, placeholders) are raised by rift drop upgrades in the rift arm. A rainbow enemy always drops one. It pays for the rift arm's final upgrades.
- Spawn mix: an area spawns its commons, uncommons and rare at weights 80/17/3 at the start. Rarity upgrades in the skill tree move this towards 50/30/20, reached with every rarity upgrade owned.
- The player travels between unlocked areas with the arena's area bar (see Screens). Travelling reloads the arena in the new area.

## Team

- 1 slot at the start, up to 6, extra slots bought in the skill tree. No duplicates.
- The first slot is the centre node of the skill tree. Slots 2 to 6 are one node each in the forest, lagoon, desert, volcano and frost arms, about mid-arm on the arm's spine, costing that area's uncommon material, each pricier than the last (forest slot 2 < lagoon slot 3 < ... < frost slot 6). The rift arm has no team slot.

## Skill tree

- Upgrades are cheap and frequent. Early upgrades should arrive every 20 to 60 seconds of play (see Balance targets).
- Effect kinds and what they can target:
  - Stat boost (damage, fire rate, range, speed), XP rate and material yield: all creatures, one area's creatures, or one rarity (common, uncommon, rare).
  - Spawn rate: everywhere, or one named area.
  - BUFF power: every BUFF creature, or one area's BUFF creature. It grows only the bonus part of the boost, and its values are kept small because BUFF creatures are already strong.
  - Global only (P4-14): rainbow chance, spawn limit (the most enemies on the board at once) and rarity (the spawn mix, see Areas).
  - Rift drop chance (all, or one rarity), team slot, area unlock.
- No upgrade targets a single creature. Boosts go to everyone, an area or a rarity, so levelling and finding rare rainbows is a little easier for a whole group.
- An area-targeted effect always names a specific area. There is no "current area" effect: you are only ever in one area, so that would be the same as "all". A main arm's area-scoped nodes boost that arm's own area.
- Shape: a six-armed star that looks like a snowflake.
  - **Centre:** the first team slot node.
  - **Arms**, one per area, 60 degrees apart: forest down, lagoon down-right, desert down-left, volcano up-right, frost up-left, rift (final upgrades) up.
  - Each arm starts at its area's unlock node, which is linked straight to the centre. Each arm has a spine running out from the centre with mirrored side branches at 60 degrees, shorter towards the tip.
  - **Full radial symmetry:** all six arms, the rift included, have the same layout: the same node positions turned by 60 degrees, the same links and the same number of nodes (41 each: a spine of 13 and side branches of 1, 3, 4, 4 and 2 nodes on each side).
  - **Mirror symmetry:** each arm is also mirrored about its spine, and mirrored nodes are the same type of node: the same scope, and both the same global-only kind, or both a game-stat boost (damage, fire rate, range, speed, XP, material yield, spawn rate, BUFF power), so left and right may boost different stats.
  - Arms may differ in content at the same position (for example, where the main arms have their team slot, the rift arm has a BUFF power node).
  - Every node that costs an area's material sits in that area's arm, and its prerequisites lead back to that area's unlock node. The rift arm's nodes cost the rift drop.
- A new game owns 2 nodes: the centre and the forest unlock node below it.
- **Prices along an arm:** the material changes as you go out along an arm: the area's common material near the unlock node, then its uncommon material, then its rare material at the tip (the rift arm uses the rift drop). Price always goes up the further a node is from the unlock node, along every prerequisite path, side branches included. Moving to a higher material counts as a price increase even if the number is lower: nodes compare by (material tier, first-rank cost).
- An area unlock costs the previous area's rare material.
- **Boost chains:** similar boosts form a chain ordered by power: the area-scoped node, then the rarity-scoped node, then the global node for the same stat. Each is the prerequisite of the next, and each costs more than the last. Spawn rate and BUFF power have no rarity scope, so their chain is area, then global. Every main arm has some global boosts. In the rift arm, team stats start at the rarity node (no creature lives in the rift) and BUFF power is global only.
- **Spawn limit:** 5 at the start, 20 with every upgrade. Each main arm gives +2 in total and the rift arm +5. Spawn limit nodes are expensive: rare material (the rift drop in the rift arm), among the 3 or 4 priciest nodes of their arm.
- **Rainbow chance:** 1 in 200 at the start, 1 in 100 with every upgrade, a hard cap everywhere (see Creatures). One short chain near the rare end of each main arm, plus a few nodes in the rift arm, all costing rare material (the rift drop in the rift arm).
- **Rarity:** moves the spawn mix linearly from 80/17/3 to 50/30/20 by the summed upgrade value, reaching exactly 50/30/20 with every rarity node owned. Its nodes sit mid to late in each main arm.
- **Rift drop:** the rift arm holds the upgrades that raise the rift drop chances.
- Each node's body is filled in its area's main colour (forest green, lagoon blue, desert sand, volcano red, frost ice, rift prism). Its outline shows its state: grey when it can't be afforded, green when it can, gold at max rank.
- The rift arm holds the final upgrades: big boosts for every game stat (team damage, fire rate, range, speed, spawn rate, spawn limit, rainbow chance, rift drop chance, XP, material yield, BUFF power).
- Cost of rank r: `base_cost x cost_growth^r` with cost_growth about 1.15. Most nodes have one rank; a few have several.

## Screens

### Start screen

- The game opens on the start screen, never straight into the arena.
- Menu: **Continue** (loads the save; greyed out when there is no save), **New game** (asks first when a save exists, then replaces it), **Settings**, **Quit** (not in the web build).
- Layout: the menu buttons on the left, a little below the middle of the screen. Above them, the title "Gelemon" drawn in the creature style (outlined rounded shapes with shadow, base and highlight shades), not plain text. On the right, a big mossling fills most of that side.
- Background, faint behind everything: a grid of creatures that slowly scrolls sideways. Each creature in it is picked with equal chance from the creatures of every area the save has unlocked (area 1 only on a new save or with no save; the special area adds every creature). Each one also rolls the game's rainbow chance and shows rainbow if it hits. New creatures roll as they scroll into view.

### Screen flow

- arena -> skill tree -> team screen. The arena has no direct way into the team screen.
- Arena, bottom-right corner: **Skill tree** button, then the settings cog.
- Skill tree, bottom-right corner: **Team** button, then the settings cog. Top-right corner: **X**.
- Team screen, top-right corner: **X**.
- X or Esc goes back one step: team screen -> skill tree -> arena. Leaving the skill tree reloads the arena so team changes take effect there.
- The arena does not run while the skill tree or team screen is open.

### Skill tree

- Corner: the player's materials as a grid with 3 columns (common, uncommon, rare material) and one row per area, in area order. Each square shows the material's icon, ":" and the amount the player has.
- An area's row appears once any of its materials has been collected and stays after that, even when the materials are spent. On area 1 there is one row; the first area 2 material adds a second row.
- Material costs on the skill tree screen are shown with the material's icon, not its name.

### Area bar

- At the top middle of the arena: one square button per area, in area order, styled like the creature cards of the team screen.
- A locked area shows the same question mark as an undiscovered creature; hovering it names the skill node that unlocks it.
- An unlocked area shows one ground tile of that area with a small decoration from that area. The current area has a highlighted frame.
- Clicking another unlocked area travels there and reloads the arena. Clicking a locked area or the current area does nothing.

### Settings

- The settings cog is a square button with a drawn cog. It opens the settings panel over the arena or the skill tree; the start screen opens the same panel from its Settings button.
- The panel holds the master volume (0 to 100 %, 0 mutes). Settings are kept apart from the save, so New game does not reset them.
- **Save and return to main menu**: saves the settings. In the game it also saves the game and goes back to the start screen; on the start screen it just closes the panel.
- X or Esc closes the panel. The arena does not run while the panel is open over it.

### Saving

- Autosave (every 30 s, on closing the window and when the app is paused) runs only while a game is being played.
- It is off on the start screen: nothing is saved there until the player picks New game or Continue. It turns on when a game starts and off again on returning to the main menu.
- No save versioning (designer, 2026-12-21: the designer starts a new save). Loading ignores what it does not know (unknown skill nodes, extra fields), fills missing fields with new-game values, and starts a new game when the file cannot be used. No save file is ever deleted.

## Ending and 100 %

- 100 % = every creature unlocked, every creature rainbow, every skill node at max rank. Creature level is not part of it.
- Once the player reaches the special area, 100 % should take about 1 to 2 hours: the area has boosted XP and material yield, and a boosted rainbow chance: about 1 in 180 with no upgrades; every rainbow upgrade raises it, reaching the 1 in 100 cap with all of them.
- Reaching 100 % shows an ending screen; the player can keep playing.

## Balance targets

Set by the designer on 2026-12-21 for the balance pass (P4-7), checked with the economy simulator.

- Early upgrades every 20 to 60 s.
- Mid and late game: the longest wait for an affordable upgrade is at most 4 to 5 minutes.
- The rift opens at about 3 h and 100 % comes at about 4 to 5 h, so the rift to 100 % takes 1 to 2 h. Spawn rate and the enemy limit carry the rainbow hunt; the simulator's bot may farm rainbows in whichever area is fastest.
- The best endgame team has 2 or 3 BUFF creatures.
- Area difficulty: right after unlocking an area, its common creatures take 3 to 5 hits from the team's best attacker and its rare takes 10 to 20, and by the time the next area unlocks, that area's commons take one hit. The designer found area 2 too easy straight out of area 1; `AREA_DIFFICULTY_STEP` may go above 4.
- Rainbow upgrades must always matter in the rift (fixed rule, designer 2026-12-21): the rift starts at about 1 in 180 and every rainbow node raises its chance; the cap is reached only with every rainbow node owned. P4-7 may retune the rift's rainbow boost but must keep it below x2 (the cap), and must keep the rainbow nodes adding up to exactly `RAINBOW_BONUS_FULL`.
- P4-7 may tune `AREA_DIFFICULTY_STEP`, the spawn rate (including its cap), the base rift drop chances, all costs and boost values, and BUFF values, but not the caps: 20 enemies, rainbow 1 in 100, spawn mix 50/30/20.
- Results (P4-7, economy simulator, seeds 1 to 5): early upgrades median 0:19 to 0:27; longest mid/late wait 2:55 to 4:48; areas open at about 0:31-0:40, 1:12-1:24, 1:49-2:04, 2:27-2:42 and the rift at 3:00-3:12; 100 % at 4:13-4:25 (rift to 100 % 1:11-1:14); every new area's commons take 3 to 5 hits and its rare 10 to 19 at unlock, the previous area's commons one hit; best endgame team has 3 BUFF creatures. The simulator plays perfectly, so real play is likely somewhat slower.

## Platform and business

- Windows and web exports. Mouse and keyboard.
- No monetization.
- Numbers stay readable (1.2K, 3.4M) via `NumberFormat`; no big-number library.
