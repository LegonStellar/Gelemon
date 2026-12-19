class_name TeamUnit
extends Node2D
## One team creature in the arena. Walks toward `goal` (set by TeamSquad), picks the
## nearest enemy in range and attacks it automatically with its creature's attack style:
## SINGLE (one shot), SPREAD (a fan of StatMath.SPREAD_SHOTS shots sharing the damage) or
## PULSE (hits every enemy in range at once). A BUFF unit only follows the goal: it never
## targets or attacks (its boost is in Stats.team_stat). Stats come from Stats.team_stat; call refresh()
## when they change. The view is never mirrored, so the light stays top left (ART.md).

## Most attacks one unit makes in a single tick, so a long frame cannot cause a burst.
const MAX_ATTACKS_PER_TICK := 4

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
## Parent of the view at the bottom of the shadow: the node the arena y-sorts this unit by.
var _footing: Node2D
var _cooldown: float = 0.0


## Sets the creature and reads its stats. Call before adding to the tree.
func setup(id: StringName) -> void:
	creature_id = id
	def = Content.creature(id)
	if view == null:
		view = CreatureView.new()
	view.creature = def
	# The unit's position stays the body centre (targeting, shots, pulses, the board clamp);
	# only the drawing sorts by the bottom of the shadow.
	_footing = CreatureView.anchor_on_ground(self, view)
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


## Outline of the ground shadow relative to the unit's position (an ellipse as a polygon).
## The squad keeps this on the tiles; the body may overhang the board edge.
func shadow_outline() -> PackedVector2Array:
	return CreatureView.shadow_outline(def)


## The node whose global y the arena y-sorts this unit by (at ground_point()).
func sort_origin() -> Node2D:
	return _footing


## World position of the bottom of the unit's shadow, where it touches the ground.
func ground_point() -> Vector2:
	return global_position + CreatureView.ground_offset(def)


## Moves toward `goal` at move_speed for `delta` seconds.
func walk(delta: float) -> void:
	global_position = global_position.move_toward(goal, move_speed * delta)


## Counts down the attack timer and attacks the nearest enemy in range when ready.
## The leftover time carries over, so the average rate is exactly fire_rate even when the
## interval is not a whole number of frames, and a fast unit can attack several times in
## one tick (at most MAX_ATTACKS_PER_TICK). With no target the timer waits at 0.
## Returns the first target attacked this tick, or null.
func tick(delta: float, candidates: Array[Node2D]) -> Node2D:
	if def == null or def.is_buff():
		return null
	_cooldown -= delta
	var first: Node2D = null
	var attacks := 0
	while _cooldown <= 0.0 and attacks < MAX_ATTACKS_PER_TICK:
		var target := TeamTargets.nearest(global_position, attack_range, candidates)
		if target == null:
			break
		attack(target, candidates)
		if first == null:
			first = target
		_cooldown += StatMath.shot_interval(fire_rate)
		attacks += 1
	# No target, or the per-tick cap: drop the backlog instead of saving it for a burst.
	_cooldown = maxf(_cooldown, 0.0)
	return first


## Attacks `target` once with this creature's style. `candidates` are the enemies a pulse
## can reach. Does nothing for a BUFF creature.
func attack(target: Node2D, candidates: Array[Node2D]) -> void:
	if def.is_buff():
		return
	match def.attack_style:
		CreatureDef.AttackStyle.SINGLE:
			_shoot(target.global_position - global_position, [0.0], damage)
		CreatureDef.AttackStyle.SPREAD:
			_shoot(target.global_position - global_position, StatMath.spread_angles(),
					StatMath.spread_shot_damage(damage))
		CreatureDef.AttackStyle.PULSE:
			_pulse(candidates)
	attacked.emit(def.attack_style)


func _shoot(aim: Vector2, angles: Array[float], shot_damage: float) -> void:
	var parent := _effects_parent()
	if parent == null:
		return
	for angle in angles:
		var shot := Projectile.new()
		parent.add_child(shot)
		shot.setup(global_position, aim.rotated(angle), shot_damage,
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
