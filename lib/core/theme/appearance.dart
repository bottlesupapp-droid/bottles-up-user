import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'appearance';

/// Light, dark, or whatever the phone is set to (the default), as chosen under "Help and settings". Kept on this phone only.
class Appearance extends StateNotifier<ThemeMode> {
  Appearance() : super(ThemeMode.system) {
    _load();
  }

  bool _chosen = false;

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      // A choice made while this was being read is newer than what was stored.
      if (!mounted || _chosen) return;
      state = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
    } catch (_) {
      // Nothing stored can be read: follow the phone.
    }
  }

  Future<void> choose(ThemeMode mode) async {
    _chosen = true;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mode == ThemeMode.system) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, mode.name);
      }
    } catch (_) {
      // It holds for this run; next time the app follows the phone again.
    }
  }
}

final appearanceProvider = StateNotifierProvider<Appearance, ThemeMode>((ref) => Appearance());

/// The three choices, as one control.
class AppearanceChoice extends ConsumerWidget {
  const AppearanceChoice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
        width: double.infinity,
        child: SegmentedButton<ThemeMode>(
          key: const Key('appearance'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('Phone', key: Key('appearance-system'))),
            ButtonSegment(value: ThemeMode.light, label: Text('Light', key: Key('appearance-light'))),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark', key: Key('appearance-dark'))),
          ],
          selected: {ref.watch(appearanceProvider)},
          onSelectionChanged: (chosen) => ref.read(appearanceProvider.notifier).choose(chosen.first),
        ),
      );
}
