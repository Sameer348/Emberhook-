// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders real screens and real game states to PNG. Run: flutter test tool/shots_test.dart
// SHOTS=dir picks the folder, SHAPE=phone|ipad|play the size.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emberhook/audio.dart';
import 'package:emberhook/legal.dart';
import 'package:emberhook/render/art.dart';
import 'package:emberhook/sim/game.dart';
import 'package:emberhook/sim/player.dart';
import 'package:emberhook/sim/world.dart';
import 'package:emberhook/store.dart';
import 'package:emberhook/ui/look.dart';
import 'package:emberhook/ui/pages.dart';
import 'package:emberhook/ui/play.dart';
import 'package:emberhook/ui/title.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final dir = Platform.environment['SHOTS'] ?? 'build/shots';
final shape = Platform.environment['SHAPE'] ?? 'phone';

void main() {
  final (size, ratio) = switch (shape) {
    'ipad' => (const Size(1376, 1032), 2.0), // 2752x2064
    'play' => (const Size(960, 540), 2.0), // 1920x1080
    'small' => (const Size(568, 320), 2.0),
    _ => (const Size(956, 440), 3.0), // 2868x1320
  };

  testWidgets('shots', (t) async {
    t.view.physicalSize = size * ratio;
    t.view.devicePixelRatio = ratio;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'haptics': false});
    late App app;
    await t.runAsync(() async {
      final f = FontLoader('Oswald')
        ..addFont(rootBundle.load('assets/fonts/Oswald-Medium.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Oswald-SemiBold.ttf'));
      await f.load();
      final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      await (FontLoader('MaterialIcons')..addFont(icons.readAsBytes().then((b) => b.buffer.asByteData()))).load();
      app = App(await Store.open(), Audio(), await Art.load());
      Directory(dir).createSync(recursive: true);
    });
    final key = GlobalKey();
    Future<void> show(Widget w) async {
      await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Oswald'), home: w)));
      await t.pump(const Duration(milliseconds: 400));
    }

    Future<void> snap(String name) async {
      expect(t.takeException(), isNull, reason: name);
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
        img.dispose();
      });
    }

    int id(Item k) => World().items.firstWhere((i) => i.kind == k).id;
    Save save([Set<int> bosses = const {}]) => Save()
      ..items = {1, 2, id(Item.dash), id(Item.ember)}
      ..seen = {for (var i = 0; i < 16; i++) i}
      ..lit = {0, 1, 2, 3, 4, 5}
      ..embers = 6
      ..bosses = {...bosses};

    /// Puts the hero somewhere and plays [act] until the picture is right.
    Future<void> scene(String name, double tx, double ty, double secs, void Function(Game, Pad, double) act, {Set<int> bosses = const {}, bool Function(Game)? until, int face = 1, bool toast = false}) async {
      await show(PlayPage(app, save(bosses), key: UniqueKey()));
      final s = t.state<PlayPageState>(find.byType(PlayPage)), g = s.game;
      g.p
        ..x = tx * ts
        ..y = ty * ts - Player.hh
        ..face = face
        ..ground = true;
      g.visit = 3;
      s.scene.snap();
      s.advance(1 / 60);
      g.visit = 3;
      for (var i = 0; i < secs * 60; i++) {
        act(g, s.pad, i / 60);
        s.advance(1 / 60);
        if (until != null && until(g)) break;
      }
      if (!toast) g.toast = null;
      await t.pump();
      await snap(name);
    }

    await show(TitlePage(app));
    await snap('title');
    if (Platform.environment['ONLY'] == 'title') return;

    await scene('hook', 73, 60, 3, (g, p, s) {
      p.ax = .8;
      p.jumpHit = s < .02;
      p.jump = true;
      p.hookHit = s > .3 && s < .33;
    }, until: (g) => g.p.move == Move.zip && g.p.x > 78 * ts);
    await scene('fight', 30.5, 60, 2, (g, p, s) {
      p.ax = (g.foes.first.x - g.p.x).abs() > 32 ? (g.foes.first.x - g.p.x).sign : 0;
      p.slashHit = p.ax == 0;
    }, until: (g) => g.slashT > 0 && g.slashT < .2);
    await scene('hub', 172, 60, 1, (g, p, s) {});
    await scene('warden', 52, 44, 8, (g, p, s) {}, until: (g) {
      g.hp = g.maxHp;
      return g.boss!.act == BossDo.leap && g.boss!.vy > -120 && g.boss!.vy < 60;
    });
    await scene('dash', 137, 78, 2, (g, p, s) {
      p.ax = -1;
      p.dashHit = g.p.x < 134.6 * ts;
    }, until: (g) => g.p.x < 132.6 * ts, face: -1);
    await scene('pipes', 107.5, 78, 2.4, (g, p, s) {
      p.ax = -.7;
      p.ay = -.7;
      p.hookHit = s > .5 && s < .52;
      g.hp = g.maxHp;
    }, until: (g) => g.p.move == Move.hang, face: -1);
    await scene('cistern', 26, 78, 6, (g, p, s) => p.hookHit = s < .02, until: (g) => g.p.move == Move.hang, face: -1);
    await scene('maw', 146, 94, 14, (g, p, s) => g.hp = g.maxHp, until: (g) => g.shots.length > 7 && g.shots.last.age > .42);
    await scene('spire', 247, 39, 2, (g, p, s) => p.slash = s > .5, until: (g) => g.charge > .7, face: -1);
    await scene('kindler', 147, 30, 14, (g, p, s) => g.hp = g.maxHp, until: (g) => g.shots.any((s) => s.kind == ShotKind.pillar && s.age > .85));
    await scene('item', 226.5, 30, .4, (g, p, s) {});

    final g = Game(save())..resting = true;
    await show(MapPage(g));
    await snap('map');
    await show(SettingsPage(app));
    await snap('settings');
    await show(const LegalPage('Privacy Policy', privacyText, privacyUrl));
    await snap('privacy');
    await show(EndingPage(app, g));
    await snap('ending');
  });
}
