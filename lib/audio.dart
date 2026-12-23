import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

/// Sound is optional: any failure leaves the game silent, never broken.
class Audio {
  static const _names = [
    'jump', 'land', 'slash', 'hit', 'kill', 'hook', 'latch', 'dash', 'hurt', 'die', 'rest', 'heal', 'item', //
    'charged', 'burst', 'rubble', 'spit', 'clink', 'lunge', 'tell', 'cast', 'slam', 'blink', 'roar', 'bossdown',
    'travel', 'ui', 'music0', 'music1', 'music2', 'music3',
  ];

  final _src = <String, AudioSource>{};
  SoundHandle? _song;
  int? _track;
  double music = .7, sfx = .9;

  Future<void> init() async {
    try {
      await SoLoud.instance.init();
      for (final n in _names) {
        _src[n] = await SoLoud.instance.loadAsset('assets/audio/$n.wav');
      }
    } on Object catch (e) {
      debugPrint('Audio off: $e');
    }
    final t = _track;
    _track = null;
    if (t != null) song(t);
  }

  void play(String n) {
    final s = _src[n];
    if (s == null || sfx <= 0) return;
    _guard(() => SoLoud.instance.play(s, volume: sfx));
  }

  void song(int track) {
    if (track == _track) return;
    _track = track;
    final s = _src['music$track'];
    if (s == null) return;
    _guard(() {
      final old = _song;
      if (old != null) {
        SoLoud.instance.fadeVolume(old, 0, const Duration(milliseconds: 700));
        SoLoud.instance.scheduleStop(old, const Duration(milliseconds: 750));
      }
      final h = _song = SoLoud.instance.play(s, volume: 0, looping: true);
      SoLoud.instance.setProtectVoice(h, true);
      SoLoud.instance.fadeVolume(h, music * .6, const Duration(milliseconds: 900));
    });
  }

  void setMusic(double v) {
    music = v;
    final s = _song;
    if (s != null) _guard(() => SoLoud.instance.setVolume(s, v * .6));
  }

  void pause(bool on) {
    final s = _song;
    if (s != null) _guard(() => SoLoud.instance.setPause(s, on));
  }

  void _guard(void Function() f) {
    try {
      f();
    } on Object catch (e) {
      debugPrint('Audio: $e');
    }
  }
}
