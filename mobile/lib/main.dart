import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ProviderScope(child: JustLynkApp()));
}

class JustLynkApp extends ConsumerWidget {
  const JustLynkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final router = ref.watch(appRouterProvider);
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark = themeState.mode == ThemeMode.dark ||
        (themeState.mode == ThemeMode.system && platformDark);

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: MaterialApp.router(
        title: 'JustLynk',
        debugShowCheckedModeBanner: false,
        themeMode: themeState.mode,
        theme: AppTheme.light(
          customAccent: themeState.customAccent,
          liquidGlassEnabled: themeState.liquidGlassEnabled,
        ),
        darkTheme: AppTheme.dark(
          customAccent: themeState.customAccent,
          liquidGlassEnabled: themeState.liquidGlassEnabled,
        ),
        routerConfig: router,
      ),
    );
  }
}
