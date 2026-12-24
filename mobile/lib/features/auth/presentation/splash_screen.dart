import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/server_config.dart';
import '../../../core/config/server_health_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_states.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_logo.dart';
import '../../../core/widgets/monochrome_progress_bar.dart';
import 'auth_controller.dart';

/// Splash & session/server check screen matching `docs/stitch/splash_server_check`.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.autoNavigate = true,
  });

  final bool autoNavigate;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  String? _connectionError;

  @override
  void initState() {
    super.initState();
    if (widget.autoNavigate) {
      Future.microtask(_bootstrap);
    }
  }

  Future<void> _bootstrap() async {
    if (mounted && _connectionError != null) {
      setState(() => _connectionError = null);
    }
    JustLynkTypography.preloadFonts();
    final isAuthenticated =
        await ref.read(authControllerProvider.notifier).checkStartupSession();
    if (!mounted) return;
    final health = ref.read(serverHealthControllerProvider);
    if (isAuthenticated && health.isOffline) {
      setState(() {
        _connectionError = health.errorMessage ?? 'Unable to reach server';
      });
      return;
    }
    context.go(isAuthenticated ? '/live' : '/sign-in');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final server = ref.watch(serverConfigProvider);
    final pad = MediaQuery.viewPaddingOf(context);

    return Scaffold(
      backgroundColor: c.background,
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          pad.top + AppSpacing.section,
          AppSpacing.xl,
          (pad.bottom > 0 ? pad.bottom : AppSpacing.lg) + AppSpacing.compact,
        ),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 48),
              const Spacer(),
              // Brand emblem, wordmark, and tagline
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: AppRadii.xlAll,
                  border: Border.all(color: c.border),
                ),
                alignment: Alignment.center,
                child: JustLynkLogo(
                  size: 46,
                  color: c.primary,
                  strokeWidth: 1.75,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'JustLynk',
                style: JustLynkTypography.headlineLg(c.onBackground),
              ),
              const SizedBox(height: AppSpacing.compact),
              Text(
                'Connect. Monitor. Control.',
                style: JustLynkTypography.bodyMd(c.onSurfaceVariant),
              ),
              const Spacer(),
              if (_connectionError != null) ...[
                ServerUnreachableCard(
                  host: server.displayHost,
                  onRetry: _bootstrap,
                  onSwitchServer: () async {
                    await context.push('/server-selection');
                    if (mounted) {
                      await _bootstrap();
                    }
                  },
                ),
              ] else ...[
                // Bottom loader, Liquid Glass status pill, and version stamp
                const MonochromeProgressBar(width: 144, height: 2.5),
                const SizedBox(height: AppSpacing.md),
                GlassCard(
                  enableBlur: false,
                  borderRadius: AppRadii.fullAll,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.compact,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: c.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.compact),
                      Flexible(
                        child: Text(
                          'Connecting to ${server.shortLabel}...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JustLynkTypography.labelSm(c.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                'v${server.version}',
                style: JustLynkTypography.monoSm(c.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
