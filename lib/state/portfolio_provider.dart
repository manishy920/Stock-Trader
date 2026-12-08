import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Paper-trading account: virtual cash, holdings and trade history,
/// persisted locally.
class PortfolioProvider extends ChangeNotifier {
  PortfolioProvider(this._prefs) {
    _load();
  }

  static const initialCash = 100000.0;
  static const feeRate = 0.001; // 0.1% per trade
  static const _key = 'portfolio_v1';

  final SharedPreferences _prefs;
  double _cash = initialCash;
  double _realizedPnl = 0;
  final Map<String, Holding> _holdings = {};
  final List<Trade> _trades = [];

  double get cash => _cash;
  double get realizedPnl => _realizedPnl;
  Map<String, Holding> get holdings => Map.unmodifiable(_holdings);
  List<Trade> get trades => List.unmodifiable(_trades);
  double quantityOf(String symbol) => _holdings[symbol]?.quantity ?? 0;

  double holdingsValue(double Function(String symbol) priceOf) => _holdings
      .values
      .fold(0, (sum, h) => sum + h.quantity * priceOf(h.symbol));

  double costBasis() =>
      _holdings.values.fold(0, (sum, h) => sum + h.costBasis);

  double equity(double Function(String symbol) priceOf) =>
      _cash + holdingsValue(priceOf);

  /// Largest quantity buyable with available cash, fees included.
  double maxBuyQuantity(double price) =>
      price <= 0 ? 0 : _cash / (price * (1 + feeRate));

  /// Returns an error message, or null on success.
  String? buy(String symbol, double quantity, double price) {
    if (quantity <= 0 || price <= 0) return 'Enter a valid quantity';
    final cost = quantity * price;
    final fee = cost * feeRate;
    if (cost + fee > _cash + 1e-6) return 'Insufficient USDT balance';
    _cash = (_cash - cost - fee).clamp(0, double.infinity);
    final existing = _holdings[symbol];
    final newQty = (existing?.quantity ?? 0) + quantity;
    final newAvg = ((existing?.costBasis ?? 0) + cost) / newQty;
    _holdings[symbol] =
        Holding(symbol: symbol, quantity: newQty, avgPrice: newAvg);
    _record(symbol, TradeSide.buy, quantity, price, fee);
    return null;
  }

  String? sell(String symbol, double quantity, double price) {
    if (quantity <= 0 || price <= 0) return 'Enter a valid quantity';
    final existing = _holdings[symbol];
    if (existing == null || quantity > existing.quantity * (1 + 1e-9)) {
      return 'Not enough ${symbol.replaceAll('USDT', '')} to sell';
    }
    quantity = quantity.clamp(0, existing.quantity);
    final proceeds = quantity * price;
    final fee = proceeds * feeRate;
    _cash += proceeds - fee;
    _realizedPnl += (price - existing.avgPrice) * quantity - fee;
    final remaining = existing.quantity - quantity;
    if (remaining * price < 1e-6) {
      _holdings.remove(symbol);
    } else {
      _holdings[symbol] = Holding(
          symbol: symbol, quantity: remaining, avgPrice: existing.avgPrice);
    }
    _record(symbol, TradeSide.sell, quantity, price, fee);
    return null;
  }

  void reset() {
    _cash = initialCash;
    _realizedPnl = 0;
    _holdings.clear();
    _trades.clear();
    _save();
  }

  void _record(
      String symbol, TradeSide side, double qty, double price, double fee) {
    final now = DateTime.now();
    _trades.insert(
      0,
      Trade(
        id: '${now.microsecondsSinceEpoch}',
        symbol: symbol,
        side: side,
        quantity: qty,
        price: price,
        fee: fee,
        time: now,
      ),
    );
    _save();
  }

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _cash = (j['cash'] as num).toDouble();
      _realizedPnl = (j['realizedPnl'] as num? ?? 0).toDouble();
      for (final h in j['holdings'] as List<dynamic>) {
        final holding = Holding.fromJson(h as Map<String, dynamic>);
        _holdings[holding.symbol] = holding;
      }
      _trades.addAll((j['trades'] as List<dynamic>)
          .map((t) => Trade.fromJson(t as Map<String, dynamic>)));
    } catch (_) {
      reset();
    }
  }

  void _save() {
    _prefs.setString(
      _key,
      jsonEncode({
        'cash': _cash,
        'realizedPnl': _realizedPnl,
        'holdings': _holdings.values.map((h) => h.toJson()).toList(),
        'trades': _trades.take(500).map((t) => t.toJson()).toList(),
      }),
    );
    notifyListeners();
  }
}
