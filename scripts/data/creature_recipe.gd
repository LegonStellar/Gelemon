class_name CreatureRecipe
extends Resource
## How a creature is drawn in code. See ART.md for the rules every recipe follows.

## Appended only: the numbers are stored in .tres files.
enum BodyShape { BLOB, DROP, ORB, SPIKY, LONG, SERPENT, BIRD, QUAD, RAY, TOWER }
enum EyeStyle { ROUND, SLEEPY, ANGRY, CYCLOPS, BEADY, SPARKLE, HAPPY }
enum Mouth { NONE, SMILE, FANGS, BEAK, OPEN, TUSKS }
enum Marking { NONE, SPOTS, STRIPES, BELLY, MASK }

## Every accessory id CreatureView can draw.
const KNOWN_ACCESSORIES: Array[StringName] = [
	&"leaf", &"horns", &"flame", &"crystal", &"mushroom_cap", &"wings",
	&"tail", &"fins", &"spines", &"ears", &"antennae", &"antlers", &"feet",
]
const MAX_ACCESSORIES := 3

@export var body_shape: BodyShape = BodyShape.BLOB
## Body radius in pixels before the size multiplier.
@export var size: float = 1.0
## Name of a colour ramp in Palette.RAMPS (4 shades, dark to light).
@export var ramp: StringName = &"forest"
## Second ramp for markings and the new accessories (tail, fins, ears, ...). Empty = shades of `ramp`.
@export var accent_ramp: StringName = &""
@export_range(1, 3) var eye_count: int = 2
@export var eye_style: EyeStyle = EyeStyle.ROUND
@export var mouth: Mouth = Mouth.NONE
@export var marking: Marking = Marking.NONE
## Accessory ids drawn on top of the body, at most MAX_ACCESSORIES. See KNOWN_ACCESSORIES.
@export var accessories: Array[StringName] = []
