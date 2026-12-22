import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';

/// Soft luminous mint/emerald glow behind the app, fading to crisp white.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.32, 0.62, 1.0],
              colors: [kAuraMint, kAuraWash, kAuraBase, kSurface],
            ),
          ),
        ),
        Positioned(
          top: -90,
          left: -70,
          child: _Glow(size: 280, color: kBrand.withValues(alpha: 0.10)),
        ),
        Positioned(
          top: -70,
          right: -90,
          child: _Glow(
            size: 260,
            color: const Color(0xFF86EFAC).withValues(alpha: 0.16),
          ),
        ),
        Positioned(
          left: -80,
          right: -80,
          bottom: -150,
          height: 380,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  kAuraMint.withValues(alpha: 0.95),
                  kAuraMint.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
    ),
  );
}

/// Small emerald dot that gently pulses to show live activity.
class PulsingDot extends StatefulWidget {
  const PulsingDot({super.key, this.size = 7, this.color = kBrand});
  final double size;
  final Color color;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);
  late final Animation<double> _opacity = Tween(
    begin: 0.55,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  late final Animation<double> _glow = Tween(
    begin: 0.18,
    end: 0.5,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: AnimatedBuilder(
      animation: _glow,
      builder: (_, _) => Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: _glow.value),
              blurRadius: widget.size * 1.4,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    ),
  );
}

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

/// Inline red note used when the present-location lookup fails.
class LocationErrorNote extends StatelessWidget {
  const LocationErrorNote({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFDECEC),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: kRed.withValues(alpha: 0.20)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.error_outline_rounded, size: 15, color: kRed),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: kRed,
              height: 1.35,
            ),
          ),
        ),
      ],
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
  const ZoneDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.zones = limbeZones,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final List<Zone> zones;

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
        items: (zones.isEmpty ? limbeZones : zones)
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (order.isLive) ...[
            const PulsingDot(size: 6),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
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
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: 0.30),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: kGreen,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 54,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.shopping_bag_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'View cart',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$count item${count > 1 ? 's' : ''} • ${xaf(total)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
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
      ),
    ),
  );
}

/// Title row for a content section, with an optional link on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: kInkDark,
            letterSpacing: -0.3,
          ),
        ),
      ),
      if (action != null && onAction != null)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAction,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                action!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: kGreenDeep,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right_rounded,
                size: 17,
                color: kGreenDeep,
              ),
            ],
          ),
        ),
    ],
  );
}

/// Emerald minus / quantity / plus control used by the item and cart sheets.
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.qty,
    required this.onMinus,
    required this.onPlus,
    this.allowRemove = false,
  });
  final int qty;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final bool allowRemove;

  @override
  Widget build(BuildContext context) {
    final canMinus = allowRemove || qty > 1;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: allowRemove && qty <= 1
                ? 'Remove item'
                : 'Decrease quantity',
            child: Material(
              color: canMinus ? kGreenSoft : kCard,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: canMinus ? onMinus : null,
                child: SizedBox(
                  width: 30,
                  height: 30,
                  child: Icon(
                    allowRemove && qty <= 1
                        ? Icons.delete_outline_rounded
                        : Icons.remove_rounded,
                    size: 16,
                    color: canMinus ? kGreenDeep : kLine,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Center(
              child: Text(
                '$qty',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Increase quantity',
            child: Material(
              color: kGreen,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPlus,
                child: const SizedBox(
                  width: 30,
                  height: 30,
                  child: Icon(
                    Icons.add_rounded,
                    size: 17,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Height of the frosted bottom bar. Screens add this much bottom space so
/// their last content can scroll above the bar.
const kBottomNavHeight = 92.0;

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
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      boxShadow: [
        BoxShadow(
          color: kBrand.withValues(alpha: 0.18),
          blurRadius: 26,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.08),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.88),
                Colors.white.withValues(alpha: 0.70),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.95),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            child: Row(
              children: _items.map((item) {
                final active = current == item.$1;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => onSelect(item.$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            width: 50,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active
                                  ? kBrand.withValues(alpha: 0.14)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: active
                                    ? kBrand.withValues(alpha: 0.28)
                                    : Colors.transparent,
                              ),
                              boxShadow: active
                                  ? [
                                      BoxShadow(
                                        color: kBrand.withValues(alpha: 0.18),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: AnimatedScale(
                              scale: active ? 1.0 : 0.94,
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutBack,
                              child: Icon(
                                item.$3,
                                size: 20,
                                color: active ? kBrand : kMuted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.$2,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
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
          ),
        ),
      ),
    ),
  );
}
