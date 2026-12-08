import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_trader/models/models.dart';
import 'package:stock_trader/state/portfolio_provider.dart';
import 'package:stock_trader/widgets/chart_utils.dart';

void main() {
  late PortfolioProvider portfolio;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    portfolio = PortfolioProvider(await SharedPreferences.getInstance());
  });

  test('buy deducts cost plus fee and averages price', () {
    expect(portfolio.buy('BTCUSDT', 0.5, 50000), isNull);
    expect(portfolio.buy('BTCUSDT', 0.5, 60000), isNull);
    final h = portfolio.holdings['BTCUSDT']!;
    expect(h.quantity, 1);
    expect(h.avgPrice, 55000);
    expect(portfolio.cash, closeTo(100000 - 55000 * 1.001, 1e-6));
  });

  test('buy rejects insufficient funds', () {
    expect(portfolio.buy('BTCUSDT', 2, 60000), isNotNull);
    expect(portfolio.cash, PortfolioProvider.initialCash);
  });

  test('sell realizes P&L and closes position', () {
    portfolio.buy('ETHUSDT', 10, 2000);
    expect(portfolio.sell('ETHUSDT', 11, 2500), isNotNull);
    expect(portfolio.sell('ETHUSDT', 10, 2500), isNull);
    expect(portfolio.holdings.containsKey('ETHUSDT'), isFalse);
    expect(portfolio.realizedPnl, closeTo(5000 - 25, 1e-6));
    expect(portfolio.trades.length, 2);
  });

  test('max buy quantity spends all cash including fee', () {
    final qty = portfolio.maxBuyQuantity(100);
    expect(portfolio.buy('SOLUSDT', qty, 100), isNull);
    expect(portfolio.cash, closeTo(0, 1e-6));
  });

  test('portfolio persists across instances', () async {
    portfolio.buy('BNBUSDT', 3, 600);
    final reloaded = PortfolioProvider(await SharedPreferences.getInstance());
    expect(reloaded.quantityOf('BNBUSDT'), 3);
    expect(reloaded.trades.single.side, TradeSide.buy);
  });

  test('sma averages closes', () {
    final candles = [1.0, 2.0, 3.0, 4.0]
        .map((c) => Candle(time: DateTime(2026), open: c, high: c, low: c, close: c, volume: 1))
        .toList();
    expect(sma(candles, 2), [null, 1.5, 2.5, 3.5]);
  });
}
