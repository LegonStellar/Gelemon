class_name Palette
extends RefCounted
## Every colour in the game. Never write a raw Color(...) anywhere else; add it here.
## Ramps go dark -> light: [0] shadow, [1] base, [2] light, [3] highlight.

const OUTLINE := Color("1b1726")
const OUTLINE_WIDTH := 2.0
## Light comes from the top left (see ART.md).
const LIGHT_DIR := Vector2(-0.6, -0.8)

const RAMPS := {
	&"forest": [Color("2f5d3a"), Color("4f8a4b"), Color("86c06c"), Color("c8e6a0")],
	&"lagoon": [Color("1f4e6b"), Color("2f86a6"), Color("5cc3d6"), Color("b8eef0")],
	&"desert": [Color("7a4a26"), Color("c08040"), Color("e6b86a"), Color("f7e2a8")],
	&"volcano": [Color("5a1e22"), Color("a8382e"), Color("e8743b"), Color("ffc46b")],
	&"frost": [Color("3b4f7a"), Color("6f8fc4"), Color("a9c8ee"), Color("eef6ff")],
	&"rift": [Color("3a1f5c"), Color("6b3fa0"), Color("a874d6"), Color("e3c8ff")],
	&"stone": [Color("3d3a45"), Color("6b6675"), Color("9d98a6"), Color("d4d0da")],
	&"bloom": [Color("7a2a4f"), Color("c4497a"), Color("f08cb0"), Color("ffd6e6")],
}

const EYE_WHITE := Color("fbf8ef")
const EYE_PUPIL := Color("1b1726")

const UI_BG := Color("15131d")
const UI_PANEL := Color("242033")
const UI_TEXT := Color("f2eee6")
const UI_TEXT_DIM := Color("a39db3")
const UI_ACCENT := Color("ffcf5c")
const UI_GOOD := Color("7bd389")
const UI_BAD := Color("ef6f6c")
## Party HUD (P2-9): XP bar fill, the full-level bar, and the bar's empty trough.
const UI_XP_FILL := Color("5fc46a")
const UI_XP_MAX := Color("ffd23f")
const UI_XP_TROUGH := Color("1b1726")
## Completion bar (P4-6): fill below 100 % (the rift's prism light), and at 100 %.
const COMPLETION_FILL := Color("a874d6")
const COMPLETION_DONE := Color("ffd23f")
## Rarity colours, one per CreatureDef.Tier (common, uncommon, rare). Use rarity_color().
const RARITY_COMMON := Color("f2eee6")
const RARITY_UNCOMMON := Color("7bd389")
const RARITY_RARE := Color("ef6f6c")
## Rainbow badge on collection cards (P3-3): the arcs, outermost first.
const RAINBOW_BADGE := [Color("ef6f6c"), Color("ffcf5c"), Color("7bd389"), Color("6f8fc4")]
## Team screen (P3-3): a drop target being hovered, and a slot that is not bought yet.
## Rift drop icon (P4-11, MaterialView PRISM): the rainbow bands across the crystal, top first.
const PRISM_BANDS := [Color("ef6f6c"), Color("ffcf5c"), Color("7bd389"), Color("6f8fc4")]
const UI_DROP_HIGHLIGHT := Color("ffcf5c")
const UI_LOCKED := Color("322d45")

## Skill node outline by state (P3-9): cannot be afforded, can be afforded, at max rank.
const SKILL_OUTLINE_UNAFFORDABLE := Color("7d7889")
const SKILL_OUTLINE_AFFORDABLE := Color("4fd96a")
const SKILL_OUTLINE_MAXED := Color("ffc933")
## Skill node outline flash on a failed buy.
const SKILL_OUTLINE_BLINK := Color("ff3b3b")
## Skill node body (P4-10): each node is filled with this shade of its arm's area ramp
## (forest green, lagoon blue, desert sand, volcano red, frost ice, rift prism).
const SKILL_FILL_SHADE := 2
## Body of the skill tree's centre node, which belongs to no area.
const SKILL_CENTRE_FILL := Color("9d98a6")

## Enemy health bar fill by HP left.
const HEALTH_HIGH := Color("7bd389")
const HEALTH_MID := Color("ffd23f")
const HEALTH_LOW := Color("ef6f6c")
## Dark backing for HUD counters and toasts.
const UI_PANEL_ALPHA := Color(0.14, 0.125, 0.2, 0.8)


## Background colours for an arena (P2-11): flat bands from the dark top to the lighter
## bottom, derived from the area ramp and the outline colour.
const BACKGROUND_BANDS := 6


## Colour of background band `index` (0 = top) for an area ramp.
static func background_band(name: StringName, index: int) -> Color:
	var t := float(index) / float(maxi(BACKGROUND_BANDS - 1, 1))
	return OUTLINE.lerp(shade(name, 0), 0.55 + 0.35 * t)


## Slightly lighter colour for the background's pattern marks.
static func background_mark(name: StringName) -> Color:
	return OUTLINE.lerp(shade(name, 1), 0.45)


static func ramp(name: StringName) -> Array:
	return RAMPS.get(name, RAMPS[&"stone"])


static func shade(name: StringName, index: int) -> Color:
	var r := ramp(name)
	return r[clampi(index, 0, r.size() - 1)]


## Colour for a creature tier (CreatureDef.Tier): white, green, red.
static func rarity_color(tier: CreatureDef.Tier) -> Color:
	match tier:
		CreatureDef.Tier.UNCOMMON:
			return RARITY_UNCOMMON
		CreatureDef.Tier.RARE:
			return RARITY_RARE
		_:
			return RARITY_COMMON
