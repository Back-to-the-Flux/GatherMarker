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
- **Icons**: a picture for each kind of thing (skull, chest, sack, star, leaf, flower, berries,
  crystal, log, bone, rubble, fish, beetle), each on a dark badge in its category colour. Simple
  coloured shapes are available instead.
- **Labels**: optional name and distance under nearby markers, for example "Greenwarish 12m".
- Seeker's Tokens have their own, longer range (100 m by default), since they're often on rooftops.
- Read-only: the mod never changes anything in the game, it only looks.

Random plant and ore spots are labelled "Plant" or "Ore": the game only decides what they give when
you harvest them.

## Requirements

- [REFramework](https://github.com/praydog/REFramework)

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
| What to Mark | Each category on or off, with its own colour; All On / All Off; Seeker's Token range | All on, tokens 100 m |
| Marker Appearance | Detailed Icons, Marker Size, Scale With Distance, Height Above Object, Marker Range | Icons on, 7 px, 40 m |
| Labels | Show Names, Show Distance, Label Range | Both on, 15 m |
| Behaviour | Hide While Menus Are Open, Show Spots Still Loading, Scan Interval, Rescan Now | Hide on, 2 s |

**Enabled** turns all markers off, and the line next to it shows what's nearby. Markers are hidden
while game menus are open, and also while the REFramework menu itself is open, so close it (Insert)
to see them. Settings are saved to `reframework\data\GatherMarker.json`.

Dragon's Dogma 2 is a game by Capcom. This mod is not affiliated with Capcom.
