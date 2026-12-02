# GatherMarker

Part of the **Hoarder Deluxe** collection of Dragon's Dogma 2 mods (REFramework Lua).

GatherMarker puts a small icon over everything worth picking up near you: unlooted enemy corpses,
unopened chests, loose items, Seeker's Tokens and gathering spots that still have harvests left.
Each marker disappears as soon as you loot, open or harvest it.

## Features

- **Loot**: enemy corpses you haven't searched, unopened chests (including fancy, ornate, frozen and
  Sphinx chests), loose items on tables, shelves and floors (labelled with their real item name), and
  Seeker's Tokens you haven't collected.
- **Gathering**: herbs, flowers, fruit, Harspud, ore and crystals, bark, bones, debris, fishing spots
  and golden trove beetles, but only while they still have harvests left.
- **Icons**: a picture for each kind of thing (skull, chest, sack, coin, herbs, flower, grapes,
  crystal, log, bones, rubble, fish, beetle). With the optional REFramework Direct2D plugin these are
  image icons in three styles: **Tinted** (just the picture, in the category's colour), **Plain**
  (just the picture, in parchment gold) or **Framed** (parchment picture on a dark plate rimmed in
  the category's colour). Seeker's Tokens are larger and glow. Without the plugin the built-in drawn
  icons are used; simple coloured shapes are available too.
- **Fade**: each category can fade out toward the edge of its range, so distant markers stay
  out of the way, or stay fully solid. Seeker's Tokens are solid by default. By default markers
  fade in from nothing at the edge of the range, on an eased curve, instead of popping in. The distance
  within which they are full size, their maximum opacity and the curve are adjustable.
- **Labels**: optional name and distance under nearby markers, for example "Greenwarish 12m".
- Seeker's Tokens have their own, longer range (100 m by default), since they're often on rooftops.
- Read-only: the mod never changes anything in the game, it only looks.

Random plant and ore spots are labelled "Plant" or "Ore": the game only decides what they give when
you harvest them.

## Requirements

- [REFramework](https://github.com/praydog/REFramework)
- Optional, for the image icons: [REFramework Direct2D](https://github.com/cursey/reframework-d2d)
  1.4.0 or newer. Without it the mod works as before with its built-in icons. If image markers trail
  behind the camera at high frame rates, raise **Max Update Rate** under **REFramework D2D** in the
  REFramework menu.

## Install

**With a mod manager**

1. Download `GatherMarker-vX.Y.Z.zip` from [Releases](../../releases/latest).
2. Add the zip (don't unpack it) to any Dragon's Dogma 2 mod manager that installs REFramework
   script mods. The zip has `modinfo.ini` and `reframework` at its root.
3. Enable **Hoarder Deluxe - GatherMarker**.

To update, replace the old version with the new zip.

**By hand**

Unpack the zip and copy its `reframework` folder into the game folder (next to `DD2.exe`).

## Settings

Open the REFramework menu (Insert) and expand **Hoarder Deluxe: GatherMarker** under Script Generated UI.

| Section | Options | Default |
|---|---|---|
| What to Mark | Marker Range; Seeker's Token range; each category on or off, with its own colour and Fade; All On / All Off | 40 m, tokens 100 m, all on, Fade on except tokens |
| Marker Appearance | Image Icons (Tinted / Plain / Framed), Detailed Icons, Marker Size, Scale With Distance, Height Above Object, Fully Visible Within, Max Opacity, Faintest, Fade Curve | Tinted image icons, 10 px, full within 15 m, 0.85, 0, 4.0 |
| Labels | Show Names, Show Distance, Label Range | Both on, 15 m |
| Behaviour | Hide While Menus Are Open, Show Spots Still Loading, Scan Interval, Rescan Now | Hide on, 2 s |

**Enabled** turns all markers off, and the line next to it shows what's nearby. Markers are hidden
while game menus are open, and also while the REFramework menu itself is open, so close it (Insert)
to see them. Settings are saved to `reframework\data\GatherMarker.json`.

## Credits

Image icons are adapted (recoloured, outlined and resized) from icons made by Lorc and Delapouite,
available on <https://game-icons.net>, licensed under
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The full list is in
`reframework/images/GatherMarker/CREDITS.txt`. They are built by the script in `tools/`
(`npm install`, then `npm run build`); swap an icon by editing `tools/icons.json` and running
`npm run fetch`.

Dragon's Dogma 2 is a game by Capcom. This mod is not affiliated with Capcom.
