import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

enum SocketStatus { connecting, connected, disconnected }

/// A WebSocket that decodes JSON messages and reconnects with exponential
/// backoff whenever the connection drops.
class LiveSocket {
  LiveSocket({
    required this.urlBuilder,
    required this.onMessage,
    this.onStatus,
    this.onConnected,
  });

  /// Called on every (re)connect so the URL can include the latest streams.
  final Uri Function() urlBuilder;
  final void Function(dynamic message) onMessage;
  final void Function(SocketStatus status)? onStatus;
  final void Function()? onConnected;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retry;
  int _attempt = 0;
  bool _closed = false;

  bool get isConnected => _channel != null && _sub != null;

  Future<void> connect() async {
    if (_closed) return;
    onStatus?.call(SocketStatus.connecting);
    try {
      final channel = WebSocketChannel.connect(urlBuilder());
      await channel.ready.timeout(const Duration(seconds: 15));
      if (_closed) {
        await channel.sink.close();
        return;
      }
      _channel = channel;
      _attempt = 0;
      _sub = channel.stream.listen(
        (data) {
          try {
            onMessage(jsonDecode(data as String));
          } catch (_) {
            // Ignore malformed frames.
          }
        },
        onDone: _scheduleReconnect,
        onError: (_) => _scheduleReconnect(),
        cancelOnError: true,
      );
      onStatus?.call(SocketStatus.connected);
      onConnected?.call();
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void send(Map<String, dynamic> message) {
    if (!isConnected) return;
    _channel!.sink.add(jsonEncode(message));
  }

  void _scheduleReconnect() {
    _sub?.cancel();
    _sub = null;
    _channel?.sink.close();
    _channel = null;
    if (_closed || (_retry?.isActive ?? false)) return;
    onStatus?.call(SocketStatus.disconnected);
    final delay = Duration(seconds: min(30, 1 << _attempt));
    _attempt = min(_attempt + 1, 5);
    _retry = Timer(delay, connect);
  }

  void close() {
    _closed = true;
    _retry?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _channel = null;
    _sub = null;
  }
}
