# طوكيو نيون — نسخة Godot 4.7

The full Godot 4.7 port of Tokyo Neon. The web version is `Game/index.html`.

## How to open it
1. Download [Godot 4.7 stable](https://godotengine.org/download).
2. Choose **Import**, select `project.godot` from this folder, then press **Run** (F5).

The first open takes a minute or two while Godot imports the models.

## What's included
- The full procedural Tokyo map, 10×10 blocks: Shibuya, Shinjuku, Akihabara, Harajuku, Ginza and the other districts, plus parks, a shrine, a stadium, a museum, the Skytree, a tower, a beach with a ferris wheel and pier, an airport, a railway, the sea and Mount Fuji.
- 7 playable characters (they unlock as the story progresses) and pedestrians, with animations: walk, run, jump and idle.
- Cars: all the web version's cars, plus motorbikes, a scooter and a plane you can fly. Driving physics, handbrake, drift and crashes.
- Traffic AI that follows the lanes, and pedestrians that run away from cars and get knocked down.
- 11 story missions with dialog, plus 8 side jobs: delivery, racing, chases, flying, escaping the police, collecting.
- Lojeh/Zigoon as a companion, a car dealer, a home, food, and money.
- A day/night cycle with a moving sun and moon, weather (clear, cloudy, rain with wet roads), neon lights, glow and fog.
- Keyboard, gamepad and touch controls (joystick and buttons), a minimap and a full map, and auto-save.
- Settings: graphics quality, weather, controls.

## Controls (keyboard)
| Key | Action |
|---|---|
| WASD / arrows | Move / drive |
| Shift | Run (on foot) / climb (plane) |
| Space | Jump / handbrake |
| F or Enter | Get in / out of a car |
| E | Talk / interact |
| M | Map |
| J | Side jobs |
| Esc | Pause |

## Exporting
`export_presets.cfg` has Windows, Linux, Web and Android presets. Install the export templates from inside Godot (Editor → Manage Export Templates), then use Project → Export.
On GitHub, `.github/workflows/godot.yml` builds all of them automatically.

## Folders
- `scripts/` holds all the code (GDScript):
  - `city.gd`: the city;
  - `player.gd`: the player;
  - `vehicle.gd`: cars;
  - `missions.gd`: missions;
  - `main.gd`: the game and its interface.
- `models/`: the 3D models (glb).
- `anims/`: animations baked by `scripts/bake_anims.gd`.
- `fonts/`: the Cairo font (OFL).
- `dev/`: test tools (they are not exported).
