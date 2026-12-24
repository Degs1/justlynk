import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/domain/auth_models.dart';
import '../theme/app_tokens.dart';
import 'server_config.dart';

enum ServerReachability {
  checking,
  online,
  offline,
}

Color serverDotColor(ServerReachability status) {
  return switch (status) {
    ServerReachability.online => AppSemanticColors.successTint,
    ServerReachability.offline => AppSemanticColors.errorTint,
    ServerReachability.checking => AppSemanticColors.warningTint,
  };
}

@immutable
class ServerHealthState {
  const ServerHealthState({
    this.status = ServerReachability.checking,
    this.latencyMs,
    this.errorMessage,
    this.checkedBaseUrl,
    this.serverInfo,
  });

  final ServerReachability status;
  final int? latencyMs;
  final String? errorMessage;
  final String? checkedBaseUrl;
  final ServerInfoResult? serverInfo;

  bool get isOnline => status == ServerReachability.online;
  bool get isOffline => status == ServerReachability.offline;
  bool get isChecking => status == ServerReachability.checking;

  ServerHealthState copyWith({
    ServerReachability? status,
    int? latencyMs,
    bool clearLatency = false,
    String? errorMessage,
    bool clearError = false,
    String? checkedBaseUrl,
    ServerInfoResult? serverInfo,
  }) {
    return ServerHealthState(
      status: status ?? this.status,
      latencyMs: clearLatency ? null : (latencyMs ?? this.latencyMs),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      checkedBaseUrl: checkedBaseUrl ?? this.checkedBaseUrl,
      serverInfo: serverInfo ?? this.serverInfo,
    );
  }
}

class ServerHealthController extends Notifier<ServerHealthState> {
  bool _disposed = false;

  @override
  ServerHealthState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return const ServerHealthState(status: ServerReachability.checking);
  }

  /// Probes `<baseUrl>/api/v1/server/info` and updates live reachability + real ping `ms`.
  /// Never runs automatically in `build()` so widget tests remain deterministic.
  Future<ServerHealthState> checkServer({String? overrideBaseUrl}) async {
    final targetUrl =
        (overrideBaseUrl ?? ref.read(serverConfigProvider).baseUrl).trim();
    final isActive = overrideBaseUrl == null ||
        targetUrl == ref.read(serverConfigProvider).baseUrl.trim();

    if (isActive && !_disposed) {
      state = ServerHealthState(
        status: ServerReachability.checking,
        checkedBaseUrl: targetUrl,
      );
    }

    try {
      final info = await ref
          .read(authRepositoryProvider)
          .testServerConnection(targetUrl);
      final next = ServerHealthState(
        status: ServerReachability.online,
        latencyMs: info.latencyMs,
        checkedBaseUrl: targetUrl,
        serverInfo: info,
      );
      if (!_disposed &&
          isActive &&
          ref.read(serverConfigProvider).baseUrl.trim() == targetUrl) {
        state = next;
      }
      return next;
    } on ServerCheckException catch (e) {
      final next = ServerHealthState(
        status: ServerReachability.offline,
        errorMessage: e.message,
        checkedBaseUrl: targetUrl,
      );
      if (!_disposed &&
          isActive &&
          ref.read(serverConfigProvider).baseUrl.trim() == targetUrl) {
        state = next;
      }
      return next;
    } catch (_) {
      final next = ServerHealthState(
        status: ServerReachability.offline,
        errorMessage: 'Unable to reach server',
        checkedBaseUrl: targetUrl,
      );
      if (!_disposed &&
          isActive &&
          ref.read(serverConfigProvider).baseUrl.trim() == targetUrl) {
        state = next;
      }
      return next;
    }
  }

  void markOnline({
    required String baseUrl,
    required int latencyMs,
    ServerInfoResult? info,
  }) {
    if (_disposed) return;
    state = ServerHealthState(
      status: ServerReachability.online,
      latencyMs: latencyMs,
      checkedBaseUrl: baseUrl,
      serverInfo: info,
    );
  }

  void markOffline({
    required String baseUrl,
    required String errorMessage,
  }) {
    if (_disposed) return;
    state = ServerHealthState(
      status: ServerReachability.offline,
      errorMessage: errorMessage,
      checkedBaseUrl: baseUrl,
    );
  }

  void resetChecking() {
    if (_disposed) return;
    state = const ServerHealthState(status: ServerReachability.checking);
  }
}

final serverHealthControllerProvider =
    NotifierProvider<ServerHealthController, ServerHealthState>(
  ServerHealthController.new,
);
