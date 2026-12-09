import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:ionicons/ionicons.dart';

import '../../theme/app_theme.dart';
import '../theme/app_tokens.dart';

// The BottlesUp customer app's component kit: the small, reusable pieces the screens are built from, in the look of the app's web prototype
// (near-black canvas, outlined panels, one orange, "eyebrow" labels over large headings, icon tiles, soft status pills). Screens use these instead of
// drawing their own boxes, so every screen moves together when the design moves. Colours come from `context.bu` (see app_tokens.dart); nothing here
// is hard-coded to a screen.

/// The small orange capitals above a heading: "TONIGHT", "YOUR TABLE", "TICKETS".
class BuEyebrow extends StatelessWidget {
  const BuEyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: color ?? context.bu.orangeText,
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.45,
        height: 1.4,
      ),
    );
  }
}

/// The top of a screen: an eyebrow, a large heading, and an optional line of explanation. Reads as one heading to a screen reader.
class BuPageHeader extends StatelessWidget {
  const BuPageHeader({super.key, required this.title, this.eyebrow, this.intro, this.trailing});

  final String title;
  final String? eyebrow;
  final String? intro;

  /// Something at the right of the heading, for example a "Share" button.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow != null) ...[BuEyebrow(eyebrow!), const SizedBox(height: 4)],
                  Semantics(header: true, child: Text(title, style: text.displayMedium)),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        if (intro != null) ...[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(intro!, style: text.bodyMedium?.copyWith(color: context.bu.muted)),
          ),
        ],
      ],
    );
  }
}

/// A section's heading inside a screen: an eyebrow, a title, and an optional "See all" at the right.
class BuSectionHeader extends StatelessWidget {
  const BuSectionHeader({super.key, required this.title, this.eyebrow, this.actionLabel, this.onAction});

  final String title;
  final String? eyebrow;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[BuEyebrow(eyebrow!), const SizedBox(height: 4)],
              Semantics(header: true, child: Text(title, style: text.titleLarge)),
            ],
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(minimumSize: const Size(48, 40), padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: Text(actionLabel!, style: text.labelMedium?.copyWith(color: context.bu.orangeSoft)),
          ),
      ],
    );
  }
}

/// A card: the design's panel with its one-pixel outline (the prototype outlines its cards and does not shadow them). Tappable when [onTap] is
/// given, with the press feedback a card should have.
class BuCard extends StatelessWidget {
  const BuCard({super.key, required this.child, this.padding = const EdgeInsets.all(BuSpace.l), this.onTap, this.highlight = false, this.accent, this.margin});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// An orange wash and edge: the thing that wants a look (tonight's booking, a featured card), like the prototype's night card.
  final bool highlight;

  /// A colour other than orange for that wash and edge (a red one for a payment that failed). Giving one highlights the card.
  final Color? accent;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    final radius = BorderRadius.circular(BuRadius.card);
    final lit = highlight || accent != null;
    final glow = accent ?? bu.orange;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: lit ? LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [glow.withValues(alpha: 0.14), glow.withValues(alpha: 0.03)]) : null,
        color: lit ? null : bu.panel,
        border: Border.all(color: lit ? glow.withValues(alpha: 0.28) : bu.hairline),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// A rounded tile holding an icon: the left edge of a list row (the prototype's night-card icon).
class BuIconTile extends StatelessWidget {
  const BuIconTile({super.key, required this.icon, this.size = 40, this.color, this.background});

  final IconData icon;
  final double size;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background ?? bu.orangeWash, borderRadius: BorderRadius.circular(BuRadius.tile)),
      child: Icon(icon, size: size * 0.5, color: color ?? bu.orangeText),
    );
  }
}

/// One row of a list: an icon tile, a title, a line under it, and something at the right (a count, a status, or by default a chevron).
/// A whole row is one tap target and reads as one item to a screen reader.
class BuListRow extends StatelessWidget {
  const BuListRow({super.key, required this.title, this.subtitle, this.icon, this.leading, this.trailing, this.onTap, this.showChevron = true, this.maxSubtitleLines = 2});

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// Replaces the icon tile (for a row that has a photo or an initials disc).
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final int maxSubtitleLines;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    final text = Theme.of(context).textTheme;
    final lead = leading ?? (icon == null ? null : BuIconTile(icon: icon!));
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: BuSpace.l, vertical: BuSpace.m),
          child: Row(
            children: [
              if (lead != null) ...[lead, const SizedBox(width: BuSpace.m)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium?.copyWith(fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!, style: text.bodySmall?.copyWith(color: bu.muted), maxLines: maxSubtitleLines, overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: BuSpace.s), trailing!],
              if (showChevron && onTap != null) ...[const SizedBox(width: BuSpace.xs), Icon(Ionicons.chevron_forward, size: 16, color: bu.muted)],
            ],
          ),
        ),
      ),
    );
  }
}

/// The kinds of status a pill can show. Colour is never the only signal: the pill always carries a word.
enum BuTone { neutral, good, attention, bad, brand }

