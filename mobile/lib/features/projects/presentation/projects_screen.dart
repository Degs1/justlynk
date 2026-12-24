import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../../core/widgets/justlynk_logo.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../notifications/notifications_sheet.dart';
import '../domain/project_models.dart';
import 'create_project_sheet.dart';
import 'projects_controller.dart';

enum _ProjectFilter { all, online, offline }

enum _ProjectSort { recent, name }

/// Projects Page matching `docs/stitch/projects/screen.png`.
class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _ProjectFilter _filter = _ProjectFilter.all;
  _ProjectSort _sort = _ProjectSort.recent;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ProjectModel> _filtered(List<ProjectModel> all) {
    final q = _query.trim().toLowerCase();
    final result = all.where((p) {
      final matchesQuery = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q) ||
          p.id.toLowerCase().contains(q);
      final matchesFilter = switch (_filter) {
        _ProjectFilter.all => true,
        _ProjectFilter.online => p.onlineDeviceCount > 0,
        _ProjectFilter.offline => p.onlineDeviceCount == 0,
      };
      return matchesQuery && matchesFilter;
    }).toList();

    if (_sort == _ProjectSort.name) {
      result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return result;
  }

  Future<void> _openCreateSheet() async {
    final created = await showCreateProjectSheet(context);
    if (created != null && mounted) {
      context.push('/projects/${created.id}?tab=devices');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final allProjects = ref.watch(projectsControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final visibleProjects = _filtered(allProjects);
    final activeCount = allProjects.where((p) => p.onlineDeviceCount > 0).length;
    final pad = MediaQuery.viewPaddingOf(context);

    return ColoredBox(
      color: c.background,
      child: RefreshIndicator(
        onRefresh: () =>
            ref.read(projectsControllerProvider.notifier).refreshFromBackend(),
        child: CustomScrollView(
        slivers: [
          // Top App Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                pad.top + AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: AppRadii.smAll,
                      border: Border.all(color: c.border),
                    ),
                    alignment: Alignment.center,
                    child: JustLynkLogo(size: 22, color: c.primary),
                  ),
                  const SizedBox(width: AppSpacing.compact),
                  Text(
                    'JustLynk',
                    style: JustLynkTypography.titleMd(c.onBackground),
                  ),
                  const Spacer(),
                  const NotificationBellButton(),
                  const SizedBox(width: AppSpacing.compact),
                  UserAvatar(
                    size: 40,
                    initials: auth.user?.initials ?? 'AK',
                    avatarUrl: auth.user?.avatarUrl,
                    tooltip: 'Account',
                    onTap: () => context.go('/settings'),
                  ),
                ],
              ),
            ),
          ),

          // Title + Create Project CTA
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.compact,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Projects',
                              style:
                                  JustLynkTypography.headlineLg(c.onBackground),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${allProjects.length} projects · $activeCount active',
                              style:
                                  JustLynkTypography.bodySm(c.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _CompactPrimaryPill(
                        label: 'Create Project',
                        icon: Icons.add_rounded,
                        onTap: _openCreateSheet,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  JustLynkSearchField(
                    controller: _searchController,
                    hintText: 'Search projects...',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      for (final (filter, label) in [
                        (_ProjectFilter.all, 'All'),
                        (_ProjectFilter.online, 'Online'),
                        (_ProjectFilter.offline, 'Offline'),
                      ]) ...[
                        _FilterChipPill(
                          label: label,
                          selected: _filter == filter,
                          onTap: () => setState(() => _filter = filter),
                        ),
                        const SizedBox(width: AppSpacing.compact),
                      ],
                      const Spacer(),
                      InkWell(
                        borderRadius: AppRadii.fullAll,
                        onTap: () => setState(
                          () => _sort = _sort == _ProjectSort.recent
                              ? _ProjectSort.name
                              : _ProjectSort.recent,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.compact,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: AppRadii.fullAll,
                            border: Border.all(color: c.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.swap_vert_rounded,
                                size: 15,
                                color: c.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _sort == _ProjectSort.recent ? 'Recent' : 'Name',
                                style: JustLynkTypography.labelSm(c.onSurface),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Project Cards
          if (visibleProjects.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              sliver: SliverToBoxAdapter(
                child: SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    children: [
                      Icon(
                        Icons.folder_off_outlined,
                        size: 32,
                        color: c.onSurfaceVariant,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'No matching projects',
                        style: JustLynkTypography.titleMd(c.onSurface),
                      ),
                      const SizedBox(height: AppSpacing.micro),
                      Text(
                        'Try a different search filter or create a new project.',
                        textAlign: TextAlign.center,
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                (pad.bottom > 0 ? pad.bottom : AppSpacing.sm) + 108,
              ),
              sliver: SliverList.separated(
                itemCount: visibleProjects.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final project = visibleProjects[index];
                  return _ProjectCard(
                    project: project,
                    onTap: () => context.push('/projects/${project.id}'),
                  );
                },
              ),
            ),
        ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.onTap,
  });

  final ProjectModel project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return SurfaceCard(
      onTap: onTap,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: AppRadii.baseAll,
                  border: Border.all(color: c.border),
                ),
                alignment: Alignment.center,
                child: Icon(
                  project.icon.iconData,
                  size: 20,
                  color: c.onSurface,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            project.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: JustLynkTypography.titleMd(c.onSurface)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.compact),
                        StatusPill(
                          label: project.statusLabel,
                          kind: project.statusKind,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.micro),
                    Text(
                      project.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(height: 1, color: c.border),
          ),
          Row(
            children: [
              Text(
                project.deviceSummaryText,
                style: JustLynkTypography.bodySm(c.onSurfaceVariant),
              ),
              const Spacer(),
              Text(
                project.lastTelemetryAgo,
                style: JustLynkTypography.monoSm(c.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactPrimaryPill extends StatelessWidget {
  const _CompactPrimaryPill({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Material(
      color: c.primary,
      borderRadius: AppRadii.baseAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 10,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: c.onPrimary),
              const SizedBox(width: 4),
              Text(
                label,
                style: JustLynkTypography.labelSm(c.onPrimary)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return InkWell(
      borderRadius: AppRadii.fullAll,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.compact,
        ),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.surface,
          borderRadius: AppRadii.fullAll,
          border: selected ? null : Border.all(color: c.border),
        ),
        child: Text(
          label,
          style: JustLynkTypography.labelSm(
            selected ? c.onPrimary : c.onSurfaceVariant,
          ).copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
        ),
      ),
    );
  }
}
