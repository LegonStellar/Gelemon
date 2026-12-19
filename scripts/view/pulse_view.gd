class_name PulseView
extends Node2D
## A PULSE attack: a ring that grows to `radius` and fades, then frees itself.

const GROW_TIME := 0.25
const RING_WIDTH := 4.0
const START_ALPHA := 0.8

var radius: float = 100.0
var ramp: StringName = &"forest"
var _progress: float = 0.0


func _ready() -> void:
	var tween := create_tween()
	tween.tween_method(_set_progress, 0.0, 1.0, GROW_TIME)
	tween.tween_callback(queue_free)


func _set_progress(value: float) -> void:
	_progress = value
	queue_redraw()


func _draw() -> void:
	# A full circle, the same shape as the area the pulse hits.
	var r := maxf(radius * _progress, 1.0)
	var alpha := START_ALPHA * (1.0 - _progress)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(Palette.OUTLINE, alpha), RING_WIDTH + Palette.OUTLINE_WIDTH, true)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(Palette.shade(ramp, 3), alpha), RING_WIDTH, true)
