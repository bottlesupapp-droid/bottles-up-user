import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/glass_kit.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ionicons/ionicons.dart';

// The bottom bar in the prototype's look: flat, the canvas at 94% with a line on top, an icon over a 12-point label, the current page orange, and a
// Create button as a small orange tile. Its class name and keys are unchanged, so the shell (and everything that taps `nav-home`) still works.
const t = BuTokens.dark;

Widget bar({int current = 0, ValueChanged<int>? onTap, int badge = 0}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: const SizedBox(),
        bottomNavigationBar: GlassBottomNavBar(
          currentIndex: current,
          onTap: onTap ?? (_) {},
          items: [
            const GlassNavItem(icon: Ionicons.home_outline, activeIcon: Ionicons.home, label: 'Home'),
            const GlassNavItem(icon: Ionicons.compass_outline, activeIcon: Ionicons.compass, label: 'Explore'),
            const GlassNavItem(icon: Ionicons.add, activeIcon: Ionicons.add, label: 'Create', isAction: true),
            GlassNavItem(icon: Ionicons.chatbubble_outline, activeIcon: Ionicons.chatbubble, label: 'Inbox', badge: badge),
            const GlassNavItem(icon: Ionicons.person_outline, activeIcon: Ionicons.person, label: 'Profile'),
          ],
        ),
      ),
    );

void main() {
  testWidgets('the bar is flat and full width, in the bar colour, with a one-pixel line on top', (tester) async {
    await tester.pumpWidget(bar());
    final box = tester.widgetList<Container>(find.descendant(of: find.byType(GlassBottomNavBar), matching: find.byType(Container))).first;
    final deco = box.decoration! as BoxDecoration;
    expect(deco.color, t.bar);
    expect((deco.border! as Border).top.color, t.line);
    expect(deco.borderRadius, isNull, reason: 'no longer a floating pill');
    expect(tester.getSize(find.byType(GlassBottomNavBar)).width, 800);
  });

  testWidgets('the current page is orange with the filled icon; the others are muted with the outline icon', (tester) async {
    await tester.pumpWidget(bar(current: 1));
    expect(find.byIcon(Ionicons.compass), findsOneWidget);
    expect(find.byIcon(Ionicons.home_outline), findsOneWidget);
    expect(tester.widget<Icon>(find.byIcon(Ionicons.compass)).color, t.orange);
    expect(tester.widget<Icon>(find.byIcon(Ionicons.home_outline)).color, t.muted);
    final explore = tester.widget<Text>(find.text('Explore')).style!;
    expect(explore.color, t.orange);
    expect(explore.fontSize, 12);
    expect(explore.fontWeight, FontWeight.w700);
    expect(tester.widget<Text>(find.text('Home')).style!.color, t.muted);
  });

  testWidgets('Create is a 42 by 32 orange tile with a near-black plus, and is never "selected"', (tester) async {
    await tester.pumpWidget(bar(current: 2));
    final tile = tester.widget<Container>(find.descendant(of: find.byKey(const Key('nav-create')), matching: find.byType(Container)).first);
    final deco = tile.decoration! as BoxDecoration;
    expect(deco.color, t.orange);
    expect(deco.borderRadius, BorderRadius.circular(11));
    expect(tester.getSize(find.descendant(of: find.byKey(const Key('nav-create')), matching: find.byType(Container)).first), const Size(42, 32));
    expect(tester.widget<Icon>(find.descendant(of: find.byKey(const Key('nav-create')), matching: find.byType(Icon))).color, t.onOrange);
  });

  testWidgets('every item still has its key and reports its position when tapped', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(bar(onTap: taps.add));
    for (final k in ['home', 'explore', 'create', 'inbox', 'profile']) {
      expect(find.byKey(Key('nav-$k')), findsOneWidget);
      await tester.tap(find.byKey(Key('nav-$k')));
    }
    expect(taps, [0, 1, 2, 3, 4]);
  });

  testWidgets('unread messages show as an orange badge on the icon; 100 or more read 99+; none shows nothing', (tester) async {
    await tester.pumpWidget(bar(badge: 7));
    expect(find.byKey(const Key('nav-badge-inbox')), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    final badge = tester.widget<Badge>(find.byType(Badge).first);
    expect(badge.backgroundColor, t.orange);
    expect(badge.textColor, t.onOrange);
    await tester.pumpWidget(bar(badge: 250));
    expect(find.text('99+'), findsOneWidget);
    await tester.pumpWidget(bar(badge: 0));
    expect(find.byKey(const Key('nav-badge-inbox')), findsNothing);
  });

  testWidgets('Create is announced as a button', (tester) async {
    await tester.pumpWidget(bar());
    expect(tester.getSemantics(find.byKey(const Key('nav-create'))).flagsCollection.isButton, isTrue);
  });
}
