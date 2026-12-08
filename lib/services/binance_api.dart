import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';

/// Free, key-less Binance public market-data endpoints.
///
/// `binance.vision` hosts are the market-data-only mirrors, which are reachable
/// from more regions than `api.binance.com`.
class BinanceApi {
  BinanceApi({http.Client? client}) : _client = client ?? http.Client();

  static const restBase = 'https://data-api.binance.vision';
  static const wsBase = 'wss://data-stream.binance.vision';

  static const intervals = ['1m', '5m', '15m', '1h', '4h', '1d', '1w'];

  // Stablecoins / fiat pairs aren't interesting to trade against USDT.
  static const _excludedBases = {
    'USDC', 'FDUSD', 'TUSD', 'BUSD', 'DAI', 'USDP', 'EUR', 'AEUR', 'USDE',
    'XUSD', 'USD1', 'EURI', 'BFUSD', 'RLUSD', 'GBP', 'TRY', 'BRL',
  };

  final http.Client _client;

  /// All actively traded USDT pairs with their 24h stats.
  Future<List<Ticker>> fetch24hTickers() async {
    final res = await _client
        .get(Uri.parse('$restBase/api/v3/ticker/24hr'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final list = jsonDecode(res.body) as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .where((j) {
          final s = j['symbol'] as String;
          if (!s.endsWith('USDT')) return false;
          final base = Ticker.baseOf(s);
          if (_excludedBases.contains(base)) return false;
          if (base.endsWith('UP') || base.endsWith('DOWN')) return false;
          return (j['count'] as num? ?? 0) > 0;
        })
        .map(Ticker.fromRest)
        .where((t) => t.price > 0)
        .toList();
  }

  Future<List<Candle>> fetchKlines(
    String symbol,
    String interval, {
    int limit = 500,
  }) async {
    final uri = Uri.parse('$restBase/api/v3/klines').replace(queryParameters: {
      'symbol': symbol,
      'interval': interval,
      'limit': '$limit',
    });
    final res = await _client.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final rows = jsonDecode(res.body) as List<dynamic>;
    return rows.map((r) => Candle.fromRest(r as List<dynamic>)).toList();
  }

  /// Combined stream: messages arrive as `{"stream": ..., "data": {...}}`.
  Uri miniTickerStreamUri(Iterable<String> symbols) => Uri.parse(
      '$wsBase/stream?streams=${symbols.map((s) => '${s.toLowerCase()}@miniTicker').join('/')}');

  /// Raw stream: messages are the kline event itself.
  Uri klineStreamUri(String symbol, String interval) =>
      Uri.parse('$wsBase/ws/${symbol.toLowerCase()}@kline_$interval');
}
