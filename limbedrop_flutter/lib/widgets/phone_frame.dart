import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Centres the app in a phone-sized frame on wide screens, and fills the
/// screen on phones.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth > 540;
      return ColoredBox(
        color: kBg,
        child: Center(
          child: Container(
            width: wide ? 402 : constraints.maxWidth,
            height: wide
                ? math.min(constraints.maxHeight - 32, 880)
                : constraints.maxHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.circular(wide ? 24 : 0),
              boxShadow: wide
                  ? [
                      BoxShadow(
                        color: kInk.withValues(alpha: 0.12),
                        blurRadius: 36,
                        offset: const Offset(0, 12),
                      ),
                    ]
                  : null,
            ),
            child: child,
          ),
        ),
      );
    },
  );
}
