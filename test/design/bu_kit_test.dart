import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ionicons/ionicons.dart';

Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(theme: AppTheme.darkTheme, home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  const t = BuTokens.dark;

  testWidgets('BuEyebrow: orange capitals, 12 points, heavy, spaced', (tester) async {
    await show(tester, const BuEyebrow('Your table'));
    expect(find.text('YOUR TABLE'), findsOneWidget);
    final style = tester.widget<Text>(find.text('YOUR TABLE')).style!;
    expect(style.color, t.orange);
    expect(style.fontSize, 12);
    expect(style.fontWeight, FontWeight.w800);
    expect(style.letterSpacing, 1.45);
  });

  testWidgets('BuPageHeader: eyebrow, 29-point title as a heading, optional intro and trailing', (tester) async {
    await show(tester, const BuPageHeader(eyebrow: 'Tonight', title: 'My Night', intro: 'Everything for the evening.', trailing: Text('Share')));
    expect(find.text('TONIGHT'), findsOneWidget);
    expect(find.text('My Night'), findsOneWidget);
    expect(find.text('Everything for the evening.'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(tester.widget<Text>(find.text('My Night')).style!.fontSize, 29);
    final semantics = tester.getSemantics(find.text('My Night'));
    expect(semantics.flagsCollection.isHeader, isTrue);
  });

  testWidgets('BuPageHeader with only a title draws only the title', (tester) async {
    await show(tester, const BuPageHeader(title: 'Events'));
    expect(find.text('Events'), findsOneWidget);
    expect(find.byType(BuEyebrow), findsNothing);
  });

  testWidgets('BuSectionHeader shows an action and calls it', (tester) async {
    var taps = 0;
    await show(tester, BuSectionHeader(title: 'Upcoming', eyebrow: 'Events', actionLabel: 'See all', onAction: () => taps++));
    expect(find.text('EVENTS'), findsOneWidget);
    await tester.tap(find.text('See all'));
    expect(taps, 1);
  });

  testWidgets('BuSectionHeader without an action has no button', (tester) async {
    await show(tester, const BuSectionHeader(title: 'Upcoming'));
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('BuCard: a panel with the one-pixel outline, no shadow', (tester) async {
    await show(tester, const BuCard(child: Text('inside')));
    final box = tester.widget<Container>(find.ancestor(of: find.byType(Material), matching: find.byType(Container)).first).decoration! as BoxDecoration;
    expect(box.color, t.panel);
    expect((box.border! as Border).top.color, t.hairline);
    expect(box.boxShadow, isNull);
    expect(box.borderRadius, BorderRadius.circular(BuRadius.card));
  });

  testWidgets('BuCard highlight and accent: a wash and an edge in the colour, no panel fill', (tester) async {
    await show(tester, const BuCard(highlight: true, child: Text('lit')));
    var box = tester.widget<Container>(find.ancestor(of: find.byType(Material), matching: find.byType(Container)).first).decoration! as BoxDecoration;
    expect(box.color, isNull);
    expect(box.gradient, isNotNull);
    expect((box.border! as Border).top.color, t.orange.withValues(alpha: 0.28));
    await show(tester, BuCard(accent: t.red, child: const Text('urgent')));
    box = tester.widget<Container>(find.ancestor(of: find.byType(Material), matching: find.byType(Container)).first).decoration! as BoxDecoration;
    expect((box.border! as Border).top.color, t.red.withValues(alpha: 0.28));
  });

  testWidgets('BuCard is tappable only when given onTap', (tester) async {
    var taps = 0;
    await show(tester, BuCard(onTap: () => taps++, child: const Text('tap me')));
    await tester.tap(find.text('tap me'));
    expect(taps, 1);
  });

  testWidgets('BuIconTile: an orange icon on the orange wash, 12-point corners', (tester) async {
    await show(tester, const BuIconTile(icon: Ionicons.wine, size: 40));
    final box = tester.widget<Container>(find.byType(Container).first).decoration! as BoxDecoration;
    expect(box.color, t.orangeWash);
    expect(box.borderRadius, BorderRadius.circular(BuRadius.tile));
    expect(tester.widget<Icon>(find.byType(Icon)).color, t.orange);
    expect(tester.widget<Icon>(find.byType(Icon)).size, 20);
  });

  testWidgets('BuListRow: title, subtitle, icon tile, trailing, and a chevron only when it opens something', (tester) async {
    var taps = 0;
    await show(tester, Column(children: [
      BuListRow(title: 'Table 4', subtitle: 'Rooftop, 6 guests', icon: Ionicons.wine, trailing: const Text('\$600'), onTap: () => taps++),
      const BuListRow(title: 'Read only'),
    ]));
    expect(find.text('Table 4'), findsOneWidget);
    expect(find.text('Rooftop, 6 guests'), findsOneWidget);
    expect(find.text('\$600'), findsOneWidget);
    expect(find.byIcon(Ionicons.chevron_forward), findsOneWidget, reason: 'only the row that opens something has one');
    await tester.tap(find.text('Table 4'));
    expect(taps, 1);
  });

  testWidgets('BuListRow keeps a custom leading in place of the icon tile', (tester) async {
    await show(tester, const BuListRow(title: 'Maya', leading: CircleAvatar(child: Text('M')), icon: Ionicons.person));
    expect(find.byType(CircleAvatar), findsOneWidget);
    expect(find.byType(BuIconTile), findsNothing);
  });

  testWidgets('BuStatusPill: the word, in the tone\'s colour', (tester) async {
    await show(tester, const Column(children: [
      BuStatusPill('Confirmed', tone: BuTone.good),
      BuStatusPill('Awaiting payment', tone: BuTone.attention),
      BuStatusPill('Refused', tone: BuTone.bad),
      BuStatusPill('New', tone: BuTone.brand),
      BuStatusPill('Past'),
    ]));
    Color colorOf(String label) => tester.widget<Text>(find.text(label)).style!.color!;
    expect(colorOf('Confirmed'), t.green);
    expect(colorOf('Awaiting payment'), t.amber);
    expect(colorOf('Refused'), t.red);
    expect(colorOf('New'), t.orange);
    expect(colorOf('Past'), t.muted);
  });

  testWidgets('BuCountBadge: the number in a soft disc; a neutral one sits on the raised panel', (tester) async {
    await show(tester, const Column(children: [BuCountBadge(3), BuCountBadge(12, tone: BuTone.neutral)]));
    expect(find.text('3'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(tester.widget<Text>(find.text('3')).style!.color, t.orange);
    expect(tester.widget<Text>(find.text('12')).style!.color, t.muted);
  });

  testWidgets('BuListCard puts one line between its rows and none above the first', (tester) async {
    await show(tester, const BuListCard(children: [BuListRow(title: 'A'), BuListRow(title: 'B'), BuListRow(title: 'C')]));
    expect(find.byType(Divider), findsNWidgets(2));
    expect(tester.widget<Divider>(find.byType(Divider).first).color, t.line);
  });

  testWidgets('BuHeroCard: eyebrow, headline, subtitle and the trailing widget, tappable', (tester) async {
    var taps = 0;
    await show(tester, BuHeroCard(eyebrow: 'Tonight', title: 'Rooftop, table 4', subtitle: 'Doors at 10 PM', trailing: const Icon(Ionicons.qr_code), onTap: () => taps++));
    expect(find.text('TONIGHT'), findsOneWidget);
    expect(find.text('Rooftop, table 4'), findsOneWidget);
    expect(find.text('Doors at 10 PM'), findsOneWidget);
    expect(find.byIcon(Ionicons.qr_code), findsOneWidget);
    await tester.tap(find.text('Rooftop, table 4'));
    expect(taps, 1);
  });

  testWidgets('BuBackdrop paints the canvas and takes no taps itself', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(theme: AppTheme.darkTheme, home: Scaffold(body: BuBackdrop(child: Center(child: TextButton(onPressed: () => taps++, child: const Text('go')))))));
    await tester.tap(find.text('go'));
    expect(taps, 1);
    final decorated = tester.widgetList<DecoratedBox>(find.descendant(of: find.byType(BuBackdrop), matching: find.byType(DecoratedBox))).first;
    expect((decorated.decoration as BoxDecoration).color, t.bg);
  });
}
