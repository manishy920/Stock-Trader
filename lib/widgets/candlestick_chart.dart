import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../models/models.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'chart_utils.dart';

/// Interactive OHLC chart with volume bars and MA overlays.
///
/// Drag to pan, pinch to zoom, long-press for the crosshair, double-tap to
/// jump back to the latest candle.
class CandlestickChart extends StatefulWidget {
  const CandlestickChart({
    super.key,
    required this.candles,
    required this.interval,
    this.showVolume = true,
    this.showMa = true,
  });

  final List<Candle> candles;
  final String interval;
  final bool showVolume;
  final bool showMa;

  @override
  State<CandlestickChart> createState() => _CandlestickChartState();
}

class _CandlestickChartState extends State<CandlestickChart> {
  static const _defaultWidth = 9.0;

  double _candleWidth = _defaultWidth;
  double _offset = 0; // candles scrolled back from the latest one
  double _startWidth = _defaultWidth;
  double _startOffset = 0;
  Offset _startFocal = Offset.zero;
  Offset? _crosshair;

  @override
  void didUpdateWidget(CandlestickChart old) {
    super.didUpdateWidget(old);
    if (old.interval != widget.interval || !identical(old.candles, widget.candles)) {
      _offset = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ma7 = widget.showMa ? sma(widget.candles, 7) : null;
    final ma25 = widget.showMa ? sma(widget.candles, 25) : null;
    return LayoutBuilder(builder: (context, constraints) {
      final maxOffset = max(0.0, widget.candles.length - 10.0);
      return GestureDetector(
        onScaleStart: (d) {
          _startWidth = _candleWidth;
          _startOffset = _offset;
          _startFocal = d.focalPoint;
        },
        onScaleUpdate: (d) => setState(() {
          _candleWidth = (_startWidth * d.scale).clamp(3.0, 32.0);
          _offset = (_startOffset + (d.focalPoint.dx - _startFocal.dx) / _candleWidth)
              .clamp(0.0, maxOffset);
        }),
        onLongPressStart: (d) => setState(() => _crosshair = d.localPosition),
        onLongPressMoveUpdate: (d) => setState(() => _crosshair = d.localPosition),
        onLongPressEnd: (_) => setState(() => _crosshair = null),
        onDoubleTap: () => setState(() {
          _offset = 0;
          _candleWidth = _defaultWidth;
        }),
        child: CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _CandlePainter(
            candles: widget.candles,
            ma7: ma7,
            ma25: ma25,
            candleWidth: _candleWidth,
            offset: _offset,
            crosshair: _crosshair,
            showVolume: widget.showVolume,
            timeFormat: axisTimeFormat(widget.interval),
          ),
        ),
      );
    });
  }
}

class _CandlePainter extends CustomPainter {
  _CandlePainter({
    required this.candles,
    required this.ma7,
    required this.ma25,
    required this.candleWidth,
    required this.offset,
    required this.crosshair,
    required this.showVolume,
    required this.timeFormat,
  });

  final List<Candle> candles;
  final List<double?>? ma7;
  final List<double?>? ma25;
  final double candleWidth;
  final double offset;
  final Offset? crosshair;
  final bool showVolume;
  final DateFormat timeFormat;

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;
    final chartW = size.width - axisWidth;
    final totalH = size.height - timeAxisHeight;
    final priceH = showVolume ? totalH * 0.78 : totalH;
    final volH = totalH - priceH - 6;

    // Visible window, measured in (fractional) candle indices.
    final end = candles.length - offset;
    final start = max(0.0, end - chartW / candleWidth);
    final i0 = start.floor();
    final i1 = min(candles.length - 1, end.ceil() - 1);
    if (i1 < i0) return;
    double xOf(int i) => chartW - (end - i - 0.5) * candleWidth;

    var hi = -double.infinity, lo = double.infinity, maxVol = 0.0;
    for (var i = i0; i <= i1; i++) {
      final c = candles[i];
      hi = max(hi, c.high);
      lo = min(lo, c.low);
      maxVol = max(maxVol, c.volume);
    }
    if (hi == lo) {
      hi *= 1.001;
      lo *= 0.999;
    }
    final pad = (hi - lo) * 0.08;
    hi += pad;
    lo -= pad;
    double yOf(double p) => (hi - p) / (hi - lo) * priceH;
    double priceAt(double y) => hi - y / priceH * (hi - lo);

