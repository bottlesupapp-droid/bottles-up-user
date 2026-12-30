import 'package:bottles_up_user/core/theme/appearance.dart';
import 'package:bottles_up_user/features/profile/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

// Light, dark or the phone's own setting, chosen under "Help and settings" and remembered on the phone.
void main() {
  Future<void> read() => Future<void>.delayed(Duration.zero);

  Future<String?> stored() async => (await SharedPreferences.getInstance()).getString('appearance');

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// The app as it starts: a new set of providers, which reads whatever is stored.
  Future<ProviderContainer> start() async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(appearanceProvider);
    await read();
    return c;
  }

  Future<void> choose(ProviderContainer c, ThemeMode mode) => c.read(appearanceProvider.notifier).choose(mode);

  test('the app follows the phone until a choice is made', () async {
    expect((await start()).read(appearanceProvider), ThemeMode.system);
  });

  test('a choice is kept, and is read back the next time the app starts', () async {
    await choose(await start(), ThemeMode.dark);
    expect(await stored(), 'dark');
    expect((await start()).read(appearanceProvider), ThemeMode.dark);
  });

  test('going back to the phone\'s setting forgets the choice', () async {
    SharedPreferences.setMockInitialValues({'appearance': 'light'});
    await choose(await start(), ThemeMode.system);
    expect(await stored(), isNull);
  });

  test('something unreadable in storage means the phone\'s setting', () async {
    SharedPreferences.setMockInitialValues({'appearance': 'purple'});
    expect((await start()).read(appearanceProvider), ThemeMode.system);
  });

  test('a choice made while the stored one is being read wins', () async {
    SharedPreferences.setMockInitialValues({'appearance': 'light'});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await choose(c, ThemeMode.dark);
    await read();
    expect(c.read(appearanceProvider), ThemeMode.dark);
  });

  testWidgets('Help and settings offers the three looks and changes the app to the one tapped', (tester) async {
    final site = FakeWebsite();
    await pumpSite(tester, const SettingsScreen(), site: site);
    final container = ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)));
    expect(container.read(appearanceProvider), ThemeMode.system);
    await tester.tap(find.byKey(const Key('appearance-light')));
    await tester.pumpAndSettle();
    expect(container.read(appearanceProvider), ThemeMode.light);
    await tester.tap(find.byKey(const Key('appearance-system')));
    await tester.pumpAndSettle();
    expect(container.read(appearanceProvider), ThemeMode.system);
  });
}
