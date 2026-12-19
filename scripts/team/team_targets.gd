class_name TeamTargets
extends RefCounted
## How team units see enemies. An enemy is any Node2D in the group Arena.ENEMY_GROUP.
## Optional methods on the enemy node:
##   is_alive() -> bool        false = skipped by targeting and projectiles (dying enemies)
##   take_hit(damage: float)   called once per projectile or pulse that hits it
## The spawner (P2-3) and the defeat flow (P2-5) own the enemy node itself.


## Every live enemy in the tree of `node`.
static func enemies(node: Node) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if node == null or not node.is_inside_tree():
		return out
	for candidate in node.get_tree().get_nodes_in_group(Arena.ENEMY_GROUP):
		if is_valid(candidate):
			out.append(candidate as Node2D)
	return out


## True when `node` can be targeted and hit.
static func is_valid(node: Object) -> bool:
	if not is_instance_valid(node) or not node is Node2D:
		return false
	var n := node as Node2D
	if not n.is_inside_tree() or n.is_queued_for_deletion():
		return false
	if n.has_method(&"is_alive") and not n.call(&"is_alive"):
		return false
	return true


## The enemy closest to `from` within `max_range` pixels, or null.
static func nearest(from: Vector2, max_range: float, candidates: Array[Node2D]) -> Node2D:
	var best: Node2D = null
	var best_dist := max_range * max_range
	for enemy in candidates:
		if not is_valid(enemy):
			continue
		var dist := from.distance_squared_to(enemy.global_position)
		if dist <= best_dist:
			best = enemy
			best_dist = dist
	return best


## Every enemy within `radius` pixels of `from`.
static func within(from: Vector2, radius: float, candidates: Array[Node2D]) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for enemy in candidates:
		if is_valid(enemy) and from.distance_squared_to(enemy.global_position) <= radius * radius:
			out.append(enemy)
	return out


## Deals `damage` to `enemy` if it is valid and takes hits.
static func hit(enemy: Node2D, damage: float) -> void:
	if is_valid(enemy) and enemy.has_method(&"take_hit"):
		enemy.call(&"take_hit", damage)
