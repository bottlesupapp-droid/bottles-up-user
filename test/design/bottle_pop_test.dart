import 'dart:math' as math;

import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/bottle_art.dart';
import 'package:bottles_up_user/core/ui/bottle_pop.dart';
import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const end = 1.87;
  // The easing curves are worked out to about a thousandth.
  const near = 0.002;

  test('the artwork reads: a bottle and thirteen pieces, all inside its box', () {
    expect(splashPieces, hasLength(13));
    final box = const Rect.fromLTWH(0, 0, bottleArtWidth, bottleArtHeight).inflate(1.5);
    for (final d in [bottlePathData, for (final p in splashPieces) p.d]) {
      final bounds = straightLinePath(d).getBounds();
      expect(bounds.isEmpty, isFalse);
      expect(box.contains(bounds.topLeft) && box.contains(bounds.bottomRight), isTrue, reason: '$bounds');
    }
  });

  test('level, upright and closing commands go where they say', () {
    final path = straightLinePath('M0 0H10V6L0 6Z');
    expect(path.getBounds(), const Rect.fromLTRB(0, 0, 10, 6));
    expect(path.contains(const Offset(9, 1)), isTrue);
    expect(() => straightLinePath('M0 0C1 1 2 2 3 3'), throwsFormatException);
  });

  test('it starts upright and whole, with no splash', () {
    expect(bottlePose(0), (turn: 0.0, jolt: 0.0, size: 1.0));
    for (var i = 0; i < splashPieces.length; i++) {
      expect(piecePose(i, 0).opacity, 0);
      expect(piecePose(i, 0.85).opacity, 0, reason: 'nothing leaves before the pop');
    }
  });

  test('it shakes both ways, then jolts', () {
    expect(bottlePose(0.15 + 0.7 * 0.15).turn, closeTo(-7 * math.pi / 180, near));
    expect(bottlePose(0.15 + 0.7 * 0.3).turn, closeTo(6 * math.pi / 180, near));
    final popped = bottlePose(0.85 + 0.35 * 0.4);
    expect(popped.turn, closeTo(0, near));
    expect(popped.jolt, closeTo(1.5, 0.01));
    expect(popped.size, closeTo(0.96, near));
  });

  test('the pieces leave one after another, grow past their size and settle', () {
    expect(piecePose(0, 0.95).opacity, greaterThan(0));
    expect(piecePose(12, 0.95).opacity, 0);
    final leaving = piecePose(0, 0.91);
    expect(leaving.away, greaterThan(0));
    expect(leaving.size, lessThan(1));
    expect(piecePose(0, 0.9 + 0.55 * 0.7).size, closeTo(1.12, near));
    expect(piecePose(0, 0.9 + 0.55 * 0.7).away, closeTo(-0.12, near));
  });

  test('it ends exactly as the artwork is drawn', () {
    expect(bottlePose(end), (turn: 0.0, jolt: 0.0, size: 1.0));
    for (var i = 0; i < splashPieces.length; i++) {
      expect(piecePose(i, end), (opacity: 1.0, away: 0.0, size: 1.0), reason: 'piece $i');
    }
    expect(bottlePopLength.inMilliseconds, (end * 1000).round());
  });

  Widget onAPhone(Widget child, {bool still = false}) => MaterialApp(
        theme: AppTheme.darkTheme,
        home: Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: still), child: Center(child: child))),
      );

  BottlePopPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(find.descendant(of: find.byType(BottlePop), matching: find.byType(CustomPaint))).painter! as BottlePopPainter;

  testWidgets('it plays once, in the brand orange, and stops', (tester) async {
    await tester.pumpWidget(onAPhone(const BottlePop()));
    expect(painter(tester).clock.value, 0);
    expect(painter(tester).color, AppTheme.darkTheme.extension<BuTokens>()!.orange);
    expect(tester.getSize(find.byType(BottlePop)).width, 104);
    // Every part of the way through paints.
    for (var ms = 0; ms < 2000; ms += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(painter(tester).clock.value, 1);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with reduce motion on it is drawn finished', (tester) async {
    await tester.pumpWidget(onAPhone(const BottlePop(), still: true));
    expect(painter(tester).clock.value, 1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final (name, theme, words) in [('dark', AppTheme.darkTheme, 'white'), ('light', AppTheme.lightTheme, 'black')]) {
    testWidgets('the name under it is read from the $name drawing, in the app\'s orange', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: theme, home: const Center(child: BuWordmarkText())));
      final asset = (tester.widget<SvgPicture>(find.byType(SvgPicture)).bytesLoader as SvgAssetLoader).assetName;
      expect(asset, 'assets/brand/wordmark_text_$name.svg');
      final drawing = await tester.runAsync(() => rootBundle.loadString(asset));
      expect(drawing, contains('fill="$words"'));
      expect(drawing, contains('fill="#FF6A00"'));
      expect(tester.getSize(find.byType(SvgPicture)).height, 36);
      expect(find.bySemanticsLabel('BottlesUp'), findsOneWidget);
    });
  }
}
