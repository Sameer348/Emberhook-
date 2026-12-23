// Test build that plays itself on a real device: flutter build apk -t tool/device_demo.dart
// Shows the hookshot and all three boss fights. Not part of the released app.
import 'dart:async';

import 'package:emberhook/audio.dart';
import 'package:emberhook/render/art.dart';
import 'package:emberhook/sim/game.dart';
import 'package:emberhook/sim/player.dart';
import 'package:emberhook/sim/world.dart';
import 'package:emberhook/store.dart';
import 'package:emberhook/ui/look.dart';
import 'package:emberhook/ui/play.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final app = App(await Store.open(), Audio(), await Art.load());
  await app.audio.init();
  runApp(MaterialApp(debugShowCheckedModeBanner: false, home: Demo(app)));
}

class Demo extends StatefulWidget {
  const Demo(this.app, {super.key});
  final App app;
  @override
  State<Demo> createState() => _DemoState();
}

class _DemoState extends State<Demo> {
  static const stops = [(72.0, 60.0), (57.0, 44.0), (134.0, 94.0), (152.0, 30.0)];
  final key = GlobalKey<PlayPageState>();
  late final Save save = Save(difficulty: Difficulty.story)..items = {for (final i in World().items) if (i.kind != Item.shard) i.id};
  int stop = -1, ticks = 0;

  @override
  void initState() {
    super.initState();
    Timer.periodic(const Duration(milliseconds: 16), (_) => _drive());
  }

  void _drive() {
    final s = key.currentState;
    if (s == null) return;
    final g = s.game, p = g.p, pad = s.pad;
    if (ticks++ % (60 * 14) == 0) {
      stop = (stop + 1) % stops.length;
      debugPrint('DEMO stop $stop bosses ${g.save.bosses} hp ${g.hp} deaths ${g.save.deaths}');
      p
        ..x = stops[stop].$1 * ts
        ..y = stops[stop].$2 * ts - Player.hh
        ..vx = 0
        ..vy = 0
        ..move = Move.free;
      g.hp = g.maxHp;
      s.scene.snap();
    }
    final b = g.boss;
    pad.jump = true;
    if (b == null) {
      pad.ax = 1;
      if (ticks % 40 == 0) pad.jumpHit = true;
      if (ticks % 40 == 18) pad.hookHit = true;
      return;
    }
    final dx = b.x - p.x, danger = b.act == BossDo.tell || b.act == BossDo.charge || b.act == BossDo.sweep;
    pad.ax = dx.abs() > 26 ? dx.sign : 0;
    pad.ay = b.y < p.y - 22 && dx.abs() < 24 ? -1 : 0;
    if (p.ground && (b.act == BossDo.charge || b.act == BossDo.sweep || b.y < p.y - 30)) pad.jumpHit = true;
    if (danger && dx.abs() < 60 && b.t > .3) pad.dashHit = true;
    if (g.slashT <= 0 && dx.abs() < 46) pad.slashHit = true;
  }

  @override
  Widget build(BuildContext context) => PlayPage(widget.app, save, key: key);
}
