import 'dart:ui';
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

// ── GlassBottomNavBar ───────────────────────────────────────────────────
/// The bottom bar, in the look of the prototype: a flat bar the width of the screen, the canvas at 94% over a blur, a one-pixel line on top, an icon
/// over a 12-point label for each page, the current page in the brand orange, and a "Create" button as a small orange tile. (The class keeps its old
/// name and keys, so the shell and its tests do not change.)
class GlassBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<GlassNavItem> items;

  const GlassBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    final bottom = MediaQuery.of(context).padding.bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: EdgeInsets.fromLTRB(BuSpace.m, BuSpace.s, BuSpace.m, bottom > 10 ? bottom : 10),
          decoration: BoxDecoration(color: bu.bar, border: Border(top: BorderSide(color: bu.line))),
          child: SizedBox(
            height: 54,
            child: Row(
              children: List.generate(items.length, (i) {
                return _GlassNavItemWidget(
                  item: items[i],
                  isSelected: i == currentIndex,
                  onTap: () => onTap(i),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassNavItemWidget extends StatelessWidget {
  final GlassNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _GlassNavItemWidget({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bu = context.bu;
    if (item.isAction) {
      return Expanded(
        child: Semantics(
          button: true,
          label: item.label,
          child: GestureDetector(
            key: Key('nav-${item.label.toLowerCase()}'),
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Center(
              child: Container(
                width: 42,
                height: 32,
                decoration: BoxDecoration(
                  color: bu.orange,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: [BoxShadow(color: bu.orange.withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 7))],
                ),
                child: Icon(item.icon, color: bu.onOrange, size: 22),
              ),
            ),
          ),
        ),
      );
    }
    final color = isSelected ? bu.orangeText : bu.muted;
    return Expanded(
      child: GestureDetector(
        key: Key('nav-${item.label.toLowerCase()}'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: item.badge > 0,
              backgroundColor: bu.orange,
              textColor: bu.onOrange,
              label: Text(item.badge > 99 ? '99+' : '${item.badge}', key: Key('nav-badge-${item.label.toLowerCase()}')),
              child: Icon(isSelected ? item.activeIcon : item.icon, color: color, size: 24),
            ),
            const SizedBox(height: 3),
            Text(item.label, style: TextStyle(color: color, fontSize: 12, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500), maxLines: 1),
          ],
        ),
      ),
    );
  }
}

class GlassNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// A number shown on the icon (unread messages); nothing when 0.
  final int badge;

  /// A button that does something instead of showing a page (Create): drawn as a filled orange circle and never selected.
  final bool isAction;
  const GlassNavItem(
      {required this.icon,
      required this.activeIcon,
      required this.label,
      this.badge = 0,
      this.isAction = false});
}
