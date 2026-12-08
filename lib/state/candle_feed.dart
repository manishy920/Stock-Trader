import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/binance_api.dart';
import '../services/live_socket.dart';

/// Historical candles for one symbol/interval, kept current by the kline
/// WebSocket stream.
class CandleFeed extends ChangeNotifier {
  CandleFeed(this._api, this.symbol, this.interval);

  final BinanceApi _api;
  final String symbol;
  final String interval;

  List<Candle> candles = [];
  bool loading = true;
  String? error;
  LiveSocket? _socket;
  bool _disposed = false;

  Future<void> load() async {
    loading = true;
    error = null;
    _notify();
    try {
      candles = await _api.fetchKlines(symbol, interval);
    } catch (_) {
      error = 'Failed to load chart data';
    }
    loading = false;
    _notify();
    if (_disposed || _socket != null) return;
    _socket = LiveSocket(
      urlBuilder: () => _api.klineStreamUri(symbol, interval),
      onMessage: _onMessage,
    )..connect();
  }

  void _onMessage(dynamic msg) {
    if (msg is! Map || msg['e'] != 'kline') return;
    final candle = Candle.fromStream(msg['k'] as Map<String, dynamic>);
    if (candles.isNotEmpty && candles.last.time == candle.time) {
      candles[candles.length - 1] = candle;
    } else if (candles.isEmpty || candle.time.isAfter(candles.last.time)) {
      candles.add(candle);
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _socket?.close();
    super.dispose();
  }
}
