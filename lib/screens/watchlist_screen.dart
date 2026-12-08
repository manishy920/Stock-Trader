import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/market_provider.dart';
import '../state/watchlist_provider.dart';
import '../theme.dart';
import '../widgets/common.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key, required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final watchlist = context.watch<WatchlistProvider>();
    final symbols = watchlist.symbols;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlist', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(tooltip: 'Add symbols', onPressed: onBrowse, icon: const Icon(Icons.add_rounded)),
          const ConnectionIndicator(),
        ],
      ),
      body: symbols.isEmpty
          ? Center(
              child: EmptyState(
                icon: Icons.star_border_rounded,
                title: 'Your watchlist is empty',
                message: 'Tap the star on any market to track it here.',
                action: FilledButton(onPressed: onBrowse, child: const Text('Browse markets')),
              ),
            )
          : Column(children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(children: [
                  Icon(Icons.info_outline, size: 14, color: AppColors.textDim),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text('Long-press to reorder · swipe left to remove',
                        style: TextStyle(color: AppColors.textDim, fontSize: 12)),
                  ),
                ]),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  itemCount: symbols.length,
                  onReorderItem: watchlist.reorder,
                  // Long-press anywhere on a row to drag, on every platform.
                  buildDefaultDragHandles: false,
                  itemBuilder: (context, i) {
                    final symbol = symbols[i];
                    final ticker = market.ticker(symbol);
                    return Dismissible(
                      key: ValueKey(symbol),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        color: AppColors.down.withValues(alpha: 0.2),
                        child: const Icon(Icons.delete_outline, color: AppColors.down),
                      ),
                      onDismissed: (_) {
                        watchlist.remove(symbol);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text('${Ticker.baseOf(symbol)} removed'),
                            action: SnackBarAction(label: 'Undo', onPressed: () => watchlist.toggle(symbol)),
                          ));
                      },
                      child: ReorderableDelayedDragStartListener(
                        index: i,
                        child: ticker == null
                            ? ListTile(
                                leading: CoinAvatar(symbol: symbol),
                                title: Text(Ticker.baseOf(symbol)),
                                subtitle: const Text('Loading…'),
                              )
                            : TickerTile(ticker: ticker),
                      ),
                    );
                  },
                ),
              ),
            ]),
    );
  }
}
