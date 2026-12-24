import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/live_sync_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/project_sub_nav.dart';
import '../../activity/presentation/project_activity_view.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../automations/presentation/automations_controller.dart';
import '../../automations/presentation/project_automations_view.dart';
import '../../dashboard/presentation/dashboard_controller.dart';
import '../../dashboard/presentation/project_dashboard_view.dart';
import '../../devices/presentation/devices_controller.dart';
import '../../devices/presentation/project_devices_view.dart';
import '../../logs/presentation/event_logs_controller.dart';
import '../../logs/presentation/project_event_logs_view.dart';
import '../../variables/presentation/project_variables_view.dart';
import '../../variables/presentation/variables_controller.dart';
import 'project_settings_view.dart';
import 'projects_controller.dart';

/// Contextual Project shell hosting the 7 project-level sections from DESIGN.md.
class ProjectShellScreen extends ConsumerStatefulWidget {
  const ProjectShellScreen({
    super.key,
    required this.projectId,
    this.initialTab,
  });

  final String projectId;
  final String? initialTab;

  @override
  ConsumerState<ProjectShellScreen> createState() => _ProjectShellScreenState();
}

class _ProjectShellScreenState extends ConsumerState<ProjectShellScreen> {
  late ProjectSection _section;
  late final PageController _pageController;
  bool _syncingFromTab = false;

  @override
  void initState() {
    super.initState();
    _section = _parseTab(widget.initialTab);
    _pageController = PageController(initialPage: _section.index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(liveSyncProvider).syncProject(widget.projectId);
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  ProjectSection _parseTab(String? tab) {
    return switch (tab) {
      'devices' => ProjectSection.devices,
      'variables' => ProjectSection.variables,
      'activity' => ProjectSection.activity,
      'automations' => ProjectSection.automations,
      'logs' => ProjectSection.logs,
      'settings' => ProjectSection.settings,
      _ => ProjectSection.dashboard,
    };
  }

  void _refreshSection(ProjectSection next) {
    if (!ref.read(isLiveBackendSessionProvider)) return;
    final pid = widget.projectId;
    switch (next) {
      case ProjectSection.dashboard:
        ref.read(dashboardControllerProvider.notifier).fetchForProject(pid);
      case ProjectSection.devices:
        ref.read(devicesControllerProvider.notifier).fetchForProject(pid);
      case ProjectSection.variables:
        ref.read(variablesControllerProvider.notifier).fetchForProject(pid);
      case ProjectSection.automations:
        ref.read(automationsControllerProvider.notifier).fetchForProject(pid);
      case ProjectSection.logs:
        ref.read(eventLogsControllerProvider.notifier).fetchForProject(pid);
      case ProjectSection.activity:
        ref.invalidate(projectActivityProvider((pid, '24h')));
        ref.invalidate(projectActivityProvider((pid, '7d')));
        ref.invalidate(projectActivityProvider((pid, '30d')));
      case ProjectSection.settings:
        break;
    }
  }

  void _onSectionSelected(ProjectSection next) {
    if (_section != next) {
      setState(() => _section = next);
    }
    if (_pageController.hasClients &&
        _pageController.page?.round() != next.index) {
      _syncingFromTab = true;
      _pageController
          .animateToPage(
            next.index,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
        if (mounted) _syncingFromTab = false;
      });
    }
    _refreshSection(next);
  }

  void _onPageChanged(int index) {
    final next = ProjectSection.values[index];
    if (_syncingFromTab || next == _section) return;
    setState(() => _section = next);
    _refreshSection(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final projects = ref.watch(projectsControllerProvider);
    final project = projects.where((p) => p.id == widget.projectId).firstOrNull;
    final pad = MediaQuery.viewPaddingOf(context);

    if (project == null) {
      return Scaffold(
        backgroundColor: c.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Project not found',
                  style: JustLynkTypography.headlineMd(c.onBackground),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Back to Projects',
                  fullWidth: false,
                  onPressed: () => context.go('/projects'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final statusDotColor = project.onlineDeviceCount == 0
        ? AppSemanticColors.errorTint
        : project.onlineDeviceCount < project.deviceCount
            ? AppSemanticColors.warningTint
            : AppSemanticColors.successTint;

    return Scaffold(
      backgroundColor: c.background,
      resizeToAvoidBottomInset: _section == ProjectSection.settings,
      body: Column(
        children: [
          // Contextual Project Top Bar + SubNav
          Container(
            padding: EdgeInsets.only(top: pad.top + AppSpacing.sm),
            decoration: BoxDecoration(
              color: c.background.withValues(alpha: 0.94),
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      AppIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back to Projects',
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/projects');
                          }
                        },
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    project.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: JustLynkTypography.titleMd(
                                      c.onBackground,
                                    ).copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.compact),
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: statusDotColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${project.onlineDeviceCount} devices online · ${project.onlineDeviceCount > 0 ? 'Live' : 'Offline'}',
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_section == ProjectSection.dashboard)
                        AppIconButton(
                          icon: Icons.edit_outlined,
                          tooltip: 'Edit Dashboard',
                          onPressed: () =>
                              context.push('/projects/${project.id}/builder'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ProjectSubNav(
                  selected: _section,
                  onSelected: _onSectionSelected,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),

          // Swipeable Project Sections matching ProjectSection.values order
          Expanded(
            child: PageView(
              controller: _pageController,
              allowImplicitScrolling: true,
              onPageChanged: _onPageChanged,
              children: [
                _KeepAliveSectionPage(
                  child: ProjectDashboardView(project: project),
                ),
                _KeepAliveSectionPage(
                  child: ProjectDevicesView(project: project),
                ),
                _KeepAliveSectionPage(
                  child: ProjectVariablesView(projectId: project.id),
                ),
                _KeepAliveSectionPage(
                  child: ProjectActivityView(
                    project: project,
                    onViewEventLogs: () =>
                        _onSectionSelected(ProjectSection.logs),
                  ),
                ),
                _KeepAliveSectionPage(
                  child: ProjectAutomationsView(project: project),
                ),
                _KeepAliveSectionPage(
                  child: ProjectEventLogsView(project: project),
                ),
                _KeepAliveSectionPage(
                  child: ProjectSettingsView(project: project),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeepAliveSectionPage extends StatefulWidget {
  const _KeepAliveSectionPage({required this.child});

  final Widget child;

  @override
  State<_KeepAliveSectionPage> createState() => _KeepAliveSectionPageState();
}

class _KeepAliveSectionPageState extends State<_KeepAliveSectionPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
