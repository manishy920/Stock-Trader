import 'package:intl/intl.dart';

final _grouped2 = NumberFormat('#,##0.00', 'en_US');
final _upTo4 = NumberFormat('#,##0.00##', 'en_US');
final _upTo6 = NumberFormat('0.0000##', 'en_US');
final _compact = NumberFormat.compact(locale: 'en_US');
final _qty = NumberFormat('#,##0.######', 'en_US');

/// Price with precision adapted to its magnitude (BTC vs. SHIB).
String fmtPrice(double v) {
  final a = v.abs();
  if (a >= 1000) return _grouped2.format(v);
  if (a >= 1) return _upTo4.format(v);
  if (a >= 0.01) return _upTo6.format(v);
  return v.toStringAsFixed(8);
}

String fmtUsd(double v) => '${v < 0 ? '-' : ''}\$${_grouped2.format(v.abs())}';

String fmtSignedUsd(double v) => '${v >= 0 ? '+' : '-'}\$${_grouped2.format(v.abs())}';

String fmtCompact(double v) => _compact.format(v);

String fmtPct(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)}%';

String fmtQty(double v) => _qty.format(v);

DateFormat axisTimeFormat(String interval) => switch (interval) {
      '1d' || '1w' => DateFormat('MMM d'),
      '4h' => DateFormat('d MMM HH:mm'),
      _ => DateFormat('HH:mm'),
    };

final crosshairTimeFormat = DateFormat('MMM d, HH:mm');
final tradeTimeFormat = DateFormat('MMM d, HH:mm:ss');
