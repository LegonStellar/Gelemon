class_name MaterialDrop
extends Node2D
## The pickup animation for a material an enemy dropped: the icon hops up out of the
## enemy, then flies to its counter in the material HUD and shrinks into it. Purely visual: GameState has already
## added the material when this appears. Frees itself when done.

## Emitted when the drop reaches its counter, just before it frees itself.
signal collected(material_id: StringName, amount: int)

## Pixels the icon hops up out of the enemy.
const HOP_HEIGHT := 26.0
## Seconds for the hop up (out) and the settle back down (half as far).
const HOP_TIME := 0.18
const SETTLE_TIME := 0.12
## Seconds to fly to the counter.
const FLY_TIME := 0.3
## Scale the icon shrinks to by the end of the flight.
const END_SCALE := 0.4
## Pause between the settle and the flight, so the player sees what dropped.
const LINGER_TIME := 0.15

var material_id: StringName
var amount: int = 1
## Called with the material id every frame of the flight; returns the global position to
## fly to (its HUD counter, which follows the camera). Unset = shrink where it lands.
var target: Callable

var view: MaterialView
var _fly_from: Vector2 = Vector2.ZERO
var _tween: Tween


## Sets what dropped and where. `at` is a position in the parent's space. Call before
## adding to the tree: the animation starts in _ready from that position.
func setup(def: MaterialDef, count: int, at: Vector2, fly_to: Callable = Callable()) -> void:
	material_id = def.id if def != null else &""
	amount = count
	target = fly_to
	if view == null:
		view = MaterialView.new()
		add_child(view)
	view.material_def = def
	position = at


func _ready() -> void:
	_tween = create_tween()
	var rest := position
	_tween.tween_property(self, "position", rest + Vector2(0.0, -HOP_HEIGHT), HOP_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", rest + Vector2(0.0, -HOP_HEIGHT * 0.5), SETTLE_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_interval(LINGER_TIME)
	_tween.tween_callback(_start_fly)
	_tween.tween_method(_fly, 0.0, 1.0, FLY_TIME)
	_tween.tween_callback(_finish)


## Total seconds from appearing to being collected.
static func total_time() -> float:
	return HOP_TIME + SETTLE_TIME + LINGER_TIME + FLY_TIME


func _start_fly() -> void:
	_fly_from = global_position


func _fly(t: float) -> void:
	var to := _fly_from
	if target.is_valid():
		to = target.call(material_id)
	# Ease in: slow start, then snaps into the counter.
	global_position = _fly_from.lerp(to, t * t)
	scale = Vector2.ONE * lerpf(1.0, END_SCALE, t)


func _finish() -> void:
	collected.emit(material_id, amount)
	EventBus.material_collected.emit(material_id, amount)
	queue_free()
