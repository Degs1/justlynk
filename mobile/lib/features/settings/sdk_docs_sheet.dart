import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/server_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/justlynk_controls.dart';

/// Quick-reference SDK & Protocol Docs sheet aligned with `docs/API_CONTRACT.md`.
Future<void> showSdkDocsSheet(BuildContext context) {
  return showJustLynkSheet<void>(
    context: context,
    builder: (_) => const _SdkDocsSheet(),
  );
}

class _SdkDocsSheet extends ConsumerWidget {
  const _SdkDocsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.jl;
    final server = ref.watch(serverConfigProvider);
    final host = server.displayHost;
    final maxH = MediaQuery.sizeOf(context).height * 0.80;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SingleChildScrollView(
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
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SDK & Protocol Docs',
                        style: JustLynkTypography.headlineMd(c.onBackground),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Active endpoint: $host',
                        style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: c.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _ProtocolSnippetCard(
              badge: 'MQTT',
              title: 'Broker & Telemetry Topic',
              subtitle: 'Auth: Username = device_id, Password = device_secret',
              snippet: 'mqtts://$host:8883\n'
                  'PUB justlynk/{project_id}/{device_id}/telemetry\n'
                  'SUB justlynk/{project_id}/{device_id}/command',
            ),
            const SizedBox(height: AppSpacing.sm),
            _ProtocolSnippetCard(
              badge: 'HTTP',
              title: 'REST Telemetry Ingest',
              subtitle: 'Headers: X-Device-ID & X-Device-Secret',
              snippet: 'POST https://$host/api/v1/ingest/telemetry\n'
                  '{"values":{"temperature":27.4,"soil_moisture":64}}',
            ),
            const SizedBox(height: AppSpacing.sm),
            _ProtocolSnippetCard(
              badge: 'WS',
              title: 'WebSocket Device Stream',
              subtitle: 'Handshake headers: X-Device-ID & X-Device-Secret',
              snippet: 'wss://$host/ws/device\n'
                  '{"type":"telemetry","values":{"joystick_x":0.8}}',
            ),
          ],
        ),
      ),
    );
  }
}

class _ProtocolSnippetCard extends StatelessWidget {
  const _ProtocolSnippetCard({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.snippet,
  });

  final String badge;
  final String title;
  final String subtitle;
  final String snippet;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: AppRadii.fullAll,
                  border: Border.all(color: c.border),
                ),
                child: Text(
                  badge,
                  style: JustLynkTypography.monoSm(c.onSurface).copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: JustLynkTypography.titleMd(c.onSurface)
                      .copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              InkWell(
                borderRadius: AppRadii.smAll,
                onTap: () => copyWithFeedback(
                  context,
                  snippet,
                  label: '$badge snippet copied',
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Icons.copy_rounded,
                    size: 16,
                    color: c.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                .copyWith(fontSize: 11.5),
          ),
          const SizedBox(height: AppSpacing.compact),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadii.smAll,
              border: Border.all(color: c.border),
            ),
            child: Text(
              snippet,
              style: JustLynkTypography.monoSm(c.onSurface)
                  .copyWith(fontSize: 11, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
