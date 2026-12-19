# Gelemon

An active incremental creature collector made with Godot 4.8.

This is the starter project: data classes, core systems (state, stats, save), the first area's 7 creatures drawn in code, 24 passing tests, and the Claude Code setup for running several agents on small tasks. Open it and press F5 to see the area 1 creatures; click one to toggle its rainbow look.

## 1. Install (once)

1. **Godot 4.8 standard** (not the .NET build): https://godotengine.org/download
2. **VS Code** with the recommended extensions (VS Code offers them when you open the folder): *godot-tools* and *Claude Code*.
3. **Node.js 18+** (for the Godot MCP server): https://nodejs.org
4. **Git**, and a GitHub account (recommended, see step 3).
5. Set an environment variable `GODOT_BIN` to the full path of the Godot executable, for example
   - Windows: `setx GODOT_BIN "C:\Godot\Godot_v4.8-stable_win64.exe"` (then reopen VS Code)
   - macOS: `export GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"` in `~/.zshrc`

## 2. Open the project

1. Unzip, open the `gelemon` folder in VS Code.
2. Open Godot, *Import*, pick `gelemon/project.godot`. The first import takes a minute.
3. In VS Code: godot-tools settings, set *Editor Path: Godot 4* to the same executable (lets VS Code use Godot's language server while the editor is open).
4. Run the tests: `tools\run_tests.cmd` (Windows) or `tools/run_tests.sh`. You should see `24 test cases | 0 errors | 0 failures`.

## 3. Put it in git (recommended before using agents)

Parallel agents each work on their own branch and git worktree, so the project should be a git repository, ideally a private GitHub one (that also enables the test workflow in `.github/workflows`):

```
git init -b main
git add .
git commit -m "Gelemon starter project"
```

Then create a private repo on GitHub and push.

## 4. Claude Code setup

In a terminal inside the project:

1. `claude` to start Claude Code. It reads `CLAUDE.md` automatically.
2. The Godot MCP server is configured in `.mcp.json` (uses `GODOT_BIN`). Approve it when Claude Code asks.
3. Optional community skill for Godot testing and exports:
   `/plugin marketplace add Randroids-Dojo/skills` then `/plugin install godot`.
   It is third-party: read it before installing.
4. Project skills are already in `.claude/skills/`: `gelemon-conventions`, `add-creature`, `add-area`, `add-skill-node`, `balance-check`.

## 5. Running tasks with agents

Tasks are in `docs/PLAN.md`. Next up (wave 4/5): P1-3, P2-1, P2-2, P3-1, P3-3, P3-4.

For each task, in its own worktree:

```
claude --worktree task-P2-1
> Do task P2-1 from docs/PLAN.md. Follow the gelemon-conventions skill.
```

Run at most 4 at a time. Review each with `/code-review`, merge, then start the next ones whose dependencies are merged. Play the game at the milestone after Phase 3.

## Project files

| Path | What |
| --- | --- |
| `CLAUDE.md` | Rules and commands for Claude Code |
| `docs/DESIGN.md` | Game spec (your confirmed decisions) |
| `docs/PLAN.md` | Task list with dependencies and status |
| `ART.md` | Art style and license rules |
| `assets/credits.json`, `CREDITS.md` | Credits for every outside file |
| `scripts/`, `scenes/`, `data/`, `tests/` | The game |
| `addons/gdUnit4` | Test framework (MIT) |
