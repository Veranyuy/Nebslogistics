import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kLine),
    ),
    child: child,
  );
}

/// The green "NEBS T" mark: a rounded square with the letter N.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: kGreen,
      borderRadius: BorderRadius.circular(size * 0.29),
    ),
    child: Text(
      'N',
      style: TextStyle(
        fontSize: size * 0.47,
        fontWeight: FontWeight.w800,
        color: Colors.white,
        height: 1,
      ),
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.height = 50,
    this.color = kGreen,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: onTap == null ? kLine : color,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 18,
                color: onTap == null ? kMuted : Colors.white,
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: onTap == null ? kMuted : Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class OutlineButton extends StatelessWidget {
  const OutlineButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.height = 50,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) => Material(
    color: kSurface,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          border: Border.all(color: kLine),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: kInk),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: kInk,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class CircleBack extends StatelessWidget {
  const CircleBack({super.key, required this.onTap, this.onImage = false});
  final VoidCallback onTap;
  final bool onImage;

  @override
  Widget build(BuildContext context) => Material(
    color: onImage ? Colors.white.withValues(alpha: 0.94) : Colors.transparent,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: const SizedBox(
        width: 36,
        height: 36,
        child: Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: kInk),
      ),
    ),
  );
}

class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.sub,
    this.onBack,
    this.trailing,
  });
  final String title;
  final String? sub;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(onBack == null ? 16 : 10, 12, 16, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (onBack != null) CircleBack(onTap: onBack!),
        if (onBack != null) const SizedBox(width: 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: kInk,
                  height: 1.25,
                ),
              ),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(sub!, style: kSmall),
              ],
            ],
          ),
        ),
        trailing ?? const SizedBox.shrink(),
      ],
    ),
  );
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.leading});
  final String text;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 7)],
        Text(text, style: kLabel),
      ],
    ),
  );
}

class CapsLabel extends StatelessWidget {
  const CapsLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: kCaps);
}

class InputShell extends StatelessWidget {
  const InputShell({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: kLine),
    ),
    child: child,
  );
}

class ZoneDropdown extends StatelessWidget {
  const ZoneDropdown({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => InputShell(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          color: kMuted,
          size: 20,
        ),
        style: kBody,
        borderRadius: BorderRadius.circular(14),
        items: limbeZones
            .map(
              (z) => DropdownMenuItem(
                value: z.id,
                child: Text(
                  '${z.name} — ${xaf(z.fee)} delivery',
                  style: const TextStyle(fontSize: 12.5, color: kInk),
                ),
              ),
            )
            .toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    ),
  );
}

class StateTag extends StatelessWidget {
  const StateTag(this.order, {super.key});
  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = order.isCancelled
        ? ('Cancelled', const Color(0xFFFDECEC), kRed)
        : order.isDelivered
        ? ('Delivered', kCard, kMuted)
        : (order.status.label, kGreenSoft, kGreenDeep);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class CartBar extends StatelessWidget {
  const CartBar({
    super.key,
    required this.count,
    required this.total,
    required this.onTap,
  });
  final int count;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
    child: Material(
      color: kGreen,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                '$count Item${count > 1 ? 's' : ''} • ${xaf(total)}',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              const Text(
                'View Cart',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 17,
                color: Colors.white,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.current, required this.onSelect});
  final AppScreen current;
  final ValueChanged<AppScreen> onSelect;

  static const _items = [
    (AppScreen.home, 'Home', Icons.home_rounded),
    (AppScreen.vendor, 'Explore', Icons.travel_explore_rounded),
    (AppScreen.orders, 'Orders', Icons.receipt_long_rounded),
    (AppScreen.rider, 'Assistant', Icons.support_agent_rounded),
  ];

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: kSurface,
      border: Border(top: BorderSide(color: kLine)),
    ),
    padding: const EdgeInsets.only(top: 2, bottom: 2),
    child: Row(
      children: _items.map((item) {
        final active = current == item.$1;
        return Expanded(
          child: InkWell(
            onTap: () => onSelect(item.$1),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.$3,
                    size: 21,
                    color: active ? kBrand : kMuted,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.$2,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? kGreenDeep : kMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    ),
  );
}
