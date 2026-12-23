import 'dart:math';

import 'world.dart';

class Pad {
  double ax = 0, ay = 0;
  bool jump = false, slash = false; // held
  bool jumpHit = false, slashHit = false, slashUp = false, hookHit = false, dashHit = false; // edges

  void clearEdges() => jumpHit = slashHit = slashUp = hookHit = dashHit = false;
}

enum Move { free, dash, zip, hang }

class Player {
  Player(this.x, this.y);

  static const hw = 5.0, hh = 11.0;
  static const run = 132.0, gravity = 920.0, jumpV = 318.0, maxFall = 380.0;
  static const dashV = 430.0, dashTime = 0.16, zipV = 520.0, hookRange = 122.0;

  double x, y, vx = 0, vy = 0; // centre of the body
  int face = 1;
  Move move = Move.free;
  bool ground = false, airDash = true, canDash = false, canBurst = false;
  double coyote = 0, buffer = 0, dashLeft = 0, dashWait = 0, drop = 0;
  int ring = -1; // ring being zipped to or hung from

  Player clone() => Player(x, y)
    ..vx = vx
    ..vy = vy
    ..face = face
    ..move = move
    ..ground = ground
    ..airDash = airDash
    ..canDash = canDash
    ..canBurst = canBurst
    ..coyote = coyote
    ..buffer = buffer
    ..dashLeft = dashLeft
    ..dashWait = dashWait
    ..drop = drop
    ..ring = ring;
}

/// Player movement against the tile grid. Pure: no enemies, no effects.
class Body {
  Body(this.world);
  final World world;

  /// Extra solid tiles (closed boss gates).
  bool Function(int x, int y) closed = (_, _) => false;

  bool solid(int tx, int ty, {bool dashing = false}) {
    final t = world.at(tx, ty);
    return t == T.solid || t == T.crack || (t == T.curtain && !dashing) || closed(tx, ty);
  }

  bool blocked(double cx, double cy, {double hw = Player.hw, double hh = Player.hh, bool dashing = false}) {
    final x2 = ((cx + hw - .01) / ts).floor(), y2 = ((cy + hh - .01) / ts).floor();
    for (var ty = ((cy - hh) / ts).floor(); ty <= y2; ty++) {
      for (var tx = ((cx - hw) / ts).floor(); tx <= x2; tx++) {
        if (solid(tx, ty, dashing: dashing)) return true;
      }
    }
    return false;
  }

  bool _inCurtain(Player p) {
    for (final dx in const [-Player.hw, Player.hw - .01]) {
      for (final dy in const [-Player.hh, 0.0, Player.hh - .01]) {
        if (world.at(((p.x + dx) / ts).floor(), ((p.y + dy) / ts).floor()) == T.curtain) return true;
      }
    }
    return false;
  }

  bool sight(double x1, double y1, double x2, double y2) {
    final n = (sqrt(pow(x2 - x1, 2) + pow(y2 - y1, 2)) / 6).ceil();
    for (var i = 1; i < n; i++) {
      final t = i / n;
      if (solid(((x1 + (x2 - x1) * t) / ts).floor(), ((y1 + (y2 - y1) * t) / ts).floor())) return false;
    }
    return true;
  }

  /// How good a hook target is, lower is better; null when it cannot be hooked.
  double? aimScore(Player p, Pad pad, double tx, double ty) {
    final dx = tx - p.x, dy = ty - p.y, d = sqrt(dx * dx + dy * dy);
    if (d > Player.hookRange || d < 14) return null;
    final aimed = pad.ax.abs() > .3 || pad.ay.abs() > .3;
    // With the stick at rest, aim ahead and up.
    final ax = aimed ? pad.ax : p.face * .7, ay = aimed ? pad.ay - .45 : -.7;
    final dot = (dx * ax + dy * ay) / (d * max(.01, sqrt(ax * ax + ay * ay)));
    if (dot < .1 || !sight(p.x, p.y, tx, ty)) return null;
    return d * (1.6 - dot);
  }

