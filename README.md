# Stock Trader

A Flutter market & paper-trading app driven by the free, key-less Binance public
market-data WebSocket (`wss://data-stream.binance.vision`) and REST API
(`https://data-api.binance.vision`).

## Features

- **Dashboard** – paper-account equity & P&L, featured markets with sparklines,
  market sentiment (rising vs. falling), top gainers / losers / volume.
- **Markets** – the 60 most-traded USDT pairs streamed live; search across every
  USDT pair; sort by volume, gainers, losers or name; star to watch.
- **Watchlist** – persisted, long-press to reorder, swipe to remove (with undo).
- **Detail** – live price with tick flashes, 1m–1w intervals,
  **candlestick chart** (pinch-zoom, pan, long-press crosshair with OHLC,
  MA7/MA25, volume, last-price line) or **line chart**, 24h stats, your position.
- **Portfolio** – $100,000 virtual USDT, market buy/sell (0.1% fee), avg cost,
  unrealized/realized P&L, allocation donut, trade history, reset.

Live prices auto-reconnect with exponential backoff; the status pill shows
Live / Connecting / Offline.

## Run

```bash
flutter pub get
flutter run            # any device: Android, iOS, macOS, web
```

## Layout

```
lib/
  models/models.dart          Ticker, Candle, Holding, Trade
  services/binance_api.dart   REST + stream URLs
  services/live_socket.dart   Reconnecting JSON WebSocket
  state/                      Market, candle feed, watchlist, portfolio (Provider)
  screens/                    Dashboard, Markets, Watchlist, Portfolio, Detail
  widgets/                    Candlestick/line/spark/donut charts, trade sheet
```
