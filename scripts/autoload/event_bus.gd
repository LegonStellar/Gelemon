extends Node
## Global signals. Systems emit and listen here instead of holding references to each other.
## Add a signal only in a task that names this file (see CLAUDE.md, shared files).

signal enemy_defeated(creature_id: StringName, is_rainbow: bool)
signal creature_unlocked(creature_id: StringName)
signal creature_became_rainbow(creature_id: StringName)
signal creature_leveled(creature_id: StringName, new_level: int)
signal material_gained(material_id: StringName, amount: int)
signal skill_bought(skill_id: StringName, new_rank: int)
signal team_changed()
signal area_changed(area_id: StringName)
signal area_unlocked(area_id: StringName)
signal game_loaded()
signal game_completed()

## XP of a team creature changed (with or without a level-up). Emitted by GameState.add_xp.
signal xp_changed(creature_id: StringName, xp: float, level: int)

# Arena feedback (P2-6): a hit landed (position is global), and a drop reached the team.
signal enemy_damaged(creature_id: StringName, amount: float, world_position: Vector2)
signal material_collected(material_id: StringName, amount: int)