    // Grid and price axis.
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.6)
      ..strokeWidth = 0.5;
    const rows = 5;
    for (var k = 0; k <= rows; k++) {
      final y = priceH * k / rows;
      canvas.drawLine(Offset(0, y), Offset(chartW, y), gridPaint);
      final tp = layoutText(fmtPrice(priceAt(y)));
      tp.paint(canvas, Offset(chartW + 6, (y - tp.height / 2).clamp(0, priceH - tp.height)));
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, chartW, totalH));

    final bodyW = max(1.0, candleWidth * 0.7);
    final wick = Paint()..strokeWidth = 1;
    final body = Paint();
    for (var i = i0; i <= i1; i++) {
      final c = candles[i];
      final x = xOf(i);
      final color = c.isUp ? AppColors.up : AppColors.down;

      if (showVolume && maxVol > 0) {
        final h = c.volume / maxVol * volH;
        canvas.drawRect(
          Rect.fromLTWH(x - bodyW / 2, totalH - h, bodyW, h),
          Paint()..color = color.withValues(alpha: 0.35),
        );
      }

      wick.color = color;
      canvas.drawLine(Offset(x, yOf(c.high)), Offset(x, yOf(c.low)), wick);
      final top = yOf(max(c.open, c.close));
      final bottom = max(top + 1, yOf(min(c.open, c.close)));
      body.color = color;
      canvas.drawRect(Rect.fromLTRB(x - bodyW / 2, top, x + bodyW / 2, bottom), body);
    }

    void drawMa(List<double?>? values, Color color) {
      if (values == null) return;
      final path = Path();
      var started = false;
      for (var i = i0; i <= i1; i++) {
        final v = values[i];
        if (v == null) continue;
        final p = Offset(xOf(i), yOf(v));
        started ? path.lineTo(p.dx, p.dy) : path.moveTo(p.dx, p.dy);
        started = true;
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    drawMa(ma7, AppColors.accent);
    drawMa(ma25, AppColors.ma);
    canvas.restore();

    // Time axis: one label roughly every 90px, aligned to index multiples.
    final step = max(1, (90 / candleWidth).ceil());
    for (var i = i0 - i0 % step; i <= i1; i += step) {
      if (i < i0) continue;
      final x = xOf(i);
      final tp = layoutText(timeFormat.format(candles[i].time));
      if (x - tp.width / 2 < 0 || x + tp.width / 2 > chartW) continue;
      tp.paint(canvas, Offset(x - tp.width / 2, totalH + 5));
    }

    // Latest price line.
    final last = candles.last;
    final lastY = yOf(last.close);
    final lastColor = last.isUp ? AppColors.up : AppColors.down;
    if (lastY >= 0 && lastY <= priceH) {
      drawDashedLine(canvas, Offset(0, lastY), Offset(chartW, lastY),
          Paint()
            ..color = lastColor.withValues(alpha: 0.8)
            ..strokeWidth = 0.8);
      drawLabelBox(canvas, fmtPrice(last.close), Offset(chartW + 2, lastY - 8), lastColor,
          width: axisWidth - 4);
    }

    // MA legend.
    if (ma7 != null && ma25 != null && crosshair == null) {
      final idx = i1;
      final legend = TextPainter(
        text: TextSpan(style: numStyle.copyWith(fontSize: 10), children: [
          TextSpan(
              text: 'MA7 ${ma7![idx] == null ? '-' : fmtPrice(ma7![idx]!)}   ',
              style: const TextStyle(color: AppColors.accent)),
          TextSpan(
              text: 'MA25 ${ma25![idx] == null ? '-' : fmtPrice(ma25![idx]!)}',
              style: const TextStyle(color: AppColors.ma)),
        ]),
        textDirection: TextDirection.ltr,
      )..layout();
      legend.paint(canvas, const Offset(4, 4));
    }

    final cross = crosshair;
    if (cross == null) return;
    final idx = (end - 0.5 - (chartW - cross.dx) / candleWidth).round().clamp(i0, i1);
    final c = candles[idx];
    final x = xOf(idx);
    final y = cross.dy.clamp(0.0, priceH);
    final crossPaint = Paint()
      ..color = Colors.white54
      ..strokeWidth = 0.7;
    drawDashedLine(canvas, Offset(x, 0), Offset(x, totalH), crossPaint);
    drawDashedLine(canvas, Offset(0, y), Offset(chartW, y), crossPaint);
    drawLabelBox(canvas, fmtPrice(priceAt(y)), Offset(chartW + 2, y - 8), AppColors.surface2,
        width: axisWidth - 4);
    final timeLabel = crosshairTimeFormat.format(c.time);
    final tw = layoutText(timeLabel).width + 8;
    drawLabelBox(canvas, timeLabel,
        Offset((x - tw / 2).clamp(0, chartW - tw), totalH + 1), AppColors.surface2);

    // OHLC readout.
    final pct = c.open == 0 ? 0.0 : (c.close - c.open) / c.open * 100;
    final color = c.isUp ? AppColors.up : AppColors.down;
    final info = TextPainter(
      text: TextSpan(style: numStyle.copyWith(fontSize: 10, color: AppColors.textDim), children: [
        const TextSpan(text: 'O '),
        TextSpan(text: '${fmtPrice(c.open)}  ', style: TextStyle(color: color)),
        const TextSpan(text: 'H '),
        TextSpan(text: '${fmtPrice(c.high)}  ', style: TextStyle(color: color)),
        const TextSpan(text: 'L '),
        TextSpan(text: '${fmtPrice(c.low)}  ', style: TextStyle(color: color)),
        const TextSpan(text: 'C '),
        TextSpan(text: '${fmtPrice(c.close)}  ', style: TextStyle(color: color)),
        TextSpan(text: fmtPct(pct), style: TextStyle(color: color)),
        const TextSpan(text: '\nVol '),
        TextSpan(text: fmtCompact(c.volume), style: const TextStyle(color: Colors.white70)),
      ]),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: chartW - 8);
    final box = Rect.fromLTWH(2, 2, info.width + 8, info.height + 6);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(4)),
        Paint()..color = AppColors.bg.withValues(alpha: 0.85));
    info.paint(canvas, const Offset(6, 5));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
