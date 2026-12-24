import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/config/server_config.dart';
import '../../../core/network/dio_client.dart';
import '../domain/auth_models.dart';

/// Handles server discovery (`GET /server/info`), OAuth exchange, token rotation,
/// and secure session persistence strictly matching `API_CONTRACT.md`.
class AuthRepository {
  AuthRepository({
    required this.dio,
    required this.storage,
    required this.getServerConfig,
  });

  final Dio dio;
  final FlutterSecureStorage storage;
  final ServerConfig Function() getServerConfig;

  /// Validates URL & probes `GET <baseUrl>/api/v1/server/info`.
  Future<ServerInfoResult> testServerConnection(String rawUrl) async {
    final trimmed = rawUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) {
      throw const ServerCheckException(message: 'Enter a valid server URL');
    }

    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const ServerCheckException(message: 'Invalid URL format');
    }

    if (uri.scheme != 'https' && !_isAllowedHttpDevHost(uri.host)) {
      throw const ServerCheckException(
        message: 'HTTPS required for TLS verification',
        isTlsWarning: true,
      );
    }

    final probeDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 4),
        receiveTimeout: const Duration(seconds: 4),
      ),
    );
    final stopwatch = Stopwatch()..start();
    try {
      final response = await probeDio.get<Map<String, dynamic>>(
        '$trimmed/api/v1/server/info',
      );
      stopwatch.stop();
      final data = response.data;
      if (data == null) {
        throw const ServerCheckException(
          message: 'Server returned an empty discovery payload',
        );
      }
      return ServerInfoResult.fromJson(data, stopwatch.elapsedMilliseconds);
    } on DioException catch (e) {
      stopwatch.stop();
      final msg = switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.receiveTimeout =>
          'Connection timed out after 4s',
        DioExceptionType.badCertificate => 'TLS certificate verification failed',
        DioExceptionType.badResponse =>
          'Unexpected status (${e.response?.statusCode ?? 'error'})',
        _ => 'Server unreachable (${uri.host})',
      };
      throw ServerCheckException(message: msg);
    }
  }

  /// Allows cleartext HTTP only for loopback hosts, and RFC1918 LAN IPs in debug builds.
  static bool _isAllowedHttpDevHost(String host) {
    if (host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2') {
      return true;
    }
    if (!kDebugMode) return false;
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = parts.map(int.tryParse).toList();
    if (octets.any((o) => o == null || o < 0 || o > 255)) return false;
    final a = octets[0]!;
    final b = octets[1]!;
    if (a == 192 && b == 168) return true;
    if (a == 10) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    return false;
  }

  /// Exchanges a provider OIDC `id_token` for JustLynk JWT tokens.
  Future<AuthUser> exchangeOAuthToken({
    required OAuthProviderKind provider,
    required String idToken,
    required String deviceInfo,
  }) async {
    final response = await dio.post<Map<String, dynamic>>(
      '/auth/oauth',
      data: {
        'provider': provider.id,
        'id_token': idToken,
        'device_info': deviceInfo,
      },
    );
    final data = response.data;
    if (data == null) {
      throw StateError('Empty authentication response');
    }

    final accessToken = data['access_token'] as String?;
    final refreshToken = data['refresh_token'] as String?;
    final userJson = data['user'] as Map<String, dynamic>?;
    if (accessToken == null || refreshToken == null || userJson == null) {
      throw StateError('Malformed authentication response');
    }

    final user = AuthUser.fromJson(userJson);
    await storage.write(key: AuthStorageKeys.accessToken, value: accessToken);
    await storage.write(key: AuthStorageKeys.refreshToken, value: refreshToken);
    await storage.write(
      key: AuthStorageKeys.userProfile,
      value: jsonEncode(user.toJson()),
    );
    return user;
  }

  Future<bool> hasStoredSession() async {
    try {
      final token = await storage.read(key: AuthStorageKeys.accessToken);
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<AuthUser?> readPersistedUser() async {
    try {
      final raw = await storage.read(key: AuthStorageKeys.userProfile);
      if (raw == null || raw.isEmpty) return null;
      return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Revokes refresh token server-side (best-effort) and clears local storage.
  Future<void> logout() async {
    try {
      final refreshToken = await storage.read(key: AuthStorageKeys.refreshToken);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await dio.post<void>(
          '/auth/logout',
          data: {'refresh_token': refreshToken},
        );
      }
    } catch (_) {
      // Clear local credentials even if server is unreachable.
    } finally {
      await storage.delete(key: AuthStorageKeys.accessToken);
      await storage.delete(key: AuthStorageKeys.refreshToken);
      await storage.delete(key: AuthStorageKeys.userProfile);
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    dio: ref.watch(dioClientProvider),
    storage: ref.read(secureStorageProvider),
    getServerConfig: () => ref.read(serverConfigProvider),
  );
});
