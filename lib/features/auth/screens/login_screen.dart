import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import '../../../routing/guest_access.dart';
import '../providers/auth_provider.dart';
import '../services/auth_rate_limiter.dart';
import '../widgets/social_sign_in_buttons.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _acceptTerms = false;

  Timer? _lockoutTimer;
  Duration? _lockoutRemaining;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _lockoutTimer?.cancel();
    super.dispose();
  }

  void _startLockoutCountdown(String email) {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final remaining = AuthRateLimiter.lockoutRemaining(email);
      setState(() => _lockoutRemaining = remaining);
      if (remaining == null) _lockoutTimer?.cancel();
    });
  }

  String _fmtDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }
    if (!value.contains('@')) {
      return 'Please enter a valid email';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  Future<void> _handleLogin() async {
    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please accept the terms and conditions'),
          backgroundColor: context.bu.red,
        ),
      );
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final email = _emailController.text.trim().toLowerCase();

    if (AuthRateLimiter.isLocked(email)) {
      _startLockoutCountdown(email);
      setState(() => _lockoutRemaining = AuthRateLimiter.lockoutRemaining(email));
      return;
    }

    final notifier = ref.read(authProvider.notifier);
    final prevState = ref.read(authProvider);

    await notifier.login(
      email: email,
      password: _passwordController.text,
    );

    final newState = ref.read(authProvider);
    if (newState.hasError && !prevState.hasError) {
      AuthRateLimiter.recordFailure(email);
      final remaining = AuthRateLimiter.attemptsRemaining(email);
      if (AuthRateLimiter.isLocked(email)) {
        _startLockoutCountdown(email);
        setState(() => _lockoutRemaining = AuthRateLimiter.lockoutRemaining(email));
      } else if (remaining <= 2 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$remaining attempt${remaining == 1 ? '' : 's'} left before 15-min lockout'),
          backgroundColor: context.bu.amber,
        ));
      }
    } else if (newState.value == true) {
      AuthRateLimiter.reset(email);
    }
  }

  Future<void> _handleSocialLogin(String provider) async {
    // A first Google or Apple sign-in makes the account, so the terms are accepted here exactly as for the e-mail buttons.
    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please accept the terms and conditions'),
          backgroundColor: context.bu.red,
        ),
      );
      return;
    }

    final notifier = ref.read(authProvider.notifier);
    if (provider == 'Google') {
      await notifier.signInWithGoogle();
    } else if (provider == 'Apple') {
      await notifier.signInWithApple();
    }

    // Closing the Google or Apple sheet is not an error (the notifier leaves no error for it); anything else is told in the sentence the sign-in gave.
    final result = ref.read(authProvider);
    if (mounted && result.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$provider login failed: ${result.error}'),
          backgroundColor: context.bu.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final size = MediaQuery.of(context).size;
    
    // Navigate to home when authenticated
    ref.listen<AsyncValue<bool>>(authProvider, (previous, next) {
      if (next.value == true) {
        context.go(afterSignIn(GoRouterState.of(context).uri.queryParameters['redirect']));
      }
    });

    return Scaffold(
      body: SizedBox.expand(
        child: Stack(
          children: [
            // Background blur circles
            Positioned(
              top: -100,
              right: -100,
              child: _BlurredCircle(
                size: size.width * 0.7,
                color: context.bu.orange,
              ),
            ),
            Positioned(
              bottom: -80,
              left: -80,
              child: _BlurredCircle(
                size: size.width * 0.6,
                color: context.bu.orange,
              ),
            ),
            
            // Main content
            SafeArea(
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 48),
                            
                            // Logo or App Name
                            const Center(child: BuWordmark(height: 44)),
                            
                            const SizedBox(height: 16),
                            
                            Text(
                              'Welcome Back',
                              style: Theme.of(context).textTheme.headlineSmall!.copyWith(
                                color: context.bu.muted,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            
                            const SizedBox(height: 32),
                            
                            // Email Field
                            TextFormField(
                              controller: _emailController,
                              decoration: InputDecoration(
                                labelText: 'Email',
                                hintText: 'your.email@example.com',
                                prefixIcon: const Icon(Iconsax.sms),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(BuRadius.control),
                                ),
                              ),
                              keyboardType: TextInputType.emailAddress,
                              validator: _validateEmail,
                              enabled: !authState.isLoading,
                            ),
                            
                            const SizedBox(height: 16),
                            
                            // Password Field
                            TextFormField(
                              controller: _passwordController,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                hintText: '••••••••',
                                prefixIcon: const Icon(Iconsax.lock),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(BuRadius.control),
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Iconsax.eye_slash : Iconsax.eye,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                              ),
                              obscureText: _obscurePassword,
                              validator: _validatePassword,
                              enabled: !authState.isLoading,
                            ),
                            
                            const SizedBox(height: 8),
                            
                            // Forgot Password
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: authState.isLoading
                                    ? null
                                    : () {
                                        context.push('/forgot-password');
                                      },
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 36),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Forgot Password?'),
                              ),
                            ),
                            
                            const SizedBox(height: 16),
                            
                            // Terms and Conditions
                            Row(
                              children: [
                                Checkbox(
                                  value: _acceptTerms,
                                  onChanged: authState.isLoading
                                      ? null
                                      : (value) {
                                          setState(() {
                                            _acceptTerms = value ?? false;
                                          });
                                        },
                                ),
                                Expanded(
                                  child: Wrap(
                                    children: [
                                      Text(
                                        'I accept the ',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                      InkWell(
                                        onTap: () => context.push('/profile/terms-conditions'),
                                        child: Text(
                                          'Terms and Conditions',
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            color: Theme.of(context).colorScheme.primary,
                                            decoration: TextDecoration.underline,
                                            decorationColor: Theme.of(context).colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        ' and ',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                      InkWell(
                                        onTap: () => context.push('/profile/privacy-policy'),
                                        child: Text(
                                          'Privacy Policy',
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            color: Theme.of(context).colorScheme.primary,
                                            decoration: TextDecoration.underline,
                                            decorationColor: Theme.of(context).colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            
                            const SizedBox(height: 24),
                            
                            // Lockout banner
                            if (_lockoutRemaining != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .error
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.lock_clock,
                                        size: 16,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Too many attempts. Try again in ${_fmtDuration(_lockoutRemaining!)}',
                                        style: TextStyle(
                                            fontSize: 13,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Login Button
                            ElevatedButton(
                              onPressed: (authState.isLoading ||
                                      _lockoutRemaining != null)
                                  ? null
                                  : _handleLogin,
                              style: FilledButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(BuRadius.control),
                                ),
                              ),
                              child: authState.isLoading
                                  ? LoadingAnimationWidget.inkDrop(
                                      color: context.bu.onOrange,
                                      size: 24,
                                    )
                                  : Text(_lockoutRemaining != null
                                      ? 'Locked — ${_fmtDuration(_lockoutRemaining!)}'
                                      : 'Login'),
                            ),

                            if (authState.hasError && _lockoutRemaining == null) ...[
                              const SizedBox(height: 16),
                              Text(
                                'Login failed. Please try again.',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                            
                            const SizedBox(height: 24),
                            

                            // Phone Login Button
                            OutlinedButton.icon(
                              onPressed: authState.isLoading
                                  ? null
                                  : () {
                                      context.push('/phone-login');
                                    },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(BuRadius.control),
                                ),
                                side: BorderSide(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                              ),
                              icon: const Icon(Iconsax.call, size: 24),
                              label: const Text('Login with Phone'),
                            ),

                            const SizedBox(height: 24),

                            // Divider
                            Row(
                              children: [
                                const Expanded(child: Divider()),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Text(
                                    'or',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                                const Expanded(child: Divider()),
                              ],
                            ),

                            const SizedBox(height: 24),

                            // Google and Apple
                            SocialSignInButtons(
                              enabled: !authState.isLoading,
                              onGoogle: () => _handleSocialLogin('Google'),
                              onApple: () => _handleSocialLogin('Apple'),
                            ),

                            const SizedBox(height: 24),

                            // Sign Up Button
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "Don't have an account? ",
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                TextButton(
                                  onPressed: authState.isLoading
                                      ? null
                                      : () {
                                          context.push('/signup');
                                        },
                                  child: Text(
                                    'Sign Up',
                                    style: TextStyle(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            TextButton(
                              key: const Key('browse-guest'),
                              onPressed: authState.isLoading ? null : () => context.go('/home'),
                              child: const Text('Just looking? Browse without an account'),
                            ),

                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Opened on top of a page (by someone browsing): a way back to it.
            if (Navigator.of(context).canPop())
              SafeArea(
                child: IconButton(key: const Key('login-close'), icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.of(context).pop()),
              ),
          ],
        ),
      ),
    );
  }
}

class _BlurredCircle extends StatelessWidget {
  final double size;
  final Color color;

  const _BlurredCircle({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.2),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 50,
          sigmaY: 50,
        ),
        child: Container(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.transparent,
          ),
        ),
      ),
    );
  }
}
