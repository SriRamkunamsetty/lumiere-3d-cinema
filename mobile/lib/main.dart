import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'routing/app_router.dart';
import 'shared/providers/app_providers.dart';
import 'shared/widgets/liquid_motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }

  runApp(const ProviderScope(child: LumiereCinemaApp()));
}

class LumiereCinemaApp extends ConsumerWidget {
  const LumiereCinemaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Lumiere Cinema',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      scrollBehavior: const IOSFluidScrollBehavior(),
      themeAnimationDuration: const Duration(milliseconds: 110),
      themeAnimationCurve: Curves.easeOut,
      routerConfig: appRouter,
    );
  }
}
