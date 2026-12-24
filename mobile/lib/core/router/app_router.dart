import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/oauth_verification_screen.dart';
import '../../features/auth/presentation/server_selection_screen.dart';
import '../../features/auth/presentation/sign_in_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/dashboard/presentation/dashboard_builder_screen.dart';
import '../../features/live/live_screen.dart';
import '../../features/projects/presentation/project_shell_screen.dart';
import '../../features/projects/presentation/projects_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/templates/presentation/templates_screen.dart';
import '../config/server_config.dart';
import '../config/server_health_controller.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/floating_nav_bar.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/sign-in',
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: '/server-selection',
        builder: (context, state) => const ServerSelectionScreen(),
      ),
      GoRoute(
        path: '/auth/verifying',
        builder: (context, state) => const OAuthVerificationScreen(),
      ),
      GoRoute(
        path: '/projects/:pid/builder',
        builder: (context, state) => DashboardBuilderScreen(
          projectId: state.pathParameters['pid'] ?? '',
        ),
      ),
      GoRoute(
        path: '/projects/:pid',
        builder: (context, state) => ProjectShellScreen(
          projectId: state.pathParameters['pid'] ?? '',
          initialTab: state.uri.queryParameters['tab'],
        ),
      ),
      StatefulShellRoute(
        navigatorContainerBuilder: (context, navigationShell, children) {
          return _SwipeableGlobalBranches(
            navigationShell: navigationShell,
            children: children,
          );
        },
        builder: (context, state, navigationShell) {
          return _GlobalAppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/live',
                builder: (context, state) => const LiveScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/projects',
                builder: (context, state) => const ProjectsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/templates',
                builder: (context, state) => const TemplatesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _SwipeableGlobalBranches extends StatefulWidget {
  const _SwipeableGlobalBranches({
    required this.navigationShell,
    required this.children,
  });

  final StatefulNavigationShell navigationShell;
  final List<Widget> children;

  @override
  State<_SwipeableGlobalBranches> createState() =>
      _SwipeableGlobalBranchesState();
}

class _SwipeableGlobalBranchesState extends State<_SwipeableGlobalBranches> {
  late final PageController _controller;
  bool _syncingFromNav = false;

  @override
  void initState() {
    super.initState();
    _controller = PageController(
      initialPage: widget.navigationShell.currentIndex,
    );
  }

  @override
  void didUpdateWidget(covariant _SwipeableGlobalBranches oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.navigationShell.currentIndex;
    if (_controller.hasClients && _controller.page?.round() != target) {
      _syncingFromNav = true;
      _controller
          .animateToPage(
            target,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
        if (mounted) _syncingFromNav = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageView(
      controller: _controller,
      allowImplicitScrolling: true,
      onPageChanged: (index) {
        if (_syncingFromNav || index == widget.navigationShell.currentIndex) {
          return;
        }
        widget.navigationShell.goBranch(index);
      },
      children: [
        for (final child in widget.children) _KeepAlivePage(child: child),
      ],
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _GlobalAppShell extends ConsumerStatefulWidget {
  const _GlobalAppShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<_GlobalAppShell> createState() => _GlobalAppShellState();
}

class _GlobalAppShellState extends ConsumerState<_GlobalAppShell> {
  bool _offlineDialogVisible = false;

  Future<void> _showOfflineDialog(String message) async {
    if (_offlineDialogVisible || !mounted) return;
    _offlineDialogVisible = true;
    final server = ref.read(serverConfigProvider);
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) {
        final c = dialogCtx.jl;
        return AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.lgAll,
            side: BorderSide(color: c.border),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 20,
                color: AppSemanticColors.errorTint,
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Text(
                  'Server Unreachable',
                  style: JustLynkTypography.titleMd(c.onBackground),
                ),
              ),
            ],
          ),
          content: Text(
            'Could not connect to ${server.displayHost}. $message',
            style: JustLynkTypography.bodySm(c.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop('switch'),
              child: Text(
                'Switch Server',
                style: JustLynkTypography.labelMd(c.onSurfaceVariant),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.primary,
                foregroundColor: c.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: AppRadii.baseAll),
              ),
              onPressed: () => Navigator.of(dialogCtx).pop('retry'),
              child: const Text('Retry'),
            ),
          ],
        );
      },
    );
    _offlineDialogVisible = false;
    if (!mounted) return;
    if (action == 'retry') {
      await ref.read(serverHealthControllerProvider.notifier).checkServer();
    } else if (action == 'switch') {
      await context.push('/server-selection');
      if (mounted) {
        await ref.read(serverHealthControllerProvider.notifier).checkServer();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ServerHealthState>(serverHealthControllerProvider, (prev, next) {
      if (next.isOnline) {
        _offlineDialogVisible = false;
        return;
      }
      if (next.isOffline &&
          prev?.status != ServerReachability.offline &&
          ref.read(isLiveBackendSessionProvider)) {
        _showOfflineDialog(next.errorMessage ?? 'Please check your server.');
      }
    });

    final navigationShell = widget.navigationShell;
    return Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          RepaintBoundary(child: navigationShell),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingNavBar(
              currentIndex: navigationShell.currentIndex,
              onTap: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
