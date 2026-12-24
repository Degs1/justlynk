import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:justlynk/core/config/server_config.dart';
import 'package:justlynk/core/network/api_sync.dart';
import 'package:justlynk/core/network/dio_client.dart';
import 'package:justlynk/features/auth/data/auth_repository.dart';
import 'package:justlynk/features/automations/domain/automation_models.dart';
import 'package:justlynk/features/dashboard/domain/dashboard_models.dart';
import 'package:justlynk/features/devices/domain/device_models.dart';
import 'package:justlynk/features/logs/domain/event_log_models.dart';
import 'package:justlynk/features/projects/domain/project_models.dart';
import 'package:justlynk/features/variables/domain/variable_models.dart';

void main() {
  test('ServerConfig rewrites loopback WS URLs for LAN self-hosted baseUrl', () {
    const cfg = ServerConfig(
      name: 'LAN Self-Hosted',
      baseUrl: 'http://192.168.1.12:8080',
      deployment: DeploymentType.selfHosted,
      wsAppUrl: 'ws://localhost:8080/ws/app',
      wsDeviceUrl: 'ws://127.0.0.1:8080/ws/device',
    );
    expect(cfg.resolvedWsAppUrl, 'ws://192.168.1.12:8080/ws/app');
    expect(cfg.resolvedWsDeviceUrl, 'ws://192.168.1.12:8080/ws/device');

    const localCfg = ServerConfig(
      name: 'USB Reverse',
      baseUrl: 'http://localhost:8080',
      deployment: DeploymentType.selfHosted,
      wsAppUrl: 'ws://localhost:8080/ws/app',
      wsDeviceUrl: 'ws://localhost:8080/ws/device',
    );
    expect(localCfg.resolvedWsAppUrl, 'ws://localhost:8080/ws/app');
    expect(localCfg.resolvedWsDeviceUrl, 'ws://localhost:8080/ws/device');
  });

  test('API JSON mappers match Go backend contracts verbatim', () {
    final prj = projectFromJson({
      'id': 'prj_abc123',
      'name': 'Lab Node',
      'description': 'Bench test',
      'icon': 'leaf',
      'project_key': {'last4': '9f0a', 'scopes': ['telemetry:write']},
      'settings': {
        'allowed_protocols': ['mqtt', 'http'],
        'offline_timeout_sec': 120,
      },
      'device_count': 2,
      'online_device_count': 1,
      'last_telemetry_at': DateTime.now().toUtc().toIso8601String(),
    });
    expect(prj.id, 'prj_abc123');
    expect(prj.icon, ProjectIconKind.leaf);
    expect(prj.projectKey.masked, 'jk_prj_••••9f0a');
    expect(prj.settings.allowedProtocols, {'mqtt', 'http'});
    expect(prj.settings.offlineTimeoutSec, 120);
    expect(prj.deviceCount, 2);
    expect(prj.onlineDeviceCount, 1);

    final dev = deviceFromJson({
      'id': 'dev_112233',
      'project_id': 'prj_abc123',
      'name': 'ESP32-Lab',
      'hardware_tag': 'ESP32-S3',
      'secret_last4': 'zT5b',
      'status': 'online',
      'active_protocol': 'mqtt',
      'last_seen_at': DateTime.now().toUtc().toIso8601String(),
    });
    expect(dev.status, DeviceStatus.online);
    expect(dev.activeProtocol, 'mqtt');
    expect(dev.maskedSecret, 'jk_dev_••••zT5b');

    final variable = variableFromJson({
      'id': 'var_01',
      'project_id': 'prj_abc123',
      'identifier': 'temperature',
      'label': 'Temperature',
      'data_type': 'float',
      'access_mode': 'telemetry_only',
      'unit': '°C',
      'default_value': 0.0,
      'current_value': 27.4,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    expect(variable.dataType, VariableDataType.float);
    expect(variable.accessMode, VariableAccessMode.telemetryOnly);
    expect(variable.currentValue, '27.4');

    final dash = dashboardFromJson({
      'id': 'dsh_01',
      'project_id': 'prj_abc123',
      'grid_columns': 2,
      'widgets': [
        {
          'id': 'wdg_01',
          'type': 'switch',
          'label': 'Pump',
          'variable_id': 'var_02',
          'variable_key': 'pump_status',
          'layout': {'x': 0, 'y': 0, 'w': 1, 'h': 1},
          'config': {'unit': ''},
        },
      ],
    });
    expect(dash.widgets.single.type, WidgetType.switchControl);
    final encodedWdg = dashboardWidgetToJson(dash.widgets.single);
    expect(encodedWdg['type'], 'switch');
    expect((encodedWdg['layout'] as Map<String, dynamic>)['w'], 1);

    final log = eventLogFromJson({
      'id': 'evt_01',
      'project_id': 'prj_abc123',
      'type': 'auth_failure',
      'source_type': 'system',
      'source_name': 'dev_bad',
      'message': 'Invalid token',
      'ts': '2026-12-23T12:00:00Z',
    });
    expect(log.type, EventLogType.authFailure);
    expect(log.type.isErrorSeverity, isTrue);

    final auto = automationFromJson({
      'id': 'aut_01',
      'project_id': 'prj_abc123',
      'name': 'Auto Pump',
      'enabled': true,
      'cooldown_sec': 300,
      'trigger': {
        'type': 'variable_condition',
        'variable_key': 'soil_moisture',
        'operator': 'lt',
        'threshold': 35,
      },
      'actions': [
        {
          'type': 'set_variable',
          'variable_key': 'pump_status',
          'value': true,
        },
      ],
      'run_count': 4,
    });
    expect(auto.trigger.operator, ConditionOperator.lt);
    expect(auto.actions.single.type, AutomationActionType.setVariable);
    final encodedAuto = automationToJson(auto);
    expect((encodedAuto['trigger'] as Map<String, dynamic>)['threshold'], 35);
    expect(
      ((encodedAuto['actions'] as List<dynamic>).single
          as Map<String, dynamic>)['value'],
      true,
    );
  });

  test('coerceJsonValueForBackend converts raw strings by VariableDataType', () {
    expect(coerceJsonValueForBackend(VariableDataType.float, '27.4'), 27.4);
    expect(coerceJsonValueForBackend(VariableDataType.integer, '42'), 42);
    expect(coerceJsonValueForBackend(VariableDataType.boolean, 'true'), true);
    expect(coerceJsonValueForBackend(VariableDataType.boolean, 'off'), false);
    expect(coerceJsonValueForBackend(VariableDataType.string, ' AUTO '), 'AUTO');
  });

  test('dioClientProvider stays alive when serverConfigProvider changes', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initialDio = container.read(dioClientProvider);
    final repo = container.read(authRepositoryProvider);
    expect(identical(repo.dio, initialDio), isTrue);

    try {
      await container.read(serverConfigProvider.notifier).save(
            const ServerConfig(
              name: 'LAN Test',
              baseUrl: 'http://192.168.1.12:8080',
              deployment: DeploymentType.selfHosted,
            ),
          );
    } catch (_) {
      // Secure storage plugin unavailable in unit test; state still updates.
    }

    final afterDio = container.read(dioClientProvider);
    expect(identical(afterDio, initialDio), isTrue);
    expect(identical(container.read(authRepositoryProvider).dio, initialDio), isTrue);
  });
}
