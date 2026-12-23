import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../render/scene.dart';
import '../sim/game.dart';
import '../sim/player.dart';
import '../sim/world.dart';
import 'look.dart';
import 'pages.dart';

class PlayPage extends StatefulWidget {
  const PlayPage(this.app, this.save, {super.key});
  final App app;
  final Save save;

  @override
  State<PlayPage> createState() => PlayPageState();
}

class PlayPageState extends State<PlayPage> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Game game = Game(widget.save);
  late final Scene scene = Scene(game, widget.app.art);
  final Pad pad = Pad();
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final FocusNode _focus = FocusNode();
  Duration _last = Duration.zero;
  double _acc = 0;
  bool _paused = false;

  App get app => widget.app;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scene.shakeOn = app.store.shake;
    _ticker.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    _focus.dispose();
    scene.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      app.audio.pause(false);
    } else {
      app.audio.pause(true);
      app.store.write(game.save);
      if (state == AppLifecycleState.paused && !_paused) _pause();
    }
  }

  void _tick(Duration now) {
    final dt = min(.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_paused) return;
    advance(dt);
  }

  /// Runs the simulation for [dt] seconds in fixed steps.
  void advance(double dt) {
    _acc += dt;
    while (_acc >= Game.dt) {
      _acc -= Game.dt;
      _readKeys();
      game.step(pad);
      if (game.freeze <= 0) pad.clearEdges(); // presses during hit-stop still count
      for (final e in game.fx) {
        scene.onFx(e);
        app.audio.play(e.name);
        if (app.store.haptics) {
          switch (e.name) {
            case 'hit' || 'latch':
              HapticFeedback.lightImpact();
            case 'hurt' || 'burst' || 'slam' || 'bossdown':
              HapticFeedback.heavyImpact();
          }
        }
      }
      game.fx.clear();
    }
    scene.update(dt, pad);
    app.audio.song(game.fighting ? 3 : game.room.area);
    if (game.needsSave) {
      game.needsSave = false;
      app.store.write(game.save);
    }
    _frame.value++;
    if (game.ended) {
      game.ended = false;
      _end();
    }
  }

  // ---- keyboard, for tablets with one attached ----

  double _keyX = 0, _keyY = 0;
  void _readKeys() {
    final k = HardwareKeyboard.instance.logicalKeysPressed;
    bool on(LogicalKeyboardKey a, LogicalKeyboardKey b) => k.contains(a) || k.contains(b);
    final x = (on(LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.keyD) ? 1.0 : 0.0) - (on(LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA) ? 1.0 : 0.0);
    final y = (on(LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.keyS) ? 1.0 : 0.0) - (on(LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW) ? 1.0 : 0.0);
    if (x != _keyX) pad.ax = _keyX = x;
    if (y != _keyY) pad.ay = _keyY = y;
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    final b = switch (e.logicalKey) {
      LogicalKeyboardKey.space || LogicalKeyboardKey.keyK => Btn.jump,
      LogicalKeyboardKey.keyJ || LogicalKeyboardKey.keyZ => Btn.slash,
      LogicalKeyboardKey.keyL || LogicalKeyboardKey.keyX => Btn.hook,
      LogicalKeyboardKey.shiftLeft || LogicalKeyboardKey.keyC => Btn.dash,
      _ => null,
    };
    if (b != null) {
      if (e is KeyDownEvent) press(b, true);
      if (e is KeyUpEvent) press(b, false);
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      _pause();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void press(Btn b, bool down) {
    switch (b) {
      case Btn.jump:
        pad.jump = down;
        if (down) pad.jumpHit = true;
      case Btn.slash:
        pad.slash = down;
        if (down) pad.slashHit = true;
      case Btn.hook:
        if (down) pad.hookHit = true;
      case Btn.dash:
        if (down) pad.dashHit = true;
    }
  }

  // ---- menus ----

  Future<void> _hold(Future<void> Function() body) async {
    if (_paused) return;
    setState(() => _paused = true);
    pad
      ..ax = 0
      ..ay = 0
      ..jump = false
      ..slash = false
      ..clearEdges();
    game.charge = 0; // a held slash must not go off after the menu closes
    await body();
    if (!mounted) return;
    scene.shakeOn = app.store.shake;
    _focus.requestFocus();
    setState(() => _paused = false);
  }

  Future<void> _map() async {
    final to = await Navigator.push<int>(context, fadeTo(MapPage(game)));
    if (to != null && mounted) game.travel(to);
  }

  void _pause() => _hold(() async {
        app.store.write(game.save);
        while (true) {
          final pick = await Navigator.push<String>(context, fadeTo(const _PauseMenu(), see: true));
          app.audio.play('ui');
          if (!mounted) return;
          switch (pick) {
            case 'map':
              await _map();
              return;
            case 'settings':
              await Navigator.push(context, fadeTo<void>(SettingsPage(app)));
              if (!mounted) return;
            case 'quit':
              Navigator.pop(context);
              return;
            default:
              return;
          }
        }
      });

  void _end() => _hold(() async {
        final quit = await Navigator.push<bool>(context, fadeTo(EndingPage(app, game), see: true));
        if (quit == true && mounted) Navigator.pop(context);
      });

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _pause();
      },
      child: Material(
        color: ink,
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _key,
          child: Stack(fit: StackFit.expand, children: [
            RepaintBoundary(child: CustomPaint(painter: _ScenePainter(scene, _frame))),
            Padding(
              padding: EdgeInsets.fromLTRB(max(14, safe.left), max(10, safe.top), max(14, safe.right), max(10, safe.bottom)),
              child: _Hud(game, _frame, app, quiet: _paused),
            ),
            Positioned.fill(child: TouchControls(app: app, pad: pad, press: press, frame: _frame, game: game, safe: safe)),
            Positioned(
              top: max(6, safe.top),
              right: max(10, safe.right),
              child: Row(children: [
                IconButton(onPressed: () => _hold(_map), tooltip: 'Map', icon: const Icon(Icons.map_outlined, color: cream, size: 26), constraints: const BoxConstraints(minWidth: 48, minHeight: 48)),
                IconButton(onPressed: _pause, tooltip: 'Pause', icon: const Icon(Icons.pause, color: cream, size: 28), constraints: const BoxConstraints(minWidth: 48, minHeight: 48)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, Listenable frame) : super(repaint: frame);
  final Scene scene;
  @override
  void paint(Canvas canvas, Size size) => scene.paint(canvas, size);
  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene;
}

class _PauseMenu extends StatelessWidget {
  const _PauseMenu();

  @override
  Widget build(BuildContext context) {
    void go(String? s) => Navigator.pop(context, s);
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: SingleChildScrollView(
          child: Column(children: [
            Text('PAUSED', style: type(28, bold: true, space: 4)),
            const SizedBox(height: 6),
            MenuButton('Resume', () => go(null), main: true),
            MenuButton('Map', () => go('map')),
            MenuButton('Settings', () => go('settings')),
            MenuButton('Save and quit', () => go('quit')),
          ]),
        ),
      ),
    );
  }
}

// ---- heads-up display ----

class _Hud extends StatelessWidget {
  const _Hud(this.game, this.frame, this.app, {required this.quiet});
  final Game game;
  final Listenable frame;
  final App app;

  /// Hides messages behind an open menu.
  final bool quiet;

  String? get _hint {
    final g = game, p = g.p;
    if ((p.x - g.world.elder.x).abs() < 40 && (p.y - g.world.elder.y).abs() < 40) {
      final b = g.save.bosses;
      if (b.contains(2)) return g.shards == 10 ? 'Old Wick: "You carried all of it back. Look up, child."' : 'Old Wick: "Warm again. But the sky still forgets. Find the memories."';
      if (g.has(Item.ember)) return 'Old Wick: "That fire can break the cracked wall behind me. The spire is past it."';
      if (g.has(Item.dash)) return 'Old Wick: "Violet curtains? Dash. Go down the well, then west."';
      return 'Old Wick: "The fire was taken up the spire. Start in the rooftops, up the well and west."';
    }
    for (final s in g.world.signs) {
      if ((p.x - s.x).abs() < 76 && (p.y - s.y).abs() < 44) {
        return switch (s.text) {
          'JUMP' => 'JUMP: hold longer to go higher',
          'SLASH' => 'SLASH: aim up or down with the stick',
          _ => 'HOOK: aim at a ring and tap. JUMP to let go.',
        };
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: frame,
          builder: (context, _) {
            final b = game.fighting ? game.boss! : null;
            final text = quiet ? null : game.toast ?? _hint;
            final naming = !quiet && game.visit < 2.6 && b == null && text == null;
            return Stack(children: [
              Semantics(
                label: 'Health ${game.hp} of ${game.maxHp}',
                child: CustomPaint(size: const Size(134, 64), painter: _Hearts(game.hp, game.maxHp, game.save.embers, app)),
              ),
              if (b != null)
                Align(
                  alignment: Alignment.topCenter,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(b.name, style: type(16, bold: true, space: 3)),
                    Container(
                      width: 260,
                      height: 9,
                      decoration: BoxDecoration(color: ink, border: Border.all(color: cream, width: 1.5)),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(widthFactor: max(0, b.hp / b.maxHp), child: Container(color: const Color(0xFFFF5A3C))),
                    ),
                  ]),
                ),
              if (naming)
                Align(
                  alignment: const Alignment(0, -.55),
                  child: Opacity(
                    opacity: min(1, min(game.visit * 3, (2.6 - game.visit) * 2)).clamp(0, 1).toDouble(),
                    child: Text(game.room.name.toUpperCase(), style: type(26, bold: true, space: 5).copyWith(shadows: const [Shadow(color: ink, blurRadius: 8)])),
                  ),
                ),
              if (text != null)
                Align(
                  alignment: const Alignment(0, -.62),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 440),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(color: panel, border: Border.all(color: gold, width: 1.5)),
                    child: Semantics(liveRegion: true, child: Text(text, textAlign: TextAlign.center, style: type(16))),
                  ),
                ),
            ]);
          },
        ),
      );
}

class _Hearts extends CustomPainter {
  _Hearts(this.hp, this.most, this.embers, this.app);
  final int hp, most, embers;
  final App app;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..filterQuality = FilterQuality.none, off = Paint()
      ..filterQuality = FilterQuality.none
      ..colorFilter = const ColorFilter.mode(Color(0xFF3A2438), BlendMode.srcIn);
    for (var i = 0; i < most; i++) {
      c.drawImageRect(app.art['items'], const Rect.fromLTWH(24, 0, 24, 24), Rect.fromLTWH(i % 6 * 21.0, i ~/ 6 * 22.0, 26, 26), i < hp ? p : off);
    }
    final y = (most - 1) ~/ 6 * 22.0 + 30; // rows of six keep clear of the boss bar
    c.drawRect(Rect.fromLTWH(3, y, 104, 8), Paint()..color = ink);
    c.drawRect(Rect.fromLTWH(5, y + 2, 10.0 * embers.clamp(0, 10), 4), Paint()..color = gold);
  }

  @override
  bool shouldRepaint(_Hearts o) => o.hp != hp || o.most != most || o.embers != embers;
}

