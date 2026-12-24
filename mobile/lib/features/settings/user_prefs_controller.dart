import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/notifications/device_notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../auth/presentation/auth_controller.dart';

enum TemperatureUnit {
  celsius('°C'),
  fahrenheit('°F');

  const TemperatureUnit(this.symbol);
  final String symbol;
}

/// Converts a raw Celsius reading string to Fahrenheit when [unit] is `°F`.
String formatTemperature(String rawCelsius, TemperatureUnit unit) {
  if (unit == TemperatureUnit.celsius) return rawCelsius;
  final c = double.tryParse(rawCelsius.trim());
  if (c == null) return rawCelsius;
  return ((c * 9 / 5) + 32).toStringAsFixed(1);
}

@immutable
class UserPrefsState {
  const UserPrefsState({
    this.pushNotifications = true,
    this.tempUnit = TemperatureUnit.celsius,
    this.simulateOffline = false,
    this.simulateLoading = false,
  });

  final bool pushNotifications;
  final TemperatureUnit tempUnit;
  final bool simulateOffline;
  final bool simulateLoading;

  UserPrefsState copyWith({
    bool? pushNotifications,
    TemperatureUnit? tempUnit,
    bool? simulateOffline,
    bool? simulateLoading,
  }) {
    return UserPrefsState(
      pushNotifications: pushNotifications ?? this.pushNotifications,
      tempUnit: tempUnit ?? this.tempUnit,
      simulateOffline: simulateOffline ?? this.simulateOffline,
      simulateLoading: simulateLoading ?? this.simulateLoading,
    );
  }
}

class UserPrefsController extends Notifier<UserPrefsState> {
  @override
  UserPrefsState build() => const UserPrefsState();

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  Future<void> loadFromBackend() async {
    if (!_isLive) return;
    try {
      final res =
          await ref.read(dioClientProvider).get<Map<String, dynamic>>('/me');
      final prefs = res.data?['preferences'];
      if (prefs is Map<String, dynamic>) {
        final rawUnit = (prefs['temp_unit'] as String?)?.toUpperCase();
        final push = prefs['push_enabled'] as bool?;
        final rawTheme = prefs['theme'] as String?;
        final rawAccent = prefs['accent_color'] as String?;
        state = state.copyWith(
          tempUnit: rawUnit == 'F'
              ? TemperatureUnit.fahrenheit
              : TemperatureUnit.celsius,
          pushNotifications: push ?? state.pushNotifications,
        );
        ref.read(themeControllerProvider.notifier).applyServerPreferences(
              theme: rawTheme,
              accentHex: rawAccent,
            );
      }
    } catch (_) {
      // Keep local defaults on transient failure.
    }
  }

  void syncToBackend({String? theme, String? accentHex}) {
    if (!_isLive) return;
    final payload = <String, dynamic>{
      'temp_unit': state.tempUnit == TemperatureUnit.fahrenheit ? 'F' : 'C',
      'push_enabled': state.pushNotifications,
      'theme': ?theme,
      'accent_color': ?accentHex,
    };
    unawaited(
      ref
          .read(dioClientProvider)
          .patch<void>('/me/preferences', data: payload)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  void togglePushNotifications() {
    final next = !state.pushNotifications;
    state = state.copyWith(pushNotifications: next);
    if (next) {
      unawaited(DeviceNotificationService.requestPermission());
    }
    syncToBackend();
  }

  void setTempUnit(TemperatureUnit unit) {
    state = state.copyWith(tempUnit: unit);
    syncToBackend();
  }

  void setSimulateOffline(bool enabled) {
    state = state.copyWith(simulateOffline: enabled);
  }

  void setSimulateLoading(bool enabled) {
    state = state.copyWith(simulateLoading: enabled);
  }
}

final userPrefsControllerProvider =
    NotifierProvider<UserPrefsController, UserPrefsState>(
  UserPrefsController.new,
);
