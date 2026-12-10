import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/age/social_age.dart';
import '../../../site/models/features.dart';
import '../../../site/models/inbox.dart';
import '../../../site/providers/site_providers.dart';
import '../../../site/rules/profile_rules.dart';
import '../../../site/site_error.dart';
import '../../profile/widgets/choose_photo.dart';
import '../../profile/widgets/profile_avatar.dart';
import '../../social/widgets/age_check.dart';
import '../../social/widgets/username_field.dart';
import '../setup_social.dart';
import '../setup_steps.dart';

enum _Step { photo, city, age, username, interests, privacy, done }

/// What a new account is shown: photo, city, three things to know. See [SetupPlan] for what is added while the social side is switched on: the age check (until the phone has said 18 or
/// over), then a username (only for an account that has none), interests and privacy.
const List<_Step> _plainSteps = [_Step.photo, _Step.city, _Step.done];
const List<_Step> _askSteps = [_Step.photo, _Step.city, _Step.age, _Step.done];

/// How long the city step waits, once the person has moved on from it, to learn which steps follow. After this the walkthrough goes on with the plain ones.
const Duration _planWait = Duration(seconds: 6);

/// What a new account is shown once: add a photo, say which city you are in, and three things to know. While the social side is switched on there are more between the city and the end:
/// the phone's 18+ check (the same one the social side asks for, only when the person taps it), a username if the account has none, what they like, and who can see them. Every step
/// can be skipped, and everything can be changed later under Profile.
class SetupStepsScreen extends ConsumerStatefulWidget {
  const SetupStepsScreen({super.key});

  @override
  ConsumerState<SetupStepsScreen> createState() => _SetupStepsScreenState();
}

class _SetupStepsScreenState extends ConsumerState<SetupStepsScreen> {
  final _city = TextEditingController();
  final _interest = TextEditingController();
  final _username = TextEditingController();
  _Step _step = _Step.photo;
  String? _photo;
  String? _name;
  String _savedCity = '';
  bool _busy = false;
  String? _problem;

  /// What the walkthrough is made of. Unknown until the switches and the remembered age answer are; then the first answer is kept (a step is never shown and then taken away). From
  /// there only two things move it: the age check turning [SetupPlan.askAge] into [SetupPlan.social], and the phone saying no after it had said yes, which ends the social steps.
  SetupPlan _plan = SetupPlan.unknown;

  /// Continue or Skip was pressed on the city step before it was known which step comes next: the screen is waiting to learn that.
  bool _waiting = false;
  Timer? _waitTimer;

  /// The account had no username when it was read, so the username step is part of this walkthrough. Skipping it leaves out interests and privacy, which need one.
  bool _hadNoUsername = false;
  bool _usernameSkipped = false;

  /// What the social steps started from (null until it has been read), what has been saved since, and what is chosen now.
  SocialStart? _start;

