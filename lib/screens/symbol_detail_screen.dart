import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/binance_api.dart';
import '../state/candle_feed.dart';
import '../state/market_provider.dart';
import '../state/portfolio_provider.dart';
import '../state/watchlist_provider.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/candlestick_chart.dart';
import '../widgets/common.dart';
import '../widgets/line_chart.dart';
import '../widgets/trade_sheet.dart';

class SymbolDetailScreen extends StatefulWidget {
  const SymbolDetailScreen({super.key, required this.symbol});
  final String symbol;

  @override
  State<SymbolDetailScreen> createState() => _SymbolDetailScreenState();
}

class _SymbolDetailScreenState extends State<SymbolDetailScreen> {
  String _interval = '1h';
  bool _candles = true;
  late CandleFeed _feed;

  @override
  void initState() {
    super.initState();
    context.read<MarketProvider>().ensureSymbols([widget.symbol]);
    _feed = _createFeed();
  }

  CandleFeed _createFeed() =>
      CandleFeed(context.read<BinanceApi>(), widget.symbol, _interval)..load();

  void _setInterval(String interval) {
    if (interval == _interval) return;
    setState(() {
      _interval = interval;
      _feed.dispose();
      _feed = _createFeed();
    });
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ticker = context.watch<MarketProvider>().ticker(widget.symbol);
    final watchlist = context.watch<WatchlistProvider>();
    final watched = watchlist.contains(widget.symbol);
    final base = Ticker.baseOf(widget.symbol);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          CoinAvatar(symbol: widget.symbol, size: 30),
          const SizedBox(width: 10),
          Text('$base/USDT', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        actions: [
          IconButton(
            tooltip: watched ? 'Remove from watchlist' : 'Add to watchlist',
            icon: Icon(watched ? Icons.star_rounded : Icons.star_border_rounded,
                color: watched ? AppColors.accent : null),
            onPressed: () {
              final added = watchlist.toggle(widget.symbol);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 1),
                  content: Text(added ? '$base added to watchlist' : '$base removed from watchlist'),
                ));
            },
          ),
          const ConnectionIndicator(),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
            _PriceHeader(ticker: ticker),
            _ChartToolbar(
              interval: _interval,
              candles: _candles,
              onInterval: _setInterval,
              onToggle: (v) => setState(() => _candles = v),
            ),
            SizedBox(
              height: 380,
              child: ListenableBuilder(
                listenable: _feed,
                builder: (context, _) {
                  if (_feed.loading && _feed.candles.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (_feed.error != null && _feed.candles.isEmpty) {
                    return ErrorRetry(message: _feed.error!, onRetry: _feed.load);
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 0, 0),
                    child: _candles
                        ? CandlestickChart(candles: _feed.candles, interval: _interval)
                        : PriceLineChart(candles: _feed.candles, interval: _interval),
                  );
                },
              ),
            ),
            if (_candles)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Text('Pinch to zoom · drag to pan · long-press for details · double-tap to reset',
                    style: TextStyle(color: AppColors.textDim, fontSize: 11)),
              ),
            if (ticker != null) _StatsGrid(ticker: ticker),
            _PositionCard(symbol: widget.symbol, price: ticker?.price ?? 0),
            _SymbolTrades(symbol: widget.symbol),
          ]),
        ),
        _TradeBar(symbol: widget.symbol, enabled: ticker != null),
      ]),
    );
  }
}

class _PriceHeader extends StatelessWidget {
  const _PriceHeader({required this.ticker});
  final Ticker? ticker;

  @override
  Widget build(BuildContext context) {
    final t = ticker;
    if (t == null) return const SizedBox(height: 72);
    final color = AppColors.forChange(t.changePercent);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FlashPrice(
          price: t.price,
          prefix: '\$',
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Row(children: [
          Text('${t.change >= 0 ? '+' : ''}${fmtPrice(t.change)}',
              style: numStyle.copyWith(color: color, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          ChangeBadge(percent: t.changePercent, filled: false),
          const SizedBox(width: 8),
          const Text('24h', style: TextStyle(color: AppColors.textDim)),
        ]),
      ]),
    );
  }
}

