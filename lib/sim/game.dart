import 'dart:math';

import 'player.dart';
import 'world.dart';

enum Difficulty {
  story('Story', 8, .6),
  normal('Normal', 5, 1),
  hard('Hard', 3, 1.25);

  const Difficulty(this.label, this.hp, this.pace);
  final String label;
  final int hp;

  /// Speed of enemy attacks.
  final double pace;
}

class Save {
  Save({this.difficulty = Difficulty.normal});

  Difficulty difficulty;
  int hearth = 0, embers = 0, deaths = 0, kills = 0;
  double time = 0;
  Set<int> items = {}, bosses = {}, seen = {0}, lit = {0};

  /// Broken cracked blocks, as tile indexes.
  Set<int> broken = {};

  Map<String, Object> toJson() => {
        'v': 1,
        'difficulty': difficulty.index,
        'hearth': hearth,
        'embers': embers,
        'deaths': deaths,
        'kills': kills,
        'time': time,
        'items': [...items],
        'bosses': [...bosses],
        'seen': [...seen],
        'lit': [...lit],
        'broken': [...broken],
      };

  /// Returns null when the stored data is damaged.
  static Save? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      Set<int> ints(String k, int max) => {
            for (final v in j[k] as List)
              if (v is int && v >= 0 && v < max) v,
          };
      final hearths = World().hearths.length;
      return Save(difficulty: Difficulty.values[j['difficulty'] as int])
        ..hearth = (j['hearth'] as int).clamp(0, hearths - 1)
        ..embers = j['embers'] as int
        ..deaths = j['deaths'] as int
        ..kills = j['kills'] as int
        ..time = (j['time'] as num).toDouble()
        ..items = ints('items', 16)
        ..bosses = ints('bosses', 3)
        ..seen = ints('seen', rooms.length)
        ..lit = ints('lit', hearths)
        ..broken = ints('broken', worldW * worldH);
    } on Object {
      return null;
    }
  }
}

class Enemy {
  Enemy(this.kind, this.x, this.y, this.hp) : homeX = x, homeY = y;
  final Foe kind;
  final double homeX, homeY;
  double x, y, vx = 0, vy = 0, t = 0, flash = 0, tell = 0, lunge = 0;
  int hp, face = -1;
  double get hw => kind == Foe.knight ? 7 : 7;
  double get hh => switch (kind) { Foe.knight => 12, Foe.flyer => 6, Foe.spitter => 9, Foe.crawler => 6 };
}

enum BossDo { sleep, idle, tell, charge, leap, swipe, stun, sweep, blink, slash, cast, dead }

class Boss {
  Boss(this.kind, this.x, this.y) : hp = const [26, 32, 40][kind];
  final int kind;
  double x, y, vx = 0, vy = 0, t = 0, flash = 0;
  int hp, face = -1, turn = 0;
  BossDo act = BossDo.sleep, next = BossDo.idle;
  int get maxHp => const [26, 32, 40][kind];
  double get hw => const [13.0, 16.0, 7.0][kind];
  double get hh => const [20.0, 14.0, 15.0][kind];
  bool get angry => hp * 2 <= maxHp;
  String get name => const ['RUST WARDEN', 'SLUICE MAW', 'THE KINDLER'][kind];
}

enum ShotKind { bolt, wave, pillar }

class Shot {
  Shot(this.kind, this.x, this.y, this.vx, this.vy, this.life);
  final ShotKind kind;
  double x, y, vx, vy, life, age = 0;

  /// Pillars only burn after their warning.
  bool get live => kind != ShotKind.pillar || age > .65;
}

typedef Fx = ({String name, double x, double y});

const shardLore = [
  'The first ember fell quietly. Nobody ran.',
  'We built bridges out of hooks and promises.',
  'The well was warm once. Children sang into it.',
  'The Warden kept the gate long after the city forgot why.',
  'Water remembers every fire it has put out.',
  'They fed the Maw so the lights would stay on.',
  'A garden grew where no one was watching.',
  'The Kindler was only afraid of the dark.',
  'Every flame up here was carried by hand.',
  'Give it back, and the sky may clear.',
];

