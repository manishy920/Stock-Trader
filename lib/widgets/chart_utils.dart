import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

const axisWidth = 64.0;
const timeAxisHeight = 20.0;

TextPainter layoutText(String text, {Color color = AppColors.textDim, double size = 10, FontWeight? weight}) =>
    TextPainter(
      text: TextSpan(
        text: text,
        style: numStyle.copyWith(color: color, fontSize: size, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

/// Draws [text] inside a filled rounded box centred vertically on [center].
void drawLabelBox(Canvas canvas, String text, Offset topLeft, Color bg, {Color fg = Colors.white, double? width}) {
  final tp = layoutText(text, color: fg, weight: FontWeight.w600);
  final w = width ?? tp.width + 8;
  final rect = Rect.fromLTWH(topLeft.dx, topLeft.dy, w, tp.height + 4);
  canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), Paint()..color = bg);
  tp.paint(canvas, Offset(rect.left + (w - tp.width) / 2, rect.top + 2));
}

void drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint, {double dash = 4, double gap = 3}) {
  final total = (b - a).distance;
  if (total == 0) return;
  final dir = (b - a) / total;
  for (double d = 0; d < total; d += dash + gap) {
    canvas.drawLine(a + dir * d, a + dir * (d + dash).clamp(0, total), paint);
  }
}

/// Simple moving average of closes; null until enough candles exist.
List<double?> sma(List<Candle> candles, int period) {
  final out = List<double?>.filled(candles.length, null);
  double sum = 0;
  for (var i = 0; i < candles.length; i++) {
    sum += candles[i].close;
    if (i >= period) sum -= candles[i - period].close;
    if (i >= period - 1) out[i] = sum / period;
  }
  return out;
}