Color _toneColor(BuTokens bu, BuTone tone) => switch (tone) {
  BuTone.neutral => bu.muted,
  BuTone.good => bu.green,
  BuTone.attention => bu.amber,
  BuTone.bad => bu.red,
  BuTone.brand => bu.orangeText,
};

/// A small word in a soft outline: "Confirmed", "Awaiting payment", "Refunded".
class BuStatusPill extends StatelessWidget {
  const BuStatusPill(this.label, {super.key, this.tone = BuTone.neutral});

  final String label;
  final BuTone tone;

  @override
  Widget build(BuildContext context) {
    final color = _toneColor(context.bu, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(BuRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700, letterSpacing: 0.2)),
    );
  }
}

/// A count shown at the right of a row: "3" in a soft disc. The tone says what the number means: brand (the default, orange), attention (amber: a
/// number that needs a person), good, bad, or neutral (a plain count that asks nothing of anyone).
class BuCountBadge extends StatelessWidget {
  const BuCountBadge(this.count, {super.key, this.tone = BuTone.brand});

  final int count;
  final BuTone tone;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    final color = _toneColor(bu, tone);
    return Semantics(
      label: '$count',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(color: tone == BuTone.neutral ? bu.panel2 : color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(BuRadius.pill)),
        // Centred but shrink-wrapped: a Container with an `alignment` would fill all the width a column offers it.
        child: Center(widthFactor: 1, heightFactor: 1, child: Text('$count', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color))),
      ),
    );
  }
}

/// A group of rows in one card with a one-pixel line between them (the prototype's settings list).
class BuListCard extends StatelessWidget {
  const BuListCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    return BuCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) Divider(height: 1, thickness: 1, color: bu.line), children[i]],
        ],
      ),
    );
  }
}

/// The page background: the canvas with the prototype's two soft orange glows (top-left, bottom-right). Put it behind a whole screen (sign-in, the
/// launch screen); it paints only, so it never takes a tap.
class BuBackdrop extends StatelessWidget {
  const BuBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    return DecoratedBox(
      decoration: BoxDecoration(color: bu.bg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(-0.8, -1.0), radius: 0.9, colors: [bu.orange.withValues(alpha: 0.13), bu.orange.withValues(alpha: 0)]),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(0.9, 1.0), radius: 0.8, colors: [bu.orange.withValues(alpha: 0.08), bu.orange.withValues(alpha: 0)]),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// The big card at the top of a screen: an eyebrow, a headline, a line under it, and something at the right. The orange wash and edge of the
/// prototype's night card, larger, so it is the first thing the eye finds.
class BuHeroCard extends StatelessWidget {
  const BuHeroCard({super.key, required this.title, this.eyebrow, this.subtitle, this.trailing, this.onTap});

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    final text = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(BuRadius.hero);
    // Its own item for a screen reader: the headline, the line under it and what is at the right are read together.
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: bu.orange.withValues(alpha: 0.25)),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bu.orangeWash, bu.orange.withValues(alpha: 0.03)]),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(BuSpace.xl),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (eyebrow != null) ...[BuEyebrow(eyebrow!), const SizedBox(height: BuSpace.s)],
                        Text(title, style: text.headlineLarge),
                        if (subtitle != null) ...[const SizedBox(height: BuSpace.s), Text(subtitle!, style: text.bodyMedium?.copyWith(color: bu.soft))],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[const SizedBox(width: BuSpace.l), trailing!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The official wordmark: the champagne bottle and "BottlesUp", in the prototype's own artwork (white letters on the dark look, black on the light).
/// The pictures are bundled (`assets/brand/`), so it shows offline and from the first frame; if one cannot be read, the name is drawn in text.
class BuWordmark extends StatelessWidget {
  const BuWordmark({super.key, this.height = 44});

  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'BottlesUp',
      image: true,
      child: Image.asset(
        dark ? 'assets/brand/wordmark_dark.png' : 'assets/brand/wordmark_light.png',
        height: height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => Text('BottlesUp', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: context.bu.orange)),
      ),
    );
  }
}

/// The name alone, without the small bottle of [BuWordmark]: for under a bottle that is already there (the launch screen).
class BuWordmarkText extends StatelessWidget {
  const BuWordmarkText({super.key, this.height = 36});

  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SvgPicture.asset(
      dark ? 'assets/brand/wordmark_text_dark.svg' : 'assets/brand/wordmark_text_light.svg',
      height: height,
      width: height * 115.808 / 27.72,
      semanticsLabel: 'BottlesUp',
    );
  }
}

/// A page that is dark whatever the phone is set to: a photo, a story, a reel or a flyer looked at on black. Everything inside takes the dark theme,
/// so buttons and words do not turn black on black on a phone set to light.
class BuAlwaysDark extends StatelessWidget {
  const BuAlwaysDark({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.statusBar(Brightness.dark),
        child: Theme(data: AppTheme.darkTheme, child: child),
      );
}

/// The orange-to-purple ring around a person's picture, with a gap the colour of the page.
class BuRing extends StatelessWidget {
  const BuRing({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bu.orange, const Color(0xFF8D2AFF)])),
      // Drawn over the picture, so the gap to the ring stays.
      child: Container(foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: bu.bg, width: 3)), child: child),
    );
  }
}