class Game {
  Game(this.save, {int seed = 7}) : _rnd = Random(seed) {
    for (final i in save.broken) {
      if (world.tiles[i] == T.crack) world.tiles[i] = T.air;
    }
    body = Body(world)..closed = _closed;
    p = Player(0, 0);
    _toHearth();
  }

  static const dt = 1 / 60;
  final Save save;
  final World world = World();
  final Random _rnd;
  late final Body body;
  late Player p;
  late Room room;

  int hp = 1;
  double hurt = 0; // invulnerable time left
  double freeze = 0, shake = 0;
  double slashT = 0, charge = 0;
  int slashDir = 0, combo = 0; // 0 forward, 1 up, 2 down
  final Set<Object> _struck = {};
  Enemy? strike; // enemy being hooked
  double dying = 0, falling = 0;
  double safeX = 0, safeY = 0;
  double visit = 0; // time in this room
  bool resting = false, ended = false;
  List<Enemy> foes = [];
  List<Shot> shots = [];
  Boss? boss;
  final List<Fx> fx = [];
  String? toast;
  double toastT = 0;
  bool needsSave = false;

  int get maxHp => save.difficulty.hp + _owned(Item.heart);
  int get shards => _owned(Item.shard);
  int _owned(Item k) => world.items.where((i) => i.kind == k && save.items.contains(i.id)).length;
  bool has(Item k) => _owned(k) > 0;
  bool get fighting => boss != null && boss!.act != BossDo.sleep && boss!.act != BossDo.dead;

  bool _closed(int x, int y) {
    final b = boss;
    // Stay shut through the boss's fall, so its ending always plays.
    if (b == null || b.act == BossDo.sleep) return false;
    return World.gates[b.kind].any((g) => g.$1 == x && y >= g.$2 && y <= g.$3);
  }

  void _emit(String n, [double? x, double? y]) => fx.add((name: n, x: x ?? p.x, y: y ?? p.y));

  void say(String s) {
    toast = s;
    toastT = 4.5;
  }

  void _toHearth() {
    final h = world.hearths[save.hearth];
    p = Player(h.x, h.y - Player.hh)
      ..ground = true
      ..canDash = has(Item.dash)
      ..canBurst = has(Item.ember);
    hp = maxHp;
    hurt = slashT = charge = dying = falling = 0;
    strike = null;
    safeX = p.x;
    safeY = p.y;
    _enter(World.roomAt(p.x, p.y));
  }

  /// Moves between lit hearths. Only while resting at one.
  bool travel(int hearth) {
    if (!resting || !save.lit.contains(hearth)) return false;
    save.hearth = hearth;
    _toHearth();
    needsSave = true;
    _emit('travel');
    return true;
  }

  void _enter(Room r) {
    room = r;
    visit = 0;
    if (save.seen.add(r.id)) needsSave = true;
    shots = [];
    foes = [
      for (final f in world.foes)
        if (f.room == r.id) _spawn(f.kind, f.x, f.y),
    ];
    boss = r.boss == null || save.bosses.contains(r.boss) ? null : _makeBoss(r.boss!);
  }

  Enemy _spawn(Foe k, double x, double floor) {
    final hp = const {Foe.crawler: 2, Foe.flyer: 2, Foe.spitter: 3, Foe.knight: 5}[k]!;
    final e = Enemy(k, x, floor, hp);
    return e..y = floor - e.hh;
  }

  Boss _makeBoss(int k) {
    final (x, floor) = const [(45, 44), (143, 94), (140, 30)][k];
    final b = Boss(k, x * ts, 0);
    return b..y = floor * ts - b.hh - (k == 1 ? 70 : 0);
  }

