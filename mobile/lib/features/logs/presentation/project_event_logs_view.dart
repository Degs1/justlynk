import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_states.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../projects/domain/project_models.dart';
import '../domain/event_log_models.dart';
import 'event_logs_controller.dart';

/// Filterable Event Logs + Live Tail view matching `docs/stitch/project_event_logs/screen.png`.
class ProjectEventLogsView extends ConsumerStatefulWidget {
  const ProjectEventLogsView({super.key, required this.project});

  final ProjectModel project;

  @override
  ConsumerState<ProjectEventLogsView> createState() =>
      _ProjectEventLogsViewState();
}

class _ProjectEventLogsViewState extends ConsumerState<ProjectEventLogsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  EventLogType? _selectedType;
  String _query = '';
  int _localVisibleCount = EventLogsController.pageSize;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _fetchFiltered() {
    if (!ref.read(isLiveBackendSessionProvider)) return;
    unawaited(
      ref.read(eventLogsControllerProvider.notifier).fetchForProject(
            widget.project.id,
            type: _selectedType?.apiValue,
            query: _query,
          ),
    );
  }

  void _onSearchChanged(String raw) {
    final next = raw.trim();
    setState(() {
      _query = next;
      _localVisibleCount = EventLogsController.pageSize;
    });
    _searchDebounce?.cancel();
    if (!ref.read(isLiveBackendSessionProvider)) return;
    if (next.isEmpty) {
      _fetchFiltered();
    } else {
      _searchDebounce = Timer(const Duration(milliseconds: 350), _fetchFiltered);
    }
  }

  void _onSelectType(EventLogType? type) {
    setState(() {
      _selectedType = type;
      _localVisibleCount = EventLogsController.pageSize;
    });
    _fetchFiltered();
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    setState(() {
      _searchCtrl.clear();
      _query = '';
      _selectedType = null;
      _localVisibleCount = EventLogsController.pageSize;
    });
    _fetchFiltered();
  }

  Color _colorForType(JustLynkColors c, EventLogType type) {
    return switch (type) {
      EventLogType.telemetry => AppSemanticColors.infoTint,
      EventLogType.command => c.onSurface,
      EventLogType.automation ||
      EventLogType.connected =>
        AppSemanticColors.successTint,
      EventLogType.disconnected => AppSemanticColors.warningTint,
      EventLogType.authFailure ||
      EventLogType.error =>
        AppSemanticColors.errorTint,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final pad = MediaQuery.viewPaddingOf(context);
    final isLive = ref.watch(isLiveBackendSessionProvider);
    final logsState = ref.watch(eventLogsControllerProvider);
    final projectLogs = logsState.forProject(widget.project.id);

    final filtered = projectLogs.where((log) {
      if (_selectedType != null && log.type != _selectedType) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return log.message.toLowerCase().contains(q) ||
          log.sourceName.toLowerCase().contains(q) ||
          log.type.badgeLabel.toLowerCase().contains(q) ||
          log.id.toLowerCase().contains(q);
    }).toList();

    final visibleLogs = isLive
        ? filtered
        : filtered.take(_localVisibleCount).toList();
    final hasMore = isLive
        ? logsState.nextCursorFor(widget.project.id) != null
        : filtered.length > _localVisibleCount;
    final isLoadingMore = logsState.isLoadingMore(widget.project.id);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search + Live Tail toggle pill
        Row(
          children: [
            Expanded(
              child: JustLynkSearchField(
                controller: _searchCtrl,
                hintText: 'Search logs, device ID, variable...',
                onChanged: _onSearchChanged,
              ),
            ),
            const SizedBox(width: AppSpacing.compact),
            InkWell(
              borderRadius: AppRadii.fullAll,
              onTap: () => ref
                  .read(eventLogsControllerProvider.notifier)
                  .toggleLiveTail(),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: AppRadii.fullAll,
                  border: Border.all(
                    color: logsState.liveTailEnabled
                        ? AppSemanticColors.successTint.withValues(alpha: 0.45)
                        : c.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: logsState.liveTailEnabled
                            ? AppSemanticColors.successTint
                            : c.textMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      logsState.liveTailEnabled ? 'Live' : 'Paused',
                      style: JustLynkTypography.labelSm(c.onSurface)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Horizontal Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _LogFilterChip(
                label: 'All',
                selected: _selectedType == null,
                onTap: () => _onSelectType(null),
              ),
              const SizedBox(width: 6),
              for (final type in const [
                EventLogType.connected,
                EventLogType.disconnected,
                EventLogType.telemetry,
                EventLogType.command,
                EventLogType.automation,
                EventLogType.authFailure,
                EventLogType.error,
              ]) ...[
                _LogFilterChip(
                  label: type.filterLabel,
                  selected: _selectedType == type,
                  onTap: () => _onSelectType(type),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );

    final itemCount = visibleLogs.isEmpty ? 2 : visibleLogs.length + 2;

    return RefreshIndicator(
      onRefresh: () => ref
          .read(eventLogsControllerProvider.notifier)
          .fetchForProject(
            widget.project.id,
            type: _selectedType?.apiValue,
            query: _query,
          ),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (index == 0) return header;

          if (visibleLogs.isEmpty) {
            return JustLynkEmptyCard(
              centered: false,
              icon: Icons.terminal_rounded,
              title: 'No matching events found',
              message:
                  'Try adjusting your query or clearing active filters.',
              primaryLabel: 'Reset Filters',
              onPrimary: _resetFilters,
            );
          }

          if (index == visibleLogs.length + 1) {
            return Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: hasMore
                  ? OutlinedButton(
                      onPressed: isLoadingMore
                          ? null
                          : () {
                              if (isLive) {
                                ref
                                    .read(eventLogsControllerProvider.notifier)
                                    .loadMoreForProject(
                                      widget.project.id,
                                      type: _selectedType?.apiValue,
                                      query: _query,
                                    );
                              } else {
                                setState(
                                  () => _localVisibleCount +=
                                      EventLogsController.pageSize,
                                );
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.onSurface,
                        side: BorderSide(color: c.border),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.baseAll,
                        ),
                      ),
                      child: isLoadingMore
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.primary,
                              ),
                            )
                          : Text(
                              'Load older logs',
                              style: JustLynkTypography.labelMd(c.onSurface),
                            ),
                    )
                  : Center(
                      child: Text(
                        'Showing ${visibleLogs.length} logs · End of history',
                        style: JustLynkTypography.monoSm(c.textMuted)
                            .copyWith(fontSize: 11),
                      ),
                    ),
            );
          }

          final logIdx = index - 1;
          final log = visibleLogs[logIdx];
          final isFirst = logIdx == 0;
          final isLast = logIdx == visibleLogs.length - 1;
          final radius = BorderRadius.vertical(
            top: isFirst ? const Radius.circular(AppRadii.md) : Radius.zero,
            bottom: isLast ? const Radius.circular(AppRadii.md) : Radius.zero,
          );

          return Container(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: radius,
              border: Border(
                top: isFirst ? BorderSide(color: c.border) : BorderSide.none,
                left: BorderSide(color: c.border),
                right: BorderSide(color: c.border),
                bottom: BorderSide(color: c.border),
              ),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: _EventLogRow(
                log: log,
                accent: _colorForType(c, log.type),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LogFilterChip extends StatelessWidget {
  const _LogFilterChip({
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
        duration: AppMotion.press,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.surface,
          borderRadius: AppRadii.fullAll,
          border: selected ? null : Border.all(color: c.border),
        ),
        child: Text(
          label,
          style: JustLynkTypography.labelSm(
            selected ? c.onPrimary : c.onSurfaceVariant,
          ).copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _EventLogRow extends StatelessWidget {
  const _EventLogRow({
    required this.log,
    required this.accent,
  });

  final EventLogModel log;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final isErr = log.type.isErrorSeverity;

    return Container(
      width: double.infinity,
      color: isErr
          ? AppSemanticColors.error.withValues(alpha: c.isDark ? 0.14 : 0.08)
          : Colors.transparent,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                log.type.badgeLabel,
                style: JustLynkTypography.monoSm(accent).copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  log.sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                      .copyWith(fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                log.tsLabel,
                style: JustLynkTypography.monoSm(c.textMuted)
                    .copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '[${log.type.badgeLabel}] ${log.message}',
            style: JustLynkTypography.monoSm(c.onSurface).copyWith(
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
