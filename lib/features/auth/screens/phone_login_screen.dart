import 'dart:ui';

import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import '../providers/auth_provider.dart';

class PhoneLoginScreen extends ConsumerStatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  ConsumerState<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends ConsumerState<PhoneLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  bool _otpSent = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value) {
    if (value == null || value.isEmpty) {
      return 'Phone number is required';
    }
    // Basic phone validation - adjust based on your requirements
    final phoneRegex = RegExp(r'^\+?[1-9]\d{1,14}$');
    if (!phoneRegex.hasMatch(value.replaceAll(RegExp(r'[\s-]'), ''))) {
      return 'Please enter a valid phone number with country code (e.g., +1234567890)';
    }
    return null;
  }

  String? _validateOtp(String? value) {
    if (value == null || value.isEmpty) {
      return 'OTP is required';
    }
    if (value.length != 6) {
      return 'OTP must be 6 digits';
    }
    return null;
  }

  Future<void> _handleSendOtp() async {
    if (_formKey.currentState?.validate() ?? false) {

      setState(() {
        _isLoading = true;
      });

      try {
        // Format phone number (remove spaces and dashes)
        final phoneNumber = _phoneController.text.replaceAll(RegExp(r'[\s-]'), '');

        await ref.read(authStateProvider.notifier).signInWithPhone(phoneNumber);


        if (mounted) {
          setState(() {
            _otpSent = true;
            _isLoading = false;
          });


          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('OTP sent successfully! Please check your phone.'),
              backgroundColor: context.bu.green,
            ),
          );
        }
      } catch (e) {

        if (mounted) {
          setState(() {
            _isLoading = false;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: context.bu.red,
            ),
          );
        }
      }
    } else {
    }
  }

  Future<void> _handleVerifyOtp() async {
    if (_otpController.text.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter a valid 6-digit OTP'),
          backgroundColor: context.bu.red,
        ),
      );
      return;
    }


    setState(() {
      _isLoading = true;
    });

    try {
      final phoneNumber = _phoneController.text.replaceAll(RegExp(r'[\s-]'), '');

      await ref.read(authStateProvider.notifier).verifyPhoneOtp(
        phoneNumber: phoneNumber,
        otp: _otpController.text,
      );


      // Navigate to home on successful verification
      if (mounted) {
        context.go('/home');
      }
    } catch (e) {

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: context.bu.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final size = MediaQuery.of(context).size;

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
                color: colorScheme.primary,
              ),
            ),
            Positioned(
              bottom: -80,
              left: -80,
              child: _BlurredCircle(
                size: size.width * 0.6,
                color: colorScheme.primary,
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

                            // Back button
                            Align(
                              alignment: Alignment.centerLeft,
                              child: IconButton(
                                onPressed: () => context.pop(),
                                icon: const Icon(Icons.arrow_back),
                              ),
                            ),

                            const SizedBox(height: 24),

                            // Title
                            Center(
                              child: Text(
                                'Phone Login',
                                style: Theme.of(context).textTheme.displayMedium,
                              ),
                            ),

                            const SizedBox(height: 16),

                            Text(
                              _otpSent
                                  ? 'Enter the OTP sent to your phone'
                                  : 'Enter your phone number to receive an OTP',
                              style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                                    color: context.bu.muted,
                                  ),
                              textAlign: TextAlign.center,
                            ),

                            const SizedBox(height: 32),

                            // Phone Number Field
                            TextFormField(
                              controller: _phoneController,
                              decoration: InputDecoration(
                                labelText: 'Phone Number',
                                hintText: '+1234567890',
                                prefixIcon: const Icon(Iconsax.call),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(BuRadius.control),
                                ),
                              ),
                              keyboardType: TextInputType.phone,
                              validator: _validatePhone,
                              enabled: !_otpSent && !_isLoading,
                            ),

                            if (_otpSent) ...[
                              const SizedBox(height: 16),

                              // OTP Field
                              TextFormField(
                                controller: _otpController,
                                decoration: InputDecoration(
                                  labelText: 'OTP',
                                  hintText: '123456',
                                  prefixIcon: const Icon(Iconsax.key),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(BuRadius.control),
                                  ),
                                ),
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                validator: _validateOtp,
                                enabled: !_isLoading,
                              ),
                            ],

                            const SizedBox(height: 24),

                            // Action Button
                            ElevatedButton(
                              onPressed: _isLoading
                                  ? null
                                  : (_otpSent ? _handleVerifyOtp : _handleSendOtp),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(BuRadius.control),
                                ),
                              ),
                              child: _isLoading
                                  ? LoadingAnimationWidget.inkDrop(
                                      color: context.bu.onOrange,
                                      size: 24,
                                    )
                                  : Text(_otpSent ? 'Verify OTP' : 'Send OTP'),
                            ),

                            if (_otpSent) ...[
                              const SizedBox(height: 16),

                              // Resend OTP button
                              TextButton(
                                onPressed: _isLoading ? null : _handleSendOtp,
                                child: const Text('Resend OTP'),
                              ),

                              const SizedBox(height: 8),

                              // Change phone number button
                              TextButton(
                                onPressed: _isLoading
                                    ? null
                                    : () {
                                        setState(() {
                                          _otpSent = false;
                                          _otpController.clear();
                                        });
                                      },
                                child: const Text('Change Phone Number'),
                              ),
                            ],

                            const Spacer(),

                            // Back to login link
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Prefer email login?',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                TextButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () {
                                          context.pop();
                                        },
                                  child: const Text('Login with Email'),
                                ),
                              ],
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