  /// Interests chosen (and Continue pressed) while the person still has no social profile. They wait here and are saved with the privacy step (with the person's choice there, or private if
  /// they skip it), so that the profile is never made public before the person has seen the choice of who can see them. Null: nothing is waiting.
  List<String>? _interestsWaiting;
  bool _loadingSocial = false;
  List<String> _interests = [];
  bool _private = false;
  MessagesFrom _who = MessagesFrom.everyone;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _plan = ref.read(setupPlanProvider);
    _load();
    // Read what the person has while they are still on the photo, so the steps and their count are known by the time they get to them.
    if (_plan == SetupPlan.social) Future.microtask(() => mounted ? _loadSocial() : null);
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    _city.dispose();
    _interest.dispose();
    _username.dispose();
    super.dispose();
  }

  SupabaseClient get _db => ref.read(siteClientProvider);

  List<_Step> get _steps => switch (_plan) {
        SetupPlan.unknown || SetupPlan.plain => _plainSteps,
        SetupPlan.askAge => _askSteps,
        SetupPlan.social => [
            _Step.photo,
            _Step.city,
            if (_hadNoUsername) _Step.username,
            if (!_usernameSkipped) ...[_Step.interests, _Step.privacy],
            _Step.done,
          ],
      };

  int get _at => _steps.indexOf(_step);

  /// The step after this one, and the one before.
  _Step get _next => _at < 0 || _at + 1 >= _steps.length ? _Step.done : _steps[_at + 1];
  _Step get _previous => _at <= 0 ? _Step.photo : _steps[_at - 1];

  /// Whether it is known which steps follow the city: the plan is, and for the social steps so is what the person already has (whether they need a username).
  bool get _ready => _plan != SetupPlan.unknown && !(_plan == SetupPlan.social && _loadingSocial);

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

  void _go(_Step step) {
    _waitTimer?.cancel();
    setState(() {
      _waiting = false;
      _step = step;
      _problem = null;
    });
    if ((step == _Step.interests || step == _Step.privacy) && _start == null && !_loadingSocial) _loadSocial();
  }

  void _back() => _go(_previous);

  /// On to the next step. From the city step that is the first one that depends on the plan, so if it is not known yet the screen waits for it (a moment, not for ever). Skipping the
  /// username leaves out the steps that need one.
  void _advance() {
    if (_step == _Step.username) {
      _usernameSkipped = true;
      return _go(_Step.done);
    }
    if (_step == _Step.city && !_ready) {
      setState(() {
        _waiting = true;
        _problem = null;
      });
      _waitTimer?.cancel();
      _waitTimer = Timer(_planWait, () {
        if (!mounted || !_waiting) return;
        if (_plan == SetupPlan.unknown) _plan = SetupPlan.plain;
        _go(_next);
      });
      return;
    }
    _go(_next);
  }

  /// The Skip button. Skipping the privacy step leaves its own switches alone, but a person who has no social profile yet is not left without one: the profile is made PRIVATE, with the interests
  /// they chose (none, if they chose none), because a person who did not answer "who can see you?" has not agreed to be seen (the website's own default, public, is only used when the person
  /// chose it by pressing Continue). A profile that exists already, including one made meanwhile on another phone, is left exactly as it is. If it cannot be done (a missing name or city, or no
  /// connection) the person is told when interests were chosen, which are then let go, and the next Skip goes on; when nothing was chosen it just goes on, the profile can be made later under
  /// Profile. Skip never traps anyone.
  Future<void> _skip() async {
    final waiting = _interestsWaiting;
    final start = _start;
    if (_step != _Step.privacy || start == null || start.profileId != null) return _advance();
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final social = ref.read(setupSocialServiceProvider);
      final existing = await social.ownProfile();
      if (existing == null) {
        final saved = await social.save(isNew: true, detailsDone: start.detailsDone, isPrivate: true, interests: waiting ?? const []);
        _start = _start!.copyWith(profileId: saved.id, isPrivate: saved.isPrivate, interests: saved.interests);
      } else {
        _start = _start!.copyWith(profileId: existing.id, isPrivate: existing.isPrivate, interests: existing.interests);
      }
      _interestsWaiting = null;
      if (!mounted) return;
      ref.invalidate(myProfilesProvider);
      _advance();
    } catch (error) {
      logProblem('make a private profile when skipping privacy', error);
      _interestsWaiting = null;
      if (!mounted) return;
      if (waiting == null) {
        _advance();
      } else {
        setState(() => _problem = '${error is SiteException ? error.message : 'We could not save your profile.'} Your interests were left out for now.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// What the person was waiting for has come: go on.
  void _resumeIfReady() {
    if (_waiting && _ready) _go(_next);
  }

  /// The answer to "what is this walkthrough made of" came in, or changed.
  void _planChanged(SetupPlan plan) {
    if (plan == SetupPlan.unknown) return;
    switch (_plan) {
      case SetupPlan.unknown:
        _plan = plan;
        if (plan == SetupPlan.social) _loadSocial();
        if (_waiting && _ready) return _go(_next);
        setState(() {});
      case SetupPlan.askAge:
        // The phone said 18 or over. Nothing else turns the age check into anything.
        if (plan != SetupPlan.social) return;
        _plan = SetupPlan.social;
        _loadSocial();
        if (_step == _Step.age) return _go(_Step.interests);
        setState(() {});
      case SetupPlan.social:
        if (plan == SetupPlan.social) return;
        // The phone said no after it had said yes (it is asked again at each start): nothing more of the social side is shown, and nothing more of it is saved.
        _plan = SetupPlan.plain;
        if (const {_Step.username, _Step.interests, _Step.privacy}.contains(_step)) return _go(_Step.done);
        setState(() {});
      case SetupPlan.plain:
        break;
    }
  }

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
    if (city.isEmpty || city == _savedCity) return _advance();
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final saved = await _db.from('profiles').update({'city': city}).eq('id', _db.auth.currentUser!.id).select('id');
      if (saved.isEmpty) throw StateError('The profile could not be updated');
      if (!mounted) return;
      _savedCity = city;
      _advance();
    } catch (error) {
      logProblem('save city', error);
      if (mounted) setState(() => _problem = 'We could not save your city. Try again, or skip it for now.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Reads what the person already has before the first social step shows anything, so that saving never puts the default over a setting they chose before.
  Future<void> _loadSocial() async {
    setState(() {
      _loadingSocial = true;
      _problem = null;
    });
    try {
      final start = await ref.read(setupSocialServiceProvider).load(messages: ref.read(featureOnProvider(Feature.inbox)));
      if (!mounted) return;
      setState(() {
        _start = start;
        _hadNoUsername = !start.hasUsername;
        _interests = [...start.interests];
        // A person with no social profile yet is offered the careful answer first; one who has a profile sees what they chose.
        _private = start.profileId == null ? newProfileStartsPrivate : start.isPrivate;
        _who = start.who;
        _show = start.onGuestLists;
      });
      // Interests and privacy need a username: an account with none is asked for one first.
      if (_hadNoUsername && !_usernameSkipped && (_step == _Step.interests || _step == _Step.privacy)) _go(_Step.username);
    } catch (error) {
      logProblem('read the social profile for setup', error);
      if (mounted) setState(() => _problem = error is SiteException ? error.message : loadFailedMessage('your profile'));
    } finally {
      if (mounted) {
        setState(() => _loadingSocial = false);
        _resumeIfReady();
      }
    }
  }

  /// Gives the account the username that was typed, the way "Set up your profile" does: the website says whether it is free.
  Future<void> _saveUsername() async {
    final typed = _username.text.trim();
    final problem = usernameProblem(typed);
    if (problem != null) return setState(() => _problem = problem);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final saved = await ref.read(setupSocialServiceProvider).saveUsername(typed);
      if (!mounted) return;
      // What the account has now (a name it got in the meantime is never replaced), which is what the step shows if the person comes back to it.
      _username.text = saved;
      _start = _start?.copyWith(hasUsername: true, detailsDone: true);
      _usernameSkipped = false;
      _go(_Step.interests);
    } catch (error) {
      logProblem('save the username', error);
      if (mounted) setState(() => _problem = error is SiteException ? error.message : 'We could not save your username. Try again, or skip it for now.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Runs a save of the social steps. A refusal is shown in the website's own words; anything else in plain ones. Either way the person stays where they are, with Skip still there.
  Future<void> _saveSocial(String what, Future<void> Function() save) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await save();
      if (!mounted) return;
      // What the rest of the app knows about the profile is out of date now.
      ref.invalidate(myProfilesProvider);
      _advance();
    } catch (error) {
      logProblem('save $what', error);
      if (mounted) setState(() => _problem = error is SiteException ? error.message : 'We could not save your $what. Try again, or skip them for now.');
      if (mounted) ref.invalidate(myProfilesProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleInterest(String value) {
    setState(() {
      if (_interests.contains(value)) {
        _interests = [..._interests]..remove(value);
        _problem = null;
      } else if (_interests.length >= setupMaxInterests) {
        _problem = 'Choose up to $setupMaxInterests interests.';
      } else {
        _interests = [..._interests, value];
        _problem = null;
      }
    });
  }

  void _addInterest() {
    final typed = _interest.text;
    if (typed.trim().isEmpty) return;
    final r = cleanInterests([..._interests, typed]);
    setState(() {
      if (r.problem != null) {
        _problem = r.problem;
        return;
      }
      _interests = r.interests;
      _interest.clear();
      _problem = null;
    });
  }

  Future<void> _saveInterests() async {
    final start = _start;
    if (start == null) return;
    final cleaned = cleanInterests(_interests);
    if (cleaned.problem != null) return setState(() => _problem = cleaned.problem);
    // Nothing chosen, or nothing different from what is saved: there is nothing to save.
    if (_sameWords(cleaned.interests, start.interests)) {
      _interestsWaiting = null;
      return _advance();
    }
    // No social profile yet: making one now would make it public before the privacy step. The interests wait for it (saved there, or when that step is skipped).
    if (start.profileId == null) {
      _interestsWaiting = cleaned.interests;
      return _advance();
    }
    await _saveSocial('interests', () async {
      final saved = await ref.read(setupSocialServiceProvider).save(isNew: start.profileId == null, detailsDone: start.detailsDone, isPrivate: start.isPrivate, interests: cleaned.interests);
      _start = _start!.copyWith(profileId: saved.id, isPrivate: saved.isPrivate, interests: saved.interests);
      _interests = [...saved.interests];
    });
  }

  Future<void> _savePrivacy() async {
    final start = _start;
    if (start == null) return;
    final messages = ref.read(featureOnProvider(Feature.inbox));
    final privateChanged = _private != start.isPrivate;
    final whoChanged = messages && _who != start.who;
    final showChanged = _show != start.onGuestLists;
    // A person with no profile yet gets one here, with the privacy shown (private unless they turned it off), even if they changed nothing.
    if (start.profileId != null && !privateChanged && !whoChanged && !showChanged && _interestsWaiting == null) return _advance();
    await _saveSocial('privacy settings', () async {
      final social = ref.read(setupSocialServiceProvider);
      // Each part that gets through is remembered at once, so trying again after a failure sends only what is left.
      if (privateChanged || _start!.profileId == null) {
        // A new profile is made here, with the privacy chosen on this step and the interests that waited for it.
        final saved = await social.save(isNew: _start!.profileId == null, detailsDone: _start!.detailsDone, isPrivate: _private, interests: _interestsWaiting ?? _start!.interests);
        _start = _start!.copyWith(profileId: saved.id, isPrivate: saved.isPrivate, interests: saved.interests);
        _interestsWaiting = null;
      }
      final id = _start!.profileId!;
      if (whoChanged) {
        await social.setMessagesFrom(id, _who);
        _start = _start!.copyWith(who: _who);
      }
      if (showChanged) {
        await social.setOnGuestLists(id, _show);
        _start = _start!.copyWith(onGuestLists: _show);
      }
    });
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
    if (_at <= 0) return false;
    if (!_busy) _back();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SetupPlan>(setupPlanProvider, (_, plan) => _planChanged(plan));
    final theme = Theme.of(context);
    final steps = _steps;
    final at = _at < 0 ? 0 : _at;
    // How many steps there are is not said until it is known, so the count never changes under the person: not while the plan is still being found out, and not while the age check
    // (whose answer decides it) or the reading of the account is still to come.
    final counted = _plan == SetupPlan.plain || (_plan == SetupPlan.social && _start != null);
    return BackButtonListener(
      onBackButtonPressed: _systemBack,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: at == 0 ? null : BackButton(key: const Key('setup-back'), onPressed: _busy ? null : _back),
          title: Text(counted ? '${at + 1} of ${steps.length}' : 'Step ${at + 1}', key: const Key('setup-progress'), style: theme.textTheme.titleSmall),
          actions: [
            if (_step != _Step.done) TextButton(key: const Key('setup-skip'), onPressed: _busy || _waiting ? null : _skip, child: const Text('Skip')),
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
                      _Step.age => _ageStep(theme),
                      _Step.username => _usernameStep(theme),
                      _Step.interests => _interestsStep(theme),
                      _Step.privacy => _privacyStep(theme),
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
          enabled: !_busy && !_waiting,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'City', counterText: '', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        FilledButton(key: const Key('setup-next'), onPressed: _busy || _waiting ? null : _saveCity, child: Text(_busy ? 'Saving...' : (_waiting ? 'One moment...' : 'Continue'))),
      ];

  /// The phone's own 18+ check, the one the social side asks for ([AgeCheckCard]): the phone is asked only when the person taps its button, only a "yes" is kept (on the phone), and
  /// anything else leaves the social side closed. They can skip it, or go on after an answer that is not a yes, and finish setting up either way.
  List<Widget> _ageStep(ThemeData theme) {
    final age = ref.watch(socialAgeProvider);
    return [
      _heading(theme, 'Want to use social?', 'Profiles, posts and messages are for people 18 and over. Your phone can tell us whether you are. You can skip this and do it later.'),
      const AgeCheckCard(),
      if (age.answer != null && !age.asking) ...[
        const SizedBox(height: 16),
        FilledButton(key: const Key('setup-next'), onPressed: _busy ? null : () => _go(_Step.done), child: const Text('Continue')),
      ],
    ];
  }

  List<Widget> _usernameStep(ThemeData theme) {
    // Once it is saved the step shows it as saved, so coming back to it never offers to type another that would quietly not be used (a username is changed in Edit profile).
    final saved = _start?.hasUsername == true;
    return [
      _heading(theme, saved ? 'Your username' : 'Choose a username', saved ? 'You chose @${_username.text}. To change it, use Edit profile after these steps.' : 'It is how people find you. You can change it later in Edit profile.'),
      UsernameField(controller: _username, fieldKey: const Key('setup-username'), enabled: !_busy && !saved),
      const SizedBox(height: 16),
      FilledButton(key: const Key('setup-next'), onPressed: _busy ? null : (saved ? () => _go(_Step.interests) : _saveUsername), child: Text(_busy ? 'Saving...' : 'Continue')),
    ];
  }

  /// The two social steps wait for what the person already has; if it could not be read, they say so and offer to try again (Skip is always there).
  List<Widget> _socialWaiting(ThemeData theme, String title, String text) => [
        _heading(theme, title, text),
        if (_loadingSocial) const Center(child: CircularProgressIndicator(key: Key('setup-social-loading'))),
        if (!_loadingSocial) OutlinedButton(key: const Key('setup-social-retry'), onPressed: _loadSocial, child: const Text('Try again')),
      ];

  List<Widget> _interestsStep(ThemeData theme) {
    const title = 'What are you into?';
    const text = 'Pick up to $setupMaxInterests. Only you can see them, and you can change them any time.';
    if (_start == null) return _socialWaiting(theme, title, text);
    final known = {for (final c in setupInterestChoices) c.value};
    return [
      _heading(theme, title, text),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in setupInterestChoices) _interestChip(c.value, c.label),
          // What the person had chosen before, when it is not one of the above.
          for (final v in _interests)
            if (!known.contains(v)) _interestChip(v, v),
        ],
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: TextField(
            key: const Key('setup-interest-field'),
            controller: _interest,
            enabled: !_busy,
            maxLength: 30,
            onSubmitted: (_) => _addInterest(),
            decoration: const InputDecoration(labelText: 'Add your own', counterText: ''),
          ),
        ),
        IconButton(key: const Key('setup-interest-add'), tooltip: 'Add', icon: const Icon(Icons.add_circle_outline), onPressed: _busy ? null : _addInterest),
      ]),
      const SizedBox(height: 16),
      FilledButton(key: const Key('setup-next'), onPressed: _busy ? null : _saveInterests, child: Text(_busy ? 'Saving...' : 'Continue')),
    ];
  }

  Widget _interestChip(String value, String label) => FilterChip(
        key: Key('setup-interest-$value'),
        label: Text(label),
        selected: _interests.contains(value),
        onSelected: _busy ? null : (_) => _toggleInterest(value),
      );

  List<Widget> _privacyStep(ThemeData theme) {
    const title = 'Who can see you?';
    const text = 'Choose now. You can change all of this later in Privacy settings.';
    if (_start == null) return _socialWaiting(theme, title, text);
    final messages = ref.watch(featureOnProvider(Feature.inbox));
    return [
      _heading(theme, title, text),
      SwitchListTile(
        key: const Key('setup-private'),
        contentPadding: EdgeInsets.zero,
        value: _private,
        onChanged: _busy ? null : (v) => setState(() => _private = v),
        title: const Text('Private account'),
        subtitle: const Text('Only people you approve can see your posts, your followers and who you follow. Anyone can still see your name and picture.'),
      ),
      SwitchListTile(
        key: const Key('setup-guest-lists'),
        contentPadding: EdgeInsets.zero,
        value: _show,
        onChanged: _busy ? null : (v) => setState(() => _show = v),
        title: const Text('Show me on guest lists'),
        subtitle: const Text('Where an event shows who is going, other ticket holders can see you.'),
      ),
      if (messages) ...[
        const SizedBox(height: 16),
        Text('Who can message me', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        RadioGroup<MessagesFrom>(
          groupValue: _who,
          onChanged: (v) {
            if (v != null && !_busy) setState(() => _who = v);
          },
          child: Column(children: [
            for (final c in MessagesFrom.values) RadioListTile<MessagesFrom>(key: Key('setup-messages-from-${c.name}'), contentPadding: EdgeInsets.zero, value: c, enabled: !_busy, title: Text(c.label), subtitle: Text(c.hint)),
          ]),
        ),
        const Padding(padding: EdgeInsets.only(top: 4), child: Text('Conversations you have already accepted carry on.')),
      ],
      const SizedBox(height: 16),
      FilledButton(key: const Key('setup-next'), onPressed: _busy ? null : _savePrivacy, child: Text(_busy ? 'Saving...' : 'Continue')),
    ];
  }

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

/// The same words, whatever the order they were chosen in.
bool _sameWords(List<String> a, List<String> b) => a.length == b.length && a.toSet().containsAll(b);
