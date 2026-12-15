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

### The big update
- **Phone** (top button or P): taxi, delivery, side jobs, call your car, properties, achievements, stats, radio, camera, what's new.
- **Taxi and delivery shifts**:
  - Taxi: pick up passengers waiting on the pavement and drop them off before the timer runs out. Faster trips earn bigger tips.
  - Delivery: collect orders from ramen shops, cafés and konbinis and deliver them by scooter.
- **Neon Garage** (next to the petrol station):
  - 3 engine stages and nitro (Shift / N).
  - 7 paint colours and 5 underglow colours.
  - Repairs.
- **Properties**: 6 places for sale around the city, each paying an income every in-game day.
- **30 lucky cats**: golden maneki-neko hidden all over Tokyo. There is a bonus for every 10 you find, and they show on the radar when you are close.
- **22 achievements**, each with a money reward.
- **Car radio**: 3 stations.
  - Neon FM (synthwave).
  - Tokyo Lo-Fi.
  - Cairo Beat (electro shaabi on a maqsum rhythm).
  - R, or the "راديو" button, changes station.
- **Photo mode** (K): free camera, filters, time of day and saving the photo.
- **Daily reward** that grows with each day in a row.
- **Chapter 4 – ليالي الياكوزا (Yakuza Nights)**: 5 new missions after the wedding.

### Driving & touch update
- **New driving model**:
  - 5-speed automatic gearbox with an RPM gauge and shift cuts; reverse.
  - Drive layouts per car: rear-wheel drive kicks the tail out under power (Phoenix), all-wheel drive stays planted (Hazer), front-wheel drive pushes wide.
  - Surfaces matter: road, pavement, grass, sand and car-park lots change grip and drag.
  - Counter-steer assist for the player, and the tail breaks loose with steering lock, speed, throttle, trail-braking, rain and off-road.
- **Drift scoring**: slide angle × speed builds a multiplier (up to ×6); banked on exit for score + money.
- Tyre marks on the asphalt, dust off-road, smoke, and headlights at night.
- **Cameras**: V cycles chase / far / bonnet (hood); B looks back; H horn (AI traffic reacts); L headlights.
- **Touch controls v2** (`scripts/touch_ui.gd`):
  - Shaped, colour-coded buttons with icons drawn in code: diamond (jump), pill (run), hexagon (fire, drift), pedals (gas/brake), trapezoid, skewed and pentagon pads, arrow pads, octagon.
  - Steering wheel, arrow pads or floating stick for cars (Settings); a D-pad cross for the plane.
  - Size, opacity and haptics sliders in Settings; layouts keep clear of the HUD.
- **Street events** (Phone → سباقات): 3 time-trial races with bronze/silver/gold medals, a drift attack, and 14 speed cameras around the city.
- **Neon Garage**: tyres, brakes and suspension (3 stages each) that really change handling.
- **Chapter 5 – ملوك الأسفلت (Asphalt Kings)**: 5 driving missions (incl. a new drift mission type) after chapter 4.
- 27 achievements.

## Controls (keyboard)
| Key | Action |
|---|---|
| WASD / arrows | Move / drive |
| Shift | Run (on foot) / climb (plane) |
| Space | Jump / handbrake (drift) |
| F or Enter | Get in / out of a car |
| E | Talk / interact |
| M | Map |
| J | Side jobs |
| P | Phone |
| K | Photo mode |
| Shift / N | Nitro (in a car) |
| R | Radio (in a car) |
| V | Camera: chase / far / bonnet |
| B | Look back (hold) |
| H | Horn |
| L | Headlights |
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
  - `main.gd`: the game and its interface;
  - `extras.gd`: the phone, taxi/delivery, garage, properties, cats, achievements, radio and photo mode;
  - `races.gd`: time-trial races, drift attack and speed cameras;
  - `touch_ui.gd`: the phone touch controls.
- `music/`: the radio stations (generated with `dev/radio_gen.py`).
- `models/`: the 3D models (glb).
- `anims/`: animations baked by `scripts/bake_anims.gd`.
- `fonts/`: the Cairo font (OFL).
- `dev/`: test tools (they are not exported).

## Performance & look update
- Distance culling (visibility ranges) for peds, cars, props, trees, signs and lucky cats; scaled by the quality setting (`Chars.VR_K`).
- Car models are baked into one mesh per material at load (cached per model); wheels stay separate.
- Interiors only render while you're inside; lamp poles use 8-sided cylinders; mesh LOD threshold rises on mid/low.
- Result (high, home street): 2494 → ~900 draw calls, 3.36M → 0.6M triangles. Low: 1233 → ~545 draws, 725k → 142k triangles.
- AgX tonemapping + colour adjustment, darker/less purple night ambient, slightly wet roads at night, detailed shop windows.
- Driving camera looks ahead at speed; smoother on-foot acceleration; touch stick pushed fully = run; key hints fade after a few seconds.
- `dev/t_perf.tscn` prints draws/objects/triangles at fixed spots (env `Q`, `TAG`); `dev/t_tris.tscn` breaks triangles down by node.

## Voice-over & lip sync
- Every dialog line is voiced (459 clips in `voice/`, ~9 MB). Each character has its own neural voice:
  Zigoon = Egyptian male (Shakir), Lojeh = Egyptian female (Salma), Ken = Lebanese male, Grandpa Hassan = older/deeper,
  Tanaka = Jordanian, Karim = Syrian, Yuki = Lebanese female. Lines that say the player's name exist once per name.
- Clips are keyed by `md5(voice_id + "|" + final text)`; regenerate after changing dialog with
  `godot --headless --path . res://dev/dump_lines.tscn` then `python3 dev/voice_gen.py /tmp/lines.json`.
- `voice/env.json` holds each clip's loudness at 30 Hz; `scripts/jaw_mod.gd` (a SkeletonModifier3D) opens the
  speaker's jaw with it (Lojeh/Zigoon have jaw bones; other rigs get a small head nod). Volume: Settings → صوت الكلام.
- A talk line advances when its clip ends (plus a short pause); skip still works at any time.
- `dev/t_play.tscn` plays the whole campaign from a new game (talk → skip → do the objective) and prints PASS/FAIL per mission.

## Ads (Android, AdMob banner)
- Plugin: `addons/admob` (poingstudios/godot-admob-plugin v5.1.0, Android binaries only; iOS disabled).
- `scripts/ads.gd` (autoload `Ads`): bottom banner, Android only, no-op elsewhere. Hidden in menus, dialogs, photo mode, death screen and interiors.
- `LIVE=false` uses Google's test banner. CI flips it to `true` only for the Play `.aab` (`build/android/TokyoNeon.aab`); the itch/GitHub APK keeps test ads.
- Interstitial (after every 2nd finished mission, max once per 4 min) uses the same LIVE flag.
- Rewarded ad: phone app "هدية" (+¥3,000), only shown when an ad is loaded.
- App-open ad: only when returning to the game after 60 s or more away (not on cold start), shared 4-min cooldown with the interstitial.
- App ID is in `project.godot` (`[admob]`); banner unit ID is in `ads.gd`.
- Never tap your own live ads; add your device as an AdMob test device.
- Play uploads need a stable key: set repo secrets `ANDROID_KEYSTORE_B64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`. Without them CI signs with a throwaway key.
