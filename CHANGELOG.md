# Changelog

Each `## X.Y.Z` section becomes that version's GitHub release description.

## 1.1.0

- New image icons themed to the game's UI, in three styles: Tinted (the picture in the category's colour), Plain (parchment gold) and Framed (on a dark plate rimmed in the category's colour). Needs the optional REFramework Direct2D plugin (1.4.0 or newer); without it the built-in icons are used as before.
- Chests and Seeker's Tokens get picture icons too (image icons only).
- Fade: each category can fade out toward the edge of its range or stay solid. On by default for everything except Seeker's Tokens. Markers fade in from nothing on an eased curve instead of popping in. Fully Visible Within sets the distance inside which markers are full size and at full strength; Max Opacity, Faintest and Fade Curve tune the rest.
- New Image Icons option under Marker Appearance to switch back to the built-in icons.
- Icon credits: Lorc and Delapouite, game-icons.net, CC BY 3.0.

## 1.0.1

- Updates through Cranky ModManager: modinfo.ini now names this GitHub repository.

## 1.0.0

- First public release.
- Marks unlooted corpses, unopened chests, loose items (with their real names) and Seeker's Tokens.
- Marks plants, ore and other gathering spots that still have harvests left.
- Icons per kind of thing, optional name and distance labels, settings in the REFramework menu.
