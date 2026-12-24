import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/server_config.dart';

/// Skeleton client for JustLynk App WebSocket (`/ws/app`).
///
/// Full subscribe/reconnect/broadcast handling will be wired in Slice 3.
class JustLynkWsClient {
  JustLynkWsClient({
    required this.storage,
    required this.getServerConfig,
  });

  final FlutterSecureStorage storage;
  final ServerConfig Function() getServerConfig;

  WebSocketChannel? _channel;

  bool get isConnected => _channel != null;

  Stream<dynamic>? get stream => _channel?.stream;

  Future<void> connect() async {
    final token = await storage.read(key: AuthStorageKeys.accessToken);
    final base = Uri.parse(getServerConfig().resolvedWsAppUrl);
    final wsUri = token != null && token.isNotEmpty
        ? base.replace(queryParameters: {...base.queryParameters, 'token': token})
        : base;
    _channel = WebSocketChannel.connect(wsUri);
  }

  void sendJson(Map<String, dynamic> payload) {
    _channel?.sink.add(jsonEncode(payload));
  }

  void subscribeProject(String projectId, {List<String>? channels}) {
    sendJson({
      'type': 'subscribe',
      'project_id': projectId,
      'channels': channels ?? ['variables', 'devices', 'logs'],
    });
  }

  Future<void> disconnect() async {
    await _channel?.sink.close();
    _channel = null;
  }
}

final wsClientProvider = Provider<JustLynkWsClient>((ref) {
  final client = JustLynkWsClient(
    storage: ref.read(secureStorageProvider),
    getServerConfig: () => ref.read(serverConfigProvider),
  );
  ref.onDispose(client.disconnect);
  return client;
});
