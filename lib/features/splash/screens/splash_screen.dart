import 'package:bottles_up_user/features/auth/models/auth_state.dart';
import 'package:bottles_up_user/features/auth/providers/auth_provider.dart';
import 'package:bottles_up_user/routing/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The splash is black on every phone, light or dark: the picture on it (the app icon's artwork) is drawn on black right out to its edges, and the
/// native launch screens (iOS `LaunchBackground`, Android `launch_background`) paint the same black, so nothing flashes between them.
const Color splashBackground = Color(0xFF000000);

/// The picture shown on the splash: the same file the app icon is made from.
const String splashImageAsset = 'assets/brand/app_icon.png';

/// How long the picture stays before the app looks at the sign-in state and moves on: five seconds (the client's wish of 13 Dec; it was three).
const Duration splashDuration = Duration(seconds: 5);

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.currentPath});

  /// Where the app is now, as a path. The app's own router answers unless a test gives another (the router needs Supabase, which a test does not start).
  final String Function()? currentPath;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    // Full screen: the status bar and the navigation bar are hidden while the picture is up (a swipe from the edge brings them back for a moment).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _startSplashTimer();
  }

  @override
  void dispose() {
    // Back to the normal bars for the screens that follow.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  void _startSplashTimer() {
    // Show the splash for at least [splashDuration]
    Future.delayed(splashDuration, () {
      if (mounted && !_hasNavigated) {
        _checkAuthAndNavigate();
      }
    });
  }

  Future<void> _checkAuthAndNavigate() async {
    if (_hasNavigated) return;

    debugPrint('🚀 [SPLASH-1] Checking auth and navigating...');

    // If the deep link handler already navigated away from splash (e.g. payment
    // return), bail out — we must not override that navigation.
    final currentLocation = (widget.currentPath ?? () => appRouter.routerDelegate.currentConfiguration.uri.path)();
    debugPrint('🚀 [SPLASH-2] Current location: $currentLocation');
    if (currentLocation != '/') {
      _hasNavigated = true;
      return;
    }

    final authState = ref.read(authStateProvider);
    debugPrint('🚀 [SPLASH-3] Auth state: $authState');
    
    await authState.when(
      initial: () async {
        // If still initializing, wait a bit more
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted && !_hasNavigated) {
          await _checkAuthAndNavigate();
        }
      },
      loading: () async {
        // If still loading, wait a bit more
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted && !_hasNavigated) {
          await _checkAuthAndNavigate();
        }
      },
      authenticated: (user) async {
        _hasNavigated = true;
        if (!mounted) return;
        context.go('/home');
      },
      unauthenticated: () async {
        _hasNavigated = true;
        if (!mounted) return;
        context.go('/login');
      },
      error: (error) async {
        _hasNavigated = true;
        if (!mounted) return;
        context.go('/login');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Listen to auth state changes
    ref.listen(authStateProvider, (AuthState? previous, AuthState next) {
      if (_hasNavigated) return;

      // Only navigate after the splash timer has completed
      Future.delayed(splashDuration, () {
        if (mounted && !_hasNavigated) {
          _checkAuthAndNavigate();
        }
      });
    });

    // The app icon's artwork over the whole screen, on black, and nothing else: no words and no loading mark, so nothing on it moves. The picture is
    // square and black out to its edges, so it is scaled up until it meets the screen on its short side and the black around it is the screen's own
    // (filling the height instead would cut the bottle and its sparks off at the sides).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: splashBackground,
        body: SizedBox.expand(
          child: Image.asset(
            splashImageAsset,
            key: const Key('splash-image'),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            semanticLabel: 'BottlesUp',
          ),
        ),
      ),
    );
  }
}
