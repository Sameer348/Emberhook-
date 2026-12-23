# Emberhook spec

Original offline pixel-art metroidvania for Android and iOS (landscape). Hookshot, slash, dash.

- One connected world: 3 areas, 19 rooms, 3 bosses, 10 memory shards, 4 heart cells, 2 endings.
- Abilities gate the world: Dash (after boss 1) passes violet curtains, Ember Burst (after boss 2) breaks cracked blocks.
- Difficulty: Story / Normal / Hard. Progress saved on the device at every hearth and pickup.
- No ads, no purchases, no accounts, no network, no data collected. In-app privacy policy and terms.
- `lib/sim` is pure Dart (no Flutter), fixed 60 Hz. `lib/render` draws it. `lib/ui` is menus and controls.
- Done means: the reachability test proves every pickup and boss can be reached, that the ability gates hold,
  and that no reachable spot traps the player; and the app has been played on a device or simulator.