// ---- touch controls ----

enum Btn { hook, slash, jump, dash }

class TouchControls extends StatefulWidget {
  const TouchControls({super.key, required this.app, required this.pad, required this.press, required this.frame, required this.game, required this.safe});
  final App app;
  final Pad pad;
  final void Function(Btn, bool) press;
  final Listenable frame;
  final Game game;
  final EdgeInsets safe;

  @override
  State<TouchControls> createState() => _TouchControlsState();
}

class _TouchControlsState extends State<TouchControls> {
  final _held = <int, Btn>{};
  int? _stick;
  Offset _origin = Offset.zero, _knob = Offset.zero;
  Size _size = Size.zero;

  Map<Btn, (Offset, double)> get _layout {
    final k = widget.app.store.buttons, r = _size.width - max(16, widget.safe.right), b = _size.height - max(16, widget.safe.bottom);
    return {
      Btn.jump: (Offset(r - 44 * k, b - 44 * k), 40 * k),
      Btn.slash: (Offset(r - 134 * k, b - 38 * k), 36 * k),
      Btn.hook: (Offset(r - 46 * k, b - 134 * k), 36 * k),
      if (widget.game.p.canDash) Btn.dash: (Offset(r - 126 * k, b - 122 * k), 32 * k),
    };
  }

