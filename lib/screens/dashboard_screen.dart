import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/market_provider.dart';
import '../state/portfolio_provider.dart';
import '../state/watchlist_provider.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/small_charts.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigate});

  /// Switches the bottom-navigation tab (1 = Markets, 2 = Watchlist, 3 = Portfolio).
  final ValueChanged<int> onNavigate;

  static const _featured = ['BTCUSDT', 'ETHUSDT', 'BNBUSDT', 'SOLUSDT', 'XRPUSDT'];

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final watchlist = context.watch<WatchlistProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: const [ConnectionIndicator()],
      ),
      body: RefreshIndicator(
        onRefresh: market.init,
        child: market.loading
            ? const Center(child: CircularProgressIndicator())
            : market.error != null && market.allTickers.isEmpty
                ? ListView(children: [ErrorRetry(message: market.error!, onRetry: market.init)])
                : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                    _PortfolioSummary(onTap: () => onNavigate(3)),
                    const SectionHeader('Market overview'),
                    SizedBox(
                      height: 132,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: _featured
                            .map(market.ticker)
                            .whereType<Ticker>()
                            .map((t) => _FeaturedCard(ticker: t))
                            .toList(),
                      ),
                    ),
                    const _MarketBreadth(),
                    _Movers(tickers: market.topMarkets),
                    SectionHeader('Watchlist', action: 'See all', onAction: () => onNavigate(2)),
                    if (watchlist.symbols.isEmpty)
                      const EmptyState(icon: Icons.star_border_rounded, title: 'No symbols yet')
                    else
                      ...watchlist.symbols
                          .take(5)
                          .map(market.ticker)
                          .whereType<Ticker>()
                          .map((t) => TickerTile(ticker: t)),
                  ]),
      ),
    );
  }
}

class _PortfolioSummary extends StatelessWidget {
  const _PortfolioSummary({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final portfolio = context.watch<PortfolioProvider>();
    final equity = portfolio.equity(market.priceOf);
    final pnl = equity - PortfolioProvider.initialCash;
    final pnlPct = pnl / PortfolioProvider.initialCash * 100;
    final invested = portfolio.holdingsValue(market.priceOf);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2A2410), Color(0xFF161A1E)],
            ),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.account_balance_wallet_outlined, size: 16, color: AppColors.textDim),
              SizedBox(width: 6),
              Text('Total equity · Paper account', style: TextStyle(color: AppColors.textDim)),
            ]),
            const SizedBox(height: 8),
            Text(fmtUsd(equity), style: numStyle.copyWith(fontSize: 30, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${fmtSignedUsd(pnl)} (${fmtPct(pnlPct)}) all time',
                style: numStyle.copyWith(color: AppColors.forChange(pnl), fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            Row(children: [
              _metric('Cash', fmtUsd(portfolio.cash)),
              _metric('Invested', fmtUsd(invested)),
              _metric('Positions', '${portfolio.holdings.length}'),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _metric(String label, String value) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
          const SizedBox(height: 2),
          Text(value, style: numStyle.copyWith(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
        ]),
      );
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.ticker});
  final Ticker ticker;

  @override
  Widget build(BuildContext context) {
    final spark = context.read<MarketProvider>().sparkline(ticker.symbol);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: SizedBox(
        width: 168,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openSymbol(context, ticker.symbol),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CoinAvatar(symbol: ticker.symbol, size: 26),
                  const SizedBox(width: 8),
                  Text(ticker.base, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(fmtPct(ticker.changePercent),
                      style: numStyle.copyWith(
                          color: AppColors.forChange(ticker.changePercent),
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 8),
                FlashPrice(
                    price: ticker.price,
                    prefix: '\$',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const Spacer(),
                Sparkline(values: spark == null ? null : [...spark, ticker.price], width: 144, height: 34),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// How many of the top markets are up vs. down over 24h.
class _MarketBreadth extends StatelessWidget {
  const _MarketBreadth();

  @override
  Widget build(BuildContext context) {
    final top = context.watch<MarketProvider>().topMarkets;
    if (top.isEmpty) return const SizedBox.shrink();
    final up = top.where((t) => t.changePercent >= 0).length;
    final down = top.length - up;
    final avg = top.fold<double>(0, (s, t) => s + t.changePercent) / top.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('Top ${top.length} sentiment', style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('Avg ${fmtPct(avg)}',
                  style: numStyle.copyWith(color: AppColors.forChange(avg), fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Row(children: [
                Expanded(flex: up == 0 ? 1 : up * 10, child: Container(height: 8, color: AppColors.up)),
                const SizedBox(width: 2),
                Expanded(flex: down == 0 ? 1 : down * 10, child: Container(height: 8, color: AppColors.down)),
              ]),
            ),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.arrow_drop_up_rounded, color: AppColors.up, size: 18),
              Text('$up rising', style: const TextStyle(color: AppColors.up, fontSize: 12)),
              const Spacer(),
              Text('$down falling', style: const TextStyle(color: AppColors.down, fontSize: 12)),
              const Icon(Icons.arrow_drop_down_rounded, color: AppColors.down, size: 18),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Movers extends StatefulWidget {
  const _Movers({required this.tickers});
  final List<Ticker> tickers;

  @override
  State<_Movers> createState() => _MoversState();
}

class _MoversState extends State<_Movers> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final list = [...widget.tickers];
    switch (_tab) {
      case 0:
        list.sort((a, b) => b.changePercent.compareTo(a.changePercent));
      case 1:
        list.sort((a, b) => a.changePercent.compareTo(b.changePercent));
      default:
        list.sort((a, b) => b.quoteVolume.compareTo(a.quoteVolume));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader('Top movers'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 0, label: Text('Gainers')),
            ButtonSegment(value: 1, label: Text('Losers')),
            ButtonSegment(value: 2, label: Text('Volume')),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
      ),
      const SizedBox(height: 4),
      ...list.take(5).indexed.map((e) => TickerTile(ticker: e.$2, rank: e.$1 + 1, showSpark: false)),
    ]);
  }
}
