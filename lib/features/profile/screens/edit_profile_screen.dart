import 'dart:typed_data';
import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/features/profile/logic/profile_completion.dart';
import 'package:bottles_up_user/features/profile/widgets/choose_photo.dart';
import 'package:bottles_up_user/features/profile/widgets/date_of_birth_field.dart';
import 'package:bottles_up_user/features/profile/widgets/profile_avatar.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:bottles_up_user/site/rules/profile_rules.dart';
import 'package:bottles_up_user/site/site_error.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();
  DateTime? _dateOfBirth;
  
  bool _isLoading = false;

  /// A picture chosen but not saved yet.
  Uint8List? _newPhoto;

  /// "Remove photo" was tapped and not saved yet.
  bool _removePhoto = false;
  String? _currentAvatarUrl;

  /// False until the saved profile has been read.
  bool _profileRead = false;

  /// The e-mail the saved profile already has (empty when it has none). It is never replaced from here.
  String _profileEmail = '';

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    final db = ref.read(siteClientProvider);
    final user = db.auth.currentUser;
    if (user == null) return;

    // Load data from auth metadata first
    _nameController.text = user.userMetadata?['name'] ?? '';
    _emailController.text = user.email ?? '';
    _currentAvatarUrl = user.userMetadata?['avatar_url'];

    // Then load additional data from profiles table
    try {
      final profileData = await db.from('profiles').select('name, email, phone_number, date_of_birth, avatar_url, city').eq('id', user.id).maybeSingle();
      if (!mounted) return;
      setState(() {
        _profileRead = true;
        if (profileData == null) return;
        _nameController.text = profileData['name'] ?? _nameController.text;
        _profileEmail = ((profileData['email'] as String?) ?? '').trim();
        // A phone sign-up has no e-mail on the sign-in: the box shows the one the profile has.
        if (_emailController.text.trim().isEmpty) _emailController.text = _profileEmail;
        _phoneController.text = profileData['phone_number'] ?? '';
        _cityController.text = profileData['city'] ?? '';
        _dateOfBirth = dateFromIso(profileData['date_of_birth']);
        _currentAvatarUrl = profileData['avatar_url'] ?? _currentAvatarUrl;
      });
    } catch (e) {
      logProblem('load profile', e);
    }
  }

  Future<void> _pickImage() async {
    try {
      final photo = await chooseSquarePhoto(context, ref);
      if (photo != null && mounted) {
        setState(() {
          _newPhoto = photo;
          _removePhoto = false;
        });
      }
    } catch (e) {
      logProblem('pick photo', e);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('We could not open your photos.')));
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final db = ref.read(siteClientProvider);
    final user = db.auth.currentUser;
    if (user == null) return;

    setState(() {
      _isLoading = true;
    });

    final avatars = ref.read(avatarServiceProvider);
    final before = _currentAvatarUrl;
    String? uploaded;
    var profileWritten = false;
    try {
      var avatarUrl = _removePhoto ? null : before;
      if (_newPhoto != null) {
        avatarUrl = await avatars.upload(_newPhoto!);
        uploaded = avatarUrl;
      }

      final phone = _phoneController.text.trim();
      final city = _cityController.text.trim();
      // The e-mail on the profile is given once and never replaced from here (its box is locked). The sign-in's is written only when the profile has none: a phone sign-up has no
      // e-mail on the sign-in, so sending that would blank the one it gave at "Finish your profile" (and a blank is also what two people cannot both have: the e-mail is unique).
      final signInEmail = (user.email ?? '').trim();
      final giveEmail = _profileRead && _profileEmail.isEmpty && signInEmail.isNotEmpty;
      // When the profile could not be read, an empty box does not mean "clear it", so it is left out.
      final changes = <String, dynamic>{
        'name': _nameController.text.trim(),
        if (giveEmail) 'email': signInEmail,
        if (_profileRead || phone.isNotEmpty) 'phone_number': phone.isEmpty ? null : phone,
        if (_profileRead || city.isNotEmpty) 'city': city.isEmpty ? null : city,
        'date_of_birth': dateToIso(_dateOfBirth!),
        // The database works the age out from the date; sending it too keeps the row right where that trigger is not in place yet.
        'age': ageOn(_dateOfBirth!, clock.now()),
        if (_profileRead || avatarUrl != null || _removePhoto) 'avatar_url': avatarUrl,
        'updated_at': DateTime.now().toIso8601String(),
      };
      // The row is UPDATED, not upserted: an upsert is an insert first, the database checks that insert for an e-mail before it looks for the row, and the e-mail is left out here on
      // purpose. Every save of a person who already had an e-mail was refused for that reason (10 Dec), and the picture was left in storage without being used.
      final saved = await db.from('profiles').update(changes).eq('id', user.id).select('id');
      if (saved.isEmpty) {
        // No row at all (an account that never got one): make it. A new row needs an e-mail.
        final email = signInEmail.isNotEmpty ? signInEmail : _emailController.text.trim();
        await db.from('profiles').insert({...changes, 'id': user.id, 'email': email});
      }
      profileWritten = true;

      // Update auth metadata
      await db.auth.updateUser(UserAttributes(data: {'name': _nameController.text.trim(), 'avatar_url': avatarUrl}));

      // Only now that nothing points at the old picture.
      if (avatarUrl != before) await avatars.discard(before);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Profile updated successfully!'),
            backgroundColor: context.bu.green,
          ),
        );
        context.pop();
      }
    } catch (e) {
      logProblem('save profile', e);
      // The new picture is in the public bucket but nothing points at it. (Once the profile points at it, it stays.)
      if (!profileWritten) await avatars.discard(uploaded);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('We could not save your profile. Check your connection and try again.'),
            backgroundColor: context.bu.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveProfile,
            child: _isLoading 
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Profile Picture Section
            Center(
              child: Stack(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 3,
                      ),
                    ),
                    child: _newPhoto != null
                        ? ClipOval(child: Image.memory(_newPhoto!, key: const Key('edit-new-photo'), fit: BoxFit.cover))
                        : ProfileAvatar(url: _removePhoto ? null : _currentAvatarUrl, name: _nameController.text.isEmpty ? _emailController.text : _nameController.text, size: 114),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      key: const Key('edit-choose-photo'),
                      onTap: _isLoading ? null : _pickImage,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.bu.orange,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.surface,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Iconsax.camera,
                          color: context.bu.onOrange,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_newPhoto != null || (!_removePhoto && (_currentAvatarUrl ?? '').isNotEmpty))
              Center(
                child: TextButton(
                  key: const Key('edit-remove-photo'),
                  onPressed: _isLoading
                      ? null
                      : () => setState(() {
                            _newPhoto = null;
                            _removePhoto = true;
                          }),
                  child: const Text('Remove photo'),
                ),
              ),
            const Gap(32),

            // Form Fields
            TextFormField(
              key: const Key('edit-name'),
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Iconsax.user),
                border: OutlineInputBorder(),
              ),
              validator: profileNameProblem,
            ),
            const Gap(16),

            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Iconsax.sms),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
              // Email cannot be changed, so there is nothing to check: a locked box must never stop a save (an address with a "+" in it, or a long ending, did).
              enabled: false,
            ),
            const Gap(16),

            TextFormField(
              key: const Key('edit-phone'),
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                prefixIcon: Icon(Iconsax.call),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
              // Needed, and checked as "Finish your profile" checks it, so a number saved here never sends the person back there. Only when the saved profile could not be read is an
              // empty box left alone: it does not mean "clear it" (see [_saveProfile]).
              validator: (value) => !_profileRead && (value ?? '').trim().isEmpty ? null : phoneTypedProblem(value),
            ),
            const Gap(16),

            TextFormField(
              key: const Key('edit-city'),
              controller: _cityController,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'City (Optional)',
                counterText: '',
                prefixIcon: Icon(Iconsax.location),
                border: OutlineInputBorder(),
              ),
            ),
            const Gap(16),

            // The age is worked out from the date of birth, so the two cannot disagree.
            DateOfBirthField(
              key: ValueKey(_dateOfBirth),
              initialValue: _dateOfBirth,
              onChanged: (day) => _dateOfBirth = day,
            ),
            const Gap(32),

            // Additional Info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Account Information',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const Gap(8),
                    const Text(
                      '• Your email cannot be changed here. Contact support if needed.\n'
                      '• Only you can change your picture; anyone with its web address can open it.\n'
                      '• Your name, phone number and date of birth are needed. Your city is optional.',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
} 