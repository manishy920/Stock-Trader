import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/market_provider.dart';
import '../state/portfolio_provider.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/small_charts.dart';
import 'symbol_detail_screen.dart' show TradeTile;

class PortfolioScreen extends StatelessWidget {
  const PortfolioScreen({super.key, required this.onBrowse});
  final VoidCallback onBrowse;

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset paper account?'),
        content: Text('All holdings and trade history will be cleared and your balance '
            'set back to ${fmtUsd(PortfolioProvider.initialCash)}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.down, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) context.read<PortfolioProvider>().reset();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Portfolio', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              tooltip: 'Reset account',
              onPressed: () => _confirmReset(context),
              icon: const Icon(Icons.restart_alt_rounded),
            ),
            const ConnectionIndicator(),
          ],
        ),
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            const SliverToBoxAdapter(child: _Summary()),
            const SliverToBoxAdapter(child: _Allocation()),
            const SliverToBoxAdapter(
              child: TabBar(
                indicatorColor: AppColors.accent,
                labelColor: AppColors.accent,
                unselectedLabelColor: AppColors.textDim,
                tabs: [Tab(text: 'Holdings'), Tab(text: 'History')],
              ),
            ),
          ],
          body: TabBarView(children: [
            _Holdings(onBrowse: onBrowse),
            const _History(),
          ]),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary();

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final p = context.watch<PortfolioProvider>();
    final value = p.holdingsValue(market.priceOf);
    final cost = p.costBasis();
    final unrealized = value - cost;
    final equity = p.cash + value;
    final total = equity - PortfolioProvider.initialCash;

    Widget metric(String label, String v, [Color? color]) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
            const SizedBox(height: 3),
            Text(v,
                style: numStyle.copyWith(fontWeight: FontWeight.w600, color: color),
                overflow: TextOverflow.ellipsis),
          ]),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Total equity', style: TextStyle(color: AppColors.textDim)),
            const SizedBox(height: 6),
            Text(fmtUsd(equity), style: numStyle.copyWith(fontSize: 28, fontWeight: FontWeight.w800)),
            Text('${fmtSignedUsd(total)} (${fmtPct(total / PortfolioProvider.initialCash * 100)})',
                style: numStyle.copyWith(color: AppColors.forChange(total), fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            Row(children: [
              metric('Cash (USDT)', fmtUsd(p.cash)),
              metric('Holdings value', fmtUsd(value)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              metric('Unrealized P&L', fmtSignedUsd(unrealized), AppColors.forChange(unrealized)),
              metric('Realized P&L', fmtSignedUsd(p.realizedPnl), AppColors.forChange(p.realizedPnl)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Allocation extends StatelessWidget {
  const _Allocation();

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final p = context.watch<PortfolioProvider>();
    final items = p.holdings.values
        .map((h) => (h.symbol, h.quantity * market.priceOf(h.symbol)))
        .toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    // Show the five largest positions, group the rest as "Other", plus cash.
    final segments = <DonutSegment>[
      for (final (i, item) in items.take(5).indexed)
        DonutSegment(Ticker.baseOf(item.$1), item.$2, AppColors.palette[i % AppColors.palette.length]),
      if (items.length > 5)
        DonutSegment('Other', items.skip(5).fold(0.0, (s, e) => s + e.$2), AppColors.palette[6]),
      DonutSegment('USDT', p.cash, AppColors.textDim),
    ];
    final total = segments.fold<double>(0, (s, e) => s + e.value);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            DonutChart(
              segments: segments,
              size: 120,
              center: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Assets', style: TextStyle(color: AppColors.textDim, fontSize: 11)),
                Text('${segments.length}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              ]),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: segments
                    .map((s) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(3))),
                            const SizedBox(width: 8),
                            Expanded(child: Text(s.label, style: const TextStyle(fontSize: 13))),
                            Text(total == 0 ? '0%' : '${(s.value / total * 100).toStringAsFixed(1)}%',
                                style: numStyle.copyWith(fontSize: 13, color: AppColors.textDim)),
                          ]),
                        ))
                    .toList(),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Holdings extends StatelessWidget {
  const _Holdings({required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final holdings = context.watch<PortfolioProvider>().holdings.values.toList()
      ..sort((a, b) => (b.quantity * market.priceOf(b.symbol)).compareTo(a.quantity * market.priceOf(a.symbol)));
    if (holdings.isEmpty) {
      return SingleChildScrollView(
        child: EmptyState(
          icon: Icons.pie_chart_outline_rounded,
          title: 'No holdings yet',
          message: 'You have ${fmtUsd(PortfolioProvider.initialCash)} of virtual USDT to practise trading.',
          action: FilledButton(onPressed: onBrowse, child: const Text('Start trading')),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: holdings.length,
      separatorBuilder: (_, _) => const Divider(indent: 64),
      itemBuilder: (context, i) {
        final h = holdings[i];
        final price = market.priceOf(h.symbol);
        final value = h.quantity * price;
        final pnl = value - h.costBasis;
        final pnlPct = h.costBasis == 0 ? 0.0 : pnl / h.costBasis * 100;
        final color = AppColors.forChange(pnl);
        return InkWell(
          onTap: () => openSymbol(context, h.symbol),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              CoinAvatar(symbol: h.symbol),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(Ticker.baseOf(h.symbol), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text('${fmtQty(h.quantity)} · avg ${fmtPrice(h.avgPrice)}',
                      style: numStyle.copyWith(color: AppColors.textDim, fontSize: 12)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(fmtUsd(value), style: numStyle.copyWith(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text('${fmtSignedUsd(pnl)} (${fmtPct(pnlPct)})',
                    style: numStyle.copyWith(color: color, fontSize: 12)),
              ]),
            ]),
          ),
        );
      },
    );
  }
}

class _History extends StatelessWidget {
  const _History();

  @override
  Widget build(BuildContext context) {
    final trades = context.watch<PortfolioProvider>().trades;
    if (trades.isEmpty) {
      return const SingleChildScrollView(
        child: EmptyState(icon: Icons.receipt_long_outlined, title: 'No trades yet'),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: trades.length,
      itemBuilder: (context, i) => InkWell(
        onTap: () => openSymbol(context, trades[i].symbol),
        child: TradeTile(trade: trades[i]),
      ),
    );
  }
}
