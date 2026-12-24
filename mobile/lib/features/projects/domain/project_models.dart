import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_pill.dart';

enum ProjectIconKind {
  leaf('leaf', Icons.eco_outlined),
  bolt('bolt', Icons.bolt_rounded),
  home('home', Icons.home_outlined),
  chip('chip', Icons.memory_rounded),
  droplet('droplet', Icons.water_drop_outlined),
  compass('compass', Icons.explore_outlined),
  wrench('wrench', Icons.build_outlined),
  weather('weather', Icons.air_rounded);

  const ProjectIconKind(this.keyName, this.iconData);
  final String keyName;
  final IconData iconData;
}

@immutable
class ProjectKeyMeta {
  const ProjectKeyMeta({
    required this.last4,
    required this.scopes,
    required this.revoked,
  });

  final String last4;
  final List<String> scopes;
  final bool revoked;

  String get masked => revoked ? 'Revoked' : 'jk_prj_••••$last4';

  ProjectKeyMeta copyWith({
    String? last4,
    List<String>? scopes,
    bool? revoked,
  }) {
    return ProjectKeyMeta(
      last4: last4 ?? this.last4,
      scopes: scopes ?? this.scopes,
      revoked: revoked ?? this.revoked,
    );
  }
}

@immutable
class ProjectSettingsModel {
  const ProjectSettingsModel({
    this.allowedProtocols = const {'mqtt', 'http', 'ws'},
    this.offlineTimeoutSec = 60,
  });

  final Set<String> allowedProtocols;
  final int offlineTimeoutSec;

  ProjectSettingsModel copyWith({
    Set<String>? allowedProtocols,
    int? offlineTimeoutSec,
  }) {
    return ProjectSettingsModel(
      allowedProtocols: allowedProtocols ?? this.allowedProtocols,
      offlineTimeoutSec: offlineTimeoutSec ?? this.offlineTimeoutSec,
    );
  }
}

@immutable
class ProjectModel {
  const ProjectModel({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.projectKey,
    required this.settings,
    required this.deviceCount,
    required this.onlineDeviceCount,
    required this.lastTelemetryAgo,
  });

  final String id;
  final String name;
  final String description;
  final ProjectIconKind icon;
  final ProjectKeyMeta projectKey;
  final ProjectSettingsModel settings;
  final int deviceCount;
  final int onlineDeviceCount;
  final String lastTelemetryAgo;

  StatusKind get statusKind {
    if (deviceCount == 0 || onlineDeviceCount == 0) return StatusKind.offline;
    if (onlineDeviceCount < deviceCount) return StatusKind.warning;
    return StatusKind.online;
  }

  String get statusLabel {
    if (deviceCount == 0) return 'No devices';
    if (onlineDeviceCount == 0) return 'Offline';
    if (onlineDeviceCount < deviceCount) {
      return '$onlineDeviceCount of $deviceCount';
    }
    return 'Online';
  }

  String get deviceSummaryText {
    if (deviceCount == 0) return '0 devices registered';
    if (onlineDeviceCount == 0) return '$deviceCount device offline';
    if (onlineDeviceCount < deviceCount) return '$deviceCount devices registered';
    return '$deviceCount devices connected';
  }

  ProjectModel copyWith({
    String? name,
    String? description,
    ProjectIconKind? icon,
    ProjectKeyMeta? projectKey,
    ProjectSettingsModel? settings,
    int? deviceCount,
    int? onlineDeviceCount,
    String? lastTelemetryAgo,
  }) {
    return ProjectModel(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      projectKey: projectKey ?? this.projectKey,
      settings: settings ?? this.settings,
      deviceCount: deviceCount ?? this.deviceCount,
      onlineDeviceCount: onlineDeviceCount ?? this.onlineDeviceCount,
      lastTelemetryAgo: lastTelemetryAgo ?? this.lastTelemetryAgo,
    );
  }
}
