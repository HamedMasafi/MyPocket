import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../services/pocket_theme.dart';
import '../services/transaction_view.dart';

class ShareChart extends StatefulWidget {
  final String title;
  final List<(String, int)> items;
  final bool showExcluded, compact;
  const ShareChart({
    super.key,
    required this.title,
    required this.items,
    this.showExcluded = false,
    this.compact = false,
  });

  static const colors = [
    Color(0xff6556c8),
    Color(0xff0a917e),
    Color(0xffe39939),
    Color(0xffd25b80),
    Color(0xff397dbf),
    Color(0xff8a65b4),
    Color(0xff56843a),
    Color(0xffb96540),
  ];

  @override
  State<ShareChart> createState() => _ShareChartState();
}

class _ShareChartState extends State<ShareChart> {
  String? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var positive = widget.items.where((e) => e.$2 > 0).toList();
    final total = positive.fold<int>(0, (a, b) => a + b.$2);
    if (widget.compact && total > 0) {
      final small = positive.where((e) => e.$2 / total < .03).toList();
      positive = [
        ...positive.where((e) => e.$2 / total >= .03),
        if (small.isNotEmpty) ('سایر', small.fold<int>(0, (a, b) => a + b.$2)),
      ];
    }
    final values = [for (final e in positive) e.$2 / total];
    String percent(int i) =>
        '${persianDigits((values[i] * 100).toStringAsFixed(1))}٪';
    int selectedIndex = positive.indexWhere((e) => e.$1 == selected);
    final chart = SizedBox(
      width: 156,
      height: 156,
      child: GestureDetector(
        onTapUp: (details) {
          final p = details.localPosition - const Offset(78, 78);
          if (p.distance > 76) return;
          final angle = (math.atan2(p.dy, p.dx) + math.pi / 2 + math.pi * 2) %
              (math.pi * 2);
          var end = 0.0;
          for (var i = 0; i < values.length; i++) {
            end += values[i] * math.pi * 2;
            if (angle <= end) {
              setState(() => selected = positive[i].$1);
              break;
            }
          }
        },
        child: CustomPaint(painter: _PiePainter(values, selectedIndex)),
      ),
    );
    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < positive.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                      color: ShareChart.colors[i % ShareChart.colors.length],
                      borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 8),
              Expanded(child: Text(positive[i].$1)),
              Text(percent(i)),
            ]),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact) ...[
          Divider(color: theme.colorScheme.outlineVariant),
          PocketSectionTitle(
              title: widget.title, icon: Icons.pie_chart_rounded),
          const SizedBox(height: 16),
        ],
        if (total == 0)
          Text('داده مثبت برای نمایش نمودار وجود ندارد.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant))
        else if (widget.compact) ...[
          Center(child: chart),
          const SizedBox(height: 8),
          Text(
              selectedIndex < 0
                  ? 'برای دیدن سهم، نمودار را لمس کنید.'
                  : '${positive[selectedIndex].$1} · ${percent(selectedIndex)}',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge),
        ] else
          LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth >= 480) {
              return Row(children: [
                chart,
                const SizedBox(width: 24),
                Expanded(child: legend)
              ]);
            }
            return Column(
                children: [chart, const SizedBox(height: 12), legend]);
          }),
        if (widget.showExcluded && widget.items.any((e) => e.$2 < 0))
          Text('مانده‌های منفی در نمودار محاسبه نمی‌شوند.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  final List<double> values;
  final int selectedIndex;
  const _PiePainter(this.values, this.selectedIndex);
  @override
  void paint(Canvas canvas, Size size) {
    var angle = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] * math.pi * 2;
      canvas.save();
      if (i == selectedIndex) {
        final middle = angle + sweep / 2;
        canvas.translate(math.cos(middle) * 6, math.sin(middle) * 6);
      }
      canvas.drawArc((Offset.zero & size).deflate(8), angle, sweep, true,
          Paint()..color = ShareChart.colors[i % ShareChart.colors.length]);
      canvas.restore();
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) => true;
}
