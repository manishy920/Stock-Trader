import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../screens/symbol_detail_screen.dart';
import '../services/live_socket.dart';
import '../state/market_provider.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'small_charts.dart';

void openSymbol(BuildContext context, String symbol) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SymbolDetailScreen(symbol: symbol)),
    );

class CoinAvatar extends StatelessWidget {
  const CoinAvatar({super.key, required this.symbol, this.size = 36});
  final String symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    final base = Ticker.baseOf(symbol);
    final color = AppColors.palette[base.codeUnits.fold(0, (a, b) => a + b) % AppColors.palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      child: Text(
        base.length > 3 ? base.substring(0, 3) : base,
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: size * 0.3),
      ),
    );
  }
}

class ChangeBadge extends StatelessWidget {
  const ChangeBadge({super.key, required this.percent, this.filled = true});
  final double percent;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forChange(percent);
    return Container(
      constraints: const BoxConstraints(minWidth: 72),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        fmtPct(percent),
        textAlign: TextAlign.center,
        style: numStyle.copyWith(
          color: filled ? Colors.white : color,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
      ),
    );
  }
}

/// Price text that briefly flashes green/red when the value ticks.
class FlashPrice extends StatefulWidget {
  const FlashPrice({super.key, required this.price, this.style, this.prefix = ''});
  final double price;
  final TextStyle? style;
  final String prefix;

  @override
  State<FlashPrice> createState() => _FlashPriceState();
}

class _FlashPriceState extends State<FlashPrice> {
  Color? _flash;
  int _gen = 0;

  @override
  void didUpdateWidget(FlashPrice old) {
    super.didUpdateWidget(old);
    if (old.price != widget.price) {
      _flash = widget.price > old.price ? AppColors.up : AppColors.down;
      final gen = ++_gen;
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted && gen == _gen) setState(() => _flash = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = numStyle.merge(widget.style);
    return AnimatedDefaultTextStyle(
      duration: const Duration(milliseconds: 250),
      style: base.copyWith(color: _flash ?? base.color ?? Colors.white),
      child: Text('${widget.prefix}${fmtPrice(widget.price)}'),
    );
  }
}

class TickerTile extends StatelessWidget {
  const TickerTile({super.key, required this.ticker, this.showSpark = true, this.rank});
  final Ticker ticker;
  final bool showSpark;
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final market = context.read<MarketProvider>();
    final spark = showSpark ? market.sparkline(ticker.symbol) : null;
    return InkWell(
      onTap: () => openSymbol(context, ticker.symbol),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          if (rank != null)
            SizedBox(
              width: 24,
              child: Text('$rank', style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
            ),
          CoinAvatar(symbol: ticker.symbol),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: ticker.base, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const TextSpan(text: ' /USDT', style: TextStyle(color: AppColors.textDim, fontSize: 12)),
              ])),
              const SizedBox(height: 2),
              Text('Vol ${fmtCompact(ticker.quoteVolume)}',
                  style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
            ]),
          ),
          if (showSpark) ...[
            Sparkline(values: spark == null ? null : [...spark, ticker.price]),
            const SizedBox(width: 12),
          ],
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            FlashPrice(price: ticker.price, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            const SizedBox(height: 4),
            ChangeBadge(percent: ticker.changePercent),
          ]),
        ]),
      ),
    );
  }
}

class ConnectionIndicator extends StatelessWidget {
  const ConnectionIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final status = context.select<MarketProvider, SocketStatus>((m) => m.status);
    final (color, label) = switch (status) {
      SocketStatus.connected => (AppColors.up, 'Live'),
      SocketStatus.connecting => (AppColors.accent, 'Connecting'),
      SocketStatus.disconnected => (AppColors.down, 'Offline'),
    };
    return Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
        child: Row(children: [
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: AppColors.textDim),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textDim)),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.wifi_off_rounded,
        title: 'Something went wrong',
        message: message,
        action: FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      );
}
