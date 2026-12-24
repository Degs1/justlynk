import 'package:flutter/foundation.dart';

/// OAuth provider supported by JustLynk (`google` primary MVP, `github` optional).
enum OAuthProviderKind {
  google('google', 'Google'),
  github('github', 'GitHub');

  const OAuthProviderKind(this.id, this.displayName);
  final String id;
  final String displayName;
}

/// Authenticated user profile matching `API_CONTRACT.md` `POST /auth/oauth`.
@immutable
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String name;
  final String? avatarUrl;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'JL';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: (json['id'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'JustLynk User',
      avatarUrl: json['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'avatar_url': avatarUrl,
      };
}

/// Server discovery payload returned by `GET /api/v1/server/info`.
@immutable
class ServerInfoResult {
  const ServerInfoResult({
    required this.name,
    required this.version,
    required this.deployment,
    required this.oauthProviders,
    required this.latencyMs,
    this.googleClientId,
    this.wsAppUrl,
    this.mqttTlsUrl,
    this.wsDeviceUrl,
  });

  final String name;
  final String version;
  final String deployment;
  final List<String> oauthProviders;
  final int latencyMs;
  final String? googleClientId;
  final String? wsAppUrl;
  final String? mqttTlsUrl;
  final String? wsDeviceUrl;

  factory ServerInfoResult.fromJson(Map<String, dynamic> json, int latencyMs) {
    final endpoints = (json['endpoints'] as Map<String, dynamic>?) ?? const {};
    final rawProviders = (json['oauth_providers'] as List<dynamic>?) ?? const [];
    final rawGoogleClientId = (json['google_client_id'] as String?)?.trim();
    return ServerInfoResult(
      name: (json['name'] as String?) ?? 'JustLynk Server',
      version: (json['version'] as String?) ?? '1.0.0',
      deployment: (json['deployment'] as String?) ?? 'self_hosted',
      oauthProviders: rawProviders.map((e) => e.toString()).toList(),
      latencyMs: latencyMs,
      googleClientId:
          (rawGoogleClientId != null && rawGoogleClientId.isNotEmpty)
              ? rawGoogleClientId
              : null,
      wsAppUrl: endpoints['ws_app'] as String?,
      mqttTlsUrl: endpoints['mqtt_tls'] as String?,
      wsDeviceUrl: endpoints['ws_device'] as String?,
    );
  }
}

/// Typed failure returned by `testServerConnection` so UI can show exact status.
class ServerCheckException implements Exception {
  const ServerCheckException({
    required this.message,
    this.isTlsWarning = false,
  });

  final String message;
  final bool isTlsWarning;

  @override
  String toString() => message;
}