  int targetRing(Player p, Pad pad) {
    var best = -1;
    var score = double.infinity;
    for (var i = 0; i < world.rings.length; i++) {
      final r = world.rings[i];
      if ((r.x - p.x).abs() > Player.hookRange || (r.y - p.y).abs() > Player.hookRange) continue;
      if (p.move == Move.hang && i == p.ring) continue;
      final s = aimScore(p, pad, r.x, r.y);
      if (s != null && s < score) {
        score = s;
        best = i;
      }
    }
    return best;
  }

  /// Moves on one axis at a time, stopping at solids. Returns true on contact.
  bool _slideX(Player p, double dx) {
    final dashing = p.move == Move.dash;
    if (!blocked(p.x + dx, p.y, dashing: dashing)) {
      p.x += dx;
      return false;
    }
    final edge = dx > 0
        ? ((p.x + dx + Player.hw) / ts).floor() * ts - Player.hw
        : ((p.x + dx - Player.hw) / ts).floor() * ts + ts + Player.hw;
    if ((edge - p.x) * dx >= 0 && !blocked(edge, p.y, dashing: dashing)) p.x = edge;
    return true;
  }

  bool _slideY(Player p, double dy) {
    final dashing = p.move == Move.dash;
    if (dy > 0 && p.drop <= 0) {
      final row = ((p.y + Player.hh + dy) / ts).floor(), top = row * ts;
      if (p.y + Player.hh <= top + .01) {
        final a = ((p.x - Player.hw) / ts).floor(), b = ((p.x + Player.hw - .01) / ts).floor();
        if ((world.at(a, row) == T.plat || world.at(b, row) == T.plat) && !blocked(p.x, top - Player.hh)) {
          p.y = top - Player.hh;
          return true;
        }
      }
    }
    if (!blocked(p.x, p.y + dy, dashing: dashing)) {
      p.y += dy;
      return false;
    }
    final edge = dy > 0
        ? ((p.y + dy + Player.hh) / ts).floor() * ts - Player.hh
        : ((p.y + dy - Player.hh) / ts).floor() * ts + ts + Player.hh;
    if ((edge - p.y) * dy >= 0 && !blocked(p.x, edge, dashing: dashing)) p.y = edge;
    return true;
  }

