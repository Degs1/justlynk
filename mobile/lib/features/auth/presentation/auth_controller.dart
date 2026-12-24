import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/server_config.dart';
import '../../../core/config/server_health_controller.dart';
import '../../../core/network/ws_client.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

enum AuthStatus {
  checking,
  unauthenticated,
  verifying,
  authenticated,
  error,
}

@immutable
class AuthState {
  const AuthState({
    this.status = AuthStatus.checking,
    this.user,
    this.activeProvider = OAuthProviderKind.google,
    this.errorMessage,
    this.errorHost,
  });

  final AuthStatus status;
  final AuthUser? user;
  final OAuthProviderKind activeProvider;
  final String? errorMessage;
  final String? errorHost;

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool clearUser = false,
    OAuthProviderKind? activeProvider,
    String? errorMessage,
    String? errorHost,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      activeProvider: activeProvider ?? this.activeProvider,
      errorMessage: errorMessage,
      errorHost: errorHost,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  String? _initializedServerClientId;

  @override
  AuthState build() => const AuthState();

  /// Hydrates server config and checks whether a stored JWT session exists.
  Future<bool> checkStartupSession() async {
    state = state.copyWith(status: AuthStatus.checking);
    final serverNotifier = ref.read(serverConfigProvider.notifier);
    final repo = ref.read(authRepositoryProvider);

    await serverNotifier.ensureHydrated();
    await Future.wait([
      ref.read(serverHealthControllerProvider.notifier).checkServer(),
      Future<void>.delayed(const Duration(milliseconds: 950)),
    ]);

    final hasSession = await repo.hasStoredSession();
    if (hasSession) {
      final user = await repo.readPersistedUser();
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    }

    state = const AuthState(status: AuthStatus.unauthenticated);
    return false;
  }

  /// Starts native OAuth verification and exchanges `id_token` with the active server.
  Future<void> startOAuth(OAuthProviderKind provider) async {
    final server = ref.read(serverConfigProvider);
    state = state.copyWith(
      status: AuthStatus.verifying,
      activeProvider: provider,
    );

    if (provider == OAuthProviderKind.github) {
      await Future<void>.delayed(const Duration(milliseconds: 650));
      state = state.copyWith(
        status: AuthStatus.error,
        activeProvider: provider,
        errorHost: server.displayHost,
        errorMessage:
            'GitHub OAuth is optional and not yet configured on ${server.displayHost}. Use Google Sign-In instead.',
      );
      return;
    }

    try {
      final repo = ref.read(authRepositoryProvider);
      var serverClientId = server.googleClientId?.trim() ?? '';
      if (serverClientId.isEmpty) {
        try {
          final info = await repo.testServerConnection(server.baseUrl);
          if (info.googleClientId != null && info.googleClientId!.isNotEmpty) {
            serverClientId = info.googleClientId!;
            await ref.read(serverConfigProvider.notifier).save(
                  server.copyWith(
                    googleClientId: info.googleClientId,
                    wsAppUrl: info.wsAppUrl,
                    mqttUrl: info.mqttTlsUrl,
                    wsDeviceUrl: info.wsDeviceUrl,
                  ),
                );
          }
        } on ServerCheckException catch (e) {
          state = state.copyWith(
            status: AuthStatus.error,
            activeProvider: provider,
            errorHost: server.displayHost,
            errorMessage: e.message,
          );
          return;
        } catch (_) {
          // Fall through to dart-define fallback below.
        }
      }
      if (serverClientId.isEmpty) {
        serverClientId =
            const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
      }
      if (serverClientId.isEmpty) {
        state = state.copyWith(
          status: AuthStatus.error,
          activeProvider: provider,
          errorHost: server.displayHost,
          errorMessage:
              'Google OAuth is not configured on ${server.displayHost} (missing google_client_id).',
        );
        return;
      }

      if (_initializedServerClientId != serverClientId) {
        await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
        _initializedServerClientId = serverClientId;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Google did not return an OIDC id_token.');
      }

      final user = await repo.exchangeOAuthToken(
        provider: provider,
        idToken: idToken,
        deviceInfo: 'Android · JustLynk Mobile',
      );
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        activeProvider: provider,
      );
    } on GoogleSignInException catch (e) {
      final cancelled = e.code == GoogleSignInExceptionCode.canceled;
      final detail = (e.description != null && e.description!.trim().isNotEmpty)
          ? ' (${e.code.name}: ${e.description!.trim()})'
          : ' (${e.code.name})';
      state = state.copyWith(
        status: AuthStatus.error,
        activeProvider: provider,
        errorHost: server.displayHost,
        errorMessage: cancelled
            ? 'Google sign-in was cancelled before verification completed.'
            : 'Google Sign-In failed$detail.',
      );
    } on DioException catch (e) {
      String? serverMsg;
      final body = e.response?.data;
      if (body is Map<String, dynamic>) {
        final errObj = body['error'];
        if (errObj is Map<String, dynamic>) {
          serverMsg = errObj['message'] as String?;
        }
      }
      final detail = (serverMsg != null && serverMsg.trim().isNotEmpty)
          ? serverMsg.trim()
          : (e.response != null
              ? 'The server ${server.displayHost} rejected the OAuth token (${e.response!.statusCode}).'
              : 'Network error contacting ${server.displayHost}: ${e.message ?? e.error?.toString() ?? e.type.name}');
      state = state.copyWith(
        status: AuthStatus.error,
        activeProvider: provider,
        errorHost: server.displayHost,
        errorMessage: detail,
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        activeProvider: provider,
        errorHost: server.displayHost,
        errorMessage:
            'OAuth verification failed on ${server.displayHost}: $e',
      );
    }
  }

  void cancelOAuth() {
    state = state.copyWith(status: AuthStatus.unauthenticated);
  }

  Future<void> signOut() async {
    await ref.read(wsClientProvider).disconnect();
    await ref.read(authRepositoryProvider).logout();
    try {
      if (_initializedServerClientId != null) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {
      // Ignore provider sign-out failures cleanly.
    }
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

/// True only when authenticated against a real Go backend (not debug preview or widget tests).
final isLiveBackendSessionProvider = Provider<bool>((ref) {
  final auth = ref.watch(authControllerProvider);
  return auth.status == AuthStatus.authenticated &&
      auth.user != null &&
      auth.user!.id != 'usr_preview_01';
});
