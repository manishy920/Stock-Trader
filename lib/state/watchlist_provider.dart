import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WatchlistProvider extends ChangeNotifier {
  WatchlistProvider(this._prefs)
      : _symbols = _prefs.getStringList(_key) ?? List.of(defaults);

  static const _key = 'watchlist';
  static const defaults = [
    'BTCUSDT', 'ETHUSDT', 'SOLUSDT', 'BNBUSDT', 'XRPUSDT', 'DOGEUSDT',
  ];

  final SharedPreferences _prefs;
  final List<String> _symbols;

  List<String> get symbols => List.unmodifiable(_symbols);
  bool contains(String symbol) => _symbols.contains(symbol);

  /// Returns true if the symbol is now in the watchlist.
  bool toggle(String symbol) {
    final added = !_symbols.remove(symbol);
    if (added) _symbols.add(symbol);
    _save();
    return added;
  }

  void remove(String symbol) {
    if (_symbols.remove(symbol)) _save();
  }

  /// [newIndex] is the final position, already adjusted for the removal.
  void reorder(int oldIndex, int newIndex) {
    _symbols.insert(newIndex, _symbols.removeAt(oldIndex));
    _save();
  }

  void _save() {
    _prefs.setStringList(_key, _symbols);
    notifyListeners();
  }
}
