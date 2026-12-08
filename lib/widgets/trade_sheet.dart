import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/market_provider.dart';
import '../state/portfolio_provider.dart';
import '../theme.dart';
import '../utils/format.dart';

Future<void> showTradeSheet(BuildContext context, String symbol, TradeSide side) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => TradeSheet(symbol: symbol, initialSide: side),
    );

/// Market order ticket for the paper-trading account.
class TradeSheet extends StatefulWidget {
  const TradeSheet({super.key, required this.symbol, required this.initialSide});
  final String symbol;
  final TradeSide initialSide;

  @override
  State<TradeSheet> createState() => _TradeSheetState();
}

class _TradeSheetState extends State<TradeSheet> {
  late TradeSide _side = widget.initialSide;
  bool _byAmount = true; // enter USDT amount vs. coin quantity
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _input => double.tryParse(_controller.text.replaceAll(',', '')) ?? 0;

  double _quantity(double price) => _byAmount ? (price > 0 ? _input / price : 0) : _input;

  void _fillPercent(double pct, double price, PortfolioProvider p) {
    final qty = _side == TradeSide.buy
        ? p.maxBuyQuantity(price) * pct
        : p.quantityOf(widget.symbol) * pct;
    final value = _byAmount ? qty * price : qty;
    // Round down so rounding never exceeds the available balance.
    final digits = _byAmount ? 2 : 6;
    final factor = digits == 2 ? 100 : 1000000;
    _controller.text = ((value * factor).floor() / factor).toStringAsFixed(digits);
    setState(() => _error = null);
  }

  void _submit(double price) {
    final portfolio = context.read<PortfolioProvider>();
    final qty = _quantity(price);
    final err = _side == TradeSide.buy
        ? portfolio.buy(widget.symbol, qty, price)
        : portfolio.sell(widget.symbol, qty, price);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(
          '${_side == TradeSide.buy ? 'Bought' : 'Sold'} ${fmtQty(qty)} ${Ticker.baseOf(widget.symbol)} at \$${fmtPrice(price)}'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final ticker = context.watch<MarketProvider>().ticker(widget.symbol);
    final portfolio = context.watch<PortfolioProvider>();
    final price = ticker?.price ?? 0;
    final base = Ticker.baseOf(widget.symbol);
    final isBuy = _side == TradeSide.buy;
    final sideColor = isBuy ? AppColors.up : AppColors.down;
    final qty = _quantity(price);
    final total = qty * price;
    final fee = total * PortfolioProvider.feeRate;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<TradeSide>(
            segments: const [
              ButtonSegment(value: TradeSide.buy, label: Text('Buy')),
              ButtonSegment(value: TradeSide.sell, label: Text('Sell')),
            ],
            selected: {_side},
            showSelectedIcon: false,
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? sideColor : null),
              foregroundColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? Colors.white : null),
            ),
            onSelectionChanged: (s) => setState(() {
              _side = s.first;
              _controller.clear();
              _error = null;
            }),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Text('$base/USDT · Market', style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('\$${fmtPrice(price)}', style: numStyle.copyWith(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Text(
            isBuy
                ? 'Available: ${fmtUsd(portfolio.cash)}'
                : 'Available: ${fmtQty(portfolio.quantityOf(widget.symbol))} $base',
            style: const TextStyle(color: AppColors.textDim, fontSize: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            style: numStyle.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(
              hintText: '0.00',
              labelText: _byAmount ? 'Amount (USDT)' : 'Quantity ($base)',
              suffixIcon: TextButton(
                onPressed: () => setState(() {
                  _byAmount = !_byAmount;
                  _controller.clear();
                }),
                child: Text(_byAmount ? 'USDT ⇄' : '$base ⇄'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [0.25, 0.5, 0.75, 1.0]
                .map((p) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            side: const BorderSide(color: AppColors.border),
                          ),
                          onPressed: price > 0 ? () => _fillPercent(p, price, portfolio) : null,
                          child: Text(p == 1 ? 'Max' : '${(p * 100).round()}%'),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 16),
          _row(_byAmount ? 'Est. quantity' : 'Est. total', _byAmount ? '${fmtQty(qty)} $base' : fmtUsd(total)),
          _row('Fee (0.1%)', fmtUsd(fee)),
          _row(isBuy ? 'Total cost' : 'You receive', fmtUsd(isBuy ? total + fee : total - fee)),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: AppColors.down)),
            ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: sideColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: qty > 0 && price > 0 ? () => _submit(price) : null,
            child: Text('${isBuy ? 'Buy' : 'Sell'} $base',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(label, style: const TextStyle(color: AppColors.textDim)),
          const Spacer(),
          Text(value, style: numStyle.copyWith(fontWeight: FontWeight.w500)),
        ]),
      );
}
