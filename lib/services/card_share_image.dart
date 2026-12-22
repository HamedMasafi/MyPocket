import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/painting.dart';

Future<Uint8List> cardShareImage({
  required String number,
  required String holder,
  required String bank,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const bounds = Rect.fromLTWH(0, 0, 960, 550);
  final shape =
      RRect.fromRectAndRadius(bounds.deflate(3), const Radius.circular(42));
  canvas.save();
  canvas.clipRRect(shape);
  canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xff6556c8), Color(0xff30266d)],
        ).createShader(bounds));
  final rings = Paint()
    ..color = const Color(0x22ffffff)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  for (var i = 0; i < 8; i++) {
    canvas.drawCircle(const Offset(90, 50), 90.0 + i * 32, rings);
  }
  void text(String value, Offset origin, double size, TextDirection direction,
      {bool bold = false}) {
    final painter = TextPainter(
      text: TextSpan(
          text: value,
          style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: size,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: const Color(0xffffffff))),
      textDirection: direction,
      textAlign:
          direction == TextDirection.rtl ? TextAlign.right : TextAlign.left,
      maxLines: 1,
      ellipsis: '…',
    )..layout(minWidth: 0, maxWidth: 840);
    painter.paint(
        canvas,
        direction == TextDirection.rtl
            ? Offset(900 - painter.width, origin.dy)
            : origin);
    painter.dispose();
  }

  text(bank, const Offset(60, 55), 42, TextDirection.rtl, bold: true);
  text(number, const Offset(60, 220), 54, TextDirection.ltr, bold: true);
  text(holder, const Offset(60, 400), 38, TextDirection.rtl);
  canvas.restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(960, 550);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (bytes == null) throw StateError('Image encoding failed');
  return bytes.buffer.asUint8List();
}