class _ChartToolbar extends StatelessWidget {
  const _ChartToolbar({
    required this.interval,
    required this.candles,
    required this.onInterval,
    required this.onToggle,
  });
  final String interval;
  final bool candles;
  final ValueChanged<String> onInterval;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: BinanceApi.intervals.map((i) {
                  final selected = i == interval;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ChoiceChip(
                      label: Text(i.toUpperCase()),
                      selected: selected,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.black : AppColors.textDim,
                      ),
                      selectedColor: AppColors.accent,
                      onSelected: (_) => onInterval(i),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          IconButton(
            tooltip: candles ? 'Line chart' : 'Candlestick chart',
            onPressed: () => onToggle(!candles),
            icon: Icon(candles ? Icons.show_chart_rounded : Icons.candlestick_chart_rounded),
          ),
        ]),
      );
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.ticker});
  final Ticker ticker;

  @override
  Widget build(BuildContext context) {
    final stats = [
      ('24h High', fmtPrice(ticker.high)),
      ('24h Low', fmtPrice(ticker.low)),
      ('Open', fmtPrice(ticker.open)),
      ('24h Vol (${ticker.base})', fmtCompact(ticker.volume)),
      ('24h Vol (USDT)', fmtCompact(ticker.quoteVolume)),
      ('Range', '${((ticker.high - ticker.low) / (ticker.low == 0 ? 1 : ticker.low) * 100).toStringAsFixed(2)}%'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.2,
            children: stats
                .map((s) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(s.$1, style: const TextStyle(color: AppColors.textDim, fontSize: 11)),
                        const SizedBox(height: 3),
                        Text(s.$2, style: numStyle.copyWith(fontWeight: FontWeight.w600, fontSize: 13)),
                      ],
                    ))
                .toList(),
          ),
        ),
      ),
    );
  }
}

class _PositionCard extends StatelessWidget {
  const _PositionCard({required this.symbol, required this.price});
  final String symbol;
  final double price;

  @override
  Widget build(BuildContext context) {
    final holding = context.watch<PortfolioProvider>().holdings[symbol];
    if (holding == null) return const SizedBox.shrink();
    final value = holding.quantity * price;
    final pnl = value - holding.costBasis;
    final pnlPct = holding.costBasis == 0 ? 0.0 : pnl / holding.costBasis * 100;
    final color = AppColors.forChange(pnl);
    Widget cell(String label, String value, [Color? c]) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: AppColors.textDim, fontSize: 11)),
            const SizedBox(height: 3),
            Text(value, style: numStyle.copyWith(fontWeight: FontWeight.w600, color: c)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your position', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Row(children: [
              cell('Quantity', fmtQty(holding.quantity)),
              cell('Avg cost', fmtPrice(holding.avgPrice)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              cell('Market value', fmtUsd(value)),
              cell('Unrealized P&L', '${fmtSignedUsd(pnl)} (${fmtPct(pnlPct)})', color),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _SymbolTrades extends StatelessWidget {
  const _SymbolTrades({required this.symbol});
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final trades = context
        .watch<PortfolioProvider>()
        .trades
        .where((t) => t.symbol == symbol)
        .take(10)
        .toList();
    if (trades.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader('Your trades'),
      for (final t in trades) TradeTile(trade: t),
    ]);
  }
}

class TradeTile extends StatelessWidget {
  const TradeTile({super.key, required this.trade});
  final Trade trade;

  @override
  Widget build(BuildContext context) {
    final isBuy = trade.side == TradeSide.buy;
    final color = isBuy ? AppColors.up : AppColors.down;
    return ListTile(
      dense: true,
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
        child: Icon(isBuy ? Icons.south_west_rounded : Icons.north_east_rounded, color: color, size: 18),
      ),
      title: Text('${isBuy ? 'Buy' : 'Sell'} ${Ticker.baseOf(trade.symbol)}',
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(tradeTimeFormat.format(trade.time), style: const TextStyle(color: AppColors.textDim)),
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${fmtQty(trade.quantity)} @ ${fmtPrice(trade.price)}', style: numStyle.copyWith(fontSize: 13)),
        Text(fmtUsd(trade.total), style: numStyle.copyWith(color: AppColors.textDim, fontSize: 12)),
      ]),
    );
  }
}

class _TradeBar extends StatelessWidget {
  const _TradeBar({required this.symbol, required this.enabled});
  final String symbol;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget button(TradeSide side) {
      final isBuy = side == TradeSide.buy;
      return Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: isBuy ? AppColors.up : AppColors.down,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: enabled ? () => showTradeSheet(context, symbol, side) : null,
          child: Text(isBuy ? 'Buy' : 'Sell', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(children: [button(TradeSide.buy), const SizedBox(width: 12), button(TradeSide.sell)]),
      ),
    );
  }
}
