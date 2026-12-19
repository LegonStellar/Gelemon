class_name CreatureRecipe
extends Resource
## How a creature is drawn in code. See ART.md for the rules every recipe follows.

enum BodyShape { BLOB, DROP, ORB, SPIKY, LONG }

@export var body_shape: BodyShape = BodyShape.BLOB
## Body radius in pixels before the size multiplier.
@export var size: float = 1.0
## Name of a colour ramp in Palette.RAMPS (4 shades, dark to light).
@export var ramp: StringName = &"forest"
@export_range(1, 3) var eye_count: int = 2
## Accessory ids drawn on top of the body, at most 2. Known: leaf, horns, flame, crystal, mushroom_cap, wings.
@export var accessories: Array[StringName] = []
