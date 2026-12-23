/// The whole game world is one tile grid. Rooms are camera rectangles on top of it.
library;

const int worldW = 256, worldH = 96;
const double ts = 16;

abstract final class T {
  static const air = 0, solid = 1, plat = 2, spike = 3, acid = 4, curtain = 5, crack = 6;
}

enum Item { shard, heart, dash, ember }

enum Foe { crawler, flyer, spitter, knight }

class Room {
  const Room(this.id, this.name, this.area, this.x, this.y, this.w, this.h, {this.boss});
  final int id, area, x, y, w, h;
  final String name;
  final int? boss;
  bool contains(double px, double py) =>
      px >= x * ts && px < (x + w) * ts && py >= y * ts && py < (y + h) * ts;
}

const rooms = [
  Room(0, 'The Waking', 0, 0, 48, 64, 16),
  Room(1, 'Broken Causeway', 0, 64, 48, 64, 16),
  Room(2, 'Old Well', 0, 128, 32, 32, 32),
  Room(3, 'Lantern Rest', 0, 160, 48, 32, 16),
  Room(4, 'Rooftops', 0, 64, 32, 64, 16),
  Room(5, 'Warden\'s Yard', 0, 32, 32, 32, 16, boss: 0),
  Room(6, 'Dash Shrine', 0, 0, 32, 32, 16),
  Room(7, 'Works Gate', 1, 128, 64, 32, 16),
  Room(8, 'Pipeline', 1, 64, 64, 64, 16),
  Room(9, 'Great Cistern', 1, 0, 64, 64, 32),
  Room(10, 'The Sump', 1, 64, 80, 64, 16),
  Room(11, 'Maw Basin', 1, 128, 80, 32, 16, boss: 1),
  Room(12, 'Broken Lift', 1, 160, 64, 32, 32),
  Room(13, 'Cold Forge', 2, 192, 48, 32, 16),
  Room(14, 'The Spire', 2, 224, 16, 32, 48),
  Room(15, 'Bellows Hall', 2, 160, 16, 64, 16),
  Room(16, 'The Kindler', 2, 128, 16, 32, 16, boss: 2),
  Room(17, 'Hidden Garden', 0, 192, 32, 32, 16),
  Room(18, 'Bell Loft', 0, 160, 32, 32, 16),
];

typedef Spot = ({double x, double y});
typedef ItemSpot = ({int id, Item kind, double x, double y});
typedef FoeSpot = ({Foe kind, double x, double y, int room});
typedef Sign = ({double x, double y, String text});

class World {
  World() {
    _build();
  }

  final List<int> tiles = List.filled(worldW * worldH, T.solid);
  final List<Spot> rings = [];
  final List<ItemSpot> items = [];
  final List<FoeSpot> foes = [];
  final List<Spot> hearths = [];
  final List<Sign> signs = [];
  late final Spot elder;

  /// Tile columns that close while a boss fight runs, as (x, y1, y2) per boss.
  static const gates = [
    [(33, 41, 43), (62, 41, 43)],
    [(129, 91, 93), (158, 91, 93)],
    [(158, 27, 29)],
  ];

  int at(int x, int y) => x < 0 || y < 0 || x >= worldW || y >= worldH ? T.solid : tiles[y * worldW + x];
  void set(int x, int y, int t) => tiles[y * worldW + x] = t;

  static Room roomAt(double x, double y) => rooms.firstWhere((r) => r.contains(x, y), orElse: () => rooms[0]);

  void _fill(int t, int x1, int y1, int x2, int y2) {
    for (var y = y1; y <= y2; y++) {
      for (var x = x1; x <= x2; x++) {
        set(x, y, t);
      }
    }
  }

  void _air(int x1, int y1, int x2, int y2) => _fill(T.air, x1, y1, x2, y2);
  void _rock(int x1, int y1, int x2, int y2) => _fill(T.solid, x1, y1, x2, y2);
  void _plat(int x, int y, int n) => _fill(T.plat, x, y, x + n - 1, y);

  /// Digs a pit [depth] tiles below floor row [y] and lines the bottom with hazard [t].
  void _pit(int t, int x1, int x2, int y, int depth) {
    _air(x1, y, x2, y + depth - 1);
    _fill(t, x1, y + depth - 1, x2, y + depth - 1);
  }

  void _rings(List<(int, int)> at) => rings.addAll(at.map((p) => (x: p.$1 * ts + 8, y: p.$2 * ts + 8)));

