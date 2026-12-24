import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/server_config.dart';
import '../../core/config/server_health_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/justlynk_controls.dart';
import '../../core/widgets/justlynk_logo.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/presentation/auth_controller.dart';
import '../notifications/notifications_sheet.dart';
import 'accent_color_sheet.dart';
import 'sdk_docs_sheet.dart';
import 'user_prefs_controller.dart';

/// Global Settings screen matching `docs/stitch/settings/screen.png`.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final server = ref.read(serverConfigProvider);
      final health = ref.read(serverHealthControllerProvider);
      if (health.checkedBaseUrl != server.baseUrl) {
        ref.read(serverHealthControllerProvider.notifier).checkServer();
      }
    });
  }

  Future<void> _openServerSelection() async {
    await context.push('/server-selection');
    if (mounted) {
      ref.read(serverHealthControllerProvider.notifier).checkServer();
    }
  }

  String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.dark => 'Dark',
      ThemeMode.light => 'Light',
      ThemeMode.system => 'System',
    };
  }

  AccentPreset _activeAccentPreset(Color? customAccent) {
    if (customAccent == null) return AppAccentPresets.all.first;
    for (final p in AppAccentPresets.all) {
      if (p.color.toARGB32() == customAccent.toARGB32()) return p;
    }
    return AppAccentPresets.all.first;
  }

  void _showThemePickerSheet(BuildContext context, WidgetRef ref) {
    showJustLynkSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final c = sheetCtx.jl;
        final current = ref.read(themeControllerProvider).mode;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.compact,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Theme Mode',
                style: JustLynkTypography.headlineMd(c.onBackground),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final (mode, label, icon) in const [
                (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
                (ThemeMode.light, 'Light', Icons.light_mode_outlined),
                (ThemeMode.system, 'System', Icons.brightness_auto_outlined),
              ]) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.baseAll,
                  ),
                  leading: Icon(icon, color: c.onSurface),
                  title: Text(
                    label,
                    style: JustLynkTypography.titleMd(c.onSurface),
                  ),
                  trailing: current == mode
                      ? Icon(Icons.check_rounded, color: c.primary)
                      : null,
                  onTap: () {
                    ref
                        .read(themeControllerProvider.notifier)
                        .setThemeMode(mode);
                    ref
                        .read(userPrefsControllerProvider.notifier)
                        .syncToBackend(theme: _themeLabel(mode).toLowerCase());
                    Navigator.of(sheetCtx).pop();
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final ok = await showJustLynkConfirmDialog(
      context: context,
      title: 'Sign out?',
      message: 'You will need to sign in again with Google OAuth to access your projects.',
      confirmLabel: 'Sign Out',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await ref.read(authControllerProvider.notifier).signOut();
    if (context.mounted) {
      context.go('/sign-in');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final themeState = ref.watch(themeControllerProvider);
    final server = ref.watch(serverConfigProvider);
    final health = ref.watch(serverHealthControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final prefs = ref.watch(userPrefsControllerProvider);
    final prefsCtrl = ref.read(userPrefsControllerProvider.notifier);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final userName = auth.user?.name ?? 'Alex Mercer';
    final userEmail = auth.user?.email ?? 'alex@example.com';
    final userInitials = auth.user?.initials ?? 'AM';
    final preset = _activeAccentPreset(themeState.customAccent);
    final hostLabel = server.deployment == DeploymentType.officialCloud
        ? 'Official Cloud'
        : server.displayHost;
    final serverSubtitle = switch (health.status) {
      ServerReachability.online => '$hostLabel · Connected',
      ServerReachability.offline => '$hostLabel · Unreachable',
      ServerReachability.checking => '$hostLabel · Checking...',
    };
    final pingLabel = switch (health.status) {
      ServerReachability.online =>
        health.latencyMs != null ? '${health.latencyMs} ms' : '-- ms',
      ServerReachability.offline => 'Offline',
      ServerReachability.checking => '-- ms',
    };
    final pingColor = switch (health.status) {
      ServerReachability.online => AppSemanticColors.successTint,
      ServerReachability.offline => AppSemanticColors.errorTint,
      ServerReachability.checking => c.textMuted,
    };

    return ColoredBox(
      color: c.background,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          topInset + AppSpacing.md,
          AppSpacing.md,
          bottomInset + 112,
        ),
        children: [
          // Top Brand Bar
          Row(
            children: [
              const JustLynkLogo(size: 32),
              const SizedBox(width: AppSpacing.compact),
              Text(
                'JustLynk',
                style: JustLynkTypography.titleMd(c.onBackground)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              const NotificationBellButton(),
              const SizedBox(width: AppSpacing.compact),
              UserAvatar(
                size: 40,
                initials: userInitials,
                avatarUrl: auth.user?.avatarUrl,
                tooltip: 'Account',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          Text(
            'Settings',
            style: JustLynkTypography.headlineLg(c.onBackground),
          ),
          const SizedBox(height: AppSpacing.md),

          // Profile Card
          SurfaceCard(
            onTap: () => _confirmSignOut(context, ref),
            child: Row(
              children: [
                UserAvatar(
                  size: 48,
                  initials: userInitials,
                  avatarUrl: auth.user?.avatarUrl,
                  backgroundColor: c.surface2,
                  textStyle: JustLynkTypography.titleMd(c.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: JustLynkTypography.titleMd(c.onSurface)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        userEmail,
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.textMuted),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Server & Connectivity
          const _SectionHeader(label: 'Server & Connectivity'),
          SurfaceCard(
            onTap: _openServerSelection,
            child: Row(
              children: [
                Icon(Icons.dns_outlined, size: 20, color: c.onSurface),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Server Connection',
                        style: JustLynkTypography.titleMd(c.onSurface)
                            .copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: serverDotColor(health.status),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              serverSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: JustLynkTypography.bodySm(
                                health.isOffline
                                    ? AppSemanticColors.errorTint
                                    : c.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  pingLabel,
                  style: JustLynkTypography.monoSm(
                    pingColor,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: c.textMuted),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Appearance
          const _SectionHeader(label: 'Appearance'),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsRow(
                  icon: themeState.mode == ThemeMode.light
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  title: 'Theme',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _themeLabel(themeState.mode),
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, color: c.textMuted),
                    ],
                  ),
                  onTap: () => _showThemePickerSheet(context, ref),
                ),
                Divider(height: 1, color: c.border),
                _SettingsRow(
                  icon: Icons.palette_outlined,
                  title: 'Accent Color',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: preset.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                preset.isDefault ? c.border : Colors.transparent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        preset.isDefault ? 'Monochrome' : preset.name,
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, color: c.textMuted),
                    ],
                  ),
                  onTap: () => showAccentColorSheet(context),
                ),
                Divider(height: 1, color: c.border),
                _SettingsRow(
                  icon: themeState.liquidGlassEnabled
                      ? Icons.blur_on_rounded
                      : Icons.blur_off_rounded,
                  title: 'Liquid Glass',
                  subtitle: themeState.liquidGlassEnabled
                      ? 'Frosted blur on nav, sheets & overlays'
                      : 'Lightweight transparent mode',
                  trailing: JustLynkSwitch(
                    value: themeState.liquidGlassEnabled,
                    semanticLabel: 'Toggle Liquid Glass',
                    onChanged: (_) => ref
                        .read(themeControllerProvider.notifier)
                        .toggleLiquidGlass(),
                  ),
                  onTap: () => ref
                      .read(themeControllerProvider.notifier)
                      .toggleLiquidGlass(),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Preferences
          const _SectionHeader(label: 'Preferences'),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.notifications_none_rounded,
                  title: 'Push Notifications',
                  subtitle: 'Alerts, Device Offline, Automations',
                  trailing: JustLynkSwitch(
                    value: prefs.pushNotifications,
                    onChanged: (_) => prefsCtrl.togglePushNotifications(),
                  ),
                  onTap: prefsCtrl.togglePushNotifications,
                ),
                Divider(height: 1, color: c.border),
                _SettingsRow(
                  icon: Icons.device_thermostat_rounded,
                  title: 'Temperature & Units',
                  trailing: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: c.background,
                      borderRadius: AppRadii.smAll,
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final unit in TemperatureUnit.values)
                          GestureDetector(
                            onTap: () => prefsCtrl.setTempUnit(unit),
                            child: AnimatedContainer(
                              duration: AppMotion.press,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: prefs.tempUnit == unit
                                    ? c.primary
                                    : Colors.transparent,
                                borderRadius: AppRadii.smAll,
                              ),
                              child: Text(
                                unit.symbol,
                                style: JustLynkTypography.monoSm(
                                  prefs.tempUnit == unit
                                      ? c.onPrimary
                                      : c.onSurfaceVariant,
                                ).copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Developer & About
          const _SectionHeader(label: 'Developer & About'),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.code_rounded,
                  title: 'SDK & Protocol Docs',
                  subtitle: 'MQTT, HTTP, WebSocket quick reference',
                  trailing: Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: c.textMuted,
                  ),
                  onTap: () => showSdkDocsSheet(context),
                ),
                Divider(height: 1, color: c.border),
                _SettingsRow(
                  icon: Icons.info_outline_rounded,
                  title: 'App Version',
                  trailing: Text(
                    'v1.0.0',
                    style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          SecondaryButton(
            label: 'Sign Out',
            leadingIcon: Icons.logout_rounded,
            onPressed: () => _confirmSignOut(context, ref),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.compact),
      child: Text(
        label,
        style: JustLynkTypography.bodySm(c.onSurfaceVariant)
            .copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 14,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c.onSurface),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: JustLynkTypography.titleMd(c.onSurface)
                      .copyWith(fontSize: 15),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                        .copyWith(fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.compact),
          trailing,
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}