  void step(Pad pad) {
    save.time += dt;
    if (toastT > 0 && (toastT -= dt) <= 0) toast = null;
    shake = max(0, shake - dt * 3);
    if (freeze > 0) {
      freeze -= dt;
      return;
    }
    visit += dt;
    if (dying > 0) {
      if ((dying -= dt) <= 0) _toHearth();
      return;
    }
    if (falling > 0) {
      if ((falling -= dt) <= 0) {
        p
          ..x = safeX
          ..y = safeY
          ..vx = 0
          ..vy = 0
          ..move = Move.free;
        hurt = 1.2;
      }
      return;
    }
    hurt = max(0, hurt - dt);
    _attack(pad);
    _movePlayer(pad);
    if (body.hazard(p)) {
      _damage(p.x, hazard: true);
      return;
    }
    final now = World.roomAt(p.x, p.y);
    if (now.id != room.id) _enter(now);
    _touchThings();
    for (final e in foes) {
      _moveFoe(e);
    }
    if (boss != null) _moveBoss(boss!);
    _moveShots();
    foes.removeWhere((e) => e.hp <= 0);
  }

  void _movePlayer(Pad pad) {
    if (pad.hookHit && strike == null && p.move != Move.dash) {
      final e = targetFoe(pad);
      if (e != null) {
        strike = e;
        p.move = Move.free;
        pad.hookHit = false;
        _emit('hook');
      }
    }
    final s = strike;
    if (s != null) {
      final dx = s.x - p.x, dy = s.y - p.y, d = sqrt(dx * dx + dy * dy), v = Player.zipV * dt;
      if (s.hp <= 0 || d > 170) {
        strike = null;
      } else if (d < 16) {
        strike = null;
        _hitFoe(s, 1);
        p
          ..vy = -250
          ..vx = 0
          ..airDash = true;
        hurt = max(hurt, .3);
      } else {
        // Slide along floors and walls; give up only when nothing moves.
        final mx = dx / d * v, my = dy / d * v;
        final okX = !body.blocked(p.x + mx, p.y), okY = !body.blocked(p.x + (okX ? mx : 0), p.y + my);
        if (!okX && !okY || !okX && dx.abs() > 16) strike = null;
        p
          ..x += okX ? mx : 0
          ..y += okY ? my : 0
          ..vx = 0
          ..vy = 0
          ..ground = false
          ..face = dx >= 0 ? 1 : -1;
      }
      return;
    }
    for (final e in body.step(p, pad, dt)) {
      _emit(e);
    }
    if (p.ground && _isSafe()) {
      safeX = p.x;
      safeY = p.y;
    }
  }

  /// Safe spots have solid floor under both feet and no hazard beside them.
  bool _isSafe() {
    final tx = (p.x / ts).floor(), row = ((p.y + Player.hh + 1) / ts).floor();
    for (var x = tx - 1; x <= tx + 1; x++) {
      if (world.at(x, row) != T.solid) return false;
    }
    return true;
  }

  Enemy? targetFoe(Pad pad) {
    final r = body.targetRing(p, pad);
    var best = r < 0 ? double.infinity : body.aimScore(p, pad, world.rings[r].x, world.rings[r].y)!;
    Enemy? out;
    for (final e in foes) {
      if (e.hp <= 0) continue;
      final s = body.aimScore(p, pad, e.x, e.y);
      if (s != null && s < best) {
        best = s;
        out = e;
      }
    }
    return out;
  }

  // ---- player attacks ----

  static const slashTime = .26;

  ({double x, double y, double hw, double hh}) get slashBox => switch (slashDir) {
        1 => (x: p.x, y: p.y - 24, hw: 17, hh: 17),
        2 => (x: p.x, y: p.y + 22, hw: 16, hh: 15),
        _ => (x: p.x + p.face * 20, y: p.y - 1, hw: 19, hh: 15),
      };

