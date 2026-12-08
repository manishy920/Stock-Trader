import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/market_provider.dart';
import '../state/watchlist_provider.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum _Sort { volume, gainers, losers, name }

class MarketsScreen extends StatefulWidget {
  const MarketsScreen({super.key});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  final _search = TextEditingController();
  _Sort _sort = _Sort.volume;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final watchlist = context.watch<WatchlistProvider>();
    final query = _search.text.trim().toUpperCase();

    // Without a query show the live top markets; a query searches every pair.
    final List<Ticker> list = query.isEmpty
        ? market.topMarkets
        : market.allTickers.where((t) => t.base.contains(query)).toList();
    switch (_sort) {
      case _Sort.volume:
        list.sort((a, b) => b.quoteVolume.compareTo(a.quoteVolume));
      case _Sort.gainers:
        list.sort((a, b) => b.changePercent.compareTo(a.changePercent));
      case _Sort.losers:
        list.sort((a, b) => a.changePercent.compareTo(b.changePercent));
      case _Sort.name:
        list.sort((a, b) => a.base.compareTo(b.base));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: const [ConnectionIndicator()],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: 'Search all USDT pairs (e.g. BTC, PEPE)',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: _Sort.values.map((s) {
              final label = switch (s) {
                _Sort.volume => 'Volume',
                _Sort.gainers => 'Gainers',
                _Sort.losers => 'Losers',
                _Sort.name => 'A–Z',
              };
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _sort == s,
                  showCheckmark: false,
                  selectedColor: AppColors.accent,
                  labelStyle: TextStyle(color: _sort == s ? Colors.black : null, fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => _sort = s),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: market.loading
              ? const Center(child: CircularProgressIndicator())
              : market.error != null && market.allTickers.isEmpty
                  ? ErrorRetry(message: market.error!, onRetry: market.init)
                  : list.isEmpty
                      ? EmptyState(icon: Icons.search_off_rounded, title: 'No pairs match "$query"')
                      : RefreshIndicator(
                          onRefresh: market.init,
                          child: ListView.separated(
                            itemCount: list.length,
                            separatorBuilder: (_, _) => const Divider(indent: 64),
                            itemBuilder: (context, i) {
                              final t = list[i];
                              return Row(children: [
                                Expanded(child: TickerTile(ticker: t, showSpark: false)),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    watchlist.contains(t.symbol) ? Icons.star_rounded : Icons.star_border_rounded,
                                    color: watchlist.contains(t.symbol) ? AppColors.accent : AppColors.textDim,
                                  ),
                                  onPressed: () => watchlist.toggle(t.symbol),
                                ),
                              ]);
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}
