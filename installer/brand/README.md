# Installer logo (source)

- `mark.svg`: the HRSystem mark, white on a navy square (`#1B2B4B`); the same picture as `public/brand/mark.svg` of the dashboard.
- `installer-logo.svg`: the mark with the name "HR SYSTEM", white on the dark panel colour.

`wizard.ps1`, `uninstall-wizard.ps1` and `bootstrap/bootstrap.ps1` draw the mark themselves (`New-HrMark`) from the path in
`$HrMarkPath`: the `d` of the path in `mark.svg`, with the circle drawn apart. It is the logo beside the title and the window icon.
To change the logo: replace the path in `mark.svg`, in the three scripts and in the dashboard (`public/brand/`, `BRAND_SVG`).

The files here are not part of the Setup zip (`scripts/pack.py` packs a fixed list of installer files). The company logo and icon chosen
on the page "Biznesi" of the wizard are a separate thing.
