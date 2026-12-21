# BrushPad

Color pads for Rebelle: change a brush's water and opacity in one gesture instead of sliders, and recall a color / water / opacity preset in one click, with several pads per brush.

**Color carries water and opacity.**
In Rebelle, water and opacity are brush settings. In BrushPad, they belong to the color: clicking a pad is like loading your brush with a paint already mixed on the palette, color, water and opacity together.

There are two types of pads:
- A **Global** pad works with any brush: the same opaque, liquid blue, whatever the brush.
- A **Sticky** pad belongs to one brush: give it one or several colors, each with its own water and opacity.

Pads are optional: don't click one, and Rebelle works as usual.

BrushPad adds pads around Rebelle's brushes; it does not replace any of Rebelle's tools.
Rebelle is a painting application by Escape Motions (https://www.escapemotions.com), known for its realistic watercolor and wet media.
BrushPad is an independent project, not affiliated with or endorsed by Escape Motions.

## Requirements

- Windows.
- AutoHotkey v2.0.
- Rebelle 8 or Rebelle 7.
- UIA-v2 (`UIA.ahk`), in the `Lib` folder next to `BrushPad.ahk`.

## Rebelle setup

Three things to do in Rebelle: create a group in Favorites, add a shortcut, and keep a few panels visible. Details below.

First:
- **Favorites**: add a group named `Sticky` in the Favorite tab (exact name). BrushPad copies the pads' brushes there.
- **Shortcuts**:
  - `Ctrl+Backspace`: remove brush preset. It is not set by default: add it in Rebelle's shortcuts (or set another one both in Rebelle and in BrushPad, tray menu > Shortcuts...).
  - `Shift+B` (Favorites brushes): Rebelle's default, nothing to do. If you changed it in Rebelle, set the same one in BrushPad (tray menu > Shortcuts...).

Then, BrushPad works only if these panels are visible (docked or floating):
- **Brushes**: the brush lists and Favorites.
- **Properties**: water & opacity panel.
- **Color**: its **HEX field** must be visible, BrushPad reads and writes the color there.

## Concept

A quick and intuitive way to change the water and opacity of a brush, and leave the slider behind. The gesture mattered.
The feeling of picking paint from a palette: admittedly more a philosophy than a reality in BrushPad.

It started as an XY field (X = water, Y = opacity) where a dot is dragged, with a color band showing the color at its opacity across the screen. A color could already be remembered per brush: selecting the brush again in its list brought its color back.
Other features came next: pads built on Favorites, several colors per pad, and mixing two of them.


## Credits

Concept, UX and UI: salulum. The code is written by AIs. 
Third-party: UIA-v2 (c) 2023 Descolada, MIT License (`UIA-LICENSE.txt`); `SpectralMix.ahk` translates spectral.js (c) 2025 Ronald van Wijnen, MIT License (`spectral.js-LICENSE.txt`).
Rebelle is a trademark of Escape Motions. BrushPad is an independent project, not affiliated with or endorsed by Escape Motions.

## License

MIT, Copyright (c) 2026 salulum.
