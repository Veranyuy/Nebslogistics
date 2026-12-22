import 'package:flutter/material.dart';

/// NEBS T palette, taken from the six-screen showcase.
const kGreen = Color(0xFF15803D); // primary fills: buttons, pills, bars
const kBrand = Color(0xFF16A34A); // bright green accent: icons, dots
const kGreenDeep = Color(0xFF166534); // green text on light green
const kGreenSoft = Color(0xFFE7F8EE);
const kAuraMint = Color(0xFFE6F9EE);
const kAuraWash = Color(0xFFF0FDF4);
const kAuraBase = Color(0xFFF8FAFC);
const kInk = Color(0xFF1E293B);
const kInkDark = Color(0xFF0F172A);
const kMuted = Color(0xFF5B6B7C);
const kBg = Color(0xFFF1F5F9);
const kSurface = Color(0xFFFFFFFF);
const kCard = Color(0xFFF8FAFC);
const kLine = Color(0xFFE2E8F0);
const kRed = Color(0xFFB42318);

const kTitle = TextStyle(
  fontSize: 21,
  fontWeight: FontWeight.w700,
  height: 1.25,
  color: kInk,
  letterSpacing: -0.3,
);
const kHello = TextStyle(
  fontSize: 26,
  fontWeight: FontWeight.w800,
  height: 1.15,
  color: kInk,
  letterSpacing: -0.8,
);
const kLabel = TextStyle(
  fontSize: 12.5,
  fontWeight: FontWeight.w600,
  color: kInk,
);
const kBody = TextStyle(fontSize: 13, color: kInk, height: 1.4);
const kSmall = TextStyle(fontSize: 11.5, color: kMuted, height: 1.35);
const kCaps = TextStyle(
  fontSize: 9.5,
  fontWeight: FontWeight.w800,
  color: kMuted,
  letterSpacing: 0.6,
);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(
      seedColor: kGreen,
      primary: kGreen,
      surface: kSurface,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: kSurface,
    textTheme: base.textTheme.apply(bodyColor: kInk, displayColor: kInk),
    splashFactory: InkSparkle.splashFactory,
  );
}
