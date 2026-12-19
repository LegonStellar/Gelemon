---
name: gelemon-conventions
description: Rules for any code or data change in the Gelemon Godot project. Use at the start of every Gelemon task.
---

# Gelemon conventions

1. Read `CLAUDE.md`, then the row for your task in `docs/PLAN.md`, then the parts of `docs/DESIGN.md` it touches.
2. Work only on files your task owns. Shared files (`project.godot`, `scripts/autoload/event_bus.gd`, the autoload list, `docs/DESIGN.md`) change only when the task names them. If you need a new signal or design change, stop and say so in your summary.
3. GDScript style: Godot 4.8, static types on every variable, parameter and return; tabs; `snake_case` files and functions; `PascalCase` `class_name`; `## doc comments` on public functions.
4. Where things go:
   - progress changes -> `GameState` only
   - formulas -> `StatMath`; skill bonuses -> `Stats`
   - colours -> `Palette`; drawing -> `scripts/view/`
   - content -> `.tres` in `data/` (file name == id)
   - cross-system messages -> `EventBus` signals
5. No magic numbers in game code: tunables are `const` in `StatMath` or `@export` on a definition.
6. Scenes: one folder per screen under `scenes/`, the root script next to it in `scripts/` with the same name.
7. Tests: add or update a GdUnit4 suite in `tests/test_<thing>.gd` (`extends GdUnitTestSuite`). Call `GameState.new_game()` in `before_test()` when the test touches progress.
8. Before you finish:
   - `"$GODOT_BIN" --headless --import` if you added a `class_name`
   - `tools/run_tests.sh` (or `tools\run_tests.cmd`) and every test passes
   - run the game for a few seconds (Godot MCP `run_project` + `get_debug_output`, or `"$GODOT_BIN" --path . --quit-after 300`) and confirm no errors
   - set your task's Status in `docs/PLAN.md`
9. Summary for the reviewer: what changed, how you tested it, anything you could not do.
