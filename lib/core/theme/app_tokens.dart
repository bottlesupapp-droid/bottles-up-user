import 'package:flutter/material.dart';

/// The design tokens of the BottlesUp customer app: colours, corner radii and spacing.
///
/// They come from the app's web prototype (branch `prototype-web`, read from its own stylesheet, so they are the designer's values, not an estimate):
/// a near-black canvas with panels a step lighter, one orange, soft neutral greys, a green and a red for status. The prototype also has a light look
/// (warm white); [BuTokens.light] holds it. The app follows the phone's own light or dark setting.
///
/// Widgets read the tokens with `context.bu`. When a widget is shown under a plain `ThemeData` (most widget tests), `context.bu` answers with
/// [BuTokens.dark], so nothing needs the extension to be registered to work.
@immutable
class BuTokens extends ThemeExtension<BuTokens> {
  const BuTokens({
    required this.bg,
    required this.panel,
    required this.panel2,
    required this.raised,
    required this.line,
    required this.hairline,
    required this.muted,
    required this.soft,
    required this.ink,
    required this.orange,
    required this.orangeSoft,
    required this.orangeText,
    required this.orangeWash,
    required this.onOrange,
    required this.green,
    required this.amber,
    required this.red,
    required this.bar,
  });

  /// The page behind everything (the prototype's `--canvas`).
  final Color bg;

  /// Cards, inputs, sheets (`--surface`).
  final Color panel;

  /// A step above [panel]: a pressed row, an icon tile, an unselected chip's fill (`--surface-2`).
  final Color panel2;

  /// The most raised surface: a toggle's track, the selected segment (`--surface-3`).
  final Color raised;

  /// Dividers and the outline of inputs and secondary buttons (`--line`).
  final Color line;

  /// The edge of a card. In this design it is the same as [line]: cards are outlined, not shadowed.
  final Color hairline;

  /// Secondary text, captions, unselected icons (`--muted`).
  final Color muted;

  /// Body text on a card, labels (`--soft-copy`).
  final Color soft;

  /// Headings and primary text (`--ink`).
  final Color ink;

  /// The brand orange (`--brand`).
  final Color orange;

  /// The orange for text links and small marks (`--brand-soft`): lighter than the brand on a dark page, deeper on a light one.
  final Color orangeSoft;

  /// The orange when it is words or a small icon rather than a fill. The brand itself on dark; a deeper orange on light, where the brand is too
  /// pale to read (2.9 : 1 on white).
  final Color orangeText;

  /// The orange at 14%: the fill of a selected or highlighted thing (`--brand-wash`).
  final Color orangeWash;

  /// Text and icons on the orange. The design puts near-black on its orange (about 7 : 1), not white (about 2.9 : 1).
  final Color onOrange;

  final Color green;

  /// The design has no amber; this is the vendor app's, so the two apps warn in the same colour (a payment waiting, a hold about to lapse).
  final Color amber;

  /// Errors and destructive actions (`--danger`).
  final Color red;

  /// The bottom bar and the top bar: the canvas at 94%, so a page can be seen faintly behind it (`--elevated`).
  final Color bar;

  /// The dark look.
  static const BuTokens dark = BuTokens(
    bg: Color(0xFF090909),
    panel: Color(0xFF131313),
    panel2: Color(0xFF1C1C1C),
    raised: Color(0xFF262626),
    line: Color(0xFF2A2A2A),
    hairline: Color(0xFF2A2A2A),
    muted: Color(0xFF959595),
    soft: Color(0xFFD7D7D7),
    ink: Color(0xFFF7F7F5),
    orange: Color(0xFFFF6A00),
    orangeSoft: Color(0xFFFF8A33),
    orangeText: Color(0xFFFF6A00),
    orangeWash: Color(0x24FF6A00),
    onOrange: Color(0xFF080808),
    green: Color(0xFF47C987),
    amber: Color(0xFFFFB258),
    red: Color(0xFFFF5151),
    bar: Color(0xF00C0C0C),
  );

