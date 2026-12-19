---
name: start-task
description: Start one or more Gelemon tasks from docs/PLAN.md, each as a background agent in its own git worktree, on the model best suited to the task. User-invoked only.
argument-hint: "[P1-3 P2-1 ...] [model=opus|sonnet|haiku]  (no IDs = next ready batch)"
disable-model-invocation: true
---

# Start Gelemon tasks

Arguments: `$ARGUMENTS`

Follow these steps in order. Stop and tell the user if any check fails; do not work around it.

## 1. Preflight

Run these and check the results:

- `echo "$GODOT_BIN"` must print a path, and that file must exist. If it is empty, tell the user to restart VS Code (or the terminal) after `setx GODOT_BIN ...` and stop.
- `git status --porcelain` on `main`: if there are uncommitted changes to tracked files, warn the user that new worktrees branch from the last commit and will not see them. Ask whether to continue.
- `git branch --list "task/*" --no-merged main`: each of these is a task still in flight. Count them.

## 2. Pick the tasks

Read `docs/PLAN.md` (on `main`, the working copy in this folder).

- **IDs given:** use them.
- **No IDs given:** take every task whose Status is not `done` and whose dependencies are all `done`, in ID order.

For each chosen task, check:

- Its Status is not `done`. If it is, skip it and say so.
- Every ID in "Depends on" has Status `done` on `main`. A dependency is not met while its `task/*` branch is still unmerged. If a dependency is `milestone`, ask the user if the area 1 playtest is done before you start the task.
- No `task/<ID>-*` branch already exists. If one does, the task is already running or waiting for a merge, so skip it.
- **P0-6** needs a GitHub remote. If `git remote` prints nothing, skip it and say why.

Cap: at most **2** tasks in flight, counting the unmerged `task/*` branches from step 1. Start only as many as fit, in ID order, and list the rest as "next".

## 3. Choose the model

Use the table below. If the arguments include `model=<name>`, that choice overrides the table for every task in this call.

| Model | When | Tasks |
| --- | --- | --- |
| `opus` | Logic that spans several systems, file formats or migrations, tricky math, or open-ended debugging. Mistakes here are expensive to find later. | P1-3, P1-5, P2-1, P2-4, P2-5, P2-8, P3-5, P4-6, P4-7, P5-5 |
| `sonnet` | One focused screen or feature with a clear spec, or content work guided by a project skill (`add-area`, `add-creature`, `add-skill-node`). | P0-6, P2-2, P2-3, P2-6, P2-9, P2-10, P2-11, P3-1, P3-2, P3-3, P3-4, P3-6, P4-1, P4-2, P4-3, P4-4, P4-5, P5-1, P5-2, P5-3, P5-4 |
| `haiku` | Only small, mechanical edits: renames, one data value, docs typos. No PLAN.md task is this small, so use it only for ad-hoc fixes. | none |

For a task that isn't in the table, such as a new one added to PLAN.md, use the "When" column to choose, and tell the user which model you picked and why.

## 4. Launch

For each task, start one **Agent** call. Put all the calls in a single message so they run in parallel:

- `description`: `Task <ID>`
- `subagent_type`: `general-purpose`
- `model`: the model from step 3
- `isolation`: `worktree`
- `prompt`: the brief below, with `<ID>` and `<SHORT>` filled in. `<SHORT>` is 2 or 3 kebab-case words taken from the task title, for example `save-manager`.

```
You are working on the Gelemon Godot 4.8 project, in your own git worktree.

Do task <ID> from docs/PLAN.md. Before anything else, read and follow
.claude/skills/gelemon-conventions/SKILL.md, then CLAUDE.md, the <ID> row
in docs/PLAN.md and the parts of docs/DESIGN.md it touches. Use any other
project skill in .claude/skills/ that fits the task.

Git:
- First run: git switch -c task/<ID>-<SHORT>
- The repository is local only. Do not push, do not add remotes, and do not merge.
- When the task is done and every test passes, set the task's Status to
  `done` in docs/PLAN.md and commit everything on your branch in one commit:
  "<ID>: <task title>". End the commit message with the line:
  Co-Authored-By: Claude <model name> <noreply@anthropic.com>

Godot is at $GODOT_BIN. Use tools/run_tests.sh (bash) or tools\run_tests.cmd.
The .godot/ cache is not in git, so run "$GODOT_BIN" --headless --import once
before your first test run.

If you need a change to a shared file your task does not name
(project.godot, event_bus.gd, the autoload list, docs/DESIGN.md), do not make
it. Finish what you can and explain what you need in your final report.

Final report, for the reviewer: branch name, what changed (files), how you
tested it (test count and result, game run result), and anything left undone
or needing a decision.
```

## 5. Report to the user

Give one short table: task, model, branch, status (started / skipped plus the reason). Add a line listing the tasks that will be ready next.

As each agent finishes, pass on its final report. Then suggest the next step for that branch:

```
/code-review task/<ID>-<SHORT>
git merge --no-ff task/<ID>-<SHORT>
git worktree remove <path> && git branch -d task/<ID>-<SHORT>
```

After a merge, `/start-task` with no arguments starts whatever became ready.
