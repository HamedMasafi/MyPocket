import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/fiscal_year.dart';
import '../services/sync_journal.dart';

class FiscalStore {
  static const key = 'fiscal_years_v1';
  Future<List<FiscalYear>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((v) => FiscalYear.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
  }

  Future<void> save(List<FiscalYear> years) async {
    final p = await SharedPreferences.getInstance();
    final rows = years.map((y) => y.toJson()).toList();
    if (!await p.setString(key, jsonEncode(rows)))
      throw StateError('Fiscal year save failed');
    await SyncJournal().track('years', rows);
  }

  Future<FiscalYear?> permittedYear(DateTime date, [DateTime? now]) async {
    final years = await load();
    for (final year in years) {
      if (year.permits(date, now ?? DateTime.now())) return year;
    }
    return null;
  }

  Future<bool> permits(DateTime date, [DateTime? now]) async {
    final years = await load();
    return years.any((y) => y.permits(date, now ?? DateTime.now()));
  }
}
