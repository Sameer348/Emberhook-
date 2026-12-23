import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../legal.dart';
import '../sim/game.dart';
import '../sim/world.dart';
import 'look.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage(this.app, {super.key});
  final App app;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  App get app => widget.app;

  Widget _slider(String label, String key, double v, double lo, double hi, void Function(double) live) => Row(children: [
        SizedBox(width: 130, child: Text(label, style: type(16))),
        Expanded(
          child: Slider(
            value: v,
            min: lo,
            max: hi,
            divisions: 10,
            label: '${(v * 100).round()}%',
            semanticFormatterCallback: (x) => '$label ${(x * 100).round()} percent',
            activeColor: gold,
            inactiveColor: line,
            onChanged: (x) {
              live(x);
              app.store.set(key, x);
              setState(() {});
            },
          ),
        ),
      ]);

  Widget _toggle(String label, String key, bool v) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: type(16)),
        value: v,
        activeThumbColor: gold,
        onChanged: (x) {
          app.store.set(key, x);
          setState(() {});
        },
      );

  @override
  Widget build(BuildContext context) => Sheet(
        title: 'Settings',
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
              _slider('Music', 'music', app.store.music, 0, 1, app.audio.setMusic),
              _slider('Sound effects', 'sfx', app.store.sfx, 0, 1, (x) => app.audio.sfx = x),
              _slider('Button size', 'buttons', app.store.buttons, .8, 1.4, (_) {}),
              _toggle('Screen shake', 'shake', app.store.shake),
              _toggle('Vibration', 'haptics', app.store.haptics),
              const SizedBox(height: 12),
              Wrap(spacing: 10, alignment: WrapAlignment.center, children: [
                MenuButton('Privacy Policy', () => Navigator.push(context, fadeTo(const LegalPage('Privacy Policy', privacyText, privacyUrl))), width: 170),
                MenuButton('Terms of Service', () => Navigator.push(context, fadeTo(const LegalPage('Terms of Service', termsText, '${siteUrl}terms.html'))), width: 170),
                MenuButton('Licenses', () => showLicensePage(context: context, applicationName: 'Emberhook', applicationVersion: '1.0.0'), width: 170),
              ]),
            ]),
          ),
        ),
      );
}

class LegalPage extends StatelessWidget {
  const LegalPage(this.title, this.text, this.url, {super.key});
  final String title, text, url;

  @override
  Widget build(BuildContext context) => Sheet(
        title: title,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 28), children: [
              for (final l in text.trim().split('\n').where((l) => l.isNotEmpty))
                Padding(
                  padding: EdgeInsets.only(top: l.startsWith('# ') ? 14 : 3),
                  child: l.startsWith('# ') ? Semantics(header: true, child: Text(l.substring(2), style: type(18, bold: true, color: gold))) : Text(l, style: type(15, space: .2)),
                ),
              const SizedBox(height: 18),
              SelectableText(url, style: type(14, color: gold)),
              Align(
                alignment: Alignment.centerLeft,
                child: MenuButton('Copy web link', () {
                  Clipboard.setData(ClipboardData(text: url));
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Link copied')));
                }, width: 170),
              ),
            ]),
          ),
        ),
      );
}

/// World map. Lit hearths can be tapped to travel while resting.
class MapPage extends StatelessWidget {
  const MapPage(this.game, {super.key});
  final Game game;

  @override
  Widget build(BuildContext context) => Sheet(
        title: 'Map',
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              '${game.room.name}   ·   Memories ${game.shards}/10   ·   ${game.resting ? 'Tap a flame to travel' : 'Rest at a hearth to travel'}',
              textAlign: TextAlign.center,
              style: type(15, color: dim),
            ),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              const top = 16, tall = worldH - top;
              final k = (box.maxWidth - 32) / worldW < (box.maxHeight - 16) / tall ? (box.maxWidth - 32) / worldW : (box.maxHeight - 16) / tall;
              Offset at(double x, double y) => Offset(x / ts * k, (y / ts - top) * k);
              return Center(
                child: SizedBox(
                  width: worldW * k,
                  height: tall * k,
                  child: Stack(clipBehavior: Clip.none, children: [
                    for (final r in rooms)
                      if (game.save.seen.contains(r.id))
                        Positioned(
                          left: r.x * k,
                          top: (r.y - top) * k,
                          width: r.w * k - 2,
                          height: r.h * k - 2,
                          child: Container(
                            alignment: Alignment.topCenter,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: const [Color(0xFF6D4A4C), Color(0xFF2F5F66), Color(0xFF7A3038)][r.area].withValues(alpha: r.id == game.room.id ? 1 : .55),
                              border: Border.all(color: r.id == game.room.id ? cream : const [Color(0xFFB9805C), Color(0xFF4F9A8F), Color(0xFFD0563F)][r.area], width: r.id == game.room.id ? 2 : 1),
                            ),
                            child: FittedBox(child: Text(r.name, style: type(12, color: cream))),
                          ),
                        ),
                    for (var i = 0; i < game.world.hearths.length; i++)
                      if (game.save.lit.contains(i))
                        Positioned(
                          left: at(game.world.hearths[i].x, 0).dx - 24,
                          top: at(0, game.world.hearths[i].y).dy - 34,
                          child: IconButton(
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            tooltip: 'Travel to ${World.roomAt(game.world.hearths[i].x, game.world.hearths[i].y - 8).name}',
                            onPressed: game.resting ? () => Navigator.pop(context, i) : null,
                            icon: Icon(Icons.local_fire_department, size: 22, color: game.resting ? const Color(0xFFFFD27A) : const Color(0xFFFF8A4A)),
                          ),
                        ),
                    Positioned(
                      left: at(game.p.x, 0).dx - 5,
                      top: at(0, game.p.y).dy - 5,
                      child: Semantics(label: 'You are here', child: Transform.rotate(angle: .785, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: cream, border: Border.all(color: ink, width: 1.5))))),
                    ),
                  ]),
                ),
              );
            }),
          ),
        ]),
      );
}

class EndingPage extends StatelessWidget {
  const EndingPage(this.app, this.game, {super.key});
  final App app;
  final Game game;

  @override
  Widget build(BuildContext context) {
    final whole = game.shards == 10, t = game.save.time.round();
    final story = whole
        ? 'You set the last flame down beside the ten memories. The Kindler takes off the burning crown and laughs, surprised to remember how. Above the spire, for the first time in an age, the ash parts. Morning comes by itself.'
        : 'The Kindler\'s fire folds into your hook. The city is warm again, and the sky stays dark. Someone has to keep the flame now. Somewhere below, ${10 - game.shards} ${game.shards == 9 ? 'memory is' : 'memories are'} still waiting.';
    return Material(
      color: const Color(0xE60F0814),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(children: [
                Text(whole ? 'MORNING' : 'THE NEW KINDLER', style: type(34, bold: true, color: gold, space: 3)),
                const SizedBox(height: 10),
                Text(story, textAlign: TextAlign.center, style: type(17)),
                const SizedBox(height: 14),
                Text('Time ${t ~/ 3600}:${(t ~/ 60 % 60).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}   ·   Memories ${game.shards}/10   ·   Deaths ${game.save.deaths}   ·   ${game.save.difficulty.label}',
                    textAlign: TextAlign.center, style: type(15, color: dim)),
                const SizedBox(height: 14),
                MenuButton('Keep exploring', () => Navigator.pop(context, false), main: true),
                MenuButton('Title screen', () => Navigator.pop(context, true)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
