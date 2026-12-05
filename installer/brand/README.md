# Installer logo (source)

The side panel of `wizard.ps1` and `uninstall-wizard.ps1` shows `$logoB64`: a transparent PNG, 336 x 200 px (shown at 168 x 100),
drawn on the dark panel (`#0F172A`). It is made from `installer-logo.svg` in this folder:

- `mark.svg`: the HRSystem mark (chosen 2026-12-05), the variant with the `#1E293B` square for dark backgrounds.
- `installer-logo.svg`: the mark + the wordmark "HRSystem" ("HR" Segoe UI Bold, white; "System" Segoe UI Semibold, `#94A3B8`),
  left-aligned, just above the "Instalimi" / "Çinstalimi" label of the panel.

To change it: edit `installer-logo.svg`, render it to PNG (336 x 200, transparent) with an SVG renderer that has the Segoe UI
fonts (e.g. `@resvg/resvg-js` in a temporary folder outside this repo, with `C:/Windows/Fonts/segoeuib.ttf` and `seguisb.ttf`),
and put the base64 of the PNG into `$logoB64` of both wizards. The files here are not part of the Setup zip (`scripts/pack.py`
packs a fixed list of installer files).

The wizards set no window or shortcut icon of their own (the Dashboard shortcut uses `shell32.dll,13`), so there is no `.ico`.
The company logo and icon chosen on page 3 of the wizard ("Biznesi") are a separate thing and work as before.
