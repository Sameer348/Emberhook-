import 'dart:ui' as ui;

import 'package:flutter/services.dart';

class Art {
  Art._(this._img);
  final Map<String, ui.Image> _img;
  ui.Image operator [](String n) => _img[n]!;

  static const _names = [
    'hero', 'crawler', 'flyer', 'spitter', 'knight', 'boss0', 'boss1', 'boss2', 'elder', 'items', 'glow', 'glyphs', //
    'logo', 'tiles0', 'tiles1', 'tiles2', 'sky0', 'sky1', 'sky2', 'far0', 'far1', 'far2', 'near0', 'near1', 'near2',
  ];

  static Future<Art> load() async {
    final out = <String, ui.Image>{};
    await Future.wait(_names.map((n) async {
      final data = await rootBundle.load('assets/img/$n.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      out[n] = (await codec.getNextFrame()).image;
    }));
    return Art._(out);
  }
}
