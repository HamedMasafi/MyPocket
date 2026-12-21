import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppTheme {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.light);
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    mode.value = (prefs.getBool('dark_theme') ?? false)
        ? ThemeMode.dark
        : ThemeMode.light;
  }

  static Future<void> setDark(bool dark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_theme', dark);
    mode.value = dark ? ThemeMode.dark : ThemeMode.light;
  }
}
