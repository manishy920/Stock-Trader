import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, this.width = 64, this.height = 28});

  final List<double>? values;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: values == null || values!.length < 2
            ? null
            : CustomPaint(painter: _SparkPainter(values!)),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final hi = values.reduce(max), lo = values.reduce(min);
    final range = hi == lo ? 1 : hi - lo;
    final color = values.last >= values.first ? AppColors.up : AppColors.down;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final p = Offset(i / (values.length - 1) * size.width,
          (hi - values[i]) / range * (size.height - 2) + 1);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.25), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values;
}

class DonutSegment {
  const DonutSegment(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.segments, this.size = 140, this.center});

  final List<DonutSegment> segments;
  final double size;
  final Widget? center;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DonutPainter(segments),
          child: Center(child: center),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments);
  final List<DonutSegment> segments;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final total = segments.fold<double>(0, (s, e) => s + e.value);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total <= 0) {
      canvas.drawArc(rect, 0, 2 * pi, false, paint..color = AppColors.surface2);
      return;
    }
    var angle = -pi / 2;
    const gap = 0.03;
    for (final s in segments) {
      final sweep = s.value / total * 2 * pi;
      final drawSweep = segments.length > 1 ? max(0.0, sweep - gap) : sweep;
      canvas.drawArc(rect, angle, drawSweep, false, paint..color = s.color);
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
