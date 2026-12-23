# Emberhook: Pixel Metroidvania

![Emberhook feature graphic](store/feature-graphic-1024x500.png)

The fire was taken up the spire. You have a hook, a blade, and a long way to climb.

Emberhook is an original, offline pixel-art metroidvania for Android and iOS, made with Flutter. It has no ads, no purchases, no accounts, and it collects no data.

- **Website:** https://sameer348.github.io/Emberhook-/
- **Privacy Policy:** https://sameer348.github.io/Emberhook-/privacy.html
- **Terms of Service:** https://sameer348.github.io/Emberhook-/terms.html
- **Support:** https://github.com/Sameer348/Emberhook-/issues

## Screenshots

| | |
|---|---|
| ![Hookshot](store/ios-iphone-6.9/1-hook.png) | ![Rust Warden boss](store/ios-iphone-6.9/2-warden.png) |
| ![Swordplay](store/ios-iphone-6.9/3-fight.png) | ![Dash](store/ios-iphone-6.9/4-dash.png) |
| ![The Kindler](store/ios-iphone-6.9/5-kindler.png) | ![Lantern Rest](store/ios-iphone-6.9/6-hub.png) |
| ![Sluice Maw boss](store/ios-iphone-6.9/7-maw.png) | ![World map](store/ios-iphone-6.9/8-map.png) |

## The game

- Hookshot to rings and enemies, a directional blade, a dash, and a burst that breaks walls
- One connected world: 19 rooms in 3 areas, 10 memories, 4 heart cells
- 3 bosses, 3 difficulty levels, 2 endings
- A map with travel between lit hearths

| Action | Touch | Keyboard |
|---|---|---|
| Move and aim | Left stick | Arrows or WASD |
| Jump (or let go of a ring) | Arrow button | Space or K |
| Slash (hold for Ember Burst) | Sword button | J or Z |
| Hook | Hook button | L or X |
| Dash | Violet button | Shift or C |

## Build

```bash
flutter pub get
flutter test
flutter run --release
```

Release signing on Android reads `android/key.properties`, which is not in this repository.

| Path | What it is |
|---|---|
| `lib/sim` | World, physics, combat. Pure Dart, fixed 60 steps a second |
| `lib/render`, `lib/ui` | Drawing, menus, touch controls |
| `test/reach_test.dart` | Plays the real movement code through the world to prove everything can be reached and nothing traps the player |
| `tool/make_art.py`, `tool/make_audio.py` | Draw every sprite and synthesise every sound |
| `tool/shots_test.dart`, `tool/make_store_art.py` | Render the store images from the real game |
| `tool/make_site.py` | Builds the website in `docs` |
| `store` | Icon, feature graphic, screenshots and [listing text](store/listing.md) |

Application ID: `com.emberhook.metroidvania.pixelgame`

## Credits

Code, art, music and sound were made for this game. The Oswald font is used under the [SIL Open Font License](assets/fonts/OFL.txt).

Copyright 2026. All rights reserved.
