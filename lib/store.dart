import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'sim/game.dart';

/// Everything the app keeps, on this device only.
class Store {
  Store(this._prefs);
  final SharedPreferences _prefs;
  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  double get music => _prefs.getDouble('music') ?? .7;
  double get sfx => _prefs.getDouble('sfx') ?? .9;
  bool get shake => _prefs.getBool('shake') ?? true;
  bool get haptics => _prefs.getBool('haptics') ?? true;
  double get buttons => _prefs.getDouble('buttons') ?? 1;

  Future<void> set(String key, Object v) =>
      v is bool ? _prefs.setBool(key, v) : _prefs.setDouble(key, v as double);

  Save? load() {
    final s = _prefs.getString('save');
    if (s == null) return null;
    try {
      return Save.fromJson(jsonDecode(s));
    } on FormatException {
      return null;
    }
  }

  Future<void> write(Save s) => _prefs.setString('save', jsonEncode(s.toJson()));
}
