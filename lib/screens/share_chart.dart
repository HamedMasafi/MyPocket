import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/pocket_theme.dart';

class ShareChart extends StatelessWidget {
  final String title;
  final List<(String, int)> items;
  final bool showExcluded;
  const ShareChart({
    required this.title,
    required this.items,
    this.showExcluded = false,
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final positive = items.where((item) => item.$2 > 0).toList();
    final total = positive.fold<int>(0, (sum, item) => sum + item.$2);
    final excluded = items.any((item) => item.$2 < 0);
    final values = [for (final item in positive) item.$2 / total];
    final chart = SizedBox(
      width: 156,
      height: 156,
      child: CustomPaint(painter: _PiePainter(values)),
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
                  color: colors[i % colors.length],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                  child:
                      Text(positive[i].$1, style: theme.textTheme.bodyMedium)),
              Text('${_fa((values[i] * 100).toStringAsFixed(1))}٪',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  )),
            ]),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(color: theme.colorScheme.outlineVariant),
        const SizedBox(height: 8),
        PocketSectionTitle(title: title, icon: Icons.pie_chart_rounded),
        const SizedBox(height: 16),
        if (total == 0)
          Text('داده مثبت برای نمایش نمودار وجود ندارد.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant))
        else
          LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth >= 480) {
              return Row(children: [
                chart,
                const SizedBox(width: 24),
                Expanded(child: legend),
              ]);
            }
            return Column(children: [
              chart,
              const SizedBox(height: 12),
              legend,
            ]);
          }),
        if (showExcluded && excluded) ...[
          const SizedBox(height: 8),
          Text('مانده‌های منفی در سهم نمودار محاسبه نمی‌شوند.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ],
    );
  }
}

String _fa(String value) {
  const digits = '۰۱۲۳۴۵۶۷۸۹';
  return value.replaceAllMapped(
      RegExp(r'[0-9.]'), (m) => m[0] == '.' ? '٫' : digits[int.parse(m[0]!)]);
}

class _PiePainter extends CustomPainter {
  final List<double> values;
  const _PiePainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    var angle = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] * math.pi * 2;
      canvas.drawArc(
          rect.deflate(2),
          angle,
          sweep,
          true,
          Paint()
            ..color = ShareChart.colors[i % ShareChart.colors.length]
            ..style = PaintingStyle.fill);
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) => true;
}
