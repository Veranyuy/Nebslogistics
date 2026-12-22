import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';

/// Soft mint tints used only by the launch animation.
const _kMintSoft = Color(0xFFDCFCE7);
const _kMintAura = Color(0xFFECFDF5);

/// Shows the launch animation once on top of [child], then hands off to it.
///
/// Set [enabled] to false for direct launches (deep links, tracking routes,
/// `?screen=` links) so those never wait for the splash. When the system asks
/// for reduced motion, the splash is skipped too.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  /// Total launch animation length. All phases are fractions of this.
  static const Duration duration = Duration(milliseconds: 2700);

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SplashGate.duration,
  );
  bool _decided = false;
  bool _skip = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!widget.enabled || reduceMotion) {
      _skip = true;
      return;
    }
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_skip) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            child!,
            if (t < 1.0)
              IgnorePointer(
                child: Material(
                  type: MaterialType.transparency,
                  child: ExcludeSemantics(child: _SplashOverlay(progress: t)),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One coordinated timeline driven by [SplashGate]'s single controller:
/// 1. 0.00-0.22 surface wash
/// 2. 0.08-0.42 mark halves slide in and lock together
/// 3. 0.38-0.60 glow settle on the locked emblem
/// 4. 0.42-0.68 brand lockup
/// 5. 0.72-0.86 mark and brand fade away first
/// 6. 0.86-1.00 backdrop lifts off Home, so no splash text sits on Home
class _SplashOverlay extends StatelessWidget {
  const _SplashOverlay({required this.progress});
  final double progress;

  static double _phase(double t, double begin, double end, Curve curve) {
    final local = ((t - begin) / (end - begin)).clamp(0.0, 1.0).toDouble();
    return curve.transform(local);
  }

  @override
  Widget build(BuildContext context) {
    // The mint aura is already visible on the first frame, so the launch
    // never starts on a near-white frame.
    final wash =
        0.35 + 0.65 * _phase(progress, 0.00, 0.22, Curves.easeOutCubic);
    final converge = _phase(progress, 0.08, 0.42, Curves.easeOutCubic);
    final lock = _phase(progress, 0.38, 0.60, Curves.easeOutCubic);
    final lockup = _phase(progress, 0.42, 0.68, Curves.easeOutQuart);
    // Content fades out first, then the opaque backdrop lifts to show Home.
    final contentExit = _phase(progress, 0.72, 0.86, Curves.easeInCubic);
    final exit = _phase(progress, 0.86, 1.00, Curves.easeInOutCubic);
    final content = 1.0 - contentExit;
    // A single soft pulse peaks mid-lock and settles back to rest.
    final glow = lock <= 0 || lock >= 1
        ? 0.0
        : (lock < 0.5 ? lock * 2 : (1 - lock) * 2);

    return Opacity(
      opacity: 1.0 - exit,
      child: Transform.translate(
        offset: Offset(0, -32 * exit),
        child: Transform.scale(
          scale: 1.0 + 0.04 * exit,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _SplashBackdrop(wash: wash, exit: exit),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: content,
                      child: Transform.translate(
                        offset: Offset(0, -14 * contentExit),
                        child: _SplitMark(
                          converge: converge,
                          glow: glow,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Opacity(
                      opacity: lockup * content,
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - lockup) - 14 * contentExit),
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'NEBS T',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: kGreenDeep,
                                letterSpacing: -0.6,
                                height: 1.1,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              appTagline,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: kMuted,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The green "NEBS T" mark built from two halves that slide in from
/// opposite sides, lock together, then glow and settle.
class _SplitMark extends StatelessWidget {
  const _SplitMark({required this.converge, required this.glow});

  /// 0 = halves are outside the frame, 1 = halves are locked together.
  final double converge;

  /// 0..1 soft pulse that peaks right after the halves lock.
  final double glow;

  static const double size = 86;

  @override
  Widget build(BuildContext context) {
    // Travel plus a 4px seam gap that closes as the halves meet.
    final travel = 122.0 * (1 - converge);
    final angle = 0.22 * (1 - converge);
    final scale = 0.92 + 0.08 * converge + 0.04 * glow;
    const box = size + 150;

    return SizedBox(
      width: box,
      height: box,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Emerald aura behind the mark. It grows with the lock pulse.
          Container(
            width: size + 64 + 26 * glow,
            height: size + 64 + 26 * glow,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  kBrand.withValues(alpha: 0.18 + 0.24 * glow + 0.06 * converge),
                  kBrand.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          Transform.scale(
            scale: scale,
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Left half comes in from the left.
                  Transform.translate(
                    offset: Offset(-travel, 0),
                    child: Transform.rotate(
                      angle: -angle,
                      child: const _HalfMark(left: true),
                    ),
                  ),
                  // Right half comes in from the right.
                  Transform.translate(
                    offset: Offset(travel, 0),
                    child: Transform.rotate(
                      angle: angle,
                      child: const _HalfMark(left: false),
                    ),
                  ),
                  // White seam flash where the halves lock together.
                  Positioned(
                    left: size / 2 - 1.25,
                    top: 8,
                    child: Opacity(
                      opacity: glow,
                      child: Container(
                        width: 2.5,
                        height: size - 16,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: [
                            BoxShadow(
                              color: _kMintSoft.withValues(alpha: 0.95),
                              blurRadius: 12,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One half of the rounded green mark, clipped through the middle.
class _HalfMark extends StatelessWidget {
  const _HalfMark({required this.left});
  final bool left;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _HalfClipper(left: left),
    child: SizedBox(
      width: _SplitMark.size,
      height: _SplitMark.size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: kGreen,
          borderRadius: BorderRadius.circular(_SplitMark.size * 0.29),
          boxShadow: [
            BoxShadow(
              color: kBrand.withValues(alpha: 0.26),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Center(
          child: Text(
            'N',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: _SplitMark.size * 0.47,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1,
            ),
          ),
        ),
      ),
    ),
  );
}

class _HalfClipper extends CustomClipper<Path> {
  const _HalfClipper({required this.left});
  final bool left;

  @override
  Path getClip(Size size) => Path()..addRect(
    left
        ? Rect.fromLTWH(0, 0, size.width / 2, size.height)
        : Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height),
  );

  @override
  bool shouldReclip(covariant _HalfClipper oldClipper) =>
      oldClipper.left != left;
}

/// Full-bleed emerald and mint aura, matching the Home screen palette.
class _SplashBackdrop extends StatelessWidget {
  const _SplashBackdrop({required this.wash, required this.exit});
  final double wash;
  final double exit;

  @override
  Widget build(BuildContext context) {
    // The aura settles during the surface wash and rises on exit.
    final glow = 0.84 + 0.16 * wash;
    final wave = 400 + 340 * exit;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.32, 0.62, 1.0],
          colors: [kAuraMint, kAuraWash, kAuraBase, kSurface],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: FractionalTranslation(
              translation: const Offset(-0.35, -0.35),
              child: SizedBox(
                width: 320 * glow,
                height: 320 * glow,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        kBrand.withValues(alpha: 0.14 * wash),
                        kBrand.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: FractionalTranslation(
              translation: const Offset(0.35, -0.35),
              child: SizedBox(
                width: 300 * glow,
                height: 300 * glow,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _kMintSoft.withValues(alpha: 0.22 * wash),
                        _kMintSoft.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: wave,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.9,
                    colors: [
                      _kMintAura.withValues(alpha: 0.95),
                      _kMintAura.withValues(alpha: 0),
                    ],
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
