import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../projects/presentation/projects_controller.dart';
import '../domain/device_models.dart';

class DevicesController extends Notifier<List<DeviceModel>> {
  @override
  List<DeviceModel> build() {
    final isLive = ref.watch(isLiveBackendSessionProvider);
    if (isLive) return const [];
    return _seedDevices;
  }

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  static const List<DeviceModel> _seedDevices = [
    DeviceModel(
      id: 'dev_9f4a21c',
      projectId: 'prj_7k29xm',
      name: 'ESP32-Greenhouse-01',
      hardwareTag: 'ESP32-S3',
      secretLast4: 'zT5b',
      status: DeviceStatus.online,
      activeProtocol: 'mqtt',
      lastSeenAgo: '4s ago',
    ),
    DeviceModel(
      id: 'dev_3b8e04a',
      projectId: 'prj_7k29xm',
      name: 'Arduino-SensorHub',
      hardwareTag: 'Nano 33',
      secretLast4: '9mQ2',
      status: DeviceStatus.online,
      activeProtocol: 'ws',
      lastSeenAgo: '19s ago',
    ),
    DeviceModel(
      id: 'dev_7c1d88e',
      projectId: 'prj_7k29xm',
      name: 'ESP8266-PumpNode',
      hardwareTag: 'ESP8266',
      secretLast4: 'kL4r',
      status: DeviceStatus.offline,
      activeProtocol: 'http',
      lastSeenAgo: 'Offline 2h',
    ),
    DeviceModel(
      id: 'dev_5a10ff2',
      projectId: 'prj_4m82ab',
      name: 'RP2040-Bench-Node',
      hardwareTag: 'RP2040',
      secretLast4: '7pX1',
      status: DeviceStatus.online,
      activeProtocol: 'mqtt',
      lastSeenAgo: '12s ago',
    ),
  ];

  List<DeviceModel> forProject(String projectId) {
    return state.where((d) => d.projectId == projectId).toList();
  }

  void _syncProjectCounts(String projectId) {
    final list = forProject(projectId);
    final online = list.where((d) => d.status == DeviceStatus.online).length;
    ref.read(projectsControllerProvider.notifier).updateDeviceCounts(
          projectId,
          total: list.length,
          online: online,
        );
  }

  Future<void> fetchForProject(String projectId) async {
    if (!_isLive) return;
    try {
      final res = await ref
          .read(dioClientProvider)
          .get<Map<String, dynamic>>('/projects/$projectId/devices');
      final raw = (res.data?['devices'] as List<dynamic>?) ?? const [];
      final loaded = raw
          .whereType<Map<String, dynamic>>()
          .map(deviceFromJson)
          .toList();
      final others = state.where((d) => d.projectId != projectId).toList();
      state = [...loaded, ...others];
      _syncProjectCounts(projectId);
    } catch (_) {
      // Keep current state on transient failure.
    }
  }

  Future<OneTimeDeviceSecret> registerDevice({
    required String projectId,
    required String name,
    required String hardwareTag,
  }) async {
    if (!_isLive) {
      final rawSecret = IdGenerator.secretToken('jk_dev');
      final device = DeviceModel(
        id: IdGenerator.shortId('dev', length: 7),
        projectId: projectId,
        name: name.trim(),
        hardwareTag: hardwareTag.trim(),
        secretLast4: IdGenerator.last4(rawSecret),
        status: DeviceStatus.offline,
        activeProtocol: 'mqtt',
        lastSeenAgo: 'Never seen',
      );
      state = [device, ...state];
      _syncProjectCounts(projectId);
      return OneTimeDeviceSecret(device: device, rawSecret: rawSecret);
    }

    final res = await ref.read(dioClientProvider).post<Map<String, dynamic>>(
      '/projects/$projectId/devices',
      data: {
        'name': name.trim(),
        'hardware_tag': hardwareTag.trim(),
      },
    );
    final devJson = res.data?['device'] as Map<String, dynamic>?;
    final rawSecret = res.data?['device_secret'] as String?;
    if (devJson == null || rawSecret == null) {
      throw StateError('Malformed device registration response');
    }
    final device = deviceFromJson(devJson);
    state = [device, ...state.where((d) => d.id != device.id)];
    _syncProjectCounts(projectId);
    return OneTimeDeviceSecret(device: device, rawSecret: rawSecret);
  }

  Future<OneTimeDeviceSecret> rotateSecret(
    String projectId,
    String deviceId,
  ) async {
    if (_isLive) {
      final res = await ref.read(dioClientProvider).post<Map<String, dynamic>>(
            '/projects/$projectId/devices/$deviceId/rotate-secret',
          );
      final rawSecret = res.data?['device_secret'] as String?;
      final last4 = res.data?['secret_last4'] as String?;
      if (rawSecret == null || last4 == null) {
        throw StateError('Malformed secret rotation response');
      }
      DeviceModel? updated;
      state = [
        for (final d in state)
          if (d.id == deviceId && d.projectId == projectId)
            (updated = d.copyWith(secretLast4: last4))
          else
            d,
      ];
      return OneTimeDeviceSecret(
        device: updated ?? state.first,
        rawSecret: rawSecret,
      );
    }

    final rawSecret = IdGenerator.secretToken('jk_dev');
    final last4 = IdGenerator.last4(rawSecret);
    DeviceModel? updated;
    state = [
      for (final d in state)
        if (d.id == deviceId && d.projectId == projectId)
          (updated = d.copyWith(secretLast4: last4))
        else
          d,
    ];
    return OneTimeDeviceSecret(
      device: updated ?? state.first,
      rawSecret: rawSecret,
    );
  }

  Future<void> revokeAndDeleteDevice(String projectId, String deviceId) async {
    if (_isLive) {
      await ref
          .read(dioClientProvider)
          .delete<void>('/projects/$projectId/devices/$deviceId');
    }
    state = [
      for (final d in state)
        if (!(d.id == deviceId && d.projectId == projectId)) d,
    ];
    _syncProjectCounts(projectId);
  }

  /// Applies real-time `device_status` frames received over `/ws/app`.
  void applyDeviceStatus(
    String projectId,
    String deviceId,
    String status,
    String? protocol,
  ) {
    final nextStatus = status.toLowerCase() == 'online'
        ? DeviceStatus.online
        : DeviceStatus.offline;
    var changed = false;
    state = [
      for (final d in state)
        if (d.projectId == projectId && d.id == deviceId)
          () {
            changed = true;
            return d.copyWith(
              status: nextStatus,
              activeProtocol: (protocol != null && protocol.isNotEmpty)
                  ? protocol.toLowerCase()
                  : d.activeProtocol,
              lastSeenAgo: nextStatus == DeviceStatus.online
                  ? 'Just now'
                  : 'Offline',
            );
          }()
        else
          d,
    ];
    if (changed) {
      _syncProjectCounts(projectId);
    }
  }
}

final devicesControllerProvider =
    NotifierProvider<DevicesController, List<DeviceModel>>(
  DevicesController.new,
);
