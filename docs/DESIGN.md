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

- Main areas have 3 materials each (15 total). Enemy HP rises 4x per area (`StatMath.AREA_DIFFICULTY_STEP`, a placeholder tuned in P4-7): each new area multiplies all of the previous area's values by 4.
- Base HP by tier, the same for creatures of every area: common 3, uncommon 6, rare 12. The area's difficulty (4^(order-1)) makes them tougher, so area 1 is deliberately quick to defeat (the starting team does about 1 damage per hit) and each area's creatures are stronger than the last.
- The rift is the sixth and, for now, last area. It follows the same step: its difficulty is 4^5 = 1024, taken from the constant (not stored in its data), so retuning the step moves it too.
- Area 6 is special: any of the 35 creatures can spawn there. It is the endgame.
- Each area looks like its place: its own decorations on the board (trees in the forest, cacti in the desert, lava in the volcano, ice in the frost ...) and its own drawn background behind it.
- Areas 2 to 6 are unlocked by skill nodes, in order. The node that unlocks an area costs the rare material of the area before it, so it can only be bought after playing that area. Every area unlock node hangs straight off the centre of the skill tree (see Skill tree).
- The rift drop: in the rift only, each defeated enemy may also drop a rift drop, alongside its normal material (2 % common, 5 % uncommon, 10 % rare, placeholders). A rainbow enemy always drops one. It pays for the rift arm's final upgrades.
- The player travels between unlocked areas with the arena's area bar (see Screens). Travelling reloads the arena in the new area.

## Team

- 1 slot at the start, up to 6, extra slots bought in the skill tree. No duplicates.
- The first slot is the centre node of the skill tree. Slots 2 to 6 are one node each in the forest, lagoon, desert, volcano and frost arms.

## Skill tree

- Many small, cheap nodes. Early upgrades should arrive every 20 to 60 seconds of play.
- Effect kinds and what they can target:
  - Stat boost (damage, fire rate, range, speed), XP rate, material yield and rainbow chance: all creatures, one area's creatures, or one rarity (common, uncommon, rare).
  - Spawn rate and spawn limit (the most enemies on the board at once): everywhere, or one named area.
  - BUFF power: every BUFF creature, or one area's BUFF creature. It grows only the bonus part of the boost, and its values are kept small because BUFF creatures are already strong.
  - Rift drop chance, team slot, area unlock.
- No upgrade targets a single creature. Boosts go to everyone, an area or a rarity, so levelling and finding rare rainbows is a little easier for a whole group.
- An area-targeted effect always names a specific area. There is no "current area" effect: you are only ever in one area, so that would be the same as "all".
- Shape: a six-armed star that looks like a snowflake.
  - **Centre:** the first team slot node.
  - **Arms**, one per area, 60 degrees apart: forest down, lagoon down-right, desert down-left, volcano up-right, frost up-left, rift (final upgrades) up.
  - Each arm starts at its area's unlock node, which is linked straight to the centre. Each arm has a spine running out from the centre with mirrored side branches at 60 degrees, shorter towards the tip.
  - Every node that costs an area's material sits in that area's arm, and its prerequisites lead back to that area's unlock node. The rift arm's nodes cost the rift drop.
  - The arms are balanced: about 40 nodes each.
- A new game owns 2 nodes: the centre and the forest unlock node below it.
- Each node's body is filled in its area's main colour (forest green, lagoon blue, desert sand, volcano red, frost ice, rift prism). Its outline shows its state: grey when it can't be afforded, green when it can, gold at max rank.
- The rift arm holds the final upgrades: big boosts for every game stat (team damage, fire rate, range, speed, spawn rate, spawn limit, rainbow chance, rift drop chance, XP, material yield).
- Cost of rank r: `base_cost x cost_growth^r` with cost_growth about 1.15.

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

## Ending and 100 %

- 100 % = every creature unlocked, every creature rainbow, every skill node at max rank. Creature level is not part of it.
- Once the player reaches the special area, 100 % should take about 1 to 2 hours: the area has boosted XP, rainbow chance and material yield.
- Reaching 100 % shows an ending screen; the player can keep playing.

## Platform and business

- Windows and web exports. Mouse and keyboard.
- No monetization.
- Numbers stay readable (1.2K, 3.4M) via `NumberFormat`; no big-number library.
