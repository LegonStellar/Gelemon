# Gelemon

Active incremental creature collector in **Godot 4.8, GDScript only**. Read these before any task:

- `docs/DESIGN.md`: the game rules. This is the spec; do not invent mechanics that contradict it.
- `docs/PLAN.md`: the task list. Every task has an ID (P0-1 ... P5-5). Work on one task at a time.
- `ART.md`: the art rules. All visuals are drawn in code with colours from `scripts/style/palette.gd`.
- `.claude/skills/`: project skills. Use `gelemon-conventions` for every task, plus `add-creature`, `add-area`, `add-skill-node` or `balance-check` when they fit.

## Commands

- Run tests (all): `tools/run_tests.sh` (macOS/Linux) or `tools\run_tests.cmd` (Windows). Needs `GODOT_BIN` set to the Godot 4.8 executable.
- Run one test file: add `-a res://tests/test_stat_math.gd`.
- Run the game: `"$GODOT_BIN" --path .` or press F5 in the editor.
- After adding or renaming a `class_name`, run `"$GODOT_BIN" --headless --import` once so Godot rebuilds its class cache.

## Layout

```
scripts/autoload/   EventBus, Content, GameState, Stats, SaveManager (singletons)
scripts/data/       Resource classes: CreatureDef, CreatureRecipe, AreaDef, MaterialDef, SkillNodeDef, SkillEffect
scripts/util/       StatMath (every formula), NumberFormat
scripts/style/      Palette (every colour)
scripts/view/       Drawing code (CreatureView)
scenes/             .tscn files, one folder per screen
data/               .tres content: creatures/, areas/, materials/, skills/   (file name == id)
tests/              GdUnit4 suites, test_<thing>.gd
assets/third_party/ Outside files only, each listed in assets/credits.json
```

## Rules

1. **Data, not code, for content.** New creatures, areas, materials and skill nodes are `.tres` files in `data/`. Never hardcode a creature, area or number in a script.
2. **One owner per system.** Only `GameState` changes progress. Only `StatMath`/`Stats` do stat math. Only `Palette` defines colours.
3. **Talk through EventBus.** Systems emit and listen to `EventBus` signals; they do not reach into each other's nodes.
4. **Shared files** (`project.godot`, `scripts/autoload/event_bus.gd`, autoload list, `docs/DESIGN.md`) change only when the task names them. If you need a new signal, say so in your summary instead of adding it.
5. **Static typing everywhere** (`var x: int`, `-> void`). Tabs for indentation.
6. **Done means tested.** Add or update GdUnit4 tests, run the whole suite, and run the game once to check the debug output has no errors.
7. **No outside asset without a credits entry.** See ART.md. Never use NC, ND or unlicensed files.
8. Keep a task to one pull request on its own branch named `task/<ID>-short-name`.
