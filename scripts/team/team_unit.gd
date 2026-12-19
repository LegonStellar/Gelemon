class_name TeamUnit
extends Node2D
## One team creature in the arena. Walks toward `goal` (set by TeamSquad), picks the
## nearest enemy in range and attacks it automatically with its creature's attack style:
## SINGLE (one shot), SPREAD (a fan of StatMath.SPREAD_SHOTS shots) or PULSE (hits every
## enemy in range at once). Stats come from Stats.team_stat; call refresh() when they change.

## Emitted for every attack, after its projectiles or pulse hits are made.
signal attacked(style: CreatureDef.AttackStyle)

var creature_id: StringName
var def: CreatureDef
## Where the unit is walking to (world position).
var goal: Vector2 = Vector2.ZERO
## Node that receives projectiles and pulse effects; defaults to the unit's parent.
var effects_parent: Node

var damage: float = 0.0
var fire_rate: float = 0.0
var attack_range: float = 0.0
var move_speed: float = 0.0

var view: CreatureView
var _cooldown: float = 0.0


## Sets the creature and reads its stats. Call before adding to the tree.
func setup(id: StringName) -> void:
	creature_id = id
	def = Content.creature(id)
	if view == null:
		view = CreatureView.new()
		add_child(view)
	view.creature = def
	refresh()


## Re-reads final stats and the rainbow look (level, rainbow, skills may have changed).
func refresh() -> void:
	damage = Stats.team_stat(creature_id, &"damage")
	fire_rate = Stats.team_stat(creature_id, &"fire_rate")
	attack_range = Stats.team_stat(creature_id, &"attack_range")
	move_speed = Stats.team_stat(creature_id, &"move_speed")
	if view != null:
		view.rainbow = GameState.is_rainbow(creature_id)


func _physics_process(delta: float) -> void:
	walk(delta)
	tick(delta, TeamTargets.enemies(self))


## Moves toward `goal` at move_speed for `delta` seconds.
func walk(delta: float) -> void:
	var before := global_position
	global_position = global_position.move_toward(goal, move_speed * delta)
	var dx := global_position.x - before.x
	if view != null and not is_zero_approx(dx):
		view.scale.x = signf(dx) * absf(view.scale.x)


## Counts down the attack timer and attacks the nearest enemy in range when ready.
## Returns the target attacked this tick, or null.
func tick(delta: float, candidates: Array[Node2D]) -> Node2D:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _cooldown > 0.0 or def == null:
		return null
	var target := TeamTargets.nearest(global_position, attack_range, candidates)
	if target == null:
		return null
	attack(target, candidates)
	_cooldown = StatMath.shot_interval(fire_rate)
	return target


## Attacks `target` once with this creature's style. `candidates` are the enemies a pulse
## can reach.
func attack(target: Node2D, candidates: Array[Node2D]) -> void:
	match def.attack_style:
		CreatureDef.AttackStyle.SINGLE:
			_shoot(target.global_position - global_position, [0.0])
		CreatureDef.AttackStyle.SPREAD:
			_shoot(target.global_position - global_position,
					StatMath.spread_angles(StatMath.SPREAD_SHOTS, StatMath.SPREAD_ARC))
		CreatureDef.AttackStyle.PULSE:
			_pulse(candidates)
	attacked.emit(def.attack_style)


func _shoot(aim: Vector2, angles: Array[float]) -> void:
	var parent := _effects_parent()
	if parent == null:
		return
	for angle in angles:
		var shot := Projectile.new()
		parent.add_child(shot)
		shot.setup(global_position, aim.rotated(angle), damage,
				attack_range * StatMath.PROJECTILE_RANGE_MULT, def.recipe.ramp if def.recipe else &"stone")


func _pulse(candidates: Array[Node2D]) -> void:
	for enemy in TeamTargets.within(global_position, attack_range, candidates):
		TeamTargets.hit(enemy, damage)
	var parent := _effects_parent()
	if parent == null:
		return
	var ring := PulseView.new()
	ring.radius = attack_range
	ring.ramp = def.recipe.ramp if def.recipe else &"stone"
	parent.add_child(ring)
	ring.global_position = global_position


func _effects_parent() -> Node:
	if is_instance_valid(effects_parent):
		return effects_parent
	return get_parent()
