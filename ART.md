# Art rules

Gelemon is drawn in code, in one flat vector style. Outside files are allowed only for fonts and audio, and only with a clear free license and a credits entry.

## Style

- **Flat vector**, soft rounded shapes, fantasy creatures.
- **Outline**: `Palette.OUTLINE`, `Palette.OUTLINE_WIDTH` (2 px) on every shape.
- **Light from the top left** (`Palette.LIGHT_DIR`). One shadow and one highlight per shape. No gradients, except the rainbow effect.
- **Colours only from `scripts/style/palette.gd`.** Every area has a 4-shade ramp (shadow, base, light, highlight). Never write `Color(...)` or a hex value anywhere else. Need a new colour? Add it to Palette in the same pull request and explain why.
- **Creatures** come from a `CreatureRecipe`: body shape (10), size, ramp, an optional accent ramp, 1 to 3 eyes in one of 7 eye styles, a mouth, a marking (spots, stripes, belly, mask) and at most 3 accessories (P4-13 raised it from 2 so rares can look grander). `scripts/view/creature_view.gd` draws them. A new look = a new body shape or accessory added to the renderer, reused by many creatures.
- **Tiles** are isometric diamonds in the area ramp, same outline, a few decorations per area.
- **Rainbow** is one shared effect (hue cycle now, a shader in task P2-2) over any creature.
- **UI** uses `Palette.UI_*` colours and one font.
- Motion: squash-and-stretch wobble, short tweens (0.1 to 0.3 s). Nothing flashes more than 3 times per second.

## Outside files (fonts, sound, music)

Allowed licenses: CC0, CC-BY 4.0, SIL Open Font License, MIT. **Never** NC (non-commercial), ND (no derivatives), "free for personal use", or anything without a license.

Good sources: Google Fonts (OFL), Kenney.nl (CC0), OpenGameArt.org (check each file's license), sfxr/jsfxr (sounds you generate are yours).

## Credits workflow

1. Put the file in `assets/third_party/<source>/` with its license text next to it.
2. Add an entry to `assets/credits.json` under `assets`:
   ```json
   { "file": "assets/third_party/kenney/click.ogg", "title": "Click 1", "author": "Kenney",
     "source": "https://kenney.nl/assets/ui-audio", "license": "CC0 1.0", "changes": "none" }
   ```
3. `tests/test_credits.gd` fails if any file there has no entry.
4. `CREDITS.md` and the in-game credits screen (task P5-2) are generated from `credits.json`. The credits screen must also show Godot's license (`Engine.get_license_text()`).