  void _down(PointerDownEvent e) {
    Btn? hit;
    var best = double.infinity;
    for (final MapEntry(key: b, value: (at, r)) in _layout.entries) {
      final d = (e.localPosition - at).distance - r;
      if (d < 14 && d < best) {
        best = d;
        hit = b;
      }
    }
    if (hit != null) {
      _held[e.pointer] = hit;
      widget.press(hit, true);
      setState(() {});
    } else if (_stick == null && e.localPosition.dx < _size.width * .48) {
      _stick = e.pointer;
      _origin = _knob = e.localPosition;
      setState(() {});
    }
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _stick) return;
    var d = e.localPosition - _origin;
    const reach = 46.0;
    if (d.distance > reach) {
      // The base follows the thumb, so turning back is instant.
      _origin = e.localPosition - d / d.distance * reach;
      d = e.localPosition - _origin;
    }
    _knob = e.localPosition;
    widget.pad
      ..ax = d.dx.abs() < 9 ? 0 : d.dx / reach
      ..ay = d.dy.abs() < 9 ? 0 : d.dy / reach;
    setState(() {});
  }

  void _up(PointerEvent e) {
    final b = _held.remove(e.pointer);
    if (b != null) widget.press(b, _held.containsValue(b));
    if (e.pointer == _stick) {
      _stick = null;
      widget.pad
        ..ax = 0
        ..ay = 0;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        _size = box.biggest;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          child: RepaintBoundary(
            child: CustomPaint(size: _size, painter: _ControlsPainter(this, widget.game.p.canDash, {..._held.values}, _stick == null ? null : (_origin, _knob), widget.frame)),
          ),
        );
      });
}

