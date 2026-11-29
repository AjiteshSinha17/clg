
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider with ChangeNotifier {
  static const _key = 'theme_mode';

  ThemeMode _themeMode;

  ThemeProvider({ThemeMode initial = ThemeMode.dark}) : _themeMode = initial;

  /// The theme chosen last time (dark if never chosen). Read before the app
  /// starts, so it doesn't flash the wrong theme.
  static Future<ThemeMode> loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key) == 'light' ? ThemeMode.light : ThemeMode.dark;
    } catch (_) {
      return ThemeMode.dark;
    }
  }

  ThemeMode get themeMode => _themeMode;

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setString(_key, _themeMode == ThemeMode.light ? 'light' : 'dark'))
        .catchError((_) => false);
  }
}
