class_name DecorProp
extends Node2D
## One solid (tall) prop. A node of its own so it can sit under the y-sorted Arena Props
## node and sort by height with enemies and team units. Drawing is ArenaDecor's.
## The node's position is the bottom of the prop's shadow (ArenaDecor.ground_offset), the
## same ground point creatures sort by; the prop is drawn from its base point above it.

var _decor: ArenaDecor
var _kind: ArenaDecor.Kind
var _variant: int = 0


func setup(decor: ArenaDecor, kind: ArenaDecor.Kind, variant: int) -> void:
	_decor = decor
	_kind = kind
	_variant = variant


## The prop's base point (where ArenaDecor places and draws it), in world space.
func base_position() -> Vector2:
	return global_position - ArenaDecor.ground_offset(_kind, _variant)


func _draw() -> void:
	if _decor != null:
		_decor.draw_prop(self, _kind, -ArenaDecor.ground_offset(_kind, _variant), _variant)
