import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/variable_models.dart';

class VariablesController extends Notifier<List<VariableModel>> {
  @override
  List<VariableModel> build() {
    final isLive = ref.watch(isLiveBackendSessionProvider);
    if (isLive) return const [];
    return _seedVariables;
  }

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  static const List<VariableModel> _seedVariables = [
    VariableModel(
      id: 'var_01jfx01',
      projectId: 'prj_7k29xm',
      identifier: 'temperature',
      label: 'Temperature',
      dataType: VariableDataType.float,
      accessMode: VariableAccessMode.telemetryOnly,
      unit: '°C',
      defaultValue: '0.0',
      currentValue: '27.4',
      linkedWidgetsCount: 2,
      updatedAgo: '3s ago',
    ),
    VariableModel(
      id: 'var_01jfx02',
      projectId: 'prj_7k29xm',
      identifier: 'soil_moisture',
      label: 'Soil Moisture',
      dataType: VariableDataType.float,
      accessMode: VariableAccessMode.rw,
      unit: '%',
      defaultValue: '0.0',
      currentValue: '64.0',
      linkedWidgetsCount: 1,
      updatedAgo: '4s ago',
    ),
    VariableModel(
      id: 'var_01jfx03',
      projectId: 'prj_7k29xm',
      identifier: 'pump_status',
      label: 'Water Pump',
      dataType: VariableDataType.boolean,
      accessMode: VariableAccessMode.rw,
      unit: '',
      defaultValue: 'false',
      currentValue: 'true',
      linkedWidgetsCount: 2,
      updatedAgo: '14m ago',
    ),
    VariableModel(
      id: 'var_01jfx04',
      projectId: 'prj_7k29xm',
      identifier: 'fan_rpm',
      label: 'Fan Speed',
      dataType: VariableDataType.integer,
      accessMode: VariableAccessMode.commandOnly,
      unit: 'RPM',
      defaultValue: '0',
      currentValue: '1450',
      linkedWidgetsCount: 1,
      updatedAgo: '8s ago',
    ),
    VariableModel(
      id: 'var_01jfx05',
      projectId: 'prj_7k29xm',
      identifier: 'op_mode',
      label: 'System Mode',
      dataType: VariableDataType.string,
      accessMode: VariableAccessMode.rw,
      unit: '',
      defaultValue: 'AUTO',
      currentValue: 'AUTO',
      linkedWidgetsCount: 1,
      updatedAgo: '1h ago',
    ),
    VariableModel(
      id: 'var_01jfx06',
      projectId: 'prj_7k29xm',
      identifier: 'grow_light_v',
      label: 'Grow Light',
      dataType: VariableDataType.float,
      accessMode: VariableAccessMode.telemetryOnly,
      unit: 'V',
      defaultValue: '0.0',
      currentValue: '12.1',
      linkedWidgetsCount: 1,
      updatedAgo: '5s ago',
    ),
    VariableModel(
      id: 'var_01jfx07',
      projectId: 'prj_7k29xm',
      identifier: 'fan_pwm',
      label: 'Fan PWM',
      dataType: VariableDataType.integer,
      accessMode: VariableAccessMode.rw,
      unit: '%',
      defaultValue: '0',
      currentValue: '70',
      linkedWidgetsCount: 1,
      updatedAgo: '6s ago',
    ),
    VariableModel(
      id: 'var_w01',
      projectId: 'prj_4m82ab',
      identifier: 'temperature',
      label: 'Ambient Temp',
      dataType: VariableDataType.float,
      accessMode: VariableAccessMode.telemetryOnly,
      unit: '°C',
      defaultValue: '0.0',
      currentValue: '21.3',
      linkedWidgetsCount: 1,
      updatedAgo: '42s ago',
    ),
    VariableModel(
      id: 'var_w02',
      projectId: 'prj_4m82ab',
      identifier: 'extractor_on',
      label: 'Fume Extractor',
      dataType: VariableDataType.boolean,
      accessMode: VariableAccessMode.rw,
      unit: '',
      defaultValue: 'false',
      currentValue: 'false',
      linkedWidgetsCount: 1,
      updatedAgo: '2m ago',
    ),
    VariableModel(
      id: 'var_s01',
      projectId: 'prj_9c15xy',
      identifier: 'temperature',
      label: 'Inverter Temp',
      dataType: VariableDataType.float,
      accessMode: VariableAccessMode.telemetryOnly,
      unit: '°C',
      defaultValue: '0.0',
      currentValue: '29.1',
      linkedWidgetsCount: 1,
      updatedAgo: '8m ago',
    ),
    VariableModel(
      id: 'var_s02',
      projectId: 'prj_9c15xy',
      identifier: 'soil_moisture',
      label: 'Battery Reserve',
      dataType: VariableDataType.integer,
      accessMode: VariableAccessMode.telemetryOnly,
      unit: '%',
      defaultValue: '0',
      currentValue: '78',
      linkedWidgetsCount: 1,
      updatedAgo: '8m ago',
    ),
    VariableModel(
      id: 'var_s03',
      projectId: 'prj_9c15xy',
      identifier: 'pump_status',
      label: 'Battery Inverter',
      dataType: VariableDataType.boolean,
      accessMode: VariableAccessMode.rw,
      unit: '',
      defaultValue: 'true',
      currentValue: 'true',
      linkedWidgetsCount: 1,
      updatedAgo: '8m ago',
    ),
  ];

