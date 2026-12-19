---
name: balance-check
description: Run the Gelemon economy simulator and report pacing against the design targets. Use after changing costs, stats, XP or drop rates.
---

# Balance check

Needs task P1-5 (`tools/simulate.gd`). If it does not exist yet, say so and stop.

1. Run `"$GODOT_BIN" --headless --path . --script res://tools/simulate.gd -- --minutes 180`.
2. Report a short table: time of each skill purchase, time to unlock each area, time to 100 % from reaching the rift.
3. Compare with the targets in `docs/DESIGN.md`:
   - early upgrades every 20 to 60 s of play
   - no gap longer than about 3 minutes without an affordable upgrade
   - rift to 100 % in about 1 to 2 hours
4. If a target is missed, change only numbers (`StatMath` constants, `base_cost`, `cost_growth`, `value_per_rank`, creature base stats), rerun, and list each change with before and after values.
