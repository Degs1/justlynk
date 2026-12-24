import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../variables/presentation/variables_controller.dart';
import '../domain/dashboard_models.dart';

class DashboardController extends Notifier<Map<String, DashboardModel>> {
  @override
  Map<String, DashboardModel> build() {
    final isLive = ref.watch(isLiveBackendSessionProvider);
    if (isLive) return const {};
    return _seedDashboards;
  }

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  static const Map<String, DashboardModel> _seedDashboards = {
    'prj_7k29xm': DashboardModel(
      id: 'dsh_01jfx01',
      projectId: 'prj_7k29xm',
      gridColumns: 2,
      widgets: [
        DashboardWidgetModel(
          id: 'wdg_01',
          type: WidgetType.temperature,
          label: 'Temperature',
          variableId: 'var_01jfx01',
          variableKey: 'temperature',
          layout: WidgetLayout(x: 0, y: 0, w: 1, h: 1),
          config: {
            'unit': '°C',
            'trend': '+0.6 °C / 1h',
          },
        ),
        DashboardWidgetModel(
          id: 'wdg_02',
          type: WidgetType.gauge,
          label: 'Soil Moisture',
          variableId: 'var_01jfx02',
          variableKey: 'soil_moisture',
          layout: WidgetLayout(x: 1, y: 0, w: 1, h: 1),
          config: {
            'unit': '%',
            'min': 0,
            'max': 100,
            'warn_below': 30,
          },
        ),
        DashboardWidgetModel(
          id: 'wdg_03',
          type: WidgetType.switchControl,
          label: 'Water Pump',
          variableId: 'var_01jfx03',
          variableKey: 'pump_status',
          layout: WidgetLayout(x: 0, y: 1, w: 1, h: 1),
        ),
        DashboardWidgetModel(
          id: 'wdg_04',
          type: WidgetType.value,
          label: 'Grow Light',
          variableId: 'var_01jfx06',
          variableKey: 'grow_light_v',
          layout: WidgetLayout(x: 1, y: 1, w: 1, h: 1),
          config: {
            'unit': 'V',
            'led_label': 'LED Active',
            'show_led': true,
          },
        ),
        DashboardWidgetModel(
          id: 'wdg_05',
          type: WidgetType.chart,
          label: 'Temp & Humidity',
          variableId: 'var_01jfx01',
          variableKey: 'temperature',
          layout: WidgetLayout(x: 0, y: 2, w: 2, h: 1),
          config: {
            'secondary_label': 'Humidity',
            'secondary_value': 68,
          },
        ),
        DashboardWidgetModel(
          id: 'wdg_06',
          type: WidgetType.slider,
          label: 'Fan Speed',
          variableId: 'var_01jfx07',
          variableKey: 'fan_pwm',
          layout: WidgetLayout(x: 0, y: 3, w: 2, h: 1),
          config: {
            'unit': '%',
            'min': 0,
            'max': 100,
          },
        ),
      ],
    ),
    'prj_4m82ab': DashboardModel(
      id: 'dsh_01jfx02',
      projectId: 'prj_4m82ab',
      gridColumns: 2,
      widgets: [
        DashboardWidgetModel(
          id: 'wdg_w1',
          type: WidgetType.temperature,
          label: 'Ambient Temp',
          variableId: 'var_w01',
          variableKey: 'temperature',
          layout: WidgetLayout(x: 0, y: 0, w: 1, h: 1),
          config: {'unit': '°C', 'trend': '+0.2 °C / 1h'},
        ),
        DashboardWidgetModel(
          id: 'wdg_w2',
          type: WidgetType.switchControl,
          label: 'Fume Extractor',
          variableId: 'var_w02',
          variableKey: 'extractor_on',
          layout: WidgetLayout(x: 1, y: 0, w: 1, h: 1),
        ),
      ],
    ),
  };

  DashboardModel? forProject(String projectId) => state[projectId];

  Future<void> fetchForProject(String projectId) async {
    if (!_isLive) return;
    try {
      final res = await ref
          .read(dioClientProvider)
          .get<Map<String, dynamic>>('/projects/$projectId/dashboard');
      final dashJson = res.data?['dashboard'] as Map<String, dynamic>?;
      if (dashJson != null) {
        final model = dashboardFromJson(dashJson);
        state = {...state, projectId: model};
      }
      final values = res.data?['values'];
      if (values is Map<String, dynamic>) {
        final varsCtrl = ref.read(variablesControllerProvider.notifier);
        for (final entry in values.entries) {
          varsCtrl.updateVariableValue(
            projectId,
            entry.key,
            '${entry.value}',
          );
        }
      }
    } catch (_) {
      // Keep current state on transient failure.
    }
  }

  /// Persists edited widget layout/config from DashboardBuilderScreen.
  Future<void> saveDashboard(
    String projectId,
    List<DashboardWidgetModel> widgets,
  ) async {
    final existing = state[projectId];
    final normalized = <DashboardWidgetModel>[];
    var col = 0;
    var row = 0;
    for (final w in widgets) {
      if (w.layout.isFullWidth) {
        if (col != 0) {
          row += 1;
          col = 0;
        }
        normalized.add(
          w.copyWith(layout: w.layout.copyWith(x: 0, y: row)),
        );
        row += w.layout.h;
      } else {
        normalized.add(
          w.copyWith(layout: w.layout.copyWith(x: col, y: row)),
        );
        col += 1;
        if (col >= 2) {
          col = 0;
          row += 1;
        }
      }
    }

    if (_isLive) {
      final res = await ref.read(dioClientProvider).put<Map<String, dynamic>>(
        '/projects/$projectId/dashboard',
        data: {
          'grid_columns': 2,
          'widgets': normalized.map(dashboardWidgetToJson).toList(),
        },
      );
      final dashJson = res.data?['dashboard'] as Map<String, dynamic>?;
      if (dashJson != null) {
        state = {...state, projectId: dashboardFromJson(dashJson)};
        return;
      }
    }

    state = {
      ...state,
      projectId: DashboardModel(
        id: existing?.id ?? IdGenerator.shortId('dsh', length: 7),
        projectId: projectId,
        gridColumns: 2,
        widgets: normalized,
      ),
    };
  }

  Future<void> loadStarterWidgets(String projectId) async {
    await saveDashboard(projectId, const [
      DashboardWidgetModel(
        id: 'wdg_s1',
        type: WidgetType.temperature,
        label: 'Temperature',
        variableId: '',
        variableKey: 'temperature',
        layout: WidgetLayout(x: 0, y: 0, w: 1, h: 1),
        config: {'unit': '°C', 'trend': 'Waiting for data'},
      ),
      DashboardWidgetModel(
        id: 'wdg_s2',
        type: WidgetType.switchControl,
        label: 'Relay Control',
        variableId: '',
        variableKey: 'pump_status',
        layout: WidgetLayout(x: 1, y: 0, w: 1, h: 1),
      ),
    ]);
  }
}

final dashboardControllerProvider =
    NotifierProvider<DashboardController, Map<String, DashboardModel>>(
  DashboardController.new,
);
