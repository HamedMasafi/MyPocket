import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppTheme {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.system);
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('theme_mode');
    mode.value = ThemeMode.values.firstWhere((m) => m.name == saved,
        orElse: () => prefs.containsKey('dark_theme')
            ? ((prefs.getBool('dark_theme') ?? false)
                ? ThemeMode.dark
                : ThemeMode.light)
            : ThemeMode.system);
  }

  static Future<void> setMode(ThemeMode value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', value.name);
    mode.value = value;
  }

  static Future<void> setDark(bool dark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_theme', dark);
    mode.value = dark ? ThemeMode.dark : ThemeMode.light;
  }
}
