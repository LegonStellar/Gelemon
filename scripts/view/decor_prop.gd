class_name DecorProp
extends Node2D
## One solid (tall) prop. A node of its own so it can sit under the y-sorted Arena Props
## node and sort by height with enemies and team units. Drawing is ArenaDecor's.

var _decor: ArenaDecor
var _kind: ArenaDecor.Kind
var _variant: int = 0


func setup(decor: ArenaDecor, kind: ArenaDecor.Kind, variant: int) -> void:
	_decor = decor
	_kind = kind
	_variant = variant


func _draw() -> void:
	if _decor != null:
		_decor.draw_prop(self, _kind, Vector2.ZERO, _variant)
