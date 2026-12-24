import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/notifications/device_notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/justlynk_controls.dart';
import '../logs/domain/event_log_models.dart';
import '../settings/user_prefs_controller.dart';
import 'notifications_controller.dart';

/// Top-bar notification bell icon with live unread indicator dot.
class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsCountProvider);
    final pushEnabled = ref.watch(userPrefsControllerProvider).pushNotifications;

    return AppIconButton(
      icon: Icons.notifications_outlined,
      tooltip: 'Notifications',
      showBadgeDot: pushEnabled && unread > 0,
      onPressed: () => showNotificationsSheet(context),
    );
  }
}

/// Opens the in-app Notifications Center bottom sheet.
Future<void> showNotificationsSheet(BuildContext context) {
  return showJustLynkSheet<void>(
    context: context,
    builder: (_) => const _NotificationsSheet(),
  );
}

class _NotificationsSheet extends ConsumerWidget {
  const _NotificationsSheet();

  Color _colorForType(JustLynkColors c, EventLogType type) {
    return switch (type) {
      EventLogType.automation ||
      EventLogType.connected =>
        AppSemanticColors.successTint,
      EventLogType.disconnected => AppSemanticColors.warningTint,
      EventLogType.authFailure ||
      EventLogType.error =>
        AppSemanticColors.errorTint,
      EventLogType.command => c.onSurface,
      EventLogType.telemetry => AppSemanticColors.infoTint,
    };
  }

  IconData _iconForType(EventLogType type) {
    return switch (type) {
      EventLogType.automation => Icons.bolt_rounded,
      EventLogType.connected => Icons.link_rounded,
      EventLogType.disconnected => Icons.link_off_rounded,
      EventLogType.authFailure => Icons.gpp_bad_outlined,
      EventLogType.error => Icons.error_outline_rounded,
      EventLogType.command => Icons.tune_rounded,
      EventLogType.telemetry => Icons.sensors_rounded,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.jl;
    final items = ref.watch(notificationsListProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final pushEnabled = ref.watch(userPrefsControllerProvider).pushNotifications;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.68,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.compact,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Text(
                  'Notifications',
                  style: JustLynkTypography.headlineMd(c.onBackground),
                ),
                if (unreadCount > 0) ...[
                  const SizedBox(width: AppSpacing.compact),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: AppRadii.fullAll,
                    ),
                    child: Text(
                      '$unreadCount',
                      style: JustLynkTypography.monoSm(c.onPrimary).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    final shown = await DeviceNotificationService.showAlert(
                      title: 'JustLynk Alert Test',
                      body:
                          'Android system notifications are active for your devices.',
                    );
                    if (!shown) {
                      final granted =
                          await DeviceNotificationService.requestPermission();
                      if (granted) {
                        await DeviceNotificationService.showAlert(
                          title: 'JustLynk Alert Test',
                          body:
                              'Android system notifications are active for your devices.',
                        );
                      }
                    }
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: c.onSurface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.compact,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                  child: Text(
                    'Test',
                    style: JustLynkTypography.labelSm(c.onSurface)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (items.isNotEmpty && unreadCount > 0)
                  TextButton(
                    onPressed: () => ref
                        .read(notificationsReadProvider.notifier)
                        .markAllRead(items.map((e) => e.id)),
                    style: TextButton.styleFrom(
                      foregroundColor: c.onSurfaceVariant,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.compact,
                      ),
                      minimumSize: const Size(0, 32),
                    ),
                    child: Text(
                      'Mark all read',
                      style: JustLynkTypography.labelSm(c.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          if (!pushEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: InkWell(
                borderRadius: AppRadii.baseAll,
                onTap: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  context.go('/settings');
                },
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppSemanticColors.warning.withValues(alpha: 0.12),
                    borderRadius: AppRadii.baseAll,
                    border: Border.all(
                      color: AppSemanticColors.warningTint.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.notifications_off_outlined,
                        size: 16,
                        color: AppSemanticColors.warningTint,
                      ),
                      const SizedBox(width: AppSpacing.compact),
                      Expanded(
                        child: Text(
                          'Alerts paused in Settings. Tap to manage preferences.',
                          style: JustLynkTypography.bodySm(c.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Divider(height: 1, color: c.border),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 36,
                    color: c.textMuted,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'All caught up',
                    style: JustLynkTypography.titleMd(c.onSurface),
                  ),
                  const SizedBox(height: AppSpacing.micro),
                  Text(
                    'Automation triggers, device alerts, and command logs will appear here.',
                    textAlign: TextAlign.center,
                    style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.micro),
                itemCount: items.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final accent = _colorForType(c, item.type);
                  return InkWell(
                    onTap: () {
                      ref
                          .read(notificationsReadProvider.notifier)
                          .markRead(item.id);
                      Navigator.of(context, rootNavigator: true).pop();
                      if (item.projectId.isNotEmpty) {
                        context.push('/projects/${item.projectId}?tab=logs');
                      }
                    },
                    child: Container(
                      color: item.isUnread
                          ? c.surface2.withValues(alpha: c.isDark ? 0.45 : 0.65)
                          : Colors.transparent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              _iconForType(item.type),
                              size: 17,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: JustLynkTypography.labelMd(
                                          c.onSurface,
                                        ).copyWith(
                                          fontWeight: item.isUnread
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      item.timeLabel,
                                      style: JustLynkTypography.monoSm(
                                        c.textMuted,
                                      ).copyWith(fontSize: 10.5),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.message,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: JustLynkTypography.bodySm(
                                    c.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.projectName,
                                  style: JustLynkTypography.monoSm(
                                    c.textMuted,
                                  ).copyWith(fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                          if (item.isUnread) ...[
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
