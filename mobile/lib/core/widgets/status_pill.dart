import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

enum StatusKind { online, warning, offline, info, neutral }

/// Accessible semantic status pill (always icon + label, never color-only).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.kind,
    this.compact = false,
  });

  const StatusPill.online({super.key, this.label = 'Online', this.compact = false})
      : kind = StatusKind.online;

  const StatusPill.warning({super.key, required this.label, this.compact = false})
      : kind = StatusKind.warning;

  const StatusPill.offline({super.key, this.label = 'Offline', this.compact = false})
      : kind = StatusKind.offline;

  const StatusPill.info({super.key, required this.label, this.compact = false})
      : kind = StatusKind.info;

  const StatusPill.neutral({super.key, required this.label, this.compact = false})
      : kind = StatusKind.neutral;

  final String label;
  final StatusKind kind;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (kind) {
      StatusKind.online => (
          AppSemanticColors.success,
          AppSemanticColors.onSuccess,
          Icons.check_circle_outline_rounded,
        ),
      StatusKind.warning => (
          AppSemanticColors.warning,
          AppSemanticColors.onWarning,
          Icons.warning_amber_rounded,
        ),
      StatusKind.offline => (
          AppSemanticColors.error,
          AppSemanticColors.onError,
          Icons.cloud_off_rounded,
        ),
      StatusKind.info => (
          AppSemanticColors.info,
          AppSemanticColors.onInfo,
          Icons.info_outline_rounded,
        ),
      StatusKind.neutral => (
          AppSemanticColors.neutral,
          AppSemanticColors.onNeutral,
          Icons.circle_outlined,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : AppSpacing.compact,
        vertical: compact ? 2 : AppSpacing.micro,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.fullAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: fg),
          const SizedBox(width: AppSpacing.micro),
          Text(
            label,
            style: JustLynkTypography.labelSm(fg).copyWith(
              fontSize: compact ? 11 : 12,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact monospace badge for device protocol (`MQTT`, `HTTP`, `WS`).
class ProtocolBadge extends StatelessWidget {
  const ProtocolBadge({super.key, required this.protocol});

  final String protocol;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.compact,
        vertical: AppSpacing.micro,
      ),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: AppRadii.fullAll,
        border: Border.all(color: c.border),
      ),
      child: Text(
        protocol.toUpperCase(),
        style: JustLynkTypography.monoSm(c.onSurfaceVariant).copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
