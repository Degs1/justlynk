import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'app_buttons.dart';
import 'glass_card.dart';

/// Reusable empty state card supporting both centered hero and compact inline variants,
/// matching `docs/stitch/empty_states/screen.png`.
class JustLynkEmptyCard extends StatelessWidget {
  const JustLynkEmptyCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.onPrimary,
    this.primaryIcon,
    this.secondaryLabel,
    this.onSecondary,
    this.centered = true,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final IconData? primaryIcon;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;

    final iconBox = Container(
      width: centered ? 64 : 44,
      height: centered ? 64 : 44,
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: c.border),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: centered ? 28 : 20,
        color: c.onSurface,
      ),
    );

    if (centered) {
      return SurfaceCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconBox,
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: JustLynkTypography.headlineMd(c.onBackground),
            ),
            const SizedBox(height: AppSpacing.compact),
            Text(
              message,
              textAlign: TextAlign.center,
              style: JustLynkTypography.bodySm(c.onSurfaceVariant),
            ),
            if (primaryLabel != null && onPrimary != null) ...[
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: primaryLabel!,
                leadingIcon: primaryIcon,
                onPressed: onPrimary,
              ),
            ],
            if (secondaryLabel != null && onSecondary != null) ...[
              const SizedBox(height: AppSpacing.compact),
              TextButton(
                onPressed: onSecondary,
                child: Text(
                  secondaryLabel!,
                  style: JustLynkTypography.labelMd(c.onSurfaceVariant),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          iconBox,
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: JustLynkTypography.titleMd(c.onBackground)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.micro),
                Text(
                  message,
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
                if (primaryLabel != null && onPrimary != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  SecondaryButton(
                    label: primaryLabel!,
                    leadingIcon: primaryIcon,
                    fullWidth: false,
                    onPressed: onPrimary,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lightweight pulsing skeleton block wrapped in `RepaintBoundary` for 60fps performance.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = AppRadii.sm,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.45, end: 0.90).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacity,
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: c.surface3,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}

/// Dashboard loading skeleton layout matching `docs/stitch/loading_states/screen.png`.
class DashboardSkeletonView extends StatelessWidget {
  const DashboardSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2-col metric skeletons
        Row(
          children: [
            Expanded(
              child: SurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Row(
                      children: [
                        SkeletonBox(width: 82, height: 12),
                        Spacer(),
                        SkeletonBox(width: 22, height: 22, radius: 11),
                      ],
                    ),
                    SizedBox(height: 28),
                    SkeletonBox(width: 92, height: 24, radius: 10),
                    SizedBox(height: 10),
                    SkeletonBox(width: 58, height: 10),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: SurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Row(
                      children: [
                        SkeletonBox(width: 82, height: 12),
                        Spacer(),
                        SkeletonBox(width: 22, height: 22, radius: 11),
                      ],
                    ),
                    SizedBox(height: 28),
                    SkeletonBox(width: 72, height: 24, radius: 10),
                    SizedBox(height: 10),
                    SkeletonBox(width: 84, height: 10),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Wide chart skeleton card
        SurfaceCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  SkeletonBox(width: 120, height: 14),
                  Spacer(),
                  SkeletonBox(width: 52, height: 22, radius: 11),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                height: 108,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: c.background,
                  borderRadius: AppRadii.baseAll,
                  border: Border.all(color: c.border),
                ),
                child: CustomPaint(
                  painter: _SkeletonWavePainter(color: c.border),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // 2 list/control skeleton rows
        for (var i = 0; i < 2; i++) ...[
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: const Row(
              children: [
                SkeletonBox(width: 36, height: 36, radius: 18),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 132, height: 12),
                      SizedBox(height: 8),
                      SkeletonBox(width: 88, height: 10),
                    ],
                  ),
                ),
                SkeletonBox(width: 48, height: 22, radius: 11),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // Inline syncing cloud pill
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppRadii.fullAll,
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.onSurface,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Syncing variables from cloud...',
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
              ),
              Text(
                'MQTT',
                style: JustLynkTypography.monoSm(c.textMuted)
                    .copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SkeletonWavePainter extends CustomPainter {
  const _SkeletonWavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(0, size.height * 0.68)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.52,
        size.width * 0.45,
        size.height * 0.58,
        size.width * 0.68,
        size.height * 0.44,
      )
      ..cubicTo(
        size.width * 0.82,
        size.height * 0.36,
        size.width * 0.92,
        size.height * 0.38,
        size.width,
        size.height * 0.38,
      );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SkeletonWavePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Amber cloud offline banner matching `docs/stitch/offline_states/screen.png`.
class CloudOfflineBanner extends StatelessWidget {
  const CloudOfflineBanner({
    super.key,
    required this.lastSync,
    required this.onRetry,
  });

  final String lastSync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppSemanticColors.warning.withValues(alpha: 0.12),
        borderRadius: AppRadii.mdAll,
        border: Border.all(
          color: AppSemanticColors.warningTint.withValues(alpha: 0.50),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: AppSemanticColors.warningTint,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Cloud connection lost · Showing cached data ($lastSync)',
              style: JustLynkTypography.bodySm(c.onSurface),
            ),
          ),
          const SizedBox(width: AppSpacing.compact),
          InkWell(
            borderRadius: AppRadii.fullAll,
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: AppRadii.fullAll,
                border: Border.all(color: c.border),
              ),
              child: Text(
                'Retry',
                style: JustLynkTypography.labelSm(c.onSurface)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact amber stale reading indicator for cached telemetry widgets.
class StaleFooterBadge extends StatelessWidget {
  const StaleFooterBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.schedule_rounded,
          size: 13,
          color: AppSemanticColors.warningTint,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.labelSm(AppSemanticColors.warningTint)
                .copyWith(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// Subtle subtitle badge shown on paused control widgets when target device is offline.
class OfflinePausedBadge extends StatelessWidget {
  const OfflinePausedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Text(
      'Device offline — commands paused',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: JustLynkTypography.bodySm(c.onSurfaceVariant)
          .copyWith(fontSize: 11),
    );
  }
}

/// Full-card server unreachable error matching `docs/stitch/error_states/screen.png`.
class ServerUnreachableCard extends StatelessWidget {
  const ServerUnreachableCard({
    super.key,
    required this.host,
    required this.onRetry,
    required this.onSwitchServer,
  });

  final String host;
  final VoidCallback onRetry;
  final VoidCallback onSwitchServer;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppSemanticColors.error.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppSemanticColors.errorTint.withValues(alpha: 0.45),
              ),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.wifi_off_rounded,
              size: 24,
              color: AppSemanticColors.errorTint,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Unable to reach server',
            style: JustLynkTypography.headlineMd(c.onBackground),
          ),
          const SizedBox(height: AppSpacing.compact),
          Text.rich(
            TextSpan(
              style: JustLynkTypography.bodySm(c.onSurfaceVariant),
              children: [
                const TextSpan(text: 'Could not connect to '),
                TextSpan(
                  text: host,
                  style: JustLynkTypography.monoSm(c.onSurface),
                ),
                const TextSpan(
                  text:
                      '. Verify the server URL or check your internet connection.',
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(label: 'Retry Connection', onPressed: onRetry),
          const SizedBox(height: AppSpacing.compact),
          SecondaryButton(label: 'Switch Server', onPressed: onSwitchServer),
        ],
      ),
    );
  }
}

/// Inline crimson command error alert matching `docs/stitch/error_states/screen.png`.
class InlineCommandErrorCard extends StatelessWidget {
  const InlineCommandErrorCard({
    super.key,
    required this.message,
    this.onDismiss,
    this.onViewLogs,
  });

  final String message;
  final VoidCallback? onDismiss;
  final VoidCallback? onViewLogs;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppSemanticColors.error.withValues(alpha: 0.08),
        borderRadius: AppRadii.mdAll,
        border: Border.all(
          color: AppSemanticColors.errorTint.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 18,
                color: AppSemanticColors.errorTint,
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Text(
                  message,
                  style: JustLynkTypography.bodySm(c.onSurface),
                ),
              ),
              if (onDismiss != null)
                InkWell(
                  onTap: onDismiss,
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: c.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (onViewLogs != null) ...[
            const SizedBox(height: AppSpacing.compact),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: onViewLogs,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View Logs',
                      style: JustLynkTypography.labelSm(c.onSurface)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: c.onSurface,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
