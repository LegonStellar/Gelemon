class_name Projectile
extends Node2D
## One shot from a team unit. Flies straight, hits the first live enemy it touches
## (StatMath.PROJECTILE_HIT_RADIUS), and frees itself on a hit or after `max_distance`.

## Emitted when the projectile hits an enemy, just before it frees itself.
signal hit_enemy(enemy: Node2D, damage: float)

var direction: Vector2 = Vector2.RIGHT
var speed: float = StatMath.PROJECTILE_SPEED
var damage: float = 1.0
var max_distance: float = 200.0
var travelled: float = 0.0

var _view: ProjectileView


## Sets up a shot. `ramp` is the Palette ramp it is drawn in.
func setup(from: Vector2, dir: Vector2, shot_damage: float, distance: float, ramp: StringName) -> void:
	global_position = from
	direction = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	damage = shot_damage
	max_distance = distance
	rotation = direction.angle()
	if _view == null:
		_view = ProjectileView.new()
		add_child(_view)
	_view.ramp = ramp


func _physics_process(delta: float) -> void:
	if step(delta, TeamTargets.enemies(self)):
		queue_free()


## Moves for `delta` seconds and checks for a hit. Returns true when the projectile is done.
func step(delta: float, candidates: Array[Node2D]) -> bool:
	var move := minf(speed * delta, max_distance - travelled)
	var from := global_position
	global_position += direction * move
	travelled += move
	# Check the whole segment so a fast shot cannot skip over an enemy.
	var target := _first_hit(from, global_position, candidates)
	if target != null:
		TeamTargets.hit(target, damage)
		hit_enemy.emit(target, damage)
		return true
	return travelled >= max_distance


func _first_hit(from: Vector2, to: Vector2, candidates: Array[Node2D]) -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	var radius_sq := StatMath.PROJECTILE_HIT_RADIUS * StatMath.PROJECTILE_HIT_RADIUS
	for enemy in candidates:
		if not TeamTargets.is_valid(enemy):
			continue
		var pos := enemy.global_position
		# Never hit anything behind the start of this step (e.g. behind the shooter).
		if (pos - from).dot(direction) < 0.0:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(pos, from, to)
		if closest.distance_squared_to(pos) > radius_sq:
			continue
		var along := from.distance_squared_to(closest)
		if along < best_dist:
			best = enemy
			best_dist = along
	return best