  void _attack(Pad pad) {
    slashT = max(0, slashT - dt);
    if (pad.slashHit && slashT <= .04) {
      slashT = slashTime;
      slashDir = pad.ay < -.6 ? 1 : (pad.ay > .6 && !p.ground ? 2 : 0);
      combo++;
      _struck.clear();
      _emit('slash');
    }
    if (p.canBurst) {
      if (pad.slash) {
        final was = charge;
        charge += dt;
        if (was < .55 && charge >= .55) _emit('charged');
      } else {
        if (charge >= .55) _burst();
        charge = 0;
      }
    }
    if (slashT > slashTime - .13) {
      final b = slashBox;
      var hit = false;
      for (final e in foes) {
        if (e.hp > 0 && _overlap(b.x, b.y, b.hw, b.hh, e.x, e.y, e.hw, e.hh) && _struck.add(e)) {
          _hitFoe(e, 1);
          hit = true;
        }
      }
      final o = boss;
      if (o != null && fighting && _overlap(b.x, b.y, b.hw, b.hh, o.x, o.y, o.hw, o.hh) && _struck.add(o)) {
        _hitBoss(o, 1);
        hit = true;
      }
      shots.removeWhere((s) {
        final cut = s.kind == ShotKind.bolt && _overlap(b.x, b.y, b.hw, b.hh, s.x, s.y, 4, 4);
        if (cut) _emit('clink', s.x, s.y);
        return cut;
      });
      if (hit && slashDir == 2) {
        p.vy = -270;
        p.airDash = true;
      } else if (hit && slashDir == 0 && p.move == Move.free) {
        p.vx = -p.face * 90;
      }
    }
  }

  void _burst() {
    _emit('burst');
    shake = 1;
    final gone = body.burst(p.x, p.y);
    if (gone.isNotEmpty) {
      save.broken.addAll(gone.map((t) => t.$2 * worldW + t.$1));
      needsSave = true;
      for (final (x, y) in gone) {
        _emit('rubble', x * ts + 8, y * ts + 8);
      }
    }
    for (final e in foes) {
      if (e.hp > 0 && _near(e.x, e.y, 58)) _hitFoe(e, 3);
    }
    final o = boss;
    if (o != null && fighting && _near(o.x, o.y, 58 + o.hw)) _hitBoss(o, 3);
    shots.removeWhere((s) => s.kind == ShotKind.bolt && _near(s.x, s.y, 58));
  }

  void _hitFoe(Enemy e, int dmg) {
    e
      ..hp -= dmg
      ..flash = .12
      ..tell = 0;
    if (e.kind != Foe.spitter) e.vx = (e.x >= p.x ? 1 : -1) * 120;
    freeze = .045;
    _emit('hit', e.x, e.y);
    if (e.hp <= 0) {
      save.kills++;
      _emit('kill', e.x, e.y);
      _gain(e.kind == Foe.knight ? 4 : 2);
    }
  }

  /// Every 10 embers mend one heart.
  void _gain(int n) {
    save.embers += n;
    if (hp < maxHp && save.embers >= 10) {
      save.embers -= 10;
      hp++;
      _emit('heal');
    }
    save.embers = min(save.embers, 10);
  }

  void _hitBoss(Boss b, int dmg) {
    b
      ..hp -= dmg
      ..flash = .1;
    freeze = .05;
    _emit('hit', b.x, b.y);
    if (b.hp <= 0) {
      b
        ..act = BossDo.dead
        ..t = 0;
      freeze = .25;
      shake = 1.5;
      shots = [];
      foes = [];
      hp = maxHp;
      _emit('bossdown', b.x, b.y);
    }
  }

  void _damage(double fromX, {bool hazard = false}) {
    if (!hazard && (hurt > 0 || p.move == Move.dash)) return;
    hp--;
    shake = .8;
    freeze = .08;
    strike = null;
    charge = 0;
    _emit('hurt');
    if (hp <= 0) {
      save.deaths++;
      needsSave = true;
      dying = 1.3;
      _emit('die');
    } else if (hazard) {
      falling = .45;
    } else {
      hurt = 1.1;
      p
        ..move = Move.free
        ..vx = (p.x >= fromX ? 1 : -1) * 190
        ..vy = -190;
    }
  }

  // ---- hearths and pickups ----

