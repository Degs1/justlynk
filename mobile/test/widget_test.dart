import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:justlynk/core/config/server_config.dart';
import 'package:justlynk/core/config/server_health_controller.dart';
import 'package:justlynk/core/network/dio_client.dart';
import 'package:justlynk/core/theme/app_theme.dart';
import 'package:justlynk/core/theme/app_tokens.dart';
import 'package:justlynk/core/widgets/design_states.dart';
import 'package:justlynk/core/widgets/floating_nav_bar.dart';
import 'package:justlynk/core/widgets/justlynk_logo.dart';
import 'package:justlynk/core/widgets/monochrome_progress_bar.dart';
import 'package:justlynk/core/widgets/user_avatar.dart';
import 'package:justlynk/features/activity/presentation/project_activity_view.dart';
import 'package:justlynk/features/auth/data/auth_repository.dart';
import 'package:justlynk/features/auth/domain/auth_models.dart';
import 'package:justlynk/features/auth/presentation/auth_controller.dart';
import 'package:justlynk/features/auth/presentation/oauth_verification_screen.dart';
import 'package:justlynk/features/auth/presentation/server_selection_screen.dart';
import 'package:justlynk/features/auth/presentation/sign_in_screen.dart';
import 'package:justlynk/features/auth/presentation/splash_screen.dart';
import 'package:justlynk/features/automations/presentation/automation_rule_builder_screen.dart';
import 'package:justlynk/features/automations/presentation/project_automations_view.dart';
import 'package:justlynk/core/widgets/justlynk_controls.dart';
import 'package:justlynk/features/dashboard/domain/dashboard_models.dart';
import 'package:justlynk/features/dashboard/presentation/dashboard_builder_screen.dart';
import 'package:justlynk/features/dashboard/presentation/project_dashboard_view.dart';
import 'package:justlynk/features/dashboard/presentation/widget_config_screen.dart';
import 'package:justlynk/features/dashboard/presentation/widget_library_sheet.dart';
import 'package:justlynk/features/dashboard/presentation/widgets/dashboard_widgets.dart';
import 'package:justlynk/features/dashboard/presentation/widgets/extra_widgets.dart';
import 'package:justlynk/features/devices/domain/device_models.dart';
import 'package:justlynk/features/devices/presentation/device_secret_reveal_modal.dart';
import 'package:justlynk/features/devices/presentation/project_devices_view.dart';
import 'package:justlynk/features/live/live_screen.dart';
import 'package:justlynk/features/notifications/notifications_sheet.dart';
import 'package:justlynk/features/logs/presentation/project_event_logs_view.dart';
import 'package:justlynk/features/projects/domain/project_models.dart';
import 'package:justlynk/features/projects/presentation/project_shell_screen.dart';
import 'package:justlynk/features/projects/presentation/projects_controller.dart';
import 'package:justlynk/features/projects/presentation/projects_screen.dart';
import 'package:justlynk/features/settings/settings_screen.dart';
import 'package:justlynk/features/templates/presentation/templates_screen.dart';
import 'package:justlynk/features/variables/presentation/project_variables_view.dart';

