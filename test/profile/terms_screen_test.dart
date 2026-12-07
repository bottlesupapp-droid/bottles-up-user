import 'package:bottles_up_user/features/profile/screens/terms_conditions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

void main() {
  late FakeWebsite site;
  setUp(() => site = FakeWebsite());

  Future<void> pump(WidgetTester tester, {List<Uri>? opened}) async {
    await pumpSite(tester, const TermsConditionsScreen(), site: site, account: null, opened: opened, settle: false);
    await settleCalls(tester);
  }

  /// Every sentence on the page, as one string.
  String words(WidgetTester tester) => tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('\n');

  testWidgets('nothing on the page is left to fill in, and no address is made up', (tester) async {
    site.tables['site_content'] = [];
    await pump(tester);
    expect(find.text('Booking Terms'), findsOneWidget, reason: 'the terms themselves are there');
    expect(words(tester), isNot(contains('[')), reason: 'no [Your Jurisdiction] or [Your Company Address]');
    expect(words(tester), isNot(contains('@')), reason: 'with nothing set in the CMS there is no address to show');
    expect(find.text('Governing Law'), findsNothing);
    expect(find.byKey(const Key('terms-contact')), findsNothing);
  });

  testWidgets('"last updated" is the day the words changed, not the day they are read', (tester) async {
    site.tables['site_content'] = [];
    await pump(tester);
    expect(find.text('Last updated: December 7, 2026'), findsOneWidget);
  });

  testWidgets('the contact is what the team set in the CMS, and the e-mail opens a message to it', (tester) async {
    site.tables['site_content'] = [
      {'contact_email': 'help@example.com', 'contact_phone': '+1 416 555 0100', 'address': '1 King St W, Toronto'}
    ];
    final opened = <Uri>[];
    await pump(tester, opened: opened);
    expect(find.text('1 King St W, Toronto'), findsOneWidget);
    expect(find.text('+1 416 555 0100'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('terms-contact-email')));
    await tester.tap(find.byKey(const Key('terms-contact-email')));
    await tester.pump();
    expect([opened.single.scheme, opened.single.path], ['mailto', 'help@example.com']);
  });

  testWidgets('if the contact cannot be read the terms still show, with no empty box', (tester) async {
    site.failAllWith = 500;
    await pump(tester);
    expect(find.text('Booking Terms'), findsOneWidget);
    expect(find.byKey(const Key('terms-contact')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