  void _touchThings() {
    resting = false;
    for (var i = 0; i < world.hearths.length; i++) {
      final h = world.hearths[i];
      if ((p.x - h.x).abs() < 18 && (p.y + Player.hh - h.y).abs() < 6) {
        resting = true;
        if (save.hearth != i || hp < maxHp || save.lit.add(i)) {
          save
            ..hearth = i
            ..lit.add(i);
          hp = maxHp;
          needsSave = true;
          _emit('rest', h.x, h.y - 10);
        }
      }
    }
    for (final it in world.items) {
      if (save.items.contains(it.id) || !_overlap(p.x, p.y, 5, 11, it.x, it.y, 8, 10)) continue;
      save.items.add(it.id);
      needsSave = true;
      _emit('item', it.x, it.y);
      switch (it.kind) {
        case Item.shard:
          say('Memory $shards/10: ${shardLore[shards - 1]}');
        case Item.heart:
          hp = maxHp;
          say('Heart cell found. Maximum health increased.');
        case Item.dash:
          p.canDash = true;
          say('DASH learned. Pass through violet curtains.');
        case Item.ember:
          p.canBurst = true;
          say('EMBER BURST learned. Hold SLASH, then release to break cracked blocks.');
      }
    }
  }

  // ---- enemies ----

  bool _overlap(double ax, double ay, double aw, double ah, double bx, double by, double bw, double bh) =>
      (ax - bx).abs() < aw + bw && (ay - by).abs() < ah + bh;
  bool _near(double x, double y, double r) => pow(x - p.x, 2) + pow(y - p.y, 2) < r * r;
  bool _hitsPlayer(double x, double y, double hw, double hh) => _overlap(p.x, p.y, 4, 9, x, y, hw, hh);

  void _moveFoe(Enemy e) {
    if (e.hp <= 0) return;
    final pace = save.difficulty.pace;
    e
      ..t += dt
      ..flash -= dt;
    final dx = p.x - e.x, dy = p.y - e.y;
    if (e.kind == Foe.flyer) {
      final chase = _near(e.x, e.y, 130) && body.sight(e.x, e.y, p.x, p.y);
      final gx = chase ? p.x : e.homeX + sin(e.t) * 24, gy = chase ? p.y - 4 : e.homeY - 8 + sin(e.t * 2) * 6;
      final d = max(1.0, sqrt(pow(gx - e.x, 2) + pow(gy - e.y, 2)));
      final v = 62 * pace;
      e
        ..vx += ((gx - e.x) / d * v - e.vx) * dt * 2.5
        ..vy += ((gy - e.y) / d * v - e.vy) * dt * 2.5
        ..face = dx >= 0 ? 1 : -1;
      if (!body.blocked(e.x + e.vx * dt, e.y, hw: e.hw, hh: e.hh)) e.x += e.vx * dt;
      if (!body.blocked(e.x, e.y + e.vy * dt, hw: e.hw, hh: e.hh)) e.y += e.vy * dt;
    } else {
      if (e.kind == Foe.spitter) {
        e.face = dx >= 0 ? 1 : -1;
        if (_near(e.x, e.y, 190) && body.sight(e.x, e.y - 4, p.x, p.y)) {
          e.tell += dt * pace;
          if (e.tell > 1.9) {
            e.tell = 0;
            final d = sqrt(dx * dx + dy * dy);
            shots.add(Shot(ShotKind.bolt, e.x + e.face * 8, e.y - 4, dx / d * 120 * pace, dy / d * 120 * pace, 3));
            _emit('spit', e.x, e.y);
          }
        } else {
          e.tell = 0;
        }
        e.vx = 0;
      } else if (e.kind == Foe.knight && (e.lunge > 0 || e.tell > 0 || (dx.abs() < 92 && dy.abs() < 26))) {
        if (e.lunge > 0) {
          e.lunge -= dt;
          e.vx = e.face * 210 * pace;
          if (e.lunge <= 0) e.tell = -.7; // recover
        } else {
          if (e.tell == 0) e.face = dx >= 0 ? 1 : -1;
          e.tell += dt;
          e.vx *= .8;
          if (e.tell.abs() < dt) e.tell = 0;
          if (e.tell > .55 / pace) {
            e
              ..tell = 0
              ..lunge = .32;
            _emit('lunge', e.x, e.y);
          }
        }
      } else {
        if (e.tell < 0) e.tell = min(0, e.tell + dt);
        e.vx += (e.face * 34 * pace - e.vx) * min(1, dt * 6);
      }
      final nx = e.x + e.vx * dt, ahead = nx + (e.vx >= 0 ? e.hw : -e.hw);
      final under = world.at((ahead / ts).floor(), ((e.y + e.hh + 2) / ts).floor());
      if (body.blocked(nx, e.y, hw: e.hw, hh: e.hh) || (under != T.solid && under != T.plat)) {
        if (e.lunge <= 0) e.face = e.vx >= 0 ? -1 : 1;
        e.vx = 0;
      } else {
        e.x = nx;
      }
    }
    if (_hitsPlayer(e.x, e.y, e.hw - 1, e.hh - 1) && strike != e) _damage(e.x);
  }