  // Things that stand on the floor are placed by the air tile just above it.
  Spot _stand(int x, int y) => (x: x * ts + 8, y: (y + 1) * ts);
  void _item(Item k, int x, int y) => items.add((id: items.length, kind: k, x: x * ts + 8, y: y * ts + 4));
  void _foe(Foe k, int x, int y) {
    final s = _stand(x, y);
    foes.add((kind: k, x: s.x, y: s.y, room: roomAt(s.x, s.y - 4).id));
  }

  void _hearth(int x, int y) => hearths.add(_stand(x, y));
  void _sign(int x, int y, String t) => signs.add((x: x * ts + 8, y: (y + 1) * ts, text: t));

  void _build() {
    // 0 The Waking
    _air(2, 51, 61, 59);
    _air(62, 57, 65, 59);
    _hearth(9, 59);
    _rock(16, 58, 24, 59);
    _rock(20, 56, 24, 59);
    _air(27, 60, 28, 62);
    _air(29, 61, 35, 62);
    _fill(T.curtain, 31, 61, 31, 62);
    _item(Item.shard, 34, 62);
    _rock(38, 57, 40, 59);
    _pit(T.spike, 45, 48, 60, 2);
    _plat(52, 57, 4);
    _foe(Foe.crawler, 34, 59);
    _foe(Foe.crawler, 56, 59);
    _sign(12, 59, 'JUMP');
    _sign(31, 59, 'SLASH');

    // 1 Broken Causeway
    _air(66, 50, 125, 59);
    _air(126, 57, 129, 59);
    _pit(T.spike, 76, 86, 60, 3);
    _pit(T.spike, 93, 107, 60, 3);
    _pit(T.spike, 118, 121, 60, 2);
    _rings([(81, 54), (96, 54), (103, 53), (110, 53)]);
    _rock(113, 53, 118, 54);
    _item(Item.shard, 116, 52);
    _foe(Foe.crawler, 90, 59);
    _foe(Foe.spitter, 115, 59);
    _sign(72, 59, 'HOOK');

    // 2 Old Well
    _air(130, 34, 157, 59);
    _air(138, 60, 149, 65);
    _rock(150, 50, 157, 51);
    _rock(130, 44, 136, 45);
    _rock(152, 44, 157, 45);
    _rings([(140, 54), (146, 48), (141, 42), (148, 41), (144, 58), (144, 63)]);
    _foe(Foe.flyer, 144, 47);

    // 3 Lantern Rest
    _air(162, 51, 189, 59);
    _air(158, 57, 161, 59);
    _hearth(168, 59);
    elder = _stand(176, 59);
    _air(184, 60, 186, 65);
    _fill(T.crack, 184, 61, 186, 62);
    _rings([(185, 57)]);

    // 4 Rooftops
    _air(66, 34, 125, 43);
    _air(126, 41, 129, 43);
    _air(62, 41, 65, 43);
    _pit(T.spike, 112, 118, 44, 2);
    _rings([(115, 39), (106, 38), (94, 37), (88, 39), (84, 36)]);
    _rock(98, 38, 102, 43);
    _pit(T.spike, 84, 92, 44, 2);
    _rock(77, 36, 81, 36);
    _item(Item.heart, 79, 35);
    _foe(Foe.flyer, 109, 39);
    _foe(Foe.crawler, 122, 43);
    _foe(Foe.flyer, 90, 37);
    _foe(Foe.knight, 77, 43);
    _hearth(69, 43);

    // 5 Warden's Yard
    _air(34, 35, 61, 43);
    _air(30, 41, 33, 43);

    // 6 Dash Shrine
    _air(3, 38, 29, 43);
    _item(Item.dash, 22, 43);
    _fill(T.curtain, 14, 38, 14, 43);
    _air(4, 44, 7, 50);

    // 7 Works Gate
    _air(135, 66, 151, 77);
    _rings([(144, 68), (144, 73)]);
    _air(126, 75, 134, 77);
    _fill(T.curtain, 132, 75, 132, 77);
    _air(152, 75, 157, 77);
    _fill(T.curtain, 154, 75, 154, 77);
    _item(Item.shard, 156, 77);
    _foe(Foe.crawler, 140, 77);

    // 8 Pipeline
    _air(66, 67, 125, 77);
    _air(62, 75, 65, 77);
    _hearth(122, 77);
    _pit(T.acid, 110, 119, 78, 1);
    _rings([(115, 72), (103, 71), (90, 71), (82, 72)]);
    _rock(94, 72, 99, 77);
    _pit(T.acid, 78, 92, 78, 1);
    _plat(85, 76, 3);
    _foe(Foe.spitter, 107, 77);
    _foe(Foe.flyer, 87, 71);
    _foe(Foe.knight, 71, 77);

    // 9 Great Cistern
    _air(3, 67, 61, 93);
    _air(62, 91, 65, 93);
    _rock(30, 78, 61, 81);
    _pit(T.spike, 38, 43, 78, 2);
    _rock(8, 72, 14, 73);
    _rings([(18, 72), (24, 76), (26, 82), (22, 88), (28, 88), (34, 87), (40, 88), (46, 87)]);
    _item(Item.shard, 11, 71);
    _pit(T.acid, 25, 50, 94, 1);
    _plat(36, 92, 3);
    _rock(3, 84, 9, 90);
    _fill(T.curtain, 8, 91, 8, 93);
    _item(Item.heart, 4, 93);
    _foe(Foe.crawler, 48, 77);
    _foe(Foe.flyer, 33, 72);
    _foe(Foe.flyer, 37, 86);
    _foe(Foe.spitter, 56, 93);
    _foe(Foe.crawler, 17, 93);

    // 10 The Sump
    _air(66, 83, 125, 93);
    _air(126, 91, 129, 93);
    _rock(67, 87, 73, 87);
    _item(Item.shard, 70, 86);
    _pit(T.acid, 80, 108, 94, 1);
    _rings([(77, 88), (83, 89), (89, 87), (96, 88), (103, 87), (108, 89)]);
    _plat(95, 92, 3);
    _foe(Foe.flyer, 93, 86);
    _foe(Foe.flyer, 101, 89);
    _foe(Foe.knight, 114, 93);
    _hearth(121, 93);

    // 11 Maw Basin
    _air(130, 83, 157, 93);
    _air(158, 91, 161, 93);

    // 12 Broken Lift
    _air(162, 66, 189, 93);
    _item(Item.ember, 167, 93);
    _rock(172, 66, 174, 90);
    _fill(T.crack, 172, 91, 174, 93);
    _rings([(180, 89), (185, 84), (179, 79), (185, 74), (183, 69), (185, 64)]);
    _foe(Foe.flyer, 182, 80);
    _foe(Foe.crawler, 183, 93);

    // 13 Cold Forge
    _air(194, 50, 221, 59);
    _fill(T.crack, 190, 57, 193, 59);
    _air(222, 57, 225, 59);
    _pit(T.acid, 202, 212, 60, 1);
    _rings([(207, 54), (207, 48)]);
    _air(205, 46, 209, 49);
    _foe(Foe.spitter, 216, 59);
    _foe(Foe.knight, 199, 59);

    // 14 The Spire
    _air(226, 19, 253, 59);
    _rock(243, 52, 253, 53);
    _rock(226, 45, 233, 46);
    _rock(244, 39, 253, 40);
    _rock(226, 30, 234, 33);
    _rock(246, 26, 253, 27);
    _rings([(239, 55), (238, 48), (239, 42), (238, 36), (240, 31), (243, 25)]);
    _air(220, 27, 225, 29);
    _hearth(229, 29);
    _item(Item.shard, 250, 25);
    _foe(Foe.knight, 236, 59);
    _foe(Foe.spitter, 250, 51);
    _foe(Foe.flyer, 236, 43);
    _foe(Foe.spitter, 250, 38);
    _foe(Foe.flyer, 238, 26);

    // 15 Bellows Hall
    _air(162, 19, 219, 29);
    _air(158, 27, 161, 29);
    _pit(T.acid, 205, 216, 30, 1);
    _rock(194, 19, 196, 26);
    _fill(T.crack, 194, 27, 196, 29);
    _pit(T.acid, 178, 191, 30, 1);
    _rings([(211, 25), (188, 25), (181, 24), (177, 21)]);
    _rock(170, 22, 174, 22);
    _item(Item.shard, 172, 21);
    _foe(Foe.flyer, 209, 22);
    _foe(Foe.knight, 200, 29);
    _foe(Foe.flyer, 185, 22);
    _foe(Foe.knight, 172, 29);
    _hearth(165, 29);

    // 16 The Kindler
    _air(130, 19, 157, 29);

    // 17 Hidden Garden
    _air(194, 36, 221, 45);
    _air(205, 46, 209, 46);
    _rings([(207, 42)]);
    _fill(T.curtain, 199, 36, 199, 45);
    _item(Item.shard, 196, 45);
    _item(Item.heart, 219, 45);
    _item(Item.shard, 215, 45);

    // 18 Bell Loft
    _air(162, 35, 189, 43);
    _fill(T.crack, 158, 41, 161, 43);
    _item(Item.shard, 186, 43);
    _item(Item.heart, 180, 43);
    _foe(Foe.knight, 172, 43);
  }
}
