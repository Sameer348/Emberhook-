import 'package:emberhook/audio.dart';
import 'package:emberhook/legal.dart';
import 'package:emberhook/render/art.dart';
import 'package:emberhook/sim/game.dart';
import 'package:emberhook/sim/player.dart';
import 'package:emberhook/store.dart';
import 'package:emberhook/ui/look.dart';
import 'package:emberhook/ui/play.dart';
import 'package:emberhook/ui/title.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late App app;
  Future<void> open(WidgetTester t, Size size, {double text = 1, Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.runAsync(() async => app = App(await Store.open(), Audio(), await Art.load()));
    await t.pumpWidget(MaterialApp(home: TitlePage(app)));
    await t.pump(const Duration(milliseconds: 300));
  }

  Future<void> tap(WidgetTester t, String s) async {
    if (find.text(s).evaluate().isEmpty) await t.scrollUntilVisible(find.text(s), 120, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.text(s));
    await t.pump();
    await t.tap(find.text(s));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  for (final (name, size, text) in [('small phone, large text', const Size(568, 320), 1.6), ('phone', const Size(956, 440), 1.0), ('tablet', const Size(1376, 1032), 1.0)]) {
    testWidgets('$name: new game, play with touch, pause, map, settings, privacy, quit, continue', (t) async {
      await open(t, size, text: text);
      expect(find.text('Continue'), findsNothing);
      await tap(t, 'New game');
      await tap(t, 'Story');
      final s = t.state<PlayPageState>(find.byType(PlayPage));
      expect(s.game.maxHp, 8);
      final x = s.game.p.x;
      final stick = await t.startGesture(Offset(90, size.height - 80));
      await stick.moveBy(const Offset(45, 0));
      final jump = await t.startGesture(Offset(size.width - 60, size.height - 60));
      var rose = false;
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 16));
        rose |= s.game.p.vy < 0;
      }
      await jump.up();
      await stick.up();
      expect(s.game.p.x, greaterThan(x + 30));
      expect(rose, isTrue);
      expect(s.pad.ax, 0);

      await t.tap(find.byTooltip('Pause'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final frozen = s.game.save.time;
      await t.pump(const Duration(seconds: 1));
      expect(s.game.save.time, frozen);
      await tap(t, 'Settings');
      await tap(t, 'Privacy Policy');
      expect(find.text('The short version'), findsOneWidget);
      await t.scrollUntilVisible(find.text(privacyUrl), 200, scrollable: find.byType(Scrollable).last);
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byTooltip('Back').last);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }
      await tap(t, 'Save and quit');
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Continue'), findsOneWidget);
      await tap(t, 'Continue');
      expect(t.state<PlayPageState>(find.byType(PlayPage)).game.save.difficulty, Difficulty.story);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('starting over asks before erasing progress', (t) async {
    await open(t, const Size(956, 440));
    await app.store.write(Save()..deaths = 3);
    await t.pumpWidget(MaterialApp(key: UniqueKey(), home: TitlePage(app)));
    await t.pump();
    await tap(t, 'New game');
    await tap(t, 'Normal');
    await tap(t, 'Keep my progress');
    expect(app.store.load()!.deaths, 3);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a corrupt save does not stop the app', (t) async {
    await open(t, const Size(956, 440), prefs: {'save': '{broken'});
    expect(find.text('New game'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  test('a press during hit-stop is not lost', () {
    final g = Game(Save())..freeze = .05;
    final pad = Pad()..jumpHit = true;
    g.step(pad);
    expect(pad.jumpHit, isTrue);
  });
}
