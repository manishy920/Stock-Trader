import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/binance_api.dart';
import '../services/live_socket.dart';

/// Holds live tickers for every USDT pair. The top pairs by volume (plus any
/// watched or held symbols) are streamed in real time over one WebSocket.
class MarketProvider extends ChangeNotifier {
  MarketProvider(this._api) {
    _flush = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (_dirty) {
        _dirty = false;
        notifyListeners();
      }
    });
  }

  static const topCount = 60;

  final BinanceApi _api;
  final Map<String, Ticker> _tickers = {};
  final List<String> _top = [];
  final Set<String> _streams = {};
  final Map<String, List<double>> _sparks = {};
  final Set<String> _sparkPending = {};
  LiveSocket? _socket;
  late final Timer _flush;
  bool _dirty = false;
  bool _disposed = false;

  bool loading = true;
  String? error;
  SocketStatus status = SocketStatus.connecting;
  DateTime? lastUpdate;

  List<Ticker> get topMarkets =>
      _top.map((s) => _tickers[s]).whereType<Ticker>().toList();
  List<Ticker> get allTickers => _tickers.values.toList();
  Ticker? ticker(String symbol) => _tickers[symbol];
  bool isLive(String symbol) => _streams.contains(symbol);

  double priceOf(String symbol) => _tickers[symbol]?.price ?? 0;

  Future<void> init() async {
    loading = _tickers.isEmpty;
    error = null;
    _sparkPending.clear();
    notifyListeners();
    try {
      final list = await _api.fetch24hTickers();
      for (final t in list) {
        _tickers[t.symbol] = t;
      }
      list.sort((a, b) => b.quoteVolume.compareTo(a.quoteVolume));
      _top
        ..clear()
        ..addAll(list.take(topCount).map((t) => t.symbol));
      ensureSymbols(_top);
      if (_socket == null) _connect();
    } catch (e) {
      error = 'Could not load market data. Check your connection.';
    }
    loading = false;
    if (!_disposed) notifyListeners();
  }

  /// Makes sure the given symbols receive live updates.
  void ensureSymbols(Iterable<String> symbols) {
    final fresh = symbols.where((s) => !_streams.contains(s)).toList();
    if (fresh.isEmpty) return;
    _streams.addAll(fresh);
    _subscribe(fresh);
  }

  void _subscribe(Iterable<String> symbols) {
    // Binance closes the connection on a SUBSCRIBE with no streams.
    if (symbols.isEmpty) return;
    _socket?.send({
      'method': 'SUBSCRIBE',
      'params': symbols.map((s) => '${s.toLowerCase()}@miniTicker').toList(),
      'id': DateTime.now().millisecondsSinceEpoch,
    });
  }

  void _connect() {
    _socket = LiveSocket(
      urlBuilder: () => _api.miniTickerStreamUri(_top),
      onMessage: _onMessage,
      onStatus: (s) {
        status = s;
        if (!_disposed) notifyListeners();
      },
      // Streams added outside the URL (watchlist, holdings) are re-subscribed.
      onConnected: () => _subscribe(_streams.where((s) => !_top.contains(s))),
    )..connect();
  }

  void _onMessage(dynamic msg) {
    if (msg is! Map) return;
    final data = msg['data'];
    if (data is! Map<String, dynamic> || data['e'] != '24hrMiniTicker') return;
    final symbol = data['s'] as String;
    _tickers[symbol] =
        Ticker.fromMiniTicker(data, previous: _tickers[symbol]);
    lastUpdate = DateTime.now();
    _dirty = true;
  }

  /// Last 24 hourly closes, fetched lazily and cached.
  List<double>? sparkline(String symbol) {
    final cached = _sparks[symbol];
    if (cached == null && _sparkPending.add(symbol)) {
      _api.fetchKlines(symbol, '1h', limit: 24).then((candles) {
        _sparks[symbol] = candles.map((c) => c.close).toList();
        _sparkPending.remove(symbol);
        _dirty = true;
      }).catchError((_) {
        // Leave it pending so a failing symbol isn't retried every frame.
      });
    }
    return cached;
  }

  @override
  void dispose() {
    _disposed = true;
    _flush.cancel();
    _socket?.close();
    super.dispose();
  }
}