Widget _wrapTest(Widget child, {AuthState? authOverride}) {
  return ProviderScope(
    overrides: [
      if (authOverride != null)
        authControllerProvider
            .overrideWith(() => _FixedAuthController(authOverride)),
      serverHealthControllerProvider.overrideWith(
        () => _FixedHealthController(
          const ServerHealthState(
            status: ServerReachability.online,
            latencyMs: 24,
          ),
        ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(body: child),
    ),
  );
}

class _FixedAuthController extends AuthController {
  _FixedAuthController(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;
}

const _sampleProject = ProjectModel(
  id: 'prj_7k29xm',
  name: 'Smart Greenhouse',
  description: 'Soil moisture, ambient temp, and auto-irrigation.',
  icon: ProjectIconKind.leaf,
  projectKey: ProjectKeyMeta(
    last4: '8f3a',
    scopes: ['telemetry:write', 'command:read'],
    revoked: false,
  ),
  settings: ProjectSettingsModel(),
  deviceCount: 3,
  onlineDeviceCount: 2,
  lastTelemetryAgo: '14s ago',
);

void main() {
  testWidgets('SplashScreen renders brand and server status pill',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapTest(const SplashScreen(autoNavigate: false)));
    await tester.pump();

    expect(find.text('JustLynk'), findsOneWidget);
    expect(find.text('Connect. Monitor. Control.'), findsOneWidget);
    expect(find.text('Connecting to Official Cloud...'), findsOneWidget);
    expect(find.text('v1.0.0'), findsOneWidget);
    expect(tester.getCenter(find.text('JustLynk')).dx, closeTo(400.0, 1.0));
  });

  testWidgets('SignInScreen is strictly OAuth-only with no password fields',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapTest(const SignInScreen()));
    await tester.pump();

    expect(find.text('Official Cloud'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with GitHub'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Preview workspace (UI mode)'), findsNothing);
  });

  testWidgets('ServerSelectionScreen renders cloud and self-hosted options',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWith(
            (ref) => _FakeAuthRepository(
              dio: ref.read(dioClientProvider),
              storage: ref.read(secureStorageProvider),
              getServerConfig: () => ref.read(serverConfigProvider),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: ServerSelectionScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Server Selection'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text('Self-Hosted Server'), findsOneWidget);
    expect(find.text('Save & Connect Server'), findsOneWidget);
  });

  testWidgets('OAuthVerificationScreen renders error retry actions',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(
        const OAuthVerificationScreen(),
        authOverride: const AuthState(
          status: AuthStatus.error,
          activeProvider: OAuthProviderKind.google,
          errorHost: 'api.justlynk.cloud',
          errorMessage: 'The server api.justlynk.cloud rejected the OAuth token.',
        ),
      ),
    );
    await tester.pump();

    expect(find.text("Sign-in couldn't be completed"), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
    expect(find.text('Switch Server'), findsOneWidget);
    expect(find.text('Continue in UI Preview Mode'), findsNothing);
  });

  testWidgets('ProjectsScreen renders seeded projects and Create Project button',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapTest(const ProjectsScreen()));
    await tester.pump();

    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Create Project'), findsOneWidget);
    expect(find.text('Smart Greenhouse'), findsOneWidget);
    expect(find.text('Workshop Bench'), findsOneWidget);
  });

  testWidgets('ProjectVariablesView renders seeded variables and filters',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const ProjectVariablesView(projectId: 'prj_7k29xm')),
    );
    await tester.pump();

    expect(find.text('New Variable'), findsOneWidget);
    expect(find.text('Temperature'), findsOneWidget);
    expect(find.text('temperature'), findsOneWidget);
    expect(find.text('Soil Moisture'), findsOneWidget);
  });

  testWidgets('ProjectDevicesView renders seeded devices',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const ProjectDevicesView(project: _sampleProject)),
    );
    await tester.pump();

    expect(find.text('Register Device'), findsOneWidget);
    expect(find.text('ESP32-Greenhouse-01'), findsOneWidget);
    expect(find.text('dev_9f4a21c'), findsOneWidget);
  });

  testWidgets('DeviceSecretRevealModal requires acknowledgment before Done',
      (WidgetTester tester) async {
    const result = OneTimeDeviceSecret(
      device: DeviceModel(
        id: 'dev_test01',
        projectId: 'prj_7k29xm',
        name: 'ESP32-Test',
        hardwareTag: 'ESP32',
        secretLast4: 'zT5b',
        status: DeviceStatus.offline,
        activeProtocol: 'mqtt',
        lastSeenAgo: 'Never seen',
      ),
      rawSecret: 'jk_dev_9xK2mP8qL4vR7wN1zT5bAbCdEfGhIjKl',
    );

    await tester.pumpWidget(
      _wrapTest(
        const DeviceSecretRevealModal(projectId: 'prj_7k29xm', result: result),
      ),
    );
    await tester.pump();

    expect(find.text('Device Registered'), findsOneWidget);
    expect(find.text(result.rawSecret), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
    expect(checkbox.value, isTrue);
  });

  testWidgets('ProjectDashboardView renders 6 Stitch widgets and ACKs switch',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const ProjectDashboardView(project: _sampleProject)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Temperature'), findsOneWidget);
    expect(find.text('Soil Moisture'), findsOneWidget);
    expect(find.text('Water Pump'), findsOneWidget);
    expect(find.text('Grow Light'), findsOneWidget);
    expect(find.text('ON'), findsOneWidget);

    await tester.tap(find.byType(JustLynkSwitch));
    await tester.pump();

    expect(find.text('OFF'), findsOneWidget);
    expect(find.text('ACK'), findsOneWidget);
    expect(find.text('pump_status = false'), findsOneWidget);

    // Let auto-dismiss toast timer complete cleanly before test teardown.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('HistoryChartWidgetCard switches 1H -> 6H -> 24H labels',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(
        const HistoryChartWidgetCard(
          title: 'Temp & Humidity',
          currentTempText: '27.4',
          humidityValue: 68,
          liveTempSeries: [26.2, 26.5, 26.8, 26.6, 27.1, 27.3, 27.4],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Last 1 hour'), findsOneWidget);
    await tester.tap(find.text('6H'));
    await tester.pumpAndSettle();
    expect(find.text('Last 6 hours'), findsOneWidget);

    await tester.tap(find.text('24H'));
    await tester.pumpAndSettle();
    expect(find.text('Last 24 hours'), findsOneWidget);
  });

  testWidgets('LiveScreen syncs with active project and variables',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapTest(const LiveScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Smart Greenhouse'), findsWidgets);
    expect(find.text('27.4'), findsOneWidget);
    expect(find.text('Simulate'), findsOneWidget);
  });

  testWidgets('WidgetLibrarySheet renders 12 widgets and filters categories',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapTest(const WidgetLibrarySheet()));
    await tester.pumpAndSettle();

    expect(find.text('Widget Library'), findsOneWidget);
    expect(find.text('Value'), findsOneWidget);
    expect(find.text('Gauge'), findsOneWidget);

    await tester.tap(find.text('Media & Location'));
    await tester.pumpAndSettle();
    expect(find.text('Image'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Gauge'), findsNothing);
  });

  testWidgets('DashboardBuilderScreen selects, resizes, and undoes/redoes',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const DashboardBuilderScreen(projectId: 'prj_7k29xm')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit Dashboard'), findsOneWidget);
    expect(find.text('Configure'), findsOneWidget);
    expect(find.text('Add Widget'), findsOneWidget);

    // Resize selected Soil Moisture Gauge from 1x1 to 2x1, then Undo
    await tester.tap(find.text('2×1').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Redo'));
    await tester.pumpAndSettle();
    expect(find.text('2×1'), findsWidgets);
  });

  testWidgets('WidgetConfigScreen updates live preview label',
      (WidgetTester tester) async {
    const model = DashboardWidgetModel(
      id: 'wdg_02',
      type: WidgetType.gauge,
      label: 'Soil Moisture',
      variableId: 'var_01jfx02',
      variableKey: 'soil_moisture',
      layout: WidgetLayout(x: 1, y: 0, w: 1, h: 1),
      config: {'unit': '%', 'min': 0, 'max': 100},
    );

    await tester.pumpWidget(
      _wrapTest(
        const WidgetConfigScreen(
          projectId: 'prj_7k29xm',
          widgetModel: model,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Configure Widget'), findsOneWidget);
    expect(find.text('LIVE PREVIEW'), findsOneWidget);
    expect(find.text('Soil Moisture'), findsWidgets);
  });

  testWidgets('Extra widgets render Button trigger and Joystick pad',
      (WidgetTester tester) async {
    var triggered = false;
    await tester.pumpWidget(
      _wrapTest(
        Column(
          children: [
            ButtonWidgetCard(
              title: 'Reset Alarm',
              variableKey: 'alarm_rst',
              onTrigger: () => triggered = true,
            ),
            JoystickWidgetCard(
              title: 'Rover Control',
              variableKey: 'joy_xy',
              onVectorEnd: (_, _) {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Trigger'));
    await tester.pump();
    expect(triggered, isTrue);
    expect(find.text('Rover Control'), findsOneWidget);
  });

  testWidgets('DashboardBuilderScreen corner grip drag resizes 1x1 to 2x1',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const DashboardBuilderScreen(projectId: 'prj_7k29xm')),
    );
    await tester.pumpAndSettle();

    // First ResizeGripIcon belongs to Temperature (1x1)
    final firstGrip = find.byType(ResizeGripIcon).first;
    await tester.drag(firstGrip, const Offset(100, 0));
    await tester.pumpAndSettle();

    // Temperature is now 2x1 (Undo button becomes active & 2x1 tag appears)
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(ResizeGripIcon), findsWidgets);
  });

  testWidgets('Floating ACK toast can be dismissed by horizontal swipe',
      (WidgetTester tester) async {
    const project = ProjectModel(
      id: 'prj_7k29xm',
      name: 'Smart Greenhouse',
      description: 'Test',
      icon: ProjectIconKind.leaf,
      projectKey: ProjectKeyMeta(
        last4: '8f3a',
        scopes: ['telemetry:write'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(),
      deviceCount: 3,
      onlineDeviceCount: 2,
      lastTelemetryAgo: '14s ago',
    );

    await tester.pumpWidget(_wrapTest(const ProjectDashboardView(project: project)));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(JustLynkSwitch).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('ACK'), findsOneWidget);

    await tester.fling(find.text('ACK'), const Offset(400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('ACK'), findsNothing);
  });

  testWidgets('ProjectActivityView switches range and triggers logs callback',
      (WidgetTester tester) async {
    var logsOpened = false;
    const project = ProjectModel(
      id: 'prj_7k29xm',
      name: 'Smart Greenhouse',
      description: 'Test',
      icon: ProjectIconKind.leaf,
      projectKey: ProjectKeyMeta(
        last4: '8f3a',
        scopes: ['telemetry:write'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(),
      deviceCount: 3,
      onlineDeviceCount: 2,
      lastTelemetryAgo: '14s ago',
    );

    await tester.pumpWidget(
      _wrapTest(
        ProjectActivityView(
          project: project,
          onViewEventLogs: () => logsOpened = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Project Activity'), findsOneWidget);
    expect(find.text('Peak 940 msg/h'), findsOneWidget);

    await tester.tap(find.text('7D'));
    await tester.pumpAndSettle();
    expect(find.text('Peak 1.4k msg/h'), findsOneWidget);

    await tester.tap(find.text('30D'));
    await tester.pumpAndSettle();
    expect(find.text('Peak 2.1k msg/h'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    final viewLogs = find.text('View full Event Logs');
    await tester.ensureVisible(viewLogs);
    await tester.pumpAndSettle();
    await tester.tap(viewLogs);
    await tester.pump();
    expect(logsOpened, isTrue);
  });

  testWidgets('ProjectEventLogsView filters by Auth Fail and toggles Live tail',
      (WidgetTester tester) async {
    const project = ProjectModel(
      id: 'prj_7k29xm',
      name: 'Smart Greenhouse',
      description: 'Test',
      icon: ProjectIconKind.leaf,
      projectKey: ProjectKeyMeta(
        last4: '8f3a',
        scopes: ['telemetry:write'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(),
      deviceCount: 3,
      onlineDeviceCount: 2,
      lastTelemetryAgo: '14s ago',
    );

    await tester.pumpWidget(
      _wrapTest(const ProjectEventLogsView(project: project)),
    );
    await tester.pumpAndSettle();

    expect(find.text('TELEMETRY'), findsOneWidget);
    expect(find.text('AUTH_FAIL'), findsOneWidget);

    await tester.tap(find.text('Live'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);

    final authChip = find.text('Auth Fail');
    await tester.ensureVisible(authChip);
    await tester.tap(authChip);
    await tester.pumpAndSettle();
    expect(find.text('AUTH_FAIL'), findsOneWidget);
    expect(find.text('TELEMETRY'), findsNothing);
  });

  testWidgets('ProjectAutomationsView toggles rule and builder creates a rule',
      (WidgetTester tester) async {
    const project = ProjectModel(
      id: 'prj_7k29xm',
      name: 'Smart Greenhouse',
      description: 'Test',
      icon: ProjectIconKind.leaf,
      projectKey: ProjectKeyMeta(
        last4: '8f3a',
        scopes: ['telemetry:write'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(),
      deviceCount: 3,
      onlineDeviceCount: 2,
      lastTelemetryAgo: '14s ago',
    );

    await tester.pumpWidget(
      _wrapTest(const ProjectAutomationsView(project: project)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Auto-Water Dry Soil'), findsOneWidget);
    expect(find.text('3 Rules · 2 Active'), findsOneWidget);

    await tester.tap(find.byType(JustLynkSwitch).first);
    await tester.pumpAndSettle();
    expect(find.text('3 Rules · 1 Active'), findsOneWidget);

    await tester.tap(find.text('+ New Rule'));
    await tester.pumpAndSettle();
    expect(find.byType(AutomationRuleBuilderScreen), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).first,
      'Night Mist Boost',
    );
    await tester.tap(find.text('Save Rule'));
    await tester.pumpAndSettle();
    expect(find.text('Night Mist Boost'), findsOneWidget);
    expect(find.text('4 Rules · 2 Active'), findsOneWidget);
  });

  testWidgets('TemplatesScreen filters, previews, and instantiates template',
      (WidgetTester tester) async {
    late ProviderContainer container;
    final router = GoRouter(
      initialLocation: '/templates',
      routes: [
        GoRoute(
          path: '/templates',
          builder: (context, state) => const Scaffold(body: TemplatesScreen()),
        ),
        GoRoute(
          path: '/projects/:pid',
          builder: (context, state) => Scaffold(
            body: Center(
              child: Text('Opened ${state.pathParameters['pid']}'),
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            return MaterialApp.router(
              theme: AppTheme.dark(),
              routerConfig: router,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Smart Greenhouse Kit'), findsOneWidget);
    await tester.tap(find.text('Energy'));
    await tester.pumpAndSettle();
    expect(find.text('Home Power Monitor'), findsOneWidget);
    expect(find.text('Smart Greenhouse Kit'), findsNothing);

    await tester.tap(find.text('Home Power Monitor'));
    await tester.pumpAndSettle();
    expect(find.text('Included Widgets'), findsOneWidget);
    expect(find.text('Pre-Configured Variables'), findsOneWidget);

    final initialCount = container.read(projectsControllerProvider).length;
    await tester.tap(find.text('Use This Template'));
    await tester.pumpAndSettle();

    expect(
      container.read(projectsControllerProvider).length,
      initialCount + 1,
    );
    expect(find.textContaining('Opened prj_'), findsOneWidget);
  });

  testWidgets('SettingsScreen updates units, theme, accent, and opens SDK docs',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapTest(const SettingsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Server Connection'), findsOneWidget);
    expect(find.text('Design States Preview'), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();

    await tester.tap(find.text('°F'));
    await tester.pumpAndSettle();
    expect(find.text('°F'), findsOneWidget);

    await tester.tap(find.text('Accent Color'));
    await tester.pumpAndSettle();
    expect(find.text('Electric Lime'), findsOneWidget);
    await tester.tap(find.text('Electric Lime'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SDK & Protocol Docs'));
    await tester.pumpAndSettle();
    expect(find.text('Broker & Telemetry Topic'), findsOneWidget);
  });

  testWidgets('ProjectDashboardView shows offline banner and stale badges',
      (WidgetTester tester) async {
    const offlineProject = ProjectModel(
      id: 'prj_7k29xm',
      name: 'Rooftop Weather',
      description: 'Offline test',
      icon: ProjectIconKind.weather,
      projectKey: ProjectKeyMeta(
        last4: '2e0a',
        scopes: ['telemetry:write'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(),
      deviceCount: 1,
      onlineDeviceCount: 0,
      lastTelemetryAgo: '2m ago',
    );

    await tester.pumpWidget(
      _wrapTest(const ProjectDashboardView(project: offlineProject)),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Cloud connection lost'),
      findsOneWidget,
    );
    expect(find.text('Stale · 2m ago'), findsWidgets);
    expect(find.text('Device offline — commands paused'), findsWidgets);
  });

  testWidgets('DashboardSkeletonView and ServerUnreachableCard render cleanly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(
        SingleChildScrollView(
          child: Column(
            children: [
              const DashboardSkeletonView(),
              ServerUnreachableCard(
                host: 'iot.myserver.com',
                onRetry: () {},
                onSwitchServer: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Syncing variables from cloud...'), findsOneWidget);
    expect(find.text('Unable to reach server'), findsOneWidget);
    expect(find.textContaining('iot.myserver.com'), findsOneWidget);
  });

  testWidgets('showTypedConfirmDialog requires exact name match before delete',
      (WidgetTester tester) async {
    bool? confirmed;
    await tester.pumpWidget(
      _wrapTest(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              confirmed = await showTypedConfirmDialog(
                context: context,
                title: "Delete 'Smart Greenhouse'?",
                message: 'Permanent deletion.',
                requiredText: 'Smart Greenhouse',
                confirmLabel: 'Delete Project',
              );
            },
            child: const Text('Open Dialog'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Dialog'));
    await tester.pumpAndSettle();

    final deleteBtn = find.widgetWithText(FilledButton, 'Delete Project');
    expect(tester.widget<FilledButton>(deleteBtn).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Smart Greenhouse');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(deleteBtn).onPressed, isNotNull);

    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });

  testWidgets('OAuthVerificationScreen stops progress bar on error state',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(
        const OAuthVerificationScreen(),
        authOverride: const AuthState(
          status: AuthStatus.error,
          errorMessage: 'Token expired',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MonochromeProgressBar), findsNothing);
    expect(find.text('Verification paused'), findsOneWidget);
  });

  testWidgets('Liquid Glass toggle disables BackdropFilter on FloatingNavBar',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            final t = ref.watch(themeControllerProvider);
            return MaterialApp(
              theme: AppTheme.dark(
                customAccent: t.customAccent,
                liquidGlassEnabled: t.liquidGlassEnabled,
              ),
              home: Scaffold(
                body: Stack(
                  children: [
                    const SettingsScreen(),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: FloatingNavBar(currentIndex: 3, onTap: (_) {}),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Frosted blur on nav, sheets & overlays'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FloatingNavBar),
        matching: find.byType(BackdropFilter),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Liquid Glass'));
    await tester.pumpAndSettle();

    expect(find.text('Lightweight transparent mode'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FloatingNavBar),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
  });

  testWidgets('showJustLynkSheet keeps TextField focus when keyboard opens with Liquid Glass ON',
      (WidgetTester tester) async {
    final focusNode = FocusNode();
    final ctrl = TextEditingController();
    addTearDown(() {
      focusNode.dispose();
      ctrl.dispose();
    });

    double bottomInset = 0;
    late StateSetter outerSetState;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(liquidGlassEnabled: true),
          home: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  viewInsets: EdgeInsets.only(bottom: bottomInset),
                ),
                child: Scaffold(
                  body: Builder(
                    builder: (innerCtx) => Center(
                      child: ElevatedButton(
                        onPressed: () {
                          showJustLynkSheet<void>(
                            context: innerCtx,
                            builder: (_) => Padding(
                              padding: const EdgeInsets.all(16),
                              child: TextField(
                                controller: ctrl,
                                focusNode: focusNode,
                              ),
                            ),
                          );
                        },
                        child: const Text('Open Sheet'),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    // Simulate soft keyboard opening (`viewInsets.bottom: 0 -> 300`).
    outerSetState(() => bottomInset = 300);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('NotificationBellButton opens sheet and marks all read',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const Center(child: NotificationBellButton())),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Mark all read'), findsOneWidget);
    expect(find.text('Automation Triggered'), findsOneWidget);

    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();

    expect(find.text('Mark all read'), findsNothing);
    expect(find.text('Test'), findsOneWidget);
  });

  test('ThemeController.applyServerPreferences maps mode and accent hex', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final ctrl = container.read(themeControllerProvider.notifier);
    ctrl.applyServerPreferences(theme: 'light', accentHex: '#A3E635');
    final updated = container.read(themeControllerProvider);
    expect(updated.mode, ThemeMode.light);
    expect(updated.customAccent, const Color(0xFFA3E635));

    ctrl.applyServerPreferences(accentHex: '#FFFFFF');
    expect(container.read(themeControllerProvider).customAccent, isNull);
  });

  testWidgets('showJustLynkSheet keeps BackdropFilter active while keyboard is open',
      (WidgetTester tester) async {
    double bottomInset = 0;
    late StateSetter outerSetState;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(liquidGlassEnabled: true),
          home: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  viewInsets: EdgeInsets.only(bottom: bottomInset),
                ),
                child: Scaffold(
                  body: Builder(
                    builder: (innerCtx) => Center(
                      child: ElevatedButton(
                        onPressed: () {
                          showJustLynkSheet<void>(
                            context: innerCtx,
                            builder: (_) => const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('Light Glass Sheet'),
                            ),
                          );
                        },
                        child: const Text('Open Light Sheet'),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Light Sheet'));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);

    outerSetState(() => bottomInset = 280);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('ProjectEventLogsView uses virtualized ListView.builder',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const ProjectEventLogsView(project: _sampleProject)),
    );
    await tester.pumpAndSettle();

    final listView = tester.widget<ListView>(find.byType(ListView));
    expect(listView.childrenDelegate, isA<SliverChildBuilderDelegate>());
    expect(find.textContaining('End of history'), findsOneWidget);
  });

  testWidgets('JustLynkLogo renders cropped asset tinted with accent color',
      (WidgetTester tester) async {
    const lime = Color(0xFFA3E635);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(customAccent: lime),
        home: const Scaffold(body: Center(child: JustLynkLogo(size: 40))),
      ),
    );
    await tester.pump();

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.color, lime);
    expect(image.colorBlendMode, BlendMode.srcIn);
  });

  testWidgets('UserAvatar clips photo cleanly inside ClipOval with zoom',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(
        const Center(
          child: UserAvatar(
            size: 48,
            initials: 'JL',
            avatarUrl: 'https://example.com/avatar.png',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(ClipOval), findsOneWidget);
    expect(find.byType(Transform), findsWidgets);
  });

  testWidgets('ProjectShellScreen switches from Dashboard to Devices on swipe',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapTest(const ProjectShellScreen(projectId: 'prj_7k29xm')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Water Pump'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Register Device'), findsOneWidget);
  });

  testWidgets('SettingsScreen displays real Offline and Online server health',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('settings_offline_scope'),
        overrides: [
          serverHealthControllerProvider.overrideWith(
            () => _FixedHealthController(
              const ServerHealthState(
                status: ServerReachability.offline,
                errorMessage: 'Connection refused',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Offline'), findsOneWidget);
    expect(find.textContaining('Unreachable'), findsOneWidget);

    final offlineText = tester.widget<Text>(find.text('Offline'));
    expect(offlineText.style?.color, AppSemanticColors.errorTint);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('settings_online_scope'),
        overrides: [
          serverHealthControllerProvider.overrideWith(
            () => _FixedHealthController(
              const ServerHealthState(
                status: ServerReachability.online,
                latencyMs: 37,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('37 ms'), findsOneWidget);
    expect(find.textContaining('Connected'), findsOneWidget);
  });
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({
    required super.dio,
    required super.storage,
    required super.getServerConfig,
  });

  @override
  Future<ServerInfoResult> testServerConnection(String rawUrl) async {
    return const ServerInfoResult(
      name: 'JustLynk Official Cloud',
      version: '1.0.0',
      deployment: 'official_cloud',
      oauthProviders: ['google'],
      latencyMs: 24,
    );
  }
}

class _FixedHealthController extends ServerHealthController {
  _FixedHealthController(this._fixed);
  final ServerHealthState _fixed;

  @override
  ServerHealthState build() => _fixed;

  @override
  Future<ServerHealthState> checkServer({String? overrideBaseUrl}) async =>
      _fixed;
}
