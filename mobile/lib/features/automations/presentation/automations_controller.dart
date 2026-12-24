import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/network/dio_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/automation_models.dart';

class AutomationsController extends Notifier<List<AutomationModel>> {
  @override
  List<AutomationModel> build() {
    final isLive = ref.watch(isLiveBackendSessionProvider);
    if (isLive) return const [];
    return _seedRules;
  }

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  static const List<AutomationModel> _seedRules = [
    AutomationModel(
      id: 'aut_01jfx01',
      projectId: 'prj_7k29xm',
      name: 'Auto-Water Dry Soil',
      enabled: true,
      cooldownSec: 300,
      trigger: AutomationTrigger(
        type: AutomationTriggerType.variableCondition,
        variableKey: 'soil_moisture',
        operator: ConditionOperator.lt,
        threshold: '35',
        unit: '%',
      ),
      actions: [
        AutomationAction(
          type: AutomationActionType.setVariable,
          variableKey: 'pump_status',
          value: 'true',
        ),
      ],
      runCount: 14,
      lastTriggeredLabel: '2h ago',
    ),
    AutomationModel(
      id: 'aut_01jfx02',
      projectId: 'prj_7k29xm',
      name: 'Device Offline Alert',
      enabled: true,
      cooldownSec: 300,
      trigger: AutomationTrigger(
        type: AutomationTriggerType.deviceStatus,
        deviceId: 'dev_9f4a21c',
        deviceName: 'ESP32-Greenhouse-01',
        deviceStatus: 'offline',
        durationSec: 300,
      ),
      actions: [
        AutomationAction(
          type: AutomationActionType.pushNotification,
          notificationMessage: 'ESP32-Greenhouse-01 went offline',
        ),
      ],
      runCount: 0,
      lastTriggeredLabel: null,
    ),
    AutomationModel(
      id: 'aut_01jfx03',
      projectId: 'prj_7k29xm',
      name: 'Overheat Exhaust Boost',
      enabled: false,
      cooldownSec: 300,
      trigger: AutomationTrigger(
        type: AutomationTriggerType.variableCondition,
        variableKey: 'temperature',
        operator: ConditionOperator.gt,
        threshold: '34',
        unit: '°C',
      ),
      actions: [
        AutomationAction(
          type: AutomationActionType.setVariable,
          variableKey: 'fan_rpm',
          value: '100',
          unit: '%',
        ),
      ],
      runCount: 5,
      lastTriggeredLabel: '3d ago',
    ),
  ];

  List<AutomationModel> forProject(String projectId) {
    return state.where((r) => r.projectId == projectId).toList();
  }

  Future<void> fetchForProject(String projectId) async {
    if (!_isLive) return;
    try {
      final res = await ref
          .read(dioClientProvider)
          .get<Map<String, dynamic>>('/projects/$projectId/automations');
      final raw = (res.data?['automations'] as List<dynamic>?) ?? const [];
      final loaded = raw
          .whereType<Map<String, dynamic>>()
          .map(automationFromJson)
          .toList();
      final others = state.where((r) => r.projectId != projectId).toList();
      state = [...loaded, ...others];
    } catch (_) {
      // Keep current rules on transient failure.
    }
  }

  Future<void> toggleEnabled(String id) async {
    final existing = state.where((r) => r.id == id).firstOrNull;
    if (existing == null) return;
    final nextEnabled = !existing.enabled;
    if (_isLive) {
      final res = await ref.read(dioClientProvider).patch<Map<String, dynamic>>(
            '/projects/${existing.projectId}/automations/$id',
            data: {'enabled': nextEnabled},
          );
      if (res.data != null) {
        final updated = automationFromJson(res.data!);
        state = [
          for (final r in state)
            if (r.id == id) updated else r,
        ];
        return;
      }
    }
    state = [
      for (final r in state)
        if (r.id == id) r.copyWith(enabled: nextEnabled) else r,
    ];
  }

  Future<void> createRule(AutomationModel rule) async {
    if (_isLive) {
      final res = await ref.read(dioClientProvider).post<Map<String, dynamic>>(
            '/projects/${rule.projectId}/automations',
            data: automationToJson(rule),
          );
      if (res.data != null) {
        final created = automationFromJson(res.data!);
        state = [created, ...state];
        return;
      }
    }
    state = [rule, ...state];
  }

  Future<void> updateRule(AutomationModel rule) async {
    if (_isLive) {
      final res = await ref.read(dioClientProvider).patch<Map<String, dynamic>>(
            '/projects/${rule.projectId}/automations/${rule.id}',
            data: automationToJson(rule),
          );
      if (res.data != null) {
        final updated = automationFromJson(res.data!);
        state = [
          for (final r in state)
            if (r.id == rule.id) updated else r,
        ];
        return;
      }
    }
    state = [
      for (final r in state)
        if (r.id == rule.id) rule else r,
    ];
  }

  Future<void> deleteRule(String id) async {
    final existing = state.where((r) => r.id == id).firstOrNull;
    if (_isLive && existing != null) {
      await ref.read(dioClientProvider).delete<void>(
            '/projects/${existing.projectId}/automations/$id',
          );
    }
    state = [
      for (final r in state)
        if (r.id != id) r,
    ];
  }
}

final automationsControllerProvider =
    NotifierProvider<AutomationsController, List<AutomationModel>>(
  AutomationsController.new,
);