  void _moveShots() {
    shots.removeWhere((s) {
      s
        ..age += dt
        ..x += s.vx * dt
        ..y += s.vy * dt;
      if (s.age > s.life) return true;
      final (hw, hh) = switch (s.kind) { ShotKind.bolt => (3.0, 3.0), ShotKind.wave => (6.0, 7.0), _ => (7.0, 90.0) };
      if (s.live && _hitsPlayer(s.x, s.y, hw, hh) && p.move != Move.dash) {
        _damage(s.x);
        return s.kind == ShotKind.bolt;
      }
      return s.kind != ShotKind.pillar && body.solid((s.x / ts).floor(), (s.y / ts).floor());
    });
  }

  void _ring(Boss b, int n, double v, [double turn = 0]) {
    for (var i = 0; i < n; i++) {
      final a = turn + i * 2 * pi / n;
      shots.add(Shot(ShotKind.bolt, b.x, b.y, cos(a) * v, sin(a) * v, 3));
    }
    _emit('cast', b.x, b.y);
  }

  void _do(Boss b, BossDo a, [BossDo next = BossDo.idle]) => b
    ..act = a
    ..next = next
    ..t = 0;

  void _moveBoss(Boss b) {
    final pace = save.difficulty.pace * (b.angry ? 1.2 : 1);
    b
      ..t += dt
      ..flash -= dt;
    final left = (room.x + 2) * ts + b.hw + 2, right = (room.x + room.w - 2) * ts - b.hw - 2;
    final floor = const [44, 94, 30][b.kind] * ts - b.hh;
    void look() => b.face = p.x >= b.x ? 1 : -1;

    switch (b.act) {
      case BossDo.dead:
        if (b.t > 2.2) {
          boss = null;
          save.bosses.add(b.kind);
          needsSave = true;
          if (b.kind == 2) {
            ended = true;
            _emit('ending');
          } else {
            say(b.kind == 0 ? 'The way west is open.' : 'The way east is open.');
          }
        }
        return;
      case BossDo.sleep:
        final inX = p.x > (room.x + 4) * ts && p.x < (room.x + room.w - 4) * ts;
        if (inX) {
          _do(b, BossDo.idle);
          _emit('roar', b.x, b.y);
          shake = 1;
        }
        return;
      case BossDo.idle:
        look();
        if (b.kind == 1) {
          b.x += ((p.x - b.x).clamp(-60, 60)) * dt * .9;
          b.y += (floor - 70 + sin(b.t * 3) * 8 - b.y) * dt * 3;
        } else if (b.kind == 0 && (p.x - b.x).abs() > 50) {
          b.x += b.face * 40 * pace * dt;
        }
        if (b.t > (b.kind == 2 ? .55 : .8) / pace) {
          b.turn++;
          final near = (p.x - b.x).abs() < 52;
          _do(
            b,
            BossDo.tell,
            switch (b.kind) {
              0 => near && b.turn.isOdd ? BossDo.swipe : (b.turn % 3 == 0 ? BossDo.charge : BossDo.leap),
              1 => b.turn % 3 == 0 && foes.length < 2 ? BossDo.leap : (b.turn.isEven ? BossDo.sweep : BossDo.cast),
              _ => b.turn % 3 == 0 ? BossDo.cast : (b.turn % 3 == 1 ? BossDo.blink : BossDo.leap),
            },
          );
          _emit('tell', b.x, b.y);
        }
      case BossDo.tell:
        if (b.next == BossDo.sweep) b.y += (floor - b.y) * dt * 5;
        if (b.t < (b.kind == 2 ? .4 : .55) / pace) return _bossTouch(b);
        switch ((b.kind, b.next)) {
          case (0, BossDo.leap):
            b
              ..vx = ((p.x - b.x) / .75).clamp(-260, 260).toDouble()
              ..vy = -340;
            _do(b, BossDo.leap);
          case (1, BossDo.leap):
            for (var i = b.angry ? 2 : 1; i > 0; i--) {
              foes.add(Enemy(Foe.flyer, b.x + (i * 2 - 3) * 24, b.y, 2));
            }
            _emit('cast', b.x, b.y);
            _do(b, BossDo.idle);
          case (1, BossDo.cast):
            _ring(b, b.angry ? 12 : 8, 95 * pace, _rnd.nextDouble());
            _do(b, BossDo.idle);
          case (2, BossDo.cast):
            for (var i = -2; i <= 2; i++) {
              final x = p.x + i * 46;
              if (x > left && x < right) shots.add(Shot(ShotKind.pillar, x, floor + b.hh - 80, 0, 0, 1.15));
            }
            _emit('cast', b.x, b.y);
            _do(b, BossDo.stun);
          case (2, BossDo.leap):
            _ring(b, b.angry ? 14 : 10, 105 * pace, _rnd.nextDouble());
            _do(b, BossDo.idle);
          case _:
            _do(b, b.next);
            _emit('lunge', b.x, b.y);
        }
      case BossDo.charge:
        b.x += b.face * 270 * pace * dt;
        if (b.x <= left || b.x >= right) {
          b.x = b.x.clamp(left, right);
          shake = 1;
          _emit('slam', b.x, b.y + b.hh);
          _do(b, BossDo.stun);
        }
      case BossDo.leap:
        b
          ..vy += 900 * dt
          ..x = (b.x + b.vx * dt).clamp(left, right)
          ..y += b.vy * dt;
        if (b.y >= floor) {
          b.y = floor;
          shake = 1.2;
          for (final d in const [-1, 1]) {
            shots.add(Shot(ShotKind.wave, b.x + d * 16, floor + b.hh - 7, d * 170 * pace, 0, 1.3));
          }
          _emit('slam', b.x, b.y + b.hh);
          _do(b, BossDo.stun);
        }
      case BossDo.swipe:
        if (b.t < .16 && _hitsPlayer(b.x + b.face * 28, b.y, 24, 20)) _damage(b.x);
        if (b.t > .4) _do(b, BossDo.idle);
      case BossDo.stun:
        if (b.t > (b.kind == 2 ? .6 : 1.0)) _do(b, BossDo.idle);
      case BossDo.sweep:
        if (b.t < dt * 1.5) look();
        b.x += b.face * 250 * pace * dt;
        if (b.x <= left || b.x >= right || b.t > 1.4) {
          b.x = b.x.clamp(left, right);
          _do(b, BossDo.idle);
        }
      case BossDo.blink:
        // Gone for a moment, then behind the player with a clear pause before the cut.
        if (b.t > .4) {
          final side = p.x - p.face * 78, other = p.x + p.face * 78;
          b.x = side > left && side < right ? side : other.clamp(left, right);
          look();
          _emit('blink', b.x, b.y);
          _do(b, BossDo.tell, BossDo.slash);
        }
        return;
      case BossDo.slash:
        b.x = (b.x + b.face * 430 * dt).clamp(left, right);
        if (b.t > .34) _do(b, BossDo.stun);
      case BossDo.cast:
        _do(b, BossDo.idle);
    }
    _bossTouch(b);
  }

  void _bossTouch(Boss b) {
    // Standing close is safe while a boss is stunned, so players can punish it.
    if (b.act != BossDo.stun && _hitsPlayer(b.x, b.y, b.hw - 3, b.hh - 3)) _damage(b.x);
  }
}
