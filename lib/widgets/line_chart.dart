import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../models/models.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'chart_utils.dart';

/// Area chart of closing prices. Drag horizontally to inspect a point.
class PriceLineChart extends StatefulWidget {
  const PriceLineChart({super.key, required this.candles, required this.interval});

  final List<Candle> candles;
  final String interval;

  @override
  State<PriceLineChart> createState() => _PriceLineChartState();
}

class _PriceLineChartState extends State<PriceLineChart> {
  double? _touchX;

  void _set(Offset p) => setState(() => _touchX = p.dx);
  void _clear() => setState(() => _touchX = null);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragStart: (d) => _set(d.localPosition),
      onHorizontalDragUpdate: (d) => _set(d.localPosition),
      onHorizontalDragEnd: (_) => _clear(),
      onLongPressStart: (d) => _set(d.localPosition),
      onLongPressMoveUpdate: (d) => _set(d.localPosition),
      onLongPressEnd: (_) => _clear(),
      child: CustomPaint(
        size: Size.infinite,
        painter: _LinePainter(
          candles: widget.candles,
          touchX: _touchX,
          timeFormat: axisTimeFormat(widget.interval),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.candles, required this.touchX, required this.timeFormat});

  final List<Candle> candles;
  final double? touchX;
  final DateFormat timeFormat;

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.length < 2) return;
    final w = size.width - axisWidth;
    final h = size.height - timeAxisHeight;
    var hi = candles.map((c) => c.close).reduce(max);
    var lo = candles.map((c) => c.close).reduce(min);
    if (hi == lo) {
      hi *= 1.001;
      lo *= 0.999;
    }
    final pad = (hi - lo) * 0.1;
    hi += pad;
    lo -= pad;
    final n = candles.length;
    double xOf(int i) => i / (n - 1) * w;
    double yOf(double p) => (hi - p) / (hi - lo) * h;

    final up = candles.last.close >= candles.first.close;
    final color = up ? AppColors.up : AppColors.down;

    final grid = Paint()
      ..color = AppColors.border.withValues(alpha: 0.6)
      ..strokeWidth = 0.5;
    for (var k = 0; k <= 4; k++) {
      final y = h * k / 4;
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
      final tp = layoutText(fmtPrice(hi - (hi - lo) * k / 4));
      tp.paint(canvas, Offset(w + 6, (y - tp.height / 2).clamp(0, h - tp.height)));
    }

    final line = Path()..moveTo(0, yOf(candles[0].close));
    for (var i = 1; i < n; i++) {
      line.lineTo(xOf(i), yOf(candles[i].close));
    }
    final area = Path.from(line)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    // Opening reference line.
    drawDashedLine(canvas, Offset(0, yOf(candles.first.close)), Offset(w, yOf(candles.first.close)),
        Paint()
          ..color = Colors.white24
          ..strokeWidth = 0.8);

    for (var k = 0; k < 4; k++) {
      final i = (k * (n - 1) / 3).round();
      final tp = layoutText(timeFormat.format(candles[i].time));
      final x = (xOf(i) - tp.width / 2).clamp(0.0, w - tp.width);
      tp.paint(canvas, Offset(x, h + 5));
    }

    final lastY = yOf(candles.last.close);
    canvas.drawCircle(Offset(w, lastY), 3.5, Paint()..color = color);
    drawLabelBox(canvas, fmtPrice(candles.last.close), Offset(w + 2, lastY - 8), color,
        width: axisWidth - 4);

    final tx = touchX;
    if (tx == null) return;
    final i = (tx / w * (n - 1)).round().clamp(0, n - 1);
    final c = candles[i];
    final p = Offset(xOf(i), yOf(c.close));
    final cross = Paint()
      ..color = Colors.white54
      ..strokeWidth = 0.7;
    drawDashedLine(canvas, Offset(p.dx, 0), Offset(p.dx, h), cross);
    canvas.drawCircle(p, 6, Paint()..color = color.withValues(alpha: 0.3));
    canvas.drawCircle(p, 3.5, Paint()..color = Colors.white);
    final label = '${fmtPrice(c.close)} · ${crosshairTimeFormat.format(c.time)}';
    final lw = layoutText(label, weight: FontWeight.w600).width + 8;
    drawLabelBox(canvas, label, Offset((p.dx - lw / 2).clamp(0, w - lw), 2), AppColors.surface2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
