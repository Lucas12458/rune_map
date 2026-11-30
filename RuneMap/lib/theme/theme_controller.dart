import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contrôleur gérant le mode de thème (clair, sombre, système) et sa persistance.
class ThemeController {
  static const String _prefKey = 'runemap_theme_mode';
  static final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);

  static Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved == 'light') {
      themeMode.value = ThemeMode.light;
    } else if (saved == 'dark') {
      themeMode.value = ThemeMode.dark;
    } else {
      themeMode.value = ThemeMode.system;
    }
  }

  static Future<void> toggleTheme(BuildContext context) async {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    final nextMode = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    themeMode.value = nextMode;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, nextMode == ThemeMode.dark ? 'dark' : 'light');
  }
}