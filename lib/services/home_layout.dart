import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeLayout {
  static const labels = <String, String>{
    'overview': 'خلاصه ماه',
    'sms': 'پیامک‌های بانکی',
    'expenses': 'جزئیات هزینه‌ها',
    'banks': 'حساب‌های بانکی',
  };
  static final order = ValueNotifier<List<String>>(labels.keys.toList());
  static final hidden = ValueNotifier<Set<String>>({});
  static final collapsed = ValueNotifier<Set<String>>({});

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('home_order') ?? [];
    order.value = [
      ...saved.where(labels.containsKey).toSet(),
      ...labels.keys.where((id) => !saved.contains(id)),
    ];
    hidden.value = (prefs.getStringList('home_hidden') ?? []).toSet();
    collapsed.value = (prefs.getStringList('home_collapsed') ?? []).toSet();
  }

  static Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('home_order', order.value);
    await prefs.setStringList('home_hidden', hidden.value.toList());
    await prefs.setStringList('home_collapsed', collapsed.value.toList());
  }

  static void toggle(String id, {bool visibility = false}) {
    final notifier = visibility ? hidden : collapsed;
    final next = {...notifier.value};
    if (!next.remove(id)) next.add(id);
    notifier.value = next;
    save();
  }

  static void move(int oldIndex, int newIndex) {
    final next = [...order.value];
    if (newIndex > oldIndex) newIndex--;
    next.insert(newIndex, next.removeAt(oldIndex));
    order.value = next;
    save();
  }
}
