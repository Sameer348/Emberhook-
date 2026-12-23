import 'dart:convert';

import 'package:emberhook/sim/game.dart';
import 'package:emberhook/sim/player.dart';
import 'package:emberhook/sim/world.dart';
import 'package:flutter_test/flutter_test.dart';

int idOf(Item k) => World().items.firstWhere((i) => i.kind == k).id;

void run(Game g, double secs, [void Function(Pad)? act]) {
  final pad = Pad();
  for (var i = 0; i < secs * 60; i++) {
    act?.call(pad);
    g.step(pad);
    pad.clearEdges();
  }
}

void place(Game g, double tx, double ty) => g.p
  ..x = tx * ts
  ..y = ty * ts - Player.hh
  ..vx = 0
  ..vy = 0
  ..move = Move.free;

/// Simple fighter: walks to the boss, slashes, jumps and dashes away from danger.
void fight(Game g, Pad pad) {
  final b = g.boss;
  if (b == null) return;
  final dx = b.x - g.p.x, danger = b.act == BossDo.tell || b.act == BossDo.charge || b.act == BossDo.sweep;
  pad.ax = dx.abs() > 26 ? dx.sign : (danger ? -dx.sign : 0);
  pad.ay = b.y < g.p.y - 22 && dx.abs() < 24 ? -1 : 0;
  final wave = g.shots.any((s) => (s.x - g.p.x).abs() < 40 && (s.y - g.p.y).abs() < 40);
  pad.jumpHit = g.p.ground && (wave || b.act == BossDo.charge || b.act == BossDo.sweep || b.y < g.p.y - 30);
  pad.jump = true;
  pad.dashHit = danger && dx.abs() < 60 && b.t > .3;
  pad.slashHit = g.slashT <= 0 && dx.abs() < 46;
}

void main() {
  test('slash kills a crawler and embers mend health', () {
    final g = Game(Save());
    final e = g.foes.first;
    place(g, e.x / ts - 1.5, 60);
    g.p.face = 1;
    g.hp = 2;
    g.save.embers = 9;
    run(g, 2, (pad) => pad.slashHit = g.slashT <= 0);
    expect(g.save.kills, greaterThan(0));
    expect(g.hp, 3);
  });

  test('spikes cost one heart and return the player to safe ground', () {
    final g = Game(Save());
    place(g, 43.5, 60);
    run(g, .1);
    final full = g.hp;
    place(g, 46.5, 61.5);
    run(g, 1);
    expect(g.hp, full - 1);
    expect(g.body.hazard(g.p), isFalse);
    expect(g.p.x / ts, lessThan(45));
  });

  test('death returns to the last hearth with full health and keeps items', () {
    final g = Game(Save()..items = {idOf(Item.heart)});
    g.hp = 1;
    place(g, 46.5, 61.5);
    run(g, 2);
    expect(g.save.deaths, 1);
    expect(g.hp, 6);
    expect(g.save.items, {idOf(Item.heart)});
    expect((g.p.x - g.world.hearths[0].x).abs(), lessThan(4));
  });

  test('dash passes a curtain, walking does not', () {
    final save = Save()..items = {idOf(Item.dash)};
    final walk = Game(save);
    place(walk, 29.5, 63);
    run(walk, 1, (pad) => pad.ax = 1);
    expect(walk.p.x / ts, lessThan(31));
    final dash = Game(save);
    place(dash, 29.5, 63);
    run(dash, 1, (pad) => pad
      ..ax = 1
      ..dashHit = true);
    expect(dash.p.x / ts, greaterThan(32));
  });

  test('ember burst breaks cracks, and the save remembers them', () {
    final g = Game(Save()..items = {idOf(Item.ember)});
    place(g, 188.5, 60);
    run(g, .8, (pad) => pad.slash = true);
    run(g, .1);
    expect(g.world.at(191, 58), T.air);
    final back = Game(Save.fromJson(jsonDecode(jsonEncode(g.save.toJson())))!);
    expect(back.world.at(191, 58), T.air);
  });

  test('damaged saves are rejected instead of crashing', () {
    for (final bad in ['null', '{}', '[1]', '{"v":1,"difficulty":99}', '{"difficulty":0,"items":"x"}']) {
      expect(Save.fromJson(jsonDecode(bad)), isNull);
    }
  });

  test('hook strikes an enemy', () {
    final g = Game(Save());
    final e = g.foes.first;
    place(g, e.x / ts - 4, 60);
    g.p.face = 1;
    final hp = e.hp;
    run(g, .6, (pad) => pad
      ..ax = 1
      ..hookHit = true);
    expect(e.hp, lessThan(hp));
  });

  test('travel only works while resting and only to lit hearths', () {
    final g = Game(Save()..lit = {0, 1});
    expect(g.travel(1), isFalse);
    run(g, .1);
    expect(g.travel(2), isFalse);
    expect(g.travel(1), isTrue);
    expect(g.room.id, 3);
  });

  test('leaving is not possible until the last boss has fallen, so the ending always plays', () {
    final g = Game(Save());
    place(g, 150, 30);
    run(g, .2);
    g.boss!
      ..act = BossDo.dead
      ..t = 0;
    run(g, 2, (pad) => pad.ax = 1);
    expect(g.room.boss, 2);
    expect(g.ended, isFalse);
    run(g, 1);
    expect(g.ended, isTrue);
    expect(g.save.bosses, {2});
  });

  for (final (kind, x, y) in [(0, 57, 44), (1, 134, 94), (2, 152, 30)]) {
    test('boss $kind closes the gates, can be beaten, then opens them', () {
      final items = {if (kind > 0) idOf(Item.dash), if (kind > 1) idOf(Item.ember)};
      final g = Game(Save(difficulty: Difficulty.story)..items = items);
      final gate = World.gates[kind].last;
      var tries = 0;
      while (!g.save.bosses.contains(kind) && tries++ < 12) {
        place(g, x.toDouble(), y.toDouble());
        run(g, .3);
        expect(g.fighting, isTrue);
        expect(g.body.solid(gate.$1, gate.$2), isTrue);
        final pad = Pad();
        for (var i = 0; i < 60 * 90 && g.boss != null && g.save.deaths < tries; i++) {
          fight(g, pad);
          g.step(pad);
          pad.clearEdges();
          final r = g.room;
          expect(g.dying > 0 || r.boss == kind, isTrue, reason: 'left the arena');
        }
        run(g, 3);
      }
      printOnFailure('tries $tries deaths ${g.save.deaths}');
      expect(g.save.bosses, contains(kind));
      expect(g.body.solid(gate.$1, gate.$2), isFalse);
      expect(g.ended, kind == 2);
      // ignore: avoid_print
      print('boss $kind beaten by the bot after ${g.save.deaths} deaths');
    });
  }
}
