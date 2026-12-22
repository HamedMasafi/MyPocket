import 'package:flutter/material.dart';
import '../services/home_layout.dart';

class HomeLayoutScreen extends StatelessWidget {
  const HomeLayoutScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ویرایش صفحه اصلی')),
        body: ValueListenableBuilder<List<String>>(
          valueListenable: HomeLayout.order,
          builder: (context, order, _) => ValueListenableBuilder<Set<String>>(
            valueListenable: HomeLayout.hidden,
            builder: (context, hidden, _) => ReorderableListView(
              padding: const EdgeInsets.all(16),
              onReorder: HomeLayout.move,
              children: [
                for (final id in order)
                  Card(
                      key: ValueKey(id),
                      child: SwitchListTile(
                        title: Text(HomeLayout.labels[id]!),
                        subtitle: Text(hidden.contains(id)
                            ? 'پنهان'
                            : 'نمایش داده می‌شود'),
                        value: !hidden.contains(id),
                        onChanged: (_) =>
                            HomeLayout.toggle(id, visibility: true),
                      )),
              ],
            ),
          ),
        ),
      );
}
