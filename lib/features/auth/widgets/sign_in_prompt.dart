import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/site_widgets.dart';

/// What someone without an account sees where a page is about their own things: what signing in gets them, and the way to do it. The sign-in screen
/// opens on top, so it can be closed again.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt({super.key, required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyState(icon: icon, title: title, text: text),
          FilledButton(key: const Key('guest-sign-in'), onPressed: () => context.push('/login'), child: const Text('Sign in or create account')),
        ],
      );
}
