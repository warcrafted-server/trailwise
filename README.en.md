# Trailwise

An addon exclusive to **WoW Forever** that walks you from place to place over the actual terrain: it goes around mountains and walls, uses roads and bridges, and crosses water where the swim is short. Author: WarCrafted. [Versión en español](README.md)

## What it does

- **An arrow** to the next turn of the path, not straight at the destination, with the walking distance and the time to get there.
- **The path drawn** on the world map and the minimap.
- **It adapts** when you wander off: it never sends you back to rejoin the line.
- **Quest route:** it sorts your quests into a short round and takes you from one to the next, with a bar, a list you can reorder and the same numbers on the map. The game's quest log is enough; with Questie it knows every spot.
- **Waypoints** with Alt+click on the map. They are kept between sessions.
- **Share what you discover:** it notes down the quest spots its map is still missing and, if you want, you send them from your browser. Only quests and coordinates, nothing about your character.
- **Works with other addons:** without TomTom, addons that set TomTom waypoints (such as Questie) set them in Trailwise. If you have TomTom, Trailwise walks you to whatever its arrow points at.

Illustrated guide: <https://campfire.techmarc.es/trailwise>

## Requirements

- WoW Forever (`_forever_` client, Interface 16001). No other addon is needed.

## Installation

From the CurseForge app. By hand: unzip into `World of Warcraft/_forever_/Interface/AddOns/`. You should get five folders: `Trailwise` and its four maps (`Trailwise_0`, `Trailwise_1`, `Trailwise_2991` and `Trailwise_2995`). Each map loads only when needed.

## Usage

| Where | What it does |
|---|---|
| Click the minimap button | Menu: quest route, sharing, remove waypoints, guide and options |
| Mouse over the route bar | The next stops |
| Click the bar | The whole list: drag to reorder, right-click to go there first |
| Alt+click on the map | Sets a waypoint |
| Click a waypoint on the map | Go to it. Right-click removes it |
| Ctrl+drag the arrow or the bar | Moves it. Right-click the arrow: removes the current waypoint |

Commands are only a shortcut:

| Command | What it does |
|---|---|
| `/way 45.2 61.8 name` | Sets a waypoint in your zone and takes you there |
| `/way clear` | Removes every waypoint |
| `/trailwise` | Opens the options |
| `/trailwise help` | Address of the illustrated guide |
| `/trailwise share` | Link with the quest spots you have discovered |

With TomTom installed, waypoints are set and removed in TomTom. You will see both arrows; TomTom's can be turned off in its options.

## Languages

English and Spanish.

## Development

```
pip install lupa
python tests/run.py              # every test, on the real maps
python tools/enlazar.py dev      # links the repository into AddOns
python tools/empaquetar.py       # builds the ZIP in dist/
```

How it works and how the maps are generated: [docs/DATOS.md](docs/DATOS.md) (Spanish). Using it from another addon: [docs/API.md](docs/API.md) (Spanish).

## Changes

See the [CHANGELOG](CHANGELOG.md).

## Credits and license

**Trailwise** is developed and maintained by **WarCrafted**.
Copyright (C) 2026 WarCrafted.

Licensed under [WNCL-TP-1.0](LICENSE): free to use, study, modify and share for non-commercial purposes. Selling or any commercial use requires written permission. It covers only original material; third-party components keep their own licenses.

Copies and forks must keep this attribution and link to https://github.com/warcrafted-server/trailwise.

### Third-party material

The maps (`Maps/`) are computed from the terrain of World of Warcraft, and place names come from the game: World of Warcraft data (c) Blizzard Entertainment. This project is not affiliated with Blizzard.

It contains no code from other addons. The tools that generate the maps use npm libraries (`recast-navigation` and `@rhyster/wow-casc-dbc`, both MIT) that are not included here.
