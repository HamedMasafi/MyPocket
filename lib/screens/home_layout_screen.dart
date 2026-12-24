import 'package:material_ui/material_ui.dart';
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
            builder: (context, hidden, _) {
              final items = order.where((id) => id != 'overview').toList();
              return ReorderableListView(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.all(16),
                onReorderItem: (oldIndex, newIndex) =>
                    HomeLayout.move(oldIndex + 1, newIndex + 1),
                children: [
                  for (var i = 0; i < items.length; i++)
                    Card(
                        key: ValueKey(items[i]),
                        child: Row(children: [
                          ReorderableDragStartListener(
                              index: i,
                              child: const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Icon(Icons.drag_handle))),
                          Expanded(
                              child: SwitchListTile(
                            title: Text(HomeLayout.labels[items[i]]!),
                            subtitle: Text(hidden.contains(items[i])
                                ? 'پنهان'
                                : 'نمایش داده می‌شود'),
                            value: !hidden.contains(items[i]),
                            onChanged: (_) =>
                                HomeLayout.toggle(items[i], visibility: true),
                          )),
                        ])),
                ],
              );
            },
          ),
        ),
      );
}
