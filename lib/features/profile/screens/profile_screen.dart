import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:ionicons/ionicons.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../site/providers/site_providers.dart';
import '../../social/widgets/social_entry_card.dart';
import '../../../site/site_error.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/bu_coming_soon.dart';
import '../../../core/ui/bu_kit.dart';
import '../../../site/rules/night_rules.dart';
import '../../classic/screens/home_tab.dart' show ClassicNightCard;
import '../../classic/widgets/profile_posts.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScrollController scrollController = ScrollController();
    return ProfileScreenInternal(scrollController: scrollController);
  }
}

class ProfileScreenInternal extends ConsumerWidget {
  final ScrollController scrollController;
  
  const ProfileScreenInternal({
    super.key,
    required this.scrollController,
  });

  Future<bool> _showLogoutConfirmation(BuildContext context) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => context.pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    ) ?? false;
  }

  Future<bool> _showDeleteAccountConfirmation(BuildContext context) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete Account',
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
        content: const Text(
          'Your account and sign-in will be permanently deleted and you will not be able to get them back. Records of payments already made are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => context.pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    ) ?? false;
  }

  void _handleLogout(BuildContext context, WidgetRef ref) async {
    final shouldLogout = await _showLogoutConfirmation(context);
    if (shouldLogout) {
      try {
        await ref.read(authStateProvider.notifier).signOut();
        resetSocialState(ref);

        if (context.mounted) {
          context.go('/login');
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Logout failed: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _handleDeleteAccount(BuildContext context, WidgetRef ref) async {
    final shouldDelete = await _showDeleteAccountConfirmation(context);
    if (!shouldDelete || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final service = ref.read(accountServiceProvider);
    // Nothing else can be tapped while the website removes the account.
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())),
    );
    String? problem;
    try {
      await service.deleteAccount();
    } on SiteException catch (e) {
      problem = e.message;
    }
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    if (problem != null) {
      messenger.showSnackBar(SnackBar(content: Text(problem), backgroundColor: Colors.red));
      return;
    }
    resetSocialState(ref);
    messenger.showSnackBar(const SnackBar(content: Text('Your account has been deleted.')));
    router.go('/login');
  }

  String _getProfileImageUrl(User user) {
    // Try to get profile picture from user metadata or profiles table
    String? avatarUrl = user.userMetadata?['avatar_url'] as String?;

    // If no avatar URL, generate a placeholder with user's initials or email
    if (avatarUrl == null || avatarUrl.isEmpty) {
      final String name = user.userMetadata?['name'] as String? ?? user.email ?? 'User';
      return 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}&background=random&color=fff&size=200';
    }

    return avatarUrl;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final bu = context.bu;
    final theme = Theme.of(context);
    final busy = authState.maybeMap(loading: (_) => true, orElse: () => false);

    Widget row(String key, IconData icon, String title, String subtitle, VoidCallback onTap) => BuListRow(key: Key(key), icon: icon, title: title, subtitle: subtitle, onTap: onTap);

    return Scaffold(
      body: authState.maybeMap(
        authenticated: (state) {
          final name = ((state.user.userMetadata?['name'] as String?) ?? '').trim();
          final shownName = name.isEmpty ? 'You' : name;
          final tickets = (ref.watch(myTicketOrdersProvider).valueOrNull ?? const []).where((o) => o.isPaid).length;
          final tables = (ref.watch(myTableBookingsProvider).valueOrNull ?? const []).where((b) => b.isPaid).length;
          final next = nextUp(bookings: ref.watch(myTableBookingsProvider).valueOrNull ?? const [], orders: ref.watch(myTicketOrdersProvider).valueOrNull ?? const [], now: DateTime.now());
          Widget stat(String key, String value, String label, {bool soon = false}) => Expanded(
                child: Column(
                  children: [
                    Text(value, key: Key(key), style: theme.textTheme.titleLarge?.copyWith(fontSize: 18)),
                    const SizedBox(height: 4),
                    Text(label, style: theme.textTheme.bodySmall?.copyWith(color: bu.muted)),
                    if (soon) const SizedBox(height: 6),
                    if (soon) const BuComingSoonPill(),
                  ],
                ),
              );
          return ListView(
            key: const Key('profile-list'),
            controller: scrollController,
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top, bottom: kBottomNavigationBarHeight + MediaQuery.of(context).padding.bottom + 56),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(BuSpace.l, BuSpace.s, BuSpace.s, BuSpace.s),
                child: Row(
                  children: [
                    const BuWordmark(height: 30),
                    const Spacer(),
                    IconButton(key: const Key('profile-menu'), tooltip: 'Settings', onPressed: () => context.push('/profile/settings'), icon: Icon(Ionicons.menu_outline, color: bu.ink)),
                    IconButton(key: const Key('profile-edit'), tooltip: 'Edit profile', onPressed: () => context.push('/profile/edit'), icon: Icon(Iconsax.edit_2, color: bu.ink)),
                    IconButton(
                      key: const Key('profile-share'),
                      tooltip: 'Share your profile, coming soon',
                      onPressed: () => showComingSoon(context, title: 'Share your profile', text: 'Send your profile to a friend, with a link that opens it in the app.'),
                      icon: Icon(Iconsax.send_2, color: bu.ink),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.s, BuSpace.page, 0),
                child: Row(
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bu.orange, const Color(0xFF8D2AFF)])),
                      child: Container(
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: bu.bg, width: 3), image: DecorationImage(image: NetworkImage(_getProfileImageUrl(state.user)), fit: BoxFit.cover)),
                      ),
                    ),
                    const SizedBox(width: BuSpace.l),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(child: Text(shownName, key: const Key('profile-name'), style: theme.textTheme.titleLarge?.copyWith(fontSize: 20), maxLines: 1, overflow: TextOverflow.ellipsis)),
                              if (state.user.emailConfirmedAt != null) ...[const SizedBox(width: 6), Icon(Ionicons.checkmark_circle, size: 18, color: bu.orange)],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(state.user.email ?? 'No email provided', key: const Key('profile-email'), style: theme.textTheme.bodyMedium?.copyWith(color: bu.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(BuSpace.page, BuSpace.xl, BuSpace.page, BuSpace.l),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    stat('stat-tickets', '$tickets', tickets == 1 ? 'Ticket' : 'Tickets'),
                    stat('stat-tables', '$tables', tables == 1 ? 'Table' : 'Tables'),
                    stat('stat-followers', '–', 'Followers', soon: true),
                  ],
                ),
              ),
              if (next != null) ClassicNightCard(next: next),
              const SocialEntryCard(),
              const SizedBox(height: BuSpace.l),
              const ClassicProfileHighlights(),
              const SizedBox(height: BuSpace.l),
              const ClassicProfilePosts(),
              const SizedBox(height: BuSpace.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: BuSpace.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BuEyebrow('Your bookings'),
                    const SizedBox(height: BuSpace.m),
                    BuListCard(children: [
                      row('profile-my-bookings', Ionicons.ticket_outline, 'My bookings', 'Your tickets and tables, with their codes', () => context.push('/me/bookings')),
                    ]),
                    const SizedBox(height: BuSpace.xl),
                    const BuEyebrow('Account'),
                    const SizedBox(height: BuSpace.m),
                    BuListCard(children: [
                      row('profile-edit-row', Ionicons.person_outline, 'Edit Profile', 'Your name, phone and date of birth', () => context.push('/profile/edit')),
                      row('profile-settings', Ionicons.settings_outline, 'Settings', 'App preferences and notifications', () => context.push('/profile/settings')),
                      row('profile-privacy', Ionicons.document_text_outline, 'Privacy Policy', 'How we protect your data', () => context.push('/profile/privacy-policy')),
                      row('profile-data', Ionicons.shield_checkmark_outline, 'What this app collects', 'The data the app uses, and why', () => context.push('/profile/data')),
                      row('profile-terms', Ionicons.document_outline, 'Terms & Conditions', 'The rules of using BottlesUp', () => context.push('/profile/terms-conditions')),
                    ]),
                    const SizedBox(height: BuSpace.xl),
                    OutlinedButton.icon(
                      key: const Key('profile-delete'),
                      onPressed: busy ? null : () => _handleDeleteAccount(context, ref),
                      style: OutlinedButton.styleFrom(foregroundColor: bu.red, side: BorderSide(color: bu.red.withValues(alpha: 0.6))),
                      icon: const Icon(Ionicons.trash_outline, size: 18),
                      label: const Text('Delete Account'),
                    ),
                    const SizedBox(height: BuSpace.m),
                    OutlinedButton.icon(
                      key: const Key('profile-logout'),
                      onPressed: busy ? null : () => _handleLogout(context, ref),
                      style: OutlinedButton.styleFrom(foregroundColor: bu.red, side: BorderSide(color: bu.red.withValues(alpha: 0.6))),
                      icon: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(bu.red))) : const Icon(Ionicons.log_out_outline, size: 18),
                      label: const Text('Logout'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: (_) => const Center(child: LoadingIndicator()),
        orElse: () => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Not logged in', style: theme.textTheme.titleLarge),
              const Gap(8),
              FilledButton(onPressed: () => context.go('/login'), child: const Text('Go to Login')),
            ],
          ),
        ),
      ),
    );
  }
}