class _ControlsPainter extends CustomPainter {
  _ControlsPainter(this.s, this.dash, this.down, this.stick, Listenable frame);
  final _TouchControlsState s;
  final bool dash;
  final Set<Btn> down;
  final (Offset, Offset)? stick;

  @override
  void paint(Canvas c, Size size) {
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = cream.withValues(alpha: .55);
    final rest = Offset(max(16, s.widget.safe.left) + 74, size.height - max(16, s.widget.safe.bottom) - 66);
    final (o, k) = stick ?? (rest, rest);
    c.drawCircle(o, 52, Paint()..color = ink.withValues(alpha: stick == null ? .22 : .35));
    c.drawCircle(o, 52, rim);
    final d = k - o;
    c.drawCircle(o + (d.distance > 40 ? d / d.distance * 40 : d), 22, Paint()..color = cream.withValues(alpha: stick == null ? .35 : .7));
    for (final MapEntry(key: b, value: (at, r)) in s._layout.entries) {
      final on = down.contains(b), rr = on ? r * .93 : r;
      c.drawCircle(at, rr, Paint()..color = (on ? gold : ink).withValues(alpha: on ? .75 : .42));
      c.drawCircle(at, rr, b == Btn.dash ? (Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = violet) : rim);
      c.drawImageRect(s.widget.app.art['glyphs'], Rect.fromLTWH(const {Btn.jump: 0.0, Btn.slash: 24.0, Btn.hook: 48.0, Btn.dash: 72.0}[b]!, 0, 24, 24), Rect.fromCenter(center: at, width: rr * 1.15, height: rr * 1.15), Paint()..filterQuality = FilterQuality.none);
    }
  }

  @override
  bool shouldRepaint(_ControlsPainter o) => true;
}
