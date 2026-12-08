import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/bottle_pop.dart';
import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/features/auth/models/auth_state.dart';
import 'package:bottles_up_user/features/auth/providers/auth_provider.dart';
import 'package:bottles_up_user/routing/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _startSplashTimer();
  }

  void _startSplashTimer() {
    // Show splash screen for at least 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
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
    final currentLocation = appRouter.routerDelegate.currentConfiguration.uri.path;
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
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted && !_hasNavigated) {
          _checkAuthAndNavigate();
        }
      });
    });

    // The prototype's launch look: the canvas with its two soft orange glows, the bottle popping over the wordmark, and a small loading mark under
    // them. With reduce motion on, the bottle is still and the mark is a dot.
    return Scaffold(
      body: BuBackdrop(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const BottlePop(),
              const SizedBox(height: 9),
              const BuWordmarkText(),
              if (MediaQuery.disableAnimationsOf(context)) ...[
                const SizedBox(height: 43),
                Container(key: const Key('splash-still-mark'), width: 6, height: 6, decoration: BoxDecoration(color: context.bu.orange, shape: BoxShape.circle)),
              ] else ...[
                const SizedBox(height: 38),
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 1.5, color: context.bu.orange)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