  List<VariableModel> forProject(String projectId) {
    return state.where((v) => v.projectId == projectId).toList();
  }

  Future<void> fetchForProject(String projectId) async {
    if (!_isLive) return;
    try {
      final res = await ref
          .read(dioClientProvider)
          .get<Map<String, dynamic>>('/projects/$projectId/variables');
      final raw = (res.data?['variables'] as List<dynamic>?) ?? const [];
      final loaded = raw
          .whereType<Map<String, dynamic>>()
          .map(variableFromJson)
          .toList();
      final others = state.where((v) => v.projectId != projectId).toList();
      state = [...loaded, ...others];
    } catch (_) {
      // Keep current state on transient failure.
    }
  }

  Future<VariableModel> createVariable({
    required String projectId,
    required String label,
    required String identifier,
    required VariableDataType dataType,
    required VariableAccessMode accessMode,
    required String unit,
    required String defaultValue,
  }) async {
    if (!_isLive) {
      final variable = VariableModel(
        id: IdGenerator.shortId('var', length: 7),
        projectId: projectId,
        identifier: identifier.trim(),
        label: label.trim(),
        dataType: dataType,
        accessMode: accessMode,
        unit: unit.trim(),
        defaultValue: defaultValue.trim(),
        currentValue: defaultValue.trim().isEmpty
            ? dataType.sample.replaceAll('"', '')
            : defaultValue.trim(),
        linkedWidgetsCount: 0,
        updatedAgo: 'Just now',
      );
      state = [variable, ...state];
      return variable;
    }

    final payload = {
      'identifier': identifier.trim(),
      'label': label.trim(),
      'data_type': dataType.apiValue,
      'access_mode': accessMode.apiValue,
      'unit': unit.trim(),
      'default_value': coerceJsonValueForBackend(dataType, defaultValue),
    };
    final res = await ref.read(dioClientProvider).post<Map<String, dynamic>>(
          '/projects/$projectId/variables',
          data: payload,
        );
    final created = variableFromJson(res.data!);
    state = [created, ...state.where((v) => v.id != created.id)];
    return created;
  }

  Future<void> updateVariable(
    String variableId, {
    required String label,
    required VariableDataType dataType,
    required VariableAccessMode accessMode,
    required String unit,
    required String defaultValue,
  }) async {
    if (_isLive) {
      final existing = state.where((v) => v.id == variableId).firstOrNull;
      if (existing != null) {
        final res =
            await ref.read(dioClientProvider).patch<Map<String, dynamic>>(
          '/projects/${existing.projectId}/variables/$variableId',
          data: {
            'label': label.trim(),
            'access_mode': accessMode.apiValue,
            'unit': unit.trim(),
            'default_value':
                coerceJsonValueForBackend(existing.dataType, defaultValue),
          },
        );
        if (res.data != null) {
          final updated = variableFromJson(res.data!);
          state = [
            for (final v in state)
              if (v.id == variableId) updated else v,
          ];
          return;
        }
      }
    }

    state = [
      for (final v in state)
        if (v.id == variableId)
          v.copyWith(
            label: label.trim(),
            dataType: dataType,
            accessMode: accessMode,
            unit: unit.trim(),
            defaultValue: defaultValue.trim(),
            updatedAgo: 'Just now',
          )
        else
          v,
    ];
  }

  Future<void> deleteVariable(String variableId) async {
    if (_isLive) {
      final existing = state.where((v) => v.id == variableId).firstOrNull;
      if (existing != null) {
        await ref.read(dioClientProvider).delete<void>(
              '/projects/${existing.projectId}/variables/$variableId',
            );
      }
    }
    state = [
      for (final v in state)
        if (v.id != variableId) v,
    ];
  }

  /// Updates `current_value` in place from telemetry or optimistic command.
  void updateVariableValue(
    String projectId,
    String identifier,
    String newValue, {
    String updatedAgo = 'Just now',
  }) {
    var matched = false;
    final next = [
      for (final v in state)
        if (v.projectId == projectId && v.identifier == identifier)
          () {
            matched = true;
            return v.copyWith(currentValue: newValue, updatedAgo: updatedAgo);
          }()
        else
          v,
    ];
    if (matched) {
      state = next;
    }
  }
}

final variablesControllerProvider =
    NotifierProvider<VariablesController, List<VariableModel>>(
  VariablesController.new,
);
