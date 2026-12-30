import 'dart:async';
import 'package:bottles_up_user/core/error/global_error_handler.dart';
import 'package:bottles_up_user/core/startup_problem.dart';
import 'package:bottles_up_user/core/theme/appearance.dart';
import 'package:bottles_up_user/features/auth/services/deep_link_listener.dart';
import 'package:bottles_up_user/routing/app_router.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  // Allow runtime font fetching - fonts will be downloaded on first use
  // TODO: Bundle Syne fonts in assets to avoid network calls
  GoogleFonts.config.allowRuntimeFetching = true;

  // Run app in error-handling zone
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Initialize global error handler
      GlobalErrorHandler().initialize(
        crashReporter: (error, stackTrace) async {
          // TODO: Integrate with Sentry, Firebase Crashlytics, or other crash reporting service
          // Example: await Sentry.captureException(error, stackTrace: stackTrace);
          debugPrint('Crash reported: $error');
        },
        userNotifier: (message) {
          // TODO: Show user-friendly error dialog or snackbar
          // This will be handled by the UI layer when needed
          debugPrint('User notification: $message');
        },
      );

      // SECURITY: Load Supabase credentials from environment variables
      // Pass via --dart-define when building:
      // --dart-define=SUPABASE_URL=https://...
      // --dart-define=SUPABASE_ANON_KEY=eyJ...
      const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
      const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

      // A build without its settings says so on the screen. It used to throw here, before anything was drawn: a white screen on a phone.
      final problem = missingSettingsProblem(supabaseUrl: supabaseUrl, supabaseAnonKey: supabaseAnonKey);
      if (problem != null) {
        runApp(StartupProblemApp(detail: '$problem Build it with --dart-define-from-file=env.json.'));
        return;
      }

      try {
        await Supabase.initialize(
          url: supabaseUrl,
          authOptions: const FlutterAuthClientOptions(
            authFlowType: AuthFlowType.implicit,
          ),
          anonKey: supabaseAnonKey,
        );
      } catch (error) {
        runApp(StartupProblemApp(detail: 'The connection to BottlesUp could not be set up: $error'));
        return;
      }

      runApp(
        const ProviderScope(
          child: MainApp(),
        ),
      );
    },
    (error, stackTrace) {
      // Catch errors outside Flutter framework
      GlobalErrorHandler().reportError(error, stackTrace);
    },
  );
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    debugPrint('🚀 [APP-1] MainApp.initState — app starting or re-mounting');
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      debugPrint('🚀 [APP-2] First frame rendered — initializing DeepLinkListener');
      if (mounted) {
        await DeepLinkListener().initialize(context);
        debugPrint('🚀 [APP-3] DeepLinkListener initialized');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    debugPrint('🚀 [APP-LIFECYCLE] AppLifecycleState changed: $state');
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) => MaterialApp.router(
        routerConfig: appRouter,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        // The phone's own setting, unless the person chose one under "Help and settings".
        themeMode: ref.watch(appearanceProvider),
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(value: AppTheme.statusBar(Theme.of(context).brightness), child: child!),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
