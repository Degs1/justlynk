import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/server_config.dart';
import '../../../core/config/server_health_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_logo.dart';
import '../../../core/widgets/oauth_icons.dart';
import '../domain/auth_models.dart';
import 'auth_controller.dart';

/// Unified OAuth Sign-In screen matching `docs/stitch/sign_in_oauth/screen.png`.
/// Strictly OAuth-only — zero email/password forms per AGENTS.md.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(serverHealthControllerProvider.notifier).checkServer();
      }
    });
  }

  void _triggerOAuth(
    BuildContext context,
    WidgetRef ref,
    OAuthProviderKind provider,
  ) {
    ref.read(authControllerProvider.notifier).startOAuth(provider);
    context.push('/auth/verifying');
  }

  Future<void> _openServerSelection() async {
    await context.push('/server-selection');
    if (mounted) {
      ref.read(serverHealthControllerProvider.notifier).checkServer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final server = ref.watch(serverConfigProvider);
    final health = ref.watch(serverHealthControllerProvider);
    final pad = MediaQuery.viewPaddingOf(context);

    return Scaffold(
      backgroundColor: c.background,
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xl,
                pad.top + AppSpacing.md,
                AppSpacing.xl,
                (pad.bottom > 0 ? pad.bottom : AppSpacing.md) +
                    AppSpacing.compact,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top pre-login server switcher pill
                  Center(
                    child: GlassCard(
                      enableBlur: false,
                      borderRadius: AppRadii.fullAll,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.compact,
                      ),
                      onTap: _openServerSelection,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: serverDotColor(health.status),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 160),
                            child: Text(
                              server.shortLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: JustLynkTypography.labelSm(c.onSurface),
                            ),
                          ),
                          if (health.isOnline && health.latencyMs != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '${health.latencyMs}ms',
                              style: JustLynkTypography.monoSm(
                                AppSemanticColors.successTint,
                              ).copyWith(fontSize: 11),
                            ),
                          ] else if (health.isOffline) ...[
                            const SizedBox(width: 6),
                            Text(
                              'Offline',
                              style: JustLynkTypography.monoSm(
                                AppSemanticColors.errorTint,
                              ).copyWith(fontSize: 11),
                            ),
                          ],
                          Container(
                            width: 1,
                            height: 12,
                            margin: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.compact,
                            ),
                            color: c.border,
                          ),
                          Text(
                            'Switch',
                            style:
                                JustLynkTypography.labelSm(c.onSurfaceVariant),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: c.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Hero section
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlassCard(
                          enableBlur: false,
                          borderRadius: AppRadii.xlAll,
                          padding: EdgeInsets.zero,
                          child: SizedBox(
                            width: 64,
                            height: 64,
                            child: Center(
                              child: JustLynkLogo(
                                size: 38,
                                color: c.primary,
                                strokeWidth: 1.75,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Connect. Monitor.\nControl.',
                          textAlign: TextAlign.center,
                          style: JustLynkTypography.headlineLg(c.onBackground),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
                          child: Text(
                            'Manage your IoT devices, variables, and real-time dashboards in one place.',
                            textAlign: TextAlign.center,
                            style: JustLynkTypography.bodyMd(
                              c.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Bottom section: OAuth card + legal footer
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlassCard(
                        enableBlur: false,
                        borderRadius: AppRadii.xlAll,
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _OAuthActionButton(
                              label: 'Continue with Google',
                              icon: GoogleMarkIcon(
                                size: 18,
                                color: c.onPrimary,
                              ),
                              backgroundColor: c.primary,
                              foregroundColor: c.onPrimary,
                              onTap: () => _triggerOAuth(
                                context,
                                ref,
                                OAuthProviderKind.google,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _OAuthActionButton(
                              label: 'Continue with GitHub',
                              icon: GitHubMarkIcon(
                                size: 18,
                                color: c.onSurface,
                              ),
                              backgroundColor:
                                  c.surface.withValues(alpha: 0.72),
                              foregroundColor: c.onSurface,
                              borderColor: c.glassBorder,
                              onTap: () => _triggerOAuth(
                                context,
                                ref,
                                OAuthProviderKind.github,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'New to JustLynk? Your account is created automatically on first sign-in.',
                              textAlign: TextAlign.center,
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text.rich(
                        TextSpan(
                          style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                          children: [
                            const TextSpan(
                              text: 'By continuing, you agree to our ',
                            ),
                            TextSpan(
                              text: 'Terms of Service',
                              style: JustLynkTypography.bodySm(c.onSurface),
                            ),
                            const TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy Policy',
                              style: JustLynkTypography.bodySm(c.onSurface),
                            ),
                            const TextSpan(text: '.'),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OAuthActionButton extends StatefulWidget {
  const _OAuthActionButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
    this.borderColor,
  });

  final String label;
  final Widget icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final VoidCallback onTap;

  @override
  State<_OAuthActionButton> createState() => _OAuthActionButtonState();
}

class _OAuthActionButtonState extends State<_OAuthActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.98 : 1.0,
      duration: AppMotion.press,
      curve: AppMotion.pressCurve,
      child: Material(
        color: widget.backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.baseAll,
          side: widget.borderColor != null
              ? BorderSide(color: widget.borderColor!)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                widget.icon,
                const SizedBox(width: AppSpacing.sm),
                Text(
                  widget.label,
                  style: JustLynkTypography.labelMd(widget.foregroundColor)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
