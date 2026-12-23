// Plays the real movement code through the whole world to prove it can be finished.
import 'dart:collection';

import 'package:emberhook/sim/player.dart';
import 'package:emberhook/sim/world.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Act = ({double ax, double ay, bool jump, bool hook, bool dash});

const acts = <Act>[
  (ax: 0, ay: 0, jump: false, hook: false, dash: false),
  (ax: 1, ay: 0, jump: false, hook: false, dash: false),
  (ax: -1, ay: 0, jump: false, hook: false, dash: false),
  (ax: 1, ay: 0, jump: true, hook: false, dash: false),
  (ax: -1, ay: 0, jump: true, hook: false, dash: false),
  (ax: 0, ay: 0, jump: true, hook: false, dash: false),
  (ax: 0, ay: 1, jump: true, hook: false, dash: false),
  (ax: .7, ay: -.7, jump: false, hook: true, dash: false),
  (ax: -.7, ay: -.7, jump: false, hook: true, dash: false),
  (ax: 0, ay: -1, jump: false, hook: true, dash: false),
  (ax: 1, ay: 0, jump: false, hook: false, dash: true),
  (ax: -1, ay: 0, jump: false, hook: false, dash: true),
];

class Reach {
  Reach({required bool dash, required bool ember}) {
    final w = World();
    final body = Body(w);
    if (ember) {
      for (var i = 0; i < w.tiles.length; i++) {
        if (w.tiles[i] == T.crack) w.tiles[i] = T.air;
      }
    }
    final h = w.hearths.first;
    final start = Player(h.x, h.y - Player.hh)
      ..ground = true
      ..canDash = dash;
    final seen = <int, int>{key(start): 0};
    final queue = Queue.of([start]);
    nodes.add(start);
    back.add([]);
    final pad = Pad();
    while (queue.isNotEmpty) {
      final from = queue.removeFirst();
      final id = seen[key(from)]!;
      for (final a in acts) {
        if (a.dash && !dash) continue;
        final p = from.clone();
        var dead = false;
        for (var i = 0; i < 6 && !dead; i++) {
          pad
            ..ax = a.ax
            ..ay = a.ay
            ..jump = a.jump || p.vy < 0 // hold to full height once rising
            ..jumpHit = a.jump && i == 0
            ..hookHit = a.hook && i == 0
            ..dashHit = a.dash && i == 0;
          body.step(p, pad, 1 / 60);
          dead = body.hazard(p);
        }
        if (dead) continue;
        final k = key(p);
        var to = seen[k];
        if (to == null) {
          to = nodes.length;
          seen[k] = to;
          nodes.add(p);
          back.add([]);
          queue.add(p);
        }
        back[to].add(id);
      }
    }
    items = {
      for (final it in w.items)
        if (nodes.any((p) => (p.x - it.x).abs() < 12 && (p.y - it.y).abs() < 14)) it.id,
    };
    // Every resting place must have a way back to the first hearth.
    final ok = List.filled(nodes.length, false);
    final todo = <int>[];
    for (var i = 0; i < nodes.length; i++) {
      final p = nodes[i];
      if (w.hearths.any((h) => (p.x - h.x).abs() < 14 && (p.y + Player.hh - h.y).abs() < 4)) {
        ok[i] = true;
        todo.add(i);
      }
    }
    while (todo.isNotEmpty) {
      for (final b in back[todo.removeLast()]) {
        if (!ok[b]) {
          ok[b] = true;
          todo.add(b);
        }
      }
    }
    for (var i = 0; i < nodes.length; i++) {
      if (!ok[i] && (nodes[i].ground || nodes[i].move == Move.hang)) {
        traps.add((nodes[i].x ~/ ts, nodes[i].y ~/ ts));
      }
    }
    roomsSeen = {for (final p in nodes) World.roomAt(p.x, p.y).id};
    hearths = {
      for (var i = 0; i < w.hearths.length; i++)
        if (nodes.any((p) => (p.x - w.hearths[i].x).abs() < 14 && (p.y + Player.hh - w.hearths[i].y).abs() < 4)) i,
    };
  }

  final nodes = <Player>[];
  final back = <List<int>>[];
  final traps = <(int, int)>{};
  late final Set<int> items, roomsSeen, hearths;

  static int key(Player p) {
    final vx = p.vx > 60 ? 2 : (p.vx < -60 ? 0 : 1);
    final vy = p.vy < -160 ? 0 : (p.vy < 0 ? 1 : (p.vy < 150 ? 2 : 3));
    var k = (p.x / 8).floor() * 1024 + (p.y / 8).floor();
    k = k * 3 + vx;
    k = k * 4 + vy;
    k = k * 4 + p.move.index;
    return k * 4 + (p.ground ? 1 : 0) + (p.airDash ? 2 : 0);
  }
}

void main() {
  int id(Item k) => World().items.firstWhere((i) => i.kind == k).id;

  test('no abilities: dash is reachable, later areas are not, nothing traps you', () {
    final r = Reach(dash: false, ember: false);
    printOnFailure('rooms ${r.roomsSeen} items ${r.items} nodes ${r.nodes.length}');
    expect(r.traps, isEmpty);
    expect(r.items, contains(id(Item.dash)));
    expect(r.items, isNot(contains(id(Item.ember))));
    expect(r.roomsSeen, containsAll([0, 1, 2, 3, 4, 5, 6, 7]));
    expect(r.roomsSeen.intersection({8, 9, 10, 11, 12, 13, 14, 15, 16}), isEmpty);
  });

  test('with dash: ember burst is reachable, the spire is not', () {
    final r = Reach(dash: true, ember: false);
    printOnFailure('rooms ${r.roomsSeen} items ${r.items} nodes ${r.nodes.length}');
    expect(r.traps, isEmpty);
    expect(r.items, contains(id(Item.ember)));
    expect(r.roomsSeen, containsAll([8, 9, 10, 11, 12]));
    expect(r.roomsSeen.intersection({13, 14, 15, 16, 17, 18}), isEmpty);
  });

  test('with both: every room, item and hearth is reachable', () {
    final r = Reach(dash: true, ember: true);
    printOnFailure('rooms ${r.roomsSeen} items ${r.items} hearths ${r.hearths} nodes ${r.nodes.length}');
    expect(r.traps, isEmpty);
    final w = World();
    expect(r.items, {for (final i in w.items) i.id});
    expect(r.hearths.length, w.hearths.length);
    expect(r.roomsSeen.length, rooms.length);
  });
}
