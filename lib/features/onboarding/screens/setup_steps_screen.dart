import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../site/providers/site_providers.dart';
import '../../../site/site_error.dart';
import '../../profile/widgets/choose_photo.dart';
import '../../profile/widgets/profile_avatar.dart';
import '../setup_steps.dart';

enum _Step { photo, city, done }

/// What a new account is shown once: add a photo, say which city you are in, and three things to know. Each of the first two can be skipped, and everything can be changed later
/// under Profile.
class SetupStepsScreen extends ConsumerStatefulWidget {
  const SetupStepsScreen({super.key});

  @override
  ConsumerState<SetupStepsScreen> createState() => _SetupStepsScreenState();
}

class _SetupStepsScreenState extends ConsumerState<SetupStepsScreen> {
  final _city = TextEditingController();
  _Step _step = _Step.photo;
  String? _photo;
  String? _name;
  String _savedCity = '';
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  SupabaseClient get _db => ref.read(siteClientProvider);

  /// What the account already has (a Google sign-in brings a picture). If it cannot be read the steps still work; they just start empty.
  Future<void> _load() async {
    final user = _db.auth.currentUser;
    if (user == null) return;
    final fromSignIn = user.userMetadata?['avatar_url'] as String?;
    try {
      final row = await _db.from('profiles').select('name, city, avatar_url').eq('id', user.id).maybeSingle();
      if (!mounted) return;
      setState(() {
        _name = (row?['name'] as String?) ?? user.email;
        _photo = (row?['avatar_url'] as String?) ?? fromSignIn;
        _savedCity = (row?['city'] as String?)?.trim() ?? '';
        if (_city.text.isEmpty) _city.text = _savedCity;
      });
    } catch (error) {
      logProblem('load profile for setup', error);
      if (mounted) setState(() => _photo ??= fromSignIn);
    }
  }

  void _go(_Step step) => setState(() {
        _step = step;
        _problem = null;
      });

  Future<void> _choosePhoto() async {
    final jpeg = await chooseSquarePhoto(context, ref);
    if (jpeg == null || !mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final avatars = ref.read(avatarServiceProvider);
    try {
      final url = await avatars.upload(jpeg);
      await avatars.use(url);
      await avatars.discard(_photo);
      if (mounted) setState(() => _photo = url);
    } catch (error) {
      logProblem('save photo', error);
      if (mounted) setState(() => _problem = 'We could not save your photo. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveCity() async {
    final city = _city.text.trim();
    // Nothing typed, or nothing changed: there is nothing to save.
    if (city.isEmpty || city == _savedCity) return _go(_Step.done);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final saved = await _db.from('profiles').update({'city': city}).eq('id', _db.auth.currentUser!.id).select('id');
      if (saved.isEmpty) throw StateError('The profile could not be updated');
      if (!mounted) return;
      _savedCity = city;
      _go(_Step.done);
    } catch (error) {
      logProblem('save city', error);
      if (mounted) setState(() => _problem = 'We could not save your city. Try again, or skip it for now.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish() async {
    final db = _db;
    final user = db.auth.currentUser;
    if (user != null) ref.read(setupStepsProvider).markSeen(user.id);
    context.go('/home');
    if (user == null) return;
    try {
      await db.auth.updateUser(UserAttributes(data: {setupDoneKey: true}));
    } catch (error) {
      logProblem('mark setup done', error);
    }
  }

  /// The phone's own back button (Android) goes back a step. On the first step it is left to do what it always does, which also closes the crop screen when that is open (it only
  /// opens from the first step). The router never asks a screen that is the only one open, so the button is listened for here.
  Future<bool> _systemBack() async {
    if (_step.index == 0) return false;
    if (!_busy) _go(_Step.values[_step.index - 1]);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BackButtonListener(
      onBackButtonPressed: _systemBack,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: _step.index == 0 ? null : BackButton(key: const Key('setup-back'), onPressed: _busy ? null : () => _go(_Step.values[_step.index - 1])),
          title: Text('${_step.index + 1} of ${_Step.values.length}', key: const Key('setup-progress'), style: theme.textTheme.titleSmall),
          actions: [
            if (_step != _Step.done) TextButton(key: const Key('setup-skip'), onPressed: _busy ? null : () => _go(_Step.values[_step.index + 1]), child: const Text('Skip')),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...switch (_step) {
                      _Step.photo => _photoStep(theme),
                      _Step.city => _cityStep(theme),
                      _Step.done => _doneStep(theme),
                    },
                    if (_problem != null)
                      Padding(padding: const EdgeInsets.only(top: 16), child: Text(_problem!, key: const Key('setup-step-problem'), style: TextStyle(color: theme.colorScheme.error))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heading(ThemeData theme, String title, String text) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, key: const Key('setup-title'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 24),
        ],
      );

  List<Widget> _photoStep(ThemeData theme) => [
        _heading(theme, 'Add a photo', 'It is shown on your profile. Anyone with its web address can open it.'),
        Center(child: ProfileAvatar(key: const Key('setup-avatar'), url: _photo, name: _name, size: 140)),
        const SizedBox(height: 16),
        OutlinedButton(key: const Key('setup-choose-photo'), onPressed: _busy ? null : _choosePhoto, child: Text(_busy ? 'Saving...' : (_photo == null ? 'Choose a photo' : 'Choose another photo'))),
        const SizedBox(height: 8),
        FilledButton(key: const Key('setup-next'), onPressed: _busy ? null : () => _go(_Step.city), child: const Text('Continue')),
      ];

  List<Widget> _cityStep(ThemeData theme) => [
        _heading(theme, 'Where do you go out?', 'The city you are usually in. The app does not read your location.'),
        TextField(
          key: const Key('setup-city'),
          controller: _city,
          enabled: !_busy,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'City', counterText: '', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        FilledButton(key: const Key('setup-next'), onPressed: _busy ? null : _saveCity, child: Text(_busy ? 'Saving...' : 'Continue')),
      ];

  List<Widget> _doneStep(ThemeData theme) {
    Widget tip(IconData icon, String key, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Icon(icon, color: theme.colorScheme.primary), const SizedBox(width: 12), Expanded(child: Text(text, key: Key(key)))],
          ),
        );
    return [
      _heading(theme, "You're all set", 'Three things to know.'),
      tip(Icons.confirmation_number_outlined, 'setup-tip-book', 'Buy tickets for an event or book a table at a venue.'),
      tip(Icons.qr_code_2, 'setup-tip-door', 'Your tickets and bookings are kept in the app. Show the code at the door.'),
      tip(Icons.person_outline, 'setup-tip-profile', 'Change your photo and details any time under Profile.'),
      const SizedBox(height: 8),
      FilledButton(key: const Key('setup-finish'), onPressed: _finish, child: const Text('Start exploring')),
    ];
  }
}
