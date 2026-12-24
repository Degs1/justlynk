import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/server_config.dart';

/// Interceptor that reads the active server `baseUrl` dynamically, attaches
/// the current JustLynk Bearer `access_token`, and attempts a single token
/// rotation against `POST /auth/refresh` on HTTP 401.
class _JustLynkAuthInterceptor extends Interceptor {
  _JustLynkAuthInterceptor({
    required this.storage,
    required this.getApiBaseUrl,
  });

  final FlutterSecureStorage storage;
  final String Function() getApiBaseUrl;
  bool _isRefreshing = false;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.baseUrl = getApiBaseUrl();
    final token = await storage.read(key: AuthStorageKeys.accessToken);
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final path = err.requestOptions.path;
    final alreadyRetried = err.requestOptions.extra['_retried'] == true;

    if (status == 401 &&
        !alreadyRetried &&
        !path.contains('/auth/') &&
        !_isRefreshing) {
      _isRefreshing = true;
      try {
        final refreshToken =
            await storage.read(key: AuthStorageKeys.refreshToken);
        if (refreshToken == null || refreshToken.isEmpty) {
          handler.next(err);
          return;
        }

        final refreshDio = Dio(
          BaseOptions(
            baseUrl: getApiBaseUrl(),
            connectTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 10),
            headers: const {'Content-Type': 'application/json'},
          ),
        );
        final res = await refreshDio.post<Map<String, dynamic>>(
          '/auth/refresh',
          data: {'refresh_token': refreshToken},
        );
        final newAccess = res.data?['access_token'] as String?;
        final newRefresh = res.data?['refresh_token'] as String?;
        if (newAccess == null || newRefresh == null) {
          handler.next(err);
          return;
        }

        await storage.write(key: AuthStorageKeys.accessToken, value: newAccess);
        await storage.write(
          key: AuthStorageKeys.refreshToken,
          value: newRefresh,
        );

        final retryOpts = err.requestOptions
          ..extra['_retried'] = true
          ..headers['Authorization'] = 'Bearer $newAccess';
        final retryResponse = await refreshDio.fetch<dynamic>(retryOpts);
        handler.resolve(retryResponse);
        return;
      } catch (_) {
        await storage.delete(key: AuthStorageKeys.accessToken);
        await storage.delete(key: AuthStorageKeys.refreshToken);
      } finally {
        _isRefreshing = false;
      }
    }

    handler.next(err);
  }
}

final dioClientProvider = Provider<Dio>((ref) {
  final server = ref.read(serverConfigProvider);
  final storage = ref.read(secureStorageProvider);

  final dio = Dio(
    BaseOptions(
      baseUrl: server.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {'Content-Type': 'application/json'},
    ),
  );

  dio.interceptors.add(
    _JustLynkAuthInterceptor(
      storage: storage,
      getApiBaseUrl: () => ref.read(serverConfigProvider).apiBaseUrl,
    ),
  );

  return dio;
});
