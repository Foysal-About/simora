import 'package:flutter/material.dart';

import '../data/local_store.dart';

class SettingsController extends ChangeNotifier {
  final LocalStore _store;
  ThemeMode themeMode = ThemeMode.system;
  bool haptics = true;
  List<String> recentSearches = [];

  SettingsController(this._store) {
    final j = _store.read('settings') as Map<String, dynamic>?;
    if (j != null) {
      themeMode = ThemeMode.values.byName(j['themeMode'] ?? 'system');
      haptics = j['haptics'] ?? true;
      recentSearches = List<String>.from(j['recentSearches'] ?? const []);
    }
  }

  void _save() {
    _store.write('settings', {'themeMode': themeMode.name, 'haptics': haptics, 'recentSearches': recentSearches});
    notifyListeners();
  }

  /// Re-writes settings to disk (used after a demo data wipe).
  void persist() => _save();

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    _save();
  }

  void setHaptics(bool v) {
    haptics = v;
    _save();
  }

  void addSearch(String q) {
    q = q.trim();
    if (q.isEmpty) return;
    recentSearches
      ..remove(q)
      ..insert(0, q);
    if (recentSearches.length > 8) recentSearches = recentSearches.sublist(0, 8);
    _save();
  }

  void clearSearches() {
    recentSearches = [];
    _save();
  }
}