  /// The light look of the prototype (`[data-theme="light"]`).
  static const BuTokens light = BuTokens(
    bg: Color(0xFFF7F7F5),
    panel: Color(0xFFFFFFFF),
    panel2: Color(0xFFF0F0ED),
    raised: Color(0xFFE7E7E3),
    line: Color(0xFFDEDED9),
    hairline: Color(0xFFDEDED9),
    muted: Color(0xFF626262),
    soft: Color(0xFF424242),
    ink: Color(0xFF161616),
    orange: Color(0xFFFF6A00),
    // The brand orange is the same in both looks (buttons, selected chips). The prototype also reuses its bright orange, green and red for words,
    // which cannot be read on white, so here the ones used for words are deeper shades: every one is at least 4.5 : 1 on the light surfaces.
    orangeSoft: Color(0xFFAD4400),
    orangeText: Color(0xFFAD4400),
    orangeWash: Color(0x24FF6A00),
    onOrange: Color(0xFF080808),
    green: Color(0xFF17704A),
    amber: Color(0xFF8C5000),
    red: Color(0xFFC22626),
    bar: Color(0xF0FFFFFF),
  );

  @override
  BuTokens copyWith({
    Color? bg,
    Color? panel,
    Color? panel2,
    Color? raised,
    Color? line,
    Color? hairline,
    Color? muted,
    Color? soft,
    Color? ink,
    Color? orange,
    Color? orangeSoft,
    Color? orangeText,
    Color? orangeWash,
    Color? onOrange,
    Color? green,
    Color? amber,
    Color? red,
    Color? bar,
  }) =>
      BuTokens(
        bg: bg ?? this.bg,
        panel: panel ?? this.panel,
        panel2: panel2 ?? this.panel2,
        raised: raised ?? this.raised,
        line: line ?? this.line,
        hairline: hairline ?? this.hairline,
        muted: muted ?? this.muted,
        soft: soft ?? this.soft,
        ink: ink ?? this.ink,
        orange: orange ?? this.orange,
        orangeSoft: orangeSoft ?? this.orangeSoft,
        orangeText: orangeText ?? this.orangeText,
        orangeWash: orangeWash ?? this.orangeWash,
        onOrange: onOrange ?? this.onOrange,
        green: green ?? this.green,
        amber: amber ?? this.amber,
        red: red ?? this.red,
        bar: bar ?? this.bar,
      );

  @override
  BuTokens lerp(ThemeExtension<BuTokens>? other, double t) {
    if (other is! BuTokens) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return BuTokens(
      bg: mix(bg, other.bg),
      panel: mix(panel, other.panel),
      panel2: mix(panel2, other.panel2),
      raised: mix(raised, other.raised),
      line: mix(line, other.line),
      hairline: mix(hairline, other.hairline),
      muted: mix(muted, other.muted),
      soft: mix(soft, other.soft),
      ink: mix(ink, other.ink),
      orange: mix(orange, other.orange),
      orangeSoft: mix(orangeSoft, other.orangeSoft),
      orangeText: mix(orangeText, other.orangeText),
      orangeWash: mix(orangeWash, other.orangeWash),
      onOrange: mix(onOrange, other.onOrange),
      green: mix(green, other.green),
      amber: mix(amber, other.amber),
      red: mix(red, other.red),
      bar: mix(bar, other.bar),
    );
  }
}

extension BuContext on BuildContext {
  /// The design tokens in force here. Falls back to the dark ones under a plain `ThemeData`.
  BuTokens get bu => Theme.of(this).extension<BuTokens>() ?? BuTokens.dark;
}

/// Corner radii, in logical pixels (the prototype's most used: 13 for buttons and inputs, 16 for cards, 99 for pills, 23 for sheets).
abstract final class BuRadius {
  /// Cards and list groups.
  static const double card = 16;

  /// The big card at the top of a screen (a night, a booking).
  static const double hero = 20;

  /// Inputs and buttons.
  static const double control = 13;

  /// Icon tiles inside a row, small chips.
  static const double tile = 12;

  /// Pills, chips, avatars' rings.
  static const double pill = 99;

  /// Bottom sheets and dialogs.
  static const double sheet = 23;
}

/// Spacing, in logical pixels. Screens keep an 18-point side margin, as the prototype does.
abstract final class BuSpace {
  static const double page = 18;
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
}
