import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Deployment target supported by JustLynk (Official Cloud or Self-Hosted).
enum DeploymentType {
  officialCloud('official_cloud'),
  selfHosted('self_hosted');

  const DeploymentType(this.value);
  final String value;

  static DeploymentType fromValue(String? raw) {
    if (raw == selfHosted.value) return DeploymentType.selfHosted;
    return DeploymentType.officialCloud;
  }
}

/// Active server configuration read dynamically before and after login.
@immutable
class ServerConfig {
  const ServerConfig({
    required this.name,
    required this.baseUrl,
    required this.deployment,
    this.version = '1.0.0',
    this.googleClientId,
    this.wsAppUrl,
    this.mqttUrl,
    this.wsDeviceUrl,
  });

  final String name;
  final String baseUrl;
  final DeploymentType deployment;
  final String version;
  final String? googleClientId;
  final String? wsAppUrl;
  final String? mqttUrl;
  final String? wsDeviceUrl;

  static const ServerConfig officialCloud = ServerConfig(
    name: 'JustLynk Official Cloud',
    baseUrl: 'https://api.justlynk.cloud',
    deployment: DeploymentType.officialCloud,
    version: '1.0.0',
    wsAppUrl: 'wss://api.justlynk.cloud/ws/app',
    mqttUrl: 'mqtts://mqtt.justlynk.cloud:8883',
    wsDeviceUrl: 'wss://api.justlynk.cloud/ws/device',
  );

  /// Normalized API base URL (`<baseUrl>/api/v1`).
  String get apiBaseUrl {
    final trimmed = baseUrl.replaceAll(RegExp(r'/+$'), '');
    return '$trimmed/api/v1';
  }

  static bool _isLoopbackHost(String host) =>
      host == 'localhost' || host == '127.0.0.1';

  /// WebSocket URL for real-time app stream (`/ws/app`).
  /// Rewrites advertised loopback WS hosts when `baseUrl` uses a LAN IP/domain.
  String get resolvedWsAppUrl {
    final baseUri = Uri.parse(baseUrl);
    if (wsAppUrl != null && wsAppUrl!.isNotEmpty) {
      final wsUri = Uri.tryParse(wsAppUrl!);
      if (wsUri != null &&
          !(_isLoopbackHost(wsUri.host) && !_isLoopbackHost(baseUri.host))) {
        return wsAppUrl!;
      }
    }
    final wsScheme = baseUri.scheme == 'https' ? 'wss' : 'ws';
    return baseUri
        .replace(scheme: wsScheme, path: '/ws/app', queryParameters: null)
        .toString();
  }

  /// WebSocket URL for device ingestion (`/ws/device`).
  /// Rewrites advertised loopback WS hosts when `baseUrl` uses a LAN IP/domain.
  String get resolvedWsDeviceUrl {
    final baseUri = Uri.parse(baseUrl);
    if (wsDeviceUrl != null && wsDeviceUrl!.isNotEmpty) {
      final wsUri = Uri.tryParse(wsDeviceUrl!);
      if (wsUri != null &&
          !(_isLoopbackHost(wsUri.host) && !_isLoopbackHost(baseUri.host))) {
        return wsDeviceUrl!;
      }
    }
    final wsScheme = baseUri.scheme == 'https' ? 'wss' : 'ws';
    return baseUri
        .replace(scheme: wsScheme, path: '/ws/device', queryParameters: null)
        .toString();
  }

  String get displayHost {
    try {
      return Uri.parse(baseUrl).host;
    } catch (_) {
      return baseUrl;
    }
  }

  String get shortLabel =>
      deployment == DeploymentType.officialCloud ? 'Official Cloud' : displayHost;

  ServerConfig copyWith({
    String? name,
    String? baseUrl,
    DeploymentType? deployment,
    String? version,
    String? googleClientId,
    String? wsAppUrl,
    String? mqttUrl,
    String? wsDeviceUrl,
  }) {
    return ServerConfig(
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      deployment: deployment ?? this.deployment,
      version: version ?? this.version,
      googleClientId: googleClientId ?? this.googleClientId,
      wsAppUrl: wsAppUrl ?? this.wsAppUrl,
      mqttUrl: mqttUrl ?? this.mqttUrl,
      wsDeviceUrl: wsDeviceUrl ?? this.wsDeviceUrl,
    );
  }
}

