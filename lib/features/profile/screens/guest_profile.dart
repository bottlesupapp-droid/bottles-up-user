import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ionicons/ionicons.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_kit.dart';
import '../../auth/widgets/sign_in_prompt.dart';

/// The Profile tab for someone looking around without an account: the sign-in, and the two legal pages.
class GuestProfile extends StatelessWidget {
  const GuestProfile({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) => ListView(
        key: const Key('guest-profile'),
        controller: scrollController,
        padding: EdgeInsets.fromLTRB(BuSpace.page, MediaQuery.of(context).padding.top + BuSpace.l, BuSpace.page, 120),
        children: [
          const BuPageHeader(eyebrow: 'Yours', title: 'Profile'),
          const SignInPrompt(icon: Ionicons.person_outline, title: 'You\'re browsing without an account', text: 'Sign in to get tickets, book tables and see My Night.'),
          const SizedBox(height: BuSpace.l),
          ListTile(
            key: const Key('guest-privacy'),
            leading: const Icon(Ionicons.document_text_outline),
            title: const Text('Privacy Policy'),
            trailing: const Icon(Ionicons.chevron_forward, size: 16),
            onTap: () => context.push('/profile/privacy-policy'),
          ),
          ListTile(
            key: const Key('guest-terms'),
            leading: const Icon(Ionicons.document_outline),
            title: const Text('Terms & Conditions'),
            trailing: const Icon(Ionicons.chevron_forward, size: 16),
            onTap: () => context.push('/profile/terms-conditions'),
          ),
        ],
      );
}
