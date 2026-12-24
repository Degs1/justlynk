import 'package:flutter/services.dart';

/// Zero-dependency bridge to Android's native `NotificationManager` via
/// `MethodChannel('dev.justlynk.justlynk/notifications')`.
abstract final class DeviceNotificationService {
  static const MethodChannel _channel =
      MethodChannel('dev.justlynk.justlynk/notifications');

  static int _nextId = 1000;

  /// Requests Android 13+ (`POST_NOTIFICATIONS`) runtime permission.
  /// Returns `false` cleanly on unsupported platforms or in widget tests.
  static Future<bool> requestPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Displays a heads-up Android system notification in the `justlynk_alerts` channel.
  static Future<bool> showAlert({
    required String title,
    required String body,
    int? id,
  }) async {
    try {
      final shown = await _channel.invokeMethod<bool>(
        'showNotification',
        <String, dynamic>{
          'id': id ?? (_nextId++),
          'title': title,
          'body': body,
        },
      );
      return shown ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
