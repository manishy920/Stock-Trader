import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/home_shell.dart';
import 'services/binance_api.dart';
import 'state/market_provider.dart';
import 'state/portfolio_provider.dart';
import 'state/watchlist_provider.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final api = BinanceApi();
  final market = MarketProvider(api);
  final watchlist = WatchlistProvider(prefs);
  final portfolio = PortfolioProvider(prefs);

  // Watched and held symbols always get live prices, even outside the top list.
  void syncStreams() => market.ensureSymbols({...watchlist.symbols, ...portfolio.holdings.keys});
  watchlist.addListener(syncStreams);
  portfolio.addListener(syncStreams);
  syncStreams();
  market.init();

  runApp(MultiProvider(
    providers: [
      Provider.value(value: api),
      ChangeNotifierProvider.value(value: market),
      ChangeNotifierProvider.value(value: watchlist),
      ChangeNotifierProvider.value(value: portfolio),
    ],
    child: const StockTraderApp(),
  ));
}

class StockTraderApp extends StatelessWidget {
  const StockTraderApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Stock Trader',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeShell(),
      );
}
