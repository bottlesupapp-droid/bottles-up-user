import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The values in BuTokens are the prototype's own (read from its stylesheet), so they are pinned here one by one: a colour that drifts is a change to
// the brand, and should be a decision, not an accident.
double _contrast(Color a, Color b) {
  final l1 = a.computeLuminance(), l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2, lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('the dark tokens are the prototype\'s', () {
    const t = BuTokens.dark;

    test('surfaces', () {
      expect(t.bg, const Color(0xFF090909)); // --canvas
      expect(t.panel, const Color(0xFF131313)); // --surface
      expect(t.panel2, const Color(0xFF1C1C1C)); // --surface-2
      expect(t.raised, const Color(0xFF262626)); // --surface-3
      expect(t.line, const Color(0xFF2A2A2A)); // --line
      expect(t.hairline, t.line, reason: 'cards are outlined with the line colour, not a separate hairline');
    });

    test('text', () {
      expect(t.ink, const Color(0xFFF7F7F5));
      expect(t.soft, const Color(0xFFD7D7D7));
      expect(t.muted, const Color(0xFF959595));
    });

    test('the one orange, its lighter twin, its 14% wash, and the near-black that goes on it', () {
      expect(t.orange, const Color(0xFFFF6A00));
      expect(t.orangeSoft, const Color(0xFFFF8A33));
      expect(t.orangeWash, const Color(0x24FF6A00));
      expect(t.onOrange, const Color(0xFF080808));
    });

    test('status colours', () {
      expect(t.green, const Color(0xFF47C987));
      expect(t.red, const Color(0xFFFF5151));
      expect(t.amber, const Color(0xFFFFB258), reason: 'the design has no amber: this is the vendor app\'s, so both apps warn in the same colour');
    });

    test('the bar is the canvas at 94%', () {
      expect(t.bar.a, closeTo(0.94, 0.01));
    });

    test('text is readable on every surface: at least 4.5 : 1 (WCAG AA) for ink, soft and muted', () {
      for (final surface in [t.bg, t.panel, t.panel2]) {
        for (final text in [t.ink, t.soft, t.muted]) {
          expect(_contrast(text, surface), greaterThanOrEqualTo(4.5), reason: '$text on $surface');
        }
      }
      expect(_contrast(t.orange, t.bg), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.orangeSoft, t.panel), greaterThanOrEqualTo(4.5));
      // The design puts near-black on its orange; white would not pass.
      expect(_contrast(t.onOrange, t.orange), greaterThanOrEqualTo(4.5));
      expect(_contrast(Colors.white, t.orange), lessThan(4.5), reason: 'which is why the buttons carry near-black text');
    });
  });

  group('the light tokens are the prototype\'s (not switched on yet)', () {
    const t = BuTokens.light;

    test('surfaces and text', () {
      expect(t.bg, const Color(0xFFF7F7F5));
      expect(t.panel, const Color(0xFFFFFFFF));
      expect(t.panel2, const Color(0xFFF0F0ED));
      expect(t.raised, const Color(0xFFE7E7E3));
      expect(t.line, const Color(0xFFDEDED9));
      expect(t.ink, const Color(0xFF161616));
      expect(t.soft, const Color(0xFF424242));
      expect(t.muted, const Color(0xFF626262));
    });

    test('the brand does not change in the light look', () {
      expect(t.orange, BuTokens.dark.orange);
      expect(t.orangeSoft, BuTokens.dark.orangeSoft);
      expect(t.green, BuTokens.dark.green);
      expect(t.red, BuTokens.dark.red);
    });

    test('ink, soft and muted are readable on the surfaces', () {
      for (final surface in [t.bg, t.panel, t.panel2, t.raised]) {
        for (final text in [t.ink, t.soft, t.muted]) {
          expect(_contrast(text, surface), greaterThanOrEqualTo(4.5), reason: '$text on $surface');
        }
      }
    });
  });

  group('radii and spacing', () {
    test('the prototype\'s corners', () {
      expect(BuRadius.control, 13); // .btn
      expect(BuRadius.card, 16);
      expect(BuRadius.tile, 12);
      expect(BuRadius.hero, 20);
      expect(BuRadius.sheet, 23);
      expect(BuRadius.pill, 99);
    });

    test('the page margin is 18, the prototype\'s `.padded`', () {
      expect(BuSpace.page, 18);
    });
  });

  group('copyWith and lerp', () {
    test('copyWith changes one colour and keeps the rest', () {
      final t = BuTokens.dark.copyWith(orange: Colors.blue);
      expect(t.orange, Colors.blue);
      expect(t.bg, BuTokens.dark.bg);
      expect(t.bar, BuTokens.dark.bar);
      expect(t.onOrange, BuTokens.dark.onOrange);
    });

    test('lerp goes from one look to the other and lerping to a stranger changes nothing', () {
      expect(BuTokens.dark.lerp(BuTokens.light, 0).bg, BuTokens.dark.bg);
      expect(BuTokens.dark.lerp(BuTokens.light, 1).bg, BuTokens.light.bg);
      expect(BuTokens.dark.lerp(null, 0.5), BuTokens.dark);
    });
  });

  testWidgets('context.bu answers with the dark tokens under a plain ThemeData and with the theme\'s own when registered', (tester) async {
    BuTokens? plain, registered;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      plain = c.bu;
      return const SizedBox();
    })));
    expect(plain, same(BuTokens.dark));
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(extensions: const [BuTokens.light]),
      home: Builder(builder: (c) {
        registered = c.bu;
        return const SizedBox();
      }),
    ));
    await tester.pumpAndSettle(); // a theme change is animated; wait for it to land
    // (What a widget gets can then be a copy: compare by colour, not by identity.)
    expect(registered!.bg, BuTokens.light.bg);
    expect(registered!.panel, BuTokens.light.panel);
    expect(registered!.ink, BuTokens.light.ink);
  });
}
