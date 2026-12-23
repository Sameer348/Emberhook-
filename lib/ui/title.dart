import 'dart:math';

import 'package:flutter/material.dart';

import '../legal.dart';
import '../render/scene.dart';
import '../sim/game.dart';
import 'look.dart';
import 'pages.dart';
import 'play.dart';

class TitlePage extends StatefulWidget {
  const TitlePage(this.app, {super.key});
  final App app;

  @override
  State<TitlePage> createState() => _TitlePageState();
}

class _TitlePageState extends State<TitlePage> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(minutes: 4))..repeat();
  bool _choosing = false;

  App get app => widget.app;

  @override
  void initState() {
    super.initState();
    app.audio.song(0);
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  Future<void> _play(Save s) async {
    app.audio.play('rest');
    _drift.stop();
    await Navigator.push(context, fadeTo<void>(PlayPage(app, s)));
    if (!mounted) return;
    app.audio.song(0);
    _drift.repeat();
    setState(() => _choosing = false);
  }

  Future<void> _new(Difficulty d) async {
    if (app.store.load() != null) {
      final ok = await Navigator.push<bool>(context, fadeTo(const _Confirm(), see: true));
      if (ok != true || !mounted) return;
    }
    final s = Save(difficulty: d);
    await app.store.write(s);
    if (mounted) await _play(s);
  }

  void _open(Widget w) {
    app.audio.play('ui');
    Navigator.push(context, fadeTo<void>(w));
  }

  @override
  Widget build(BuildContext context) {
    final save = app.store.load();
    return Material(
      color: ink,
      child: Stack(fit: StackFit.expand, children: [
        ExcludeSemantics(child: RepaintBoundary(child: CustomPaint(painter: _Sky(app, _drift)))),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Semantics(
                  header: true,
                  label: 'Emberhook',
                  image: true,
                  child: SizedBox(width: min(430, MediaQuery.sizeOf(context).width * .55), child: FittedBox(child: RawImage(image: app.art['logo'], filterQuality: FilterQuality.none))),
                ),
                const SizedBox(height: 8),
                if (_choosing) ...[
                  Text('Choose a difficulty', style: type(17)),
                  Wrap(spacing: 10, children: [
                    for (final d in Difficulty.values)
                      MenuButton(d.label, () => _new(d), main: d == Difficulty.normal, width: 170, note: '${d.hp} hearts, ${const ['slower foes', 'balanced', 'faster foes'][d.index]}'),
                  ]),
                  MenuButton('Back', () => setState(() => _choosing = false), width: 170),
                ] else ...[
                  if (save != null) MenuButton('Continue', () => _play(save), main: true),
                  MenuButton('New game', () => setState(() => _choosing = true), main: save == null),
                  MenuButton('Settings', () => _open(SettingsPage(app))),
                  TextButton(
                    onPressed: () => _open(const LegalPage('Privacy Policy', privacyText, privacyUrl)),
                    child: Text('Privacy Policy', style: type(14, color: cream)),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Sky extends CustomPainter {
  _Sky(this.app, this.t) : super(repaint: t);
  final App app;
  final Animation<double> t;

  @override
  void paint(Canvas c, Size size) {
    final v = Scene.viewFor(size), s = size.height / v.height;
    c.save();
    c.scale(s);
    Scene.backdrop(c, app.art, 0, v.width, v.height, t.value * 512 * 50, 0);
    // The hero looks out over the city.
    c.drawRect(Rect.fromLTWH(0, v.height - 14, v.width, 14), Paint()..color = const Color(0xFF1A0F1E));
    c.drawImageRect(app.art['hero'], Rect.fromLTWH(((t.value * 240 * 3.4).floor() % 4) * 48.0, 0, 48, 40), Rect.fromLTWH(v.width * .12, v.height - 14 - 72, 96, 80), Paint()..filterQuality = FilterQuality.none);
    for (var i = 0; i < 26; i++) {
      final k = (t.value * 240 / (5 + i % 4) + i * .37) % 1, x = (i * 97.3 + sin(k * 6 + i) * 14) % v.width;
      c.drawRect(Rect.fromLTWH(x, v.height * (1 - k), 1.6, 1.6), Paint()..color = gold.withValues(alpha: sin(k * pi) * .9));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Sky o) => false;
}

class _Confirm extends StatelessWidget {
  const _Confirm();

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(color: panel, border: Border.all(color: line, width: 2)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Start over?', style: type(22, bold: true)),
              Text('Your current progress will be erased.', textAlign: TextAlign.center, style: type(16, color: dim)),
              const SizedBox(height: 8),
              MenuButton('Keep my progress', () => Navigator.pop(context, false), main: true),
              MenuButton('Erase and start', () => Navigator.pop(context, true)),
            ]),
          ),
        ),
      );
}
