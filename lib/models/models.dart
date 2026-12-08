/// Live 24h market snapshot for one trading pair (e.g. BTCUSDT).
class Ticker {
  const Ticker({
    required this.symbol,
    required this.price,
    required this.open,
    required this.high,
    required this.low,
    required this.volume,
    required this.quoteVolume,
    this.prevPrice,
  });

  final String symbol;
  final double price;
  final double open;
  final double high;
  final double low;
  final double volume;
  final double quoteVolume;

  /// Price before the most recent live tick, used for flash animations.
  final double? prevPrice;

  double get change => price - open;
  double get changePercent => open == 0 ? 0 : (price - open) / open * 100;
  bool get isUp => price >= open;

  String get base => baseOf(symbol);

  static String baseOf(String symbol) =>
      symbol.endsWith('USDT') ? symbol.substring(0, symbol.length - 4) : symbol;

  factory Ticker.fromRest(Map<String, dynamic> j) => Ticker(
        symbol: j['symbol'] as String,
        price: double.parse(j['lastPrice'] as String),
        open: double.parse(j['openPrice'] as String),
        high: double.parse(j['highPrice'] as String),
        low: double.parse(j['lowPrice'] as String),
        volume: double.parse(j['volume'] as String),
        quoteVolume: double.parse(j['quoteVolume'] as String),
      );

  /// Parses a Binance `24hrMiniTicker` WebSocket event.
  factory Ticker.fromMiniTicker(Map<String, dynamic> j, {Ticker? previous}) =>
      Ticker(
        symbol: j['s'] as String,
        price: double.parse(j['c'] as String),
        open: double.parse(j['o'] as String),
        high: double.parse(j['h'] as String),
        low: double.parse(j['l'] as String),
        volume: double.parse(j['v'] as String),
        quoteVolume: double.parse(j['q'] as String),
        prevPrice: previous?.price,
      );
}

class Candle {
  const Candle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  bool get isUp => close >= open;

  /// Parses one row of the REST `/api/v3/klines` response.
  factory Candle.fromRest(List<dynamic> r) => Candle(
        time: DateTime.fromMillisecondsSinceEpoch(r[0] as int),
        open: double.parse(r[1] as String),
        high: double.parse(r[2] as String),
        low: double.parse(r[3] as String),
        close: double.parse(r[4] as String),
        volume: double.parse(r[5] as String),
      );

  /// Parses the `k` object of a `kline` WebSocket event.
  factory Candle.fromStream(Map<String, dynamic> k) => Candle(
        time: DateTime.fromMillisecondsSinceEpoch(k['t'] as int),
        open: double.parse(k['o'] as String),
        high: double.parse(k['h'] as String),
        low: double.parse(k['l'] as String),
        close: double.parse(k['c'] as String),
        volume: double.parse(k['v'] as String),
      );
}

class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.avgPrice,
  });

  final String symbol;
  final double quantity;
  final double avgPrice;

  double get costBasis => quantity * avgPrice;

  Map<String, dynamic> toJson() =>
      {'symbol': symbol, 'quantity': quantity, 'avgPrice': avgPrice};

  factory Holding.fromJson(Map<String, dynamic> j) => Holding(
        symbol: j['symbol'] as String,
        quantity: (j['quantity'] as num).toDouble(),
        avgPrice: (j['avgPrice'] as num).toDouble(),
      );
}

enum TradeSide { buy, sell }

class Trade {
  const Trade({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.price,
    required this.fee,
    required this.time,
  });

  final String id;
  final String symbol;
  final TradeSide side;
  final double quantity;
  final double price;
  final double fee;
  final DateTime time;

  double get total => quantity * price;

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'side': side.name,
        'quantity': quantity,
        'price': price,
        'fee': fee,
        'time': time.millisecondsSinceEpoch,
      };

  factory Trade.fromJson(Map<String, dynamic> j) => Trade(
        id: j['id'] as String,
        symbol: j['symbol'] as String,
        side: TradeSide.values.byName(j['side'] as String),
        quantity: (j['quantity'] as num).toDouble(),
        price: (j['price'] as num).toDouble(),
        fee: (j['fee'] as num).toDouble(),
        time: DateTime.fromMillisecondsSinceEpoch(j['time'] as int),
      );
}
