import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../sim/game.dart';
import '../sim/player.dart';
import '../sim/world.dart';
import 'art.dart';

class _Spark {
  _Spark(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color, {this.g = 0});
  double x, y, vx, vy, age = 0;
  final double life, size, g;
  final Color color;
}

const _areaGlow = [Color(0xFFFFB066), Color(0xFF6FE8C8), Color(0xFFFF7A4A)];

/// Camera, particles and drawing. Reads the game, never changes it.
class Scene {
  Scene(this.game, this.art) {
    snap();
  }

  final Game game;
  final Art art;
  final Random _rnd = Random(3);
  double camX = 0, camY = 0, time = 0;
  bool shakeOn = true;
  int targetRing = -1;
  Enemy? targetFoe;
  double _viewW = 480, _viewH = 224;
  bool _snap = true;
  final List<_Spark> _sparks = [];
  final List<({double x, double y, double t, double r})> _rings = [];
  final List<Offset> _scarf = [];
  final List<({double x, double y, int face, double t})> _ghosts = [];
  final Map<int, ui.Image> _rooms = {};
  int _broken = 0;

  void snap() => _snap = true;

  void dispose() {
    for (final i in _rooms.values) {
      i.dispose();
    }
    _rooms.clear();
  }

  static Size viewFor(Size s) {
    var h = 224.0, w = h * s.width / s.height;
    if (w < 340) {
      w = 340;
      h = w * s.height / s.width;
    }
    return Size(w, h);
  }

  // ---- per-frame update ----

  void update(double dt, Pad pad) {
    time += dt;
    final p = game.p, r = game.room;
    double fit(double want, double lo, double size, double view) =>
        size <= view ? lo + (size - view) / 2 : want.clamp(lo, lo + size - view);
    final tx = fit(p.x + p.face * 26 - _viewW / 2, r.x * ts, r.w * ts, _viewW);
    final ty = fit(p.y - _viewH * .56, r.y * ts, r.h * ts, _viewH);
    if (_snap || (tx - camX).abs() > 700 || (ty - camY).abs() > 500) {
      camX = tx;
      camY = ty;
      _snap = false;
      _scarf.clear();
    } else {
      final k = 1 - exp(-7 * dt);
      camX += (tx - camX) * k;
      camY += (ty - camY) * k;
    }

    targetFoe = game.targetFoe(pad);
    targetRing = targetFoe != null ? -1 : game.body.targetRing(p, pad);

    _updateScarf(dt);
    if (p.move == Move.dash) _ghosts.add((x: p.x, y: p.y, face: p.face, t: time));
    _ghosts.removeWhere((g) => time - g.t > .22);
    _rings.removeWhere((g) => time - g.t > .4);

    // Drifting embers fill the air of every room.
    if (_rnd.nextDouble() < dt * 22) {
      _sparks.add(_Spark(
        camX + _rnd.nextDouble() * _viewW,
        camY + _rnd.nextDouble() * _viewH,
        -8 + _rnd.nextDouble() * 16,
        r.area == 1 ? 6 : -10 - _rnd.nextDouble() * 14,
        2.5,
        _rnd.nextBool() ? 1 : 1.6,
        _areaGlow[r.area].withValues(alpha: .7),
      ));
    }
    if (p.move == Move.free && p.ground && p.vx.abs() > 100 && _rnd.nextDouble() < dt * 14) {
      _puff(p.x - p.face * 4, p.y + 10, 1, const Color(0x99E8D8C0), 20);
    }
    if (game.charge > .1) {
      final a = _rnd.nextDouble() * 2 * pi;
      _sparks.add(_Spark(p.x + cos(a) * 24, p.y + sin(a) * 24, -cos(a) * 80, -sin(a) * 80, .28, 1.6, const Color(0xFFFFB347)));
    }
    for (final s in _sparks) {
      s
        ..age += dt
        ..vy += s.g * dt
        ..x += s.vx * dt
        ..y += s.vy * dt;
    }
    _sparks.removeWhere((s) => s.age > s.life);
    if (_sparks.length > 320) _sparks.removeRange(0, _sparks.length - 320);
  }