/// Shared secure storage provider for server URL and JWT tokens.
final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

abstract final class _StorageKeys {
  static const serverBaseUrl = 'justlynk.server.base_url';
  static const serverName = 'justlynk.server.name';
  static const serverDeployment = 'justlynk.server.deployment';
  static const serverGoogleClientId = 'justlynk.server.google_client_id';
  static const serverWsAppUrl = 'justlynk.server.ws_app_url';
  static const serverMqttUrl = 'justlynk.server.mqtt_url';
  static const serverWsDeviceUrl = 'justlynk.server.ws_device_url';
  static const accessToken = 'justlynk.auth.access_token';
  static const refreshToken = 'justlynk.auth.refresh_token';
  static const userProfile = 'justlynk.auth.user_profile';
}

/// Exposes auth storage keys for Dio / WS interceptors.
abstract final class AuthStorageKeys {
  static const String accessToken = _StorageKeys.accessToken;
  static const String refreshToken = _StorageKeys.refreshToken;
  static const String userProfile = _StorageKeys.userProfile;
}

class ServerConfigNotifier extends Notifier<ServerConfig> {
  Future<void>? _hydrateFuture;

  @override
  ServerConfig build() {
    // Load persisted configuration asynchronously without blocking frame 1.
    _hydrateFuture = hydrate();
    return ServerConfig.officialCloud;
  }

  /// Ensures persisted server config is loaded before auth checks run.
  Future<void> ensureHydrated() => _hydrateFuture ??= hydrate();

  Future<void> hydrate() async {
    try {
      final storage = ref.read(secureStorageProvider);
      final url = await storage.read(key: _StorageKeys.serverBaseUrl);
      if (url == null || url.isEmpty) return;
      final name = await storage.read(key: _StorageKeys.serverName);
      final dep = await storage.read(key: _StorageKeys.serverDeployment);
      final googleClientId =
          await storage.read(key: _StorageKeys.serverGoogleClientId);
      final wsApp = await storage.read(key: _StorageKeys.serverWsAppUrl);
      final mqtt = await storage.read(key: _StorageKeys.serverMqttUrl);
      final wsDev = await storage.read(key: _StorageKeys.serverWsDeviceUrl);
      state = ServerConfig(
        name: (name != null && name.isNotEmpty) ? name : 'Custom Server',
        baseUrl: url,
        deployment: DeploymentType.fromValue(dep),
        googleClientId:
            (googleClientId != null && googleClientId.isNotEmpty)
                ? googleClientId
                : null,
        wsAppUrl: wsApp,
        mqttUrl: mqtt,
        wsDeviceUrl: wsDev,
      );
    } catch (_) {
      // Keep default Official Cloud if secure storage is unavailable in tests.
    }
  }

  Future<void> save(ServerConfig config) async {
    state = config;
    final storage = ref.read(secureStorageProvider);
    await storage.write(key: _StorageKeys.serverBaseUrl, value: config.baseUrl);
    await storage.write(key: _StorageKeys.serverName, value: config.name);
    await storage.write(
      key: _StorageKeys.serverDeployment,
      value: config.deployment.value,
    );
    await storage.write(
      key: _StorageKeys.serverGoogleClientId,
      value: config.googleClientId,
    );
    await storage.write(
      key: _StorageKeys.serverWsAppUrl,
      value: config.wsAppUrl,
    );
    await storage.write(
      key: _StorageKeys.serverMqttUrl,
      value: config.mqttUrl,
    );
    await storage.write(
      key: _StorageKeys.serverWsDeviceUrl,
      value: config.wsDeviceUrl,
    );
  }
}

final serverConfigProvider =
    NotifierProvider<ServerConfigNotifier, ServerConfig>(
  ServerConfigNotifier.new,
);
