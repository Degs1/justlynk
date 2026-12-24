import 'package:flutter/foundation.dart';

enum DeviceStatus { online, offline }

@immutable
class DeviceModel {
  const DeviceModel({
    required this.id,
    required this.projectId,
    required this.name,
    required this.hardwareTag,
    required this.secretLast4,
    required this.status,
    required this.activeProtocol,
    required this.lastSeenAgo,
  });

  final String id;
  final String projectId;
  final String name;
  final String hardwareTag;
  final String secretLast4;
  final DeviceStatus status;
  final String activeProtocol; // "mqtt" | "http" | "ws"
  final String lastSeenAgo;

  String get maskedSecret => 'jk_dev_••••$secretLast4';

  DeviceModel copyWith({
    String? name,
    String? hardwareTag,
    String? secretLast4,
    DeviceStatus? status,
    String? activeProtocol,
    String? lastSeenAgo,
  }) {
    return DeviceModel(
      id: id,
      projectId: projectId,
      name: name ?? this.name,
      hardwareTag: hardwareTag ?? this.hardwareTag,
      secretLast4: secretLast4 ?? this.secretLast4,
      status: status ?? this.status,
      activeProtocol: activeProtocol ?? this.activeProtocol,
      lastSeenAgo: lastSeenAgo ?? this.lastSeenAgo,
    );
  }
}

/// Returned ONCE when registering a device or rotating its secret.
@immutable
class OneTimeDeviceSecret {
  const OneTimeDeviceSecret({
    required this.device,
    required this.rawSecret,
  });

  final DeviceModel device;
  final String rawSecret; // jk_dev_<32-byte-base62>
}
