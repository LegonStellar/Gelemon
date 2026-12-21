# itch.io page draft (not published)

Publishing waits for the designer. Everything below is a draft to review. Names and prices are placeholders.

## Page settings

- **Title:** Gelemon
- **Short description:** An active incremental creature collector. Fight, collect materials, grow your team and hunt rainbow creatures.
- **Kind of project:** HTML (web build, playable in browser) plus a downloadable Windows build.
- **Price:** free, no monetization (DESIGN.md, Platform and business).
- **Genre:** Role Playing / Simulation. **Tags:** incremental, idle, creature-collector, clicker, pixel-free, singleplayer.
- **Controls:** mouse and keyboard.
- **Embed options (web):** viewport 1280 x 720, click to launch in fullscreen, enable the fullscreen button. SharedArrayBuffer support is off (the web preset has threads off), so no extra header setup is needed.
- **Cover / screenshots:** to be taken from a running build by the designer (arena, skill tree, team, rainbow creature).

## Description

Gelemon is an active incremental creature collector. Move through the arena, defeat wild creatures and gather materials. Spend them in a big skill tree to unlock new areas, new creatures and stronger upgrades.

- Six areas, each with seven creatures and three materials to collect.
- Build a team of creatures; support (BUFF) creatures boost the rest.
- Every creature has a rare rainbow look. Hunt them all in the rift.
- A skill tree that grows outward from the start; plan your route.
- Your progress saves automatically.

Everything you see is drawn in code. Sound and music are open-licensed; see the in-game Credits screen.

## Build and upload

1. Install Godot 4.8 export templates (Editor, Manage Export Templates).
2. Windows: `"$GODOT_BIN" --headless --path . --export-release "Windows Desktop"` writes `build/windows/Gelemon.exe` (the pck is embedded). Zip it.
3. Web: `"$GODOT_BIN" --headless --path . --export-release "Web"` writes `build/web/`. Zip the contents of that folder (`index.html` at the zip root) and upload as an HTML5 project.
4. `build/` is git-ignored.

## Notes

- The Quit button is hidden in the web build.
- Saves in the browser live in IndexedDB; clearing site data erases them.
- Windows builds are unsigned, so SmartScreen may warn on first run.
