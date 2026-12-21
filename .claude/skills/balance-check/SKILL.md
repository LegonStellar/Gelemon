---
name: balance-check
description: Run the Gelemon economy simulator and report pacing against the design targets. Use after changing costs, stats, XP or drop rates.
---

# Balance check

Needs task P1-5 (`tools/simulate.gd`). If it does not exist yet, say so and stop.

1. Run `"$GODOT_BIN" --headless --path . --script res://tools/simulate.gd -- --minutes 330 --brief --seed N` for at least 3 seeds (about 15 s each; drop `--brief` for the purchase list).
2. Report a short table per seed: early and mid/late gaps, time to unlock each area with the hits at unlock, rift to 100 %, time to 100 % and the final team's BUFF count. The report marks each target OK or MISS.
3. Compare with the targets in `docs/DESIGN.md`:
   - early upgrades every 20 to 60 s of play
   - mid and late game: no gap longer than 4 to 5 minutes without an affordable upgrade
   - rift opens at about 3 h, 100 % at 4 to 5 h, rift to 100 % in 1 to 2 hours
   - new area's commons 3 to 5 hits and rare 10 to 20 at unlock, previous area's commons 1 hit
   - best endgame team has 2 or 3 BUFF creatures
4. If a target is missed, change only numbers (`StatMath` constants, `base_cost`, `cost_growth`, `value_per_rank`, creature base stats), rerun, and list each change with before and after values.