  /// Advances one frame and returns what happened, for sounds and effects.
  Set<String> step(Player p, Pad pad, double dt) {
    final ev = <String>{};
    final ax = pad.ax.abs() < .25 ? 0.0 : pad.ax.clamp(-1.0, 1.0);
    if (ax != 0 && p.move != Move.dash) p.face = ax > 0 ? 1 : -1;
    p.buffer = pad.jumpHit ? .12 : p.buffer - dt;
    p.coyote -= dt;
    p.dashWait -= dt;
    p.drop -= dt;

    if (pad.hookHit && p.move != Move.dash) {
      final r = targetRing(p, pad);
      if (r >= 0) {
        p.ring = r;
        p.move = Move.zip;
        ev.add('hook');
      }
    }
    if (pad.dashHit && p.canDash && p.dashWait <= 0 && p.airDash && p.move != Move.dash) {
      p
        ..move = Move.dash
        ..dashLeft = Player.dashTime
        ..dashWait = .4
        ..airDash = false
        ..ring = -1;
      ev.add('dash');
    }

    switch (p.move) {
      case Move.dash:
        p
          ..vx = p.face * Player.dashV
          ..vy = 0
          ..dashLeft -= dt;
        final hit = _slideX(p, p.vx * dt);
        // Never end a dash inside a curtain.
        if ((p.dashLeft <= 0 || hit) && !_inCurtain(p)) {
          p.move = Move.free;
          p.vx = p.face * Player.run;
        } else if (hit) {
          p.face = -p.face;
        }
      case Move.zip:
        final r = world.rings[p.ring];
        final dx = r.x - p.x, dy = r.y + 14 - p.y, d = sqrt(dx * dx + dy * dy), s = Player.zipV * dt;
        if (d <= s) {
          if (!blocked(r.x, r.y + 14)) {
            p.x = r.x;
            p.y = r.y + 14;
          }
          p
            ..move = Move.hang
            ..vx = 0
            ..vy = 0
            ..airDash = true;
          ev.add('latch');
        } else {
          final ox = p.x, oy = p.y;
          _slideX(p, dx / d * s);
          _slideY(p, dy / d * s);
          p
            ..vx = dx / d * Player.run
            ..vy = dy / d * 200;
          if ((p.x - ox).abs() + (p.y - oy).abs() < s * .3) p.move = Move.free; // caught on a corner
        }
      case Move.hang:
        if (p.buffer > 0) {
          p.buffer = 0;
          p.move = Move.free;
          if (pad.ay > .6) {
            p.vy = 20;
          } else {
            p.vy = -Player.jumpV;
            p.vx = ax * Player.run;
            ev.add('jump');
          }
        }
      case Move.free:
        final rate = (p.ground ? 1500.0 : 1000.0) * dt, want = ax * Player.run;
        p.vx += (want - p.vx).clamp(-rate, rate);
        if (p.buffer > 0 && (p.ground || p.coyote > 0)) {
          p.buffer = 0;
          p.coyote = 0;
          if (pad.ay > .6 && p.ground && _onPlat(p)) {
            p.drop = .18;
          } else {
            p.vy = -Player.jumpV;
            ev.add('jump');
          }
        }
        final light = p.vy < 0 && !pad.jump ? 2.4 : 1.0; // short hop when released early
        p.vy = min(Player.maxFall, p.vy + Player.gravity * light * dt);
        if (_slideX(p, p.vx * dt)) p.vx = 0;
        final fell = p.vy;
        if (_slideY(p, p.vy * dt)) {
          if (fell > 0) {
            if (!p.ground && fell > 120) ev.add('land');
            p.ground = true;
            p.coyote = .09;
          }
          p.vy = 0;
        } else {
          p.ground = false;
        }
        if (p.ground) p.airDash = true;
    }
    if (p.move != Move.free) p.ground = false;
    return ev;
  }

  bool _onPlat(Player p) {
    final row = ((p.y + Player.hh + 1) / ts).floor();
    return world.at((p.x / ts).floor(), row) == T.plat && !blocked(p.x, p.y + 2);
  }

  /// True when the body touches spikes or acid. Slightly forgiving.
  bool hazard(Player p) {
    final x2 = ((p.x + Player.hw - 2) / ts).floor(), y2 = ((p.y + Player.hh - .5) / ts).floor();
    for (var ty = ((p.y - Player.hh) / ts).floor(); ty <= y2; ty++) {
      for (var tx = ((p.x - Player.hw + 2) / ts).floor(); tx <= x2; tx++) {
        final t = world.at(tx, ty);
        if ((t == T.spike || t == T.acid) && p.y + Player.hh > ty * ts + 5) return true;
      }
    }
    return false;
  }

  /// Breaks cracked blocks around a point. Connected cracks fall together.
  List<(int, int)> burst(double x, double y, {double radius = 46}) {
    final open = <(int, int)>[], out = <(int, int)>{};
    for (var ty = ((y - radius) / ts).floor(); ty <= (y + radius) / ts; ty++) {
      for (var tx = ((x - radius) / ts).floor(); tx <= (x + radius) / ts; tx++) {
        if (world.at(tx, ty) == T.crack) open.add((tx, ty));
      }
    }
    while (open.isNotEmpty) {
      final (a, b) = open.removeLast();
      if (world.at(a, b) != T.crack || !out.add((a, b))) continue;
      open.addAll([(a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)]);
    }
    for (final (a, b) in out) {
      world.set(a, b, T.air);
    }
    return out.toList();
  }
}