  void _puff(double x, double y, int n, Color c, double v, {double g = 0, double life = .45, double size = 2}) {
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * 2 * pi, s = v * (.3 + _rnd.nextDouble());
      _sparks.add(_Spark(x, y, cos(a) * s, sin(a) * s, life * (.5 + _rnd.nextDouble() * .7), size * (.6 + _rnd.nextDouble() * .8), c, g: g));
    }
  }

  void onFx(Fx e) {
    const hot = Color(0xFFFFC05A), white = Color(0xFFFFF4D8);
    switch (e.name) {
      case 'hit' || 'clink':
        _puff(e.x, e.y, 9, white, 150, life: .25);
        _puff(e.x, e.y, 5, hot, 90, g: 300);
      case 'kill':
        _puff(e.x, e.y, 22, hot, 130, g: 200, life: .7);
        _rings.add((x: e.x, y: e.y, t: time, r: 26));
      case 'jump' || 'land':
        _puff(e.x, e.y + 10, 5, const Color(0x99E8D8C0), 36);
      case 'latch':
        _puff(e.x, e.y - 14, 8, hot, 80, life: .3);
      case 'burst':
        _puff(e.x, e.y, 40, hot, 240, life: .5, size: 3);
        _rings.add((x: e.x, y: e.y, t: time, r: 62));
      case 'rubble':
        _puff(e.x, e.y, 8, const Color(0xFFB9805C), 110, g: 500, life: .8, size: 3.4);
      case 'item' || 'rest' || 'heal' || 'travel':
        _puff(e.x, e.y, 24, hot, 90, g: -60, life: .9);
        _rings.add((x: e.x, y: e.y, t: time, r: 34));
      case 'hurt' || 'die':
        _puff(e.x, e.y, 16, const Color(0xFFFF6A5C), 140, life: .5);
      case 'slam':
        _puff(e.x, e.y, 18, const Color(0xCCE8D8C0), 120, life: .5, size: 3);
      case 'bossdown':
        _puff(e.x, e.y, 90, hot, 260, life: 1.4, size: 3.4);
        _rings.add((x: e.x, y: e.y, t: time, r: 130));
      case 'blink' || 'cast':
        _puff(e.x, e.y, 14, const Color(0xFFFF8A4A), 110, life: .4);
    }
    if (e.name == 'travel') snap();
  }

  void _updateScarf(double dt) {
    final p = game.p, root = Offset(p.x - p.face * 2, p.y - 5);
    if (_scarf.length != 8) {
      _scarf
        ..clear()
        ..addAll(List.generate(8, (i) => root - Offset(p.face * i * 2.6, 0)));
    }
    _scarf[0] = root;
    for (var i = 1; i < 8; i++) {
      var q = _scarf[i] + Offset(-p.face * 26 * dt, (12 + sin(time * 7 - i * .9) * 34) * dt);
      final d = q - _scarf[i - 1];
      if (d.distance > 2.7) q = _scarf[i - 1] + d / d.distance * 2.7;
      _scarf[i] = q;
    }
  }

  // ---- room pictures ----

  static int _hash(int x, int y) => ((x * 73856093) ^ (y * 19349663)) & 0x7fffffff;

  /// Rooms are drawn once into an image, so a frame costs one draw per room.
  ui.Image _roomImage(Room r) => _rooms.putIfAbsent(r.id, () {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec), w = game.world, sheet = art['tiles${r.area}'];
        final paint = Paint()..filterQuality = FilterQuality.none;
        void cell(int n, int x, int y) => c.drawImageRect(
            sheet,
            Rect.fromLTWH(n % 16 * 16.0, n ~/ 16 * 16.0, 16, 16),
            Rect.fromLTWH((x - r.x) * 16.0, (y - r.y) * 16.0, 16, 16),
            paint);
        bool solid(int x, int y) => w.at(x, y) == T.solid || w.at(x, y) == T.crack;
        for (var y = r.y; y < r.y + r.h; y++) {
          for (var x = r.x; x < r.x + r.w; x++) {
            final t = w.at(x, y), h = _hash(x, y);
            if (t == T.solid) {
              final m = (solid(x, y - 1) ? 0 : 1) + (solid(x + 1, y) ? 0 : 2) + (solid(x, y + 1) ? 0 : 4) + (solid(x - 1, y) ? 0 : 8);
              cell(m + (h ~/ 7 % 3 == 0 ? 16 : 0), x, y);
              if (m == 0) {
                // Deep rock sinks into shadow.
                var depth = 3;
                for (var i = 1; i <= 2 && depth == 3; i++) {
                  for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)]) {
                    if (!solid(x + dx * i, y + dy * i)) depth = i;
                  }
                }
                c.drawRect(Rect.fromLTWH((x - r.x) * 16.0, (y - r.y) * 16.0, 16, 16), Paint()..color = Color.fromRGBO(8, 4, 14, const [0, .12, .4, .72][depth].toDouble()));
              }
            } else if (t == T.plat) {
              cell(32, x, y);
            } else if (t == T.spike) {
              cell(33, x, y);
            } else if (t == T.crack) {
              cell(42, x, y);
            } else if (t == T.air) {
              if (w.at(x, y + 1) == T.solid && h % 5 < 2) cell(48 + h ~/ 11 % 8, x, y);
              if (w.at(x, y - 1) == T.solid && h % 7 < 3) cell(56 + h ~/ 13 % 8, x, y);
            }
          }
        }
        final pic = rec.endRecording();
        final img = pic.toImageSync(r.w * 16, r.h * 16);
        pic.dispose();
        return img;
      });

  // ---- drawing ----

  final Paint _px = Paint()..filterQuality = FilterQuality.none;
  final Paint _flash = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0xFFFFFFFF), BlendMode.srcATop);

  void _sprite(Canvas c, String name, int fw, int frame, double cx, double top, int face, {bool white = false, Paint? paint}) {
    final img = art[name];
    c.save();
    c.translate(cx, top);
    if (face < 0) c.scale(-1, 1);
    c.drawImageRect(img, Rect.fromLTWH(frame * fw * 1.0, 0, fw * 1.0, img.height * 1.0), Rect.fromLTWH(-fw / 2, 0, fw * 1.0, img.height * 1.0), white ? _flash : (paint ?? _px));
    c.restore();
  }

  void _glow(Canvas c, double x, double y, double r, Color color) => c.drawImageRect(
      art['glow'],
      const Rect.fromLTWH(0, 0, 128, 128),
      Rect.fromCircle(center: Offset(x, y), radius: r),
      Paint()
        ..blendMode = BlendMode.plus
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(color, BlendMode.modulate));

  static void backdrop(Canvas c, Art art, int area, double w, double h, double x, double y) {
    final p = Paint()..filterQuality = FilterQuality.none;
    c.drawImageRect(art['sky$area'], const Rect.fromLTWH(0, 0, 512, 270), Rect.fromLTWH(0, 0, max(w, 512), max(h, 270)), p);
    for (final (n, k) in const [('far', .18), ('near', .38)]) {
      final img = art['$n$area'];
      final sink = (n == 'far' ? 6 : 22) - y * k * .4;
      for (var ox = -((x * k) % 512); ox < w; ox += 512) {
        c.drawImage(img, Offset(ox, h - 270 + sink.clamp(-10, 60)), p);
      }
    }
  }

  void paint(Canvas canvas, Size size) {
    final view = viewFor(size);
    if (view.width != _viewW || view.height != _viewH) {
      _viewW = view.width;
      _viewH = view.height;
      _snap = true;
      update(0, Pad());
    }
    if (_broken != game.save.broken.length) {
      _broken = game.save.broken.length;
      dispose();
    }
    final s = size.height / view.height, c = canvas, g = game, r = g.room;
    c.save();
    c.clipRect(Offset.zero & size);
    c.scale(s);
    final sh = shakeOn ? g.shake * 3 : 0.0;
    double snapPx(double v) => (v * s).roundToDouble() / s;
    final cx = snapPx(camX + sin(time * 71) * sh), cy = snapPx(camY + cos(time * 63) * sh);
    backdrop(c, art, r.area, view.width, view.height, camX, camY - r.y * ts);
    // Haze pulls the backdrop away from the playfield.
    c.drawRect(Offset.zero & view, Paint()..color = const [Color(0x332A1C2C), Color(0x4410222F), Color(0x401D0F20)][r.area]);
    c.translate(-cx, -cy);

    final seen = Rect.fromLTWH(cx, cy, view.width, view.height);
    for (final o in rooms) {
      if (Rect.fromLTWH(o.x * ts, o.y * ts, o.w * ts, o.h * ts).overlaps(seen)) {
        c.drawImage(_roomImage(o), Offset(o.x * ts, o.y * ts), _px);
      }
    }
    _liveTiles(c, seen);
    _props(c, seen);
    _actors(c);
    _shots(c);
    _hero(c);
    for (final q in _sparks) {
      final k = 1 - q.age / q.life;
      c.drawRect(Rect.fromCenter(center: Offset(q.x, q.y), width: q.size, height: q.size), Paint()..color = q.color.withValues(alpha: q.color.a * min(1, k * 2)));
    }
    for (final q in _rings) {
      final k = (time - q.t) / .4;
      c.drawCircle(Offset(q.x, q.y), q.r * (1 - pow(1 - k, 3)), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - k)
        ..color = const Color(0xFFFFE9B0).withValues(alpha: 1 - k));
    }
    c.restore();

    c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(size.center(Offset.zero), size.longestSide * .62, const [Color(0x00000000), Color(0x00000000), Color(0x99080410)], const [0, .55, 1]));
    final fade = g.dying > 0 ? 1 - g.dying / 1.3 : (g.falling > 0 ? 1 - g.falling / .45 : max(0.0, 1 - g.visit / .22) * .7);
    if (fade > 0) c.drawRect(Offset.zero & size, Paint()..color = Color.fromRGBO(10, 5, 16, fade.clamp(0, 1)));
  }

  void _liveTiles(Canvas c, Rect seen) {
    final w = game.world, f = (time * 7).floor() % 4;
    final x2 = (seen.right / ts).ceil(), y2 = (seen.bottom / ts).ceil(), sheet = art['tiles${game.room.area}'];
    final from = <Rect>[], at = <RSTransform>[];
    void cell(int n, int x, int y) {
      from.add(Rect.fromLTWH(n % 16 * 16.0, n ~/ 16 * 16.0, 16, 16));
      at.add(RSTransform(1, 0, x * ts, y * ts));
    }

    for (var y = (seen.top / ts).floor(); y < y2; y++) {
      for (var x = (seen.left / ts).floor(); x < x2; x++) {
        final t = w.at(x, y);
        if (t == T.acid) {
          cell(34 + f, x, y);
        } else if (t == T.curtain) {
          cell(38 + f, x, y);
        } else if (t == T.air && game.boss != null && game.body.closed(x, y)) {
          cell(43, x, y);
        }
      }
    }
    if (from.isNotEmpty) c.drawAtlas(sheet, at, from, null, null, null, _px);
    for (var i = 0; i < from.length; i++) {
      final liquid = from[i].top == 32 && from[i].left < 96;
      if (i.isEven) {
        _glow(c, at[i].tx + 8, at[i].ty + 6, 26, liquid ? (game.room.area == 2 ? const Color(0x50FF6A2A) : const Color(0x3040E070)) : const Color(0x509050FF));
      }
    }
  }

  void _item(Canvas c, int n, double x, double y, [double scale = 1]) => c.drawImageRect(art['items'], Rect.fromLTWH(n * 24.0, 0, 24, 24), Rect.fromCenter(center: Offset(x, y), width: 24 * scale, height: 24 * scale), _px);

  void _props(Canvas c, Rect seen) {
    final w = game.world, near = seen.inflate(80);
    final area = _areaGlow[game.room.area];
    for (var i = 0; i < w.rings.length; i++) {
      final q = w.rings[i];
      if (!near.contains(Offset(q.x, q.y))) continue;
      final on = i == targetRing;
      _glow(c, q.x, q.y, on ? 40 : 28, (on ? const Color(0xFFFFD070) : area).withValues(alpha: on ? .8 : .35));
      _item(c, 4, q.x, q.y);
      if (on) _reticle(c, q.x, q.y, 14);
    }
    final e = targetFoe;
    if (e != null) _reticle(c, e.x, e.y, 13);
    for (var i = 0; i < w.hearths.length; i++) {
      final h = w.hearths[i];
      if (!near.contains(Offset(h.x, h.y))) continue;
      _item(c, 5, h.x, h.y - 9);
      if (game.save.lit.contains(i)) {
        final k = 1 + sin(time * 9 + i) * .08;
        _glow(c, h.x, h.y - 14, 90 * k, const Color(0xCCFF9A40));
        for (final (hw, hh, col) in [(6.0, 18.0, const Color(0xFFFF7A2F)), (4.0, 12.0, const Color(0xFFFFC05A)), (2.0, 7.0, const Color(0xFFFFF4D8))]) {
          final sway = sin(time * 8 + i) * 1.6;
          c.drawPath(
              Path()
                ..moveTo(h.x - hw, h.y - 11)
                ..quadraticBezierTo(h.x - hw, h.y - 11 - hh * .5, h.x + sway, h.y - 11 - hh * k)
                ..quadraticBezierTo(h.x + hw, h.y - 11 - hh * .5, h.x + hw, h.y - 11)
                ..close(),
              Paint()
                ..color = col
                ..isAntiAlias = false);
        }
      }
    }
    for (final it in w.items) {
      if (game.save.items.contains(it.id) || !near.contains(Offset(it.x, it.y))) continue;
      final y = it.y - 2 + sin(time * 2.4 + it.id) * 2.5;
      _glow(c, it.x, y, 44, const [Color(0x9960C8FF), Color(0x99FF6A6A), Color(0xBB9A60FF), Color(0xBBFF8A30)][it.kind.index]);
      _item(c, it.kind.index, it.x, y, it.kind.index > 1 ? 1.25 : 1);
    }
    final l = w.elder;
    if (near.contains(Offset(l.x, l.y))) {
      _sprite(c, 'elder', 32, (time * 1.6).floor() % 2, l.x, l.y - 39, game.p.x > l.x ? 1 : -1);
      _glow(c, l.x + (game.p.x > l.x ? 13 : -13), l.y - 21, 60, const Color(0x99FFC861));
    }
  }

  void _reticle(Canvas c, double x, double y, double r) {
    final k = r + sin(time * 8), p = Paint()
      ..color = const Color(0xFFFFF0B8)
      ..isAntiAlias = false;
    for (final (sx, sy) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      final px = x + sx * k, py = y + sy * k;
      c.drawRect(Rect.fromPoints(Offset(px, py), Offset(px - sx * 6, py - sy * 1.6)), p);
      c.drawRect(Rect.fromPoints(Offset(px, py), Offset(px - sx * 1.6, py - sy * 6)), p);
    }
  }

  void _actors(Canvas c) {
    for (final e in game.foes) {
      final w = e.flash > 0, feet = e.y + e.hh;
      switch (e.kind) {
        case Foe.crawler:
          _sprite(c, 'crawler', 32, (e.t * 7).floor() % 4, e.x, feet - 22, e.face, white: w);
        case Foe.flyer:
          _glow(c, e.x, e.y, 30, const Color(0x5560E0FF));
          _sprite(c, 'flyer', 32, (e.t * 11).floor() % 4, e.x, e.y - 12, e.face, white: w);
        case Foe.spitter:
          final f = e.tell > 1.35 ? 2 : (e.tell > .8 ? 1 : 0);
          if (f == 2) _glow(c, e.x + e.face * 9, e.y - 4, 26, const Color(0xAAF3FF8A));
          _sprite(c, 'spitter', 32, f, e.x, feet - 27, e.face, white: w);
        case Foe.knight:
          final f = e.lunge > 0 ? 5 : (e.tell > 0 ? 4 : (e.t * 6).floor() % 4);
          if (e.tell > .1) _glow(c, e.x + e.face * 14, e.y - 6, 22, const Color(0xAAFFE9B0));
          _sprite(c, 'knight', 56, f, e.x, feet - 35, e.face, white: w);
      }
    }
    final b = game.boss;
    if (b == null) return;
    if (b.act == BossDo.blink) return;
    final f4 = (time * 5).floor() % 4;
    final frame = switch ((b.kind, b.act)) {
      (0, BossDo.tell) => 4,
      (0, BossDo.charge) => 5,
      (0, BossDo.leap) => 6,
      (0, BossDo.swipe) => 7,
      (0, BossDo.stun || BossDo.dead) => 8,
      (1, BossDo.tell || BossDo.dead) => 4,
      (1, BossDo.sweep) => 5,
      (2, BossDo.tell) => b.next == BossDo.slash || b.next == BossDo.blink ? 4 : 6,
      (2, BossDo.slash) => 5,
      (2, BossDo.stun || BossDo.dead) => 7,
      _ => f4,
    };
    final paint = b.act == BossDo.dead ? (Paint()..color = Color.fromRGBO(255, 255, 255, max(0, 1 - b.t / 1.8))) : null;
    final hot = b.act == BossDo.tell;
    _glow(c, b.x, b.y, hot ? 95 : 70, const [Color(0xFFFFB050), Color(0xFF50E0C0), Color(0xFFFF6A30)][b.kind].withValues(alpha: hot ? .7 : .4));
    final jitter = b.act == BossDo.dead || hot ? sin(time * 90) * 1.2 : 0.0;
    _sprite(c, 'boss${b.kind}', 96, frame, b.x + jitter, b.kind == 1 ? b.y - 34 : b.y + b.hh - 74, b.face, white: b.flash > 0, paint: paint);
  }

  void _shots(Canvas c) {
    for (final s in game.shots) {
      switch (s.kind) {
        case ShotKind.bolt:
          _glow(c, s.x, s.y, 20, const Color(0xCCFF8A40));
          c.drawCircle(Offset(s.x, s.y), 4, Paint()..color = const Color(0xFFFF7A2F));
          c.drawCircle(Offset(s.x, s.y), 2, Paint()..color = const Color(0xFFFFF4D8));
        case ShotKind.wave:
          _glow(c, s.x, s.y, 26, const Color(0xAAFFB050));
          for (var i = 0; i < 3; i++) {
            final h = (14 - i * 3) * (1 - s.age / s.life * .4), x = s.x - s.vx.sign * i * 5;
            c.drawPath(
                Path()
                  ..moveTo(x - 4, s.y + 7)
                  ..lineTo(x + s.vx.sign * 3, s.y + 7 - h)
                  ..lineTo(x + 4, s.y + 7),
                Paint()
                  ..color = i == 0 ? const Color(0xFFFFE0A0) : const Color(0xFFD9803A)
                  ..isAntiAlias = false);
          }
        case ShotKind.pillar:
          final foot = s.y + 80;
          if (!s.live) {
            final k = s.age / .65;
            c.drawRect(Rect.fromLTWH(s.x - 1, foot - 160, 2, 160), Paint()..color = const Color(0xFFFF8A4A).withValues(alpha: .25 + .5 * k * (sin(time * 40) * .5 + .5)));
            c.drawRect(Rect.fromLTWH(s.x - 9 * k, foot - 3, 18 * k, 3), Paint()..color = const Color(0xFFFFD36B));
          } else {
            final k = min(1.0, (s.age - .65) * 12) * min(1.0, (s.life - s.age) * 8);
            _glow(c, s.x, foot - 30, 70, const Color(0xCCFF6A2A));
            for (final (w, col) in const [(9.0, Color(0xFFE0442A)), (6.0, Color(0xFFFF9A3C)), (2.5, Color(0xFFFFF4D8))]) {
              c.drawRect(Rect.fromCenter(center: Offset(s.x + sin(time * 50) * .8, foot - 90), width: w * 2 * k, height: 180), Paint()..color = col);
            }
          }
      }
    }
  }

  int get _heroFrame {
    final p = game.p;
    if (game.dying > 0) return 17;
    if (game.strike != null) return 16;
    if (game.slashT > 0) {
      final k = ((1 - game.slashT / Game.slashTime) * 3).floor().clamp(0, 2);
      return switch (game.slashDir) { 1 => 24, 2 => 25, _ => (game.combo.isEven ? 21 : 18) + k };
    }
    return switch (p.move) {
      Move.dash => 14,
      Move.zip => 16,
      Move.hang => 15,
      Move.free when game.hurt > .85 => 17,
      Move.free when !p.ground => p.vy < 0 ? 12 : 13,
      Move.free when p.vx.abs() > 14 => 4 + (time * 14).floor() % 8,
      _ => (time * 3.4).floor() % 4,
    };
  }

  void _hero(Canvas c) {
    final p = game.p;
    if (game.falling > 0) return;
    // Hook line.
    final e = game.strike;
    final ring = p.ring >= 0 && (p.move == Move.zip || p.move == Move.hang) ? game.world.rings[p.ring] : null;
    if (e != null || ring != null) {
      final to = e != null ? Offset(e.x, e.y) : Offset(ring!.x, ring.y), from = Offset(p.x + p.face * 2, p.y - 8);
      c.drawLine(from, to, Paint()
        ..color = const Color(0xFF4A2A1C)
        ..strokeWidth = 3);
      c.drawLine(from, to, Paint()
        ..color = const Color(0xFFFFC05A)
        ..strokeWidth = 1.4);
    }
    for (final g in _ghosts) {
      final k = 1 - (time - g.t) / .22;
      _sprite(c, 'hero', 48, 14, g.x, g.y - 25, g.face, paint: Paint()
        ..filterQuality = FilterQuality.none
        ..colorFilter = ColorFilter.mode(const Color(0xFFB18CFF).withValues(alpha: k * .6), BlendMode.srcIn));
    }
    _glow(c, p.x, p.y, 74, const Color(0x55FFB870));
    // Blink while invulnerable.
    if (game.hurt > 0 && game.dying <= 0 && (time * 16).floor().isOdd) return;
    for (final (w, col) in const [(4.6, Color(0xFF150D1C)), (2.8, Color(0xFFFF7A2F))]) {
      for (var i = 1; i < _scarf.length; i++) {
        c.drawLine(_scarf[i - 1], _scarf[i], Paint()
          ..color = col
          ..strokeCap = StrokeCap.square
          ..isAntiAlias = false
          ..strokeWidth = w * (1 - i / 14));
      }
    }
    _sprite(c, 'hero', 48, _heroFrame, p.x, p.y - 25, p.face, white: game.charge > .55 && (time * 12).floor().isEven);
    if (game.slashT > 0) _slash(c);
  }

  void _slash(Canvas c) {
    final p = game.p, k = 1 - game.slashT / Game.slashTime;
    if (k > .75) return;
    c.save();
    c.translate(p.x, p.y - 2);
    if (p.face < 0) c.scale(-1, 1);
    if (game.slashDir == 1) c.rotate(-pi / 2);
    if (game.slashDir == 2) c.rotate(pi / 2);
    if (game.combo.isEven) c.scale(1, -1);
    // A crescent whose tail catches up with its tip.
    final tip = -1.5 + min(1.0, k * 3.2) * 2.9, tail = -1.5 + pow(k / .75, 2) * 2.9;
    for (final (r1, r2, col) in const [(38.0, 24.0, Color(0xCCFF7A2F)), (37.0, 29.0, Color(0xFFFFD27A)), (36.0, 33.0, Color(0xFFFFFFFF))]) {
      final path = Path();
      for (var i = 0; i <= 14; i++) {
        final a = tail + (tip - tail) * i / 14;
        i == 0 ? path.moveTo(cos(a) * r1, sin(a) * r1 * .8) : path.lineTo(cos(a) * r1, sin(a) * r1 * .8);
      }
      for (var i = 14; i >= 0; i--) {
        final a = tail + (tip - tail) * i / 14, r = r1 - (r1 - r2) * sin(pi * i / 14);
        path.lineTo(cos(a) * r, sin(a) * r * .8);
      }
      c.drawPath(path, Paint()
        ..color = col
        ..isAntiAlias = false);
    }
    c.restore();
  }
}
