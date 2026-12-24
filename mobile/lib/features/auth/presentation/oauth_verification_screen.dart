import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/server_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_logo.dart';
import '../../../core/widgets/monochrome_progress_bar.dart';
import '../../../core/widgets/oauth_icons.dart';
import '../domain/auth_models.dart';
import 'auth_controller.dart';

/// OAuth verification & error/retry state matching
/// `docs/stitch/oauth_verification_error/screen.png`.
class OAuthVerificationScreen extends ConsumerWidget {
  const OAuthVerificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.jl;
    final auth = ref.watch(authControllerProvider);
    final server = ref.watch(serverConfigProvider);
    final pad = MediaQuery.viewPaddingOf(context);

    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (next.status == AuthStatus.authenticated && context.mounted) {
        context.go('/live');
      }
    });

    final isError = auth.status == AuthStatus.error;
    final providerIcon = auth.activeProvider == OAuthProviderKind.github
        ? GitHubMarkIcon(size: 22, color: c.primary)
        : GoogleMarkIcon(size: 22, color: c.primary);
    final hostLabel = auth.errorHost ?? server.displayHost;

    return Scaffold(
      backgroundColor: c.background,
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          pad.top + AppSpacing.xl,
          AppSpacing.md,
          (pad.bottom > 0 ? pad.bottom : AppSpacing.lg) + AppSpacing.compact,
        ),
        child: Column(
          children: [
            const Spacer(),
            // Primary Verifying Card
            GlassCard(
              enableBlur: false,
              borderRadius: AppRadii.xlAll,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ProviderBadgeBox(child: providerIcon),
                      const SizedBox(width: AppSpacing.sm),
                      if (isError)
                        Container(
                          width: 64,
                          height: 2.5,
                          decoration: BoxDecoration(
                            color: AppSemanticColors.errorTint
                                .withValues(alpha: 0.45),
                            borderRadius: AppRadii.fullAll,
                          ),
                        )
                      else
                        const MonochromeProgressBar(
                          width: 64,
                          height: 2.5,
                          thumbFraction: 0.44,
                          duration: Duration(milliseconds: 1600),
                        ),
                      const SizedBox(width: AppSpacing.sm),
                      _ProviderBadgeBox(
                        child: JustLynkLogo(
                          size: 26,
                          color: c.primary,
                          strokeWidth: 1.75,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    isError ? 'Verification paused' : 'Signing you in...',
                    style: JustLynkTypography.headlineMd(c.onBackground),
                  ),
                  const SizedBox(height: AppSpacing.compact),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Verifying credentials with',
                        style: JustLynkTypography.bodyMd(c.onSurfaceVariant),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.compact,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: AppRadii.smAll,
                          border: Border.all(color: c.border),
                        ),
                        child: Text(
                          server.shortLabel,
                          style: JustLynkTypography.monoSm(c.onSurface),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.micro,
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
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: c.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.micro),
                        Text(
                          isError
                              ? 'OAuth token exchange failed'
                              : 'Exchanging OAuth session token',
                          style:
                              JustLynkTypography.labelSm(c.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextButton(
              onPressed: () {
                ref.read(authControllerProvider.notifier).cancelOAuth();
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/sign-in');
                }
              },
              child: Text(
                'Cancel',
                style: JustLynkTypography.labelMd(c.onSurfaceVariant),
              ),
            ),
            const Spacer(),

            // Error / Retry Card (matches Stitch error variant layout)
            if (isError) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppSemanticColors.error.withValues(alpha: 0.08),
                  borderRadius: AppRadii.xlAll,
                  border: Border.all(
                    color: AppSemanticColors.errorTint.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppSemanticColors.error
                                .withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppSemanticColors.errorTint
                                  .withValues(alpha: 0.40),
                            ),
                          ),
                          child: const Icon(
                            Icons.gpp_bad_outlined,
                            size: 20,
                            color: AppSemanticColors.errorTint,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Sign-in couldn't be completed",
                                style: JustLynkTypography.titleMd(
                                  c.onBackground,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.micro),
                              Text.rich(
                                TextSpan(
                                  style: JustLynkTypography.bodySm(
                                    c.onSurfaceVariant,
                                  ),
                                  children: auth.errorMessage != null
                                      ? [TextSpan(text: auth.errorMessage)]
                                      : [
                                          const TextSpan(text: 'The server '),
                                          TextSpan(
                                            text: hostLabel,
                                            style: JustLynkTypography.monoSm(
                                              c.onSurface,
                                            ),
                                          ),
                                          const TextSpan(
                                            text:
                                                ' rejected the OAuth token or Google sign-in was cancelled.',
                                          ),
                                        ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: PrimaryButton(
                            label: 'Try Again',
                            onPressed: () => ref
                                .read(authControllerProvider.notifier)
                                .startOAuth(auth.activeProvider),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: SecondaryButton(
                            label: 'Switch Server',
                            onPressed: () => context.push('/server-selection'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProviderBadgeBox extends StatelessWidget {
  const _ProviderBadgeBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: c.border),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}
