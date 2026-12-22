import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/phone_frame.dart';

/// Which form the [AuthView] shows.
enum AuthMode { signIn, signUp }

/// Opens the Sign In screen on top of the current screen. Guests can close it
/// and keep browsing. Works in local demo mode and in live mode.
void openAuthScreen(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (routeContext) => PhoneFrame(
        child: AuthView(
          onBack: () => Navigator.of(routeContext).pop(),
          onDone: () => Navigator.of(routeContext).pop(),
        ),
      ),
    ),
  );
}

/// The NEBS T Sign In ("Welcome Back") and Sign Up ("Create Something New")
/// screens.
///
/// Auth stays optional: the close button lets a guest go back to the app.
/// Only Rider Console actions need a sign-in, so this view is also the gate
/// shown on the Assistant tab.
class AuthView extends StatefulWidget {
  const AuthView({super.key, this.onBack, this.onDone});

  /// Leaves the screen without signing in. The close button uses it on Sign In.
  final VoidCallback? onBack;

  /// Called after a successful sign-in or sign-up when this view is a pushed
  /// route. The rider console gate leaves it null and rebuilds instead.
  final VoidCallback? onDone;

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  AuthMode _mode = AuthMode.signIn;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _error;
  String? _notice;

  bool get _isSignUp => _mode == AuthMode.signUp;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _switchMode(AuthMode mode) {
    if (_busy || mode == _mode) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _error = null;
      _notice = null;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    String? problem;
    if (_isSignUp && _name.text.trim().isEmpty) {
      problem = 'Enter your full name.';
    } else if (email.isEmpty || !email.contains('@')) {
      problem = 'Enter a valid email address.';
    } else if (password.length < 6) {
      problem = 'Use at least 6 characters for the password.';
    } else if (_isSignUp && password != _confirm.text) {
      problem = 'The passwords do not match.';
    }
    if (problem != null) {
      setState(() {
        _error = problem;
        _notice = null;
      });
      return;
    }

    final app = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });

    if (_isSignUp) {
      final error = await app.signUpAccount(_name.text.trim(), email, password);
      if (!mounted) return;
      if (error != null) {
        setState(() {
          _busy = false;
          _error = error;
        });
        return;
      }
      _clearPasswords();
      // Live projects may ask for email confirmation before the first login.
      final notice = app.authNotice;
      if (notice != null) {
        setState(() {
          _busy = false;
          _mode = AuthMode.signIn;
          _notice = notice;
        });
        return;
      }
      // Signed up and signed in (local demo or instant confirmation).
      if (widget.onDone != null) {
        widget.onDone!();
        return;
      }
      setState(() {
        _busy = false;
        _mode = AuthMode.signIn;
        _notice = 'Account created. Log in to continue.';
      });
      return;
    }

    final error = await app.signInAccount(email, password);
    if (!mounted) return;
    // app.authError covers a live sign-in that has no rider profile linked.
    final message = error ?? app.authError;
    setState(() {
      _busy = false;
      _error = message;
    });
    if (message == null) widget.onDone?.call();
  }

  void _clearPasswords() {
    _password.clear();
    _confirm.clear();
  }

  void _forgotPassword() => _showInfo(
    context,
    'Password reset is not set up in this demo. Ask your NEBS T admin.',
  );

  @override
  Widget build(BuildContext context) {
    // The transparent Material gives every text style a clean base, so no
    // default yellow underlines appear on web.
    return Material(
      type: MaterialType.transparency,
      child: SizedBox.expand(
        child: ColoredBox(
          color: kSurface,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final headerHeight = (constraints.maxHeight * 0.48).clamp(
                260.0,
                350.0,
              );
              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: headerHeight,
                    child: _AuthHeader(
                      mode: _mode,
                      onBack: _isSignUp
                          ? () => _switchMode(AuthMode.signIn)
                          : widget.onBack,
                    ),
                  ),
                  Positioned(
                    top: headerHeight - 28,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _AuthCard(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, 0.03),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.topCenter,
                          children: [
                            for (final child in previous) child,
                            ?current,
                          ],
                        ),
                        child: _buildForm(),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    final isSignUp = _isSignUp;
    return Column(
      key: ValueKey(_mode),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isSignUp) ...[
          _AuthField(
            controller: _name,
            hint: 'Full name',
            icon: Icons.person_outline_rounded,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
        ],
        _AuthField(
          controller: _email,
          hint: 'Email',
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        _AuthField(
          controller: _password,
          hint: 'Password',
          icon: Icons.lock_outline_rounded,
          obscure: _obscurePassword,
          onToggleObscure: () =>
              setState(() => _obscurePassword = !_obscurePassword),
          textInputAction: isSignUp
              ? TextInputAction.next
              : TextInputAction.done,
          onSubmitted: isSignUp ? null : (_) => _submit(),
        ),
        if (isSignUp) ...[
          const SizedBox(height: 12),
          _AuthField(
            controller: _confirm,
            hint: 'Confirm password',
            icon: Icons.verified_user_outlined,
            obscure: _obscureConfirm,
            onToggleObscure: () =>
                setState(() => _obscureConfirm = !_obscureConfirm),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
        ] else ...[
          Align(
            alignment: Alignment.centerRight,
            child: _PressLink(
              text: 'Forgot password?',
              onTap: _forgotPassword,
              color: kGreenDeep,
              fontSize: 12,
            ),
          ),
        ],
        if (_notice != null) ...[
          const SizedBox(height: 12),
          _NoticeBox(
            text: _notice!,
            icon: Icons.check_circle_outline_rounded,
            color: kGreenDeep,
            background: kGreenSoft,
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          _NoticeBox(
            text: _error!,
            icon: Icons.error_outline_rounded,
            color: kRed,
            background: const Color(0xFFFDECEC),
          ),
        ],
        const SizedBox(height: 18),
        _AuthButton(
          label: isSignUp ? 'Create account' : 'Log in',
          busy: _busy,
          onTap: _submit,
        ),
        const SizedBox(height: 20),
        const _OrDivider(),
        const SizedBox(height: 16),
        const _SocialRow(),
        const SizedBox(height: 18),
        _SwitchLine(
          prompt: isSignUp ? 'Already have an account?' : 'New here?',
          action: isSignUp ? 'Log in' : 'Sign up',
          onTap: () => _switchMode(
            isSignUp ? AuthMode.signIn : AuthMode.signUp,
          ),
        ),
      ],
    );
  }
}

void _showInfo(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: kGreenDeep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
}

/// Top emerald wave header with the NEBS T mark and screen titles.
class _AuthHeader extends StatelessWidget {
  const _AuthHeader({required this.mode, this.onBack});
  final AuthMode mode;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final isSignUp = mode == AuthMode.signUp;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _WaveHeaderPainter(mode: mode)),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 18, 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (isSignUp && onBack != null)
                      _GlassCircle(
                        icon: Icons.arrow_back_ios_new_rounded,
                        onTap: onBack!,
                      ),
                    if (!isSignUp) ...[
                      const BrandMark(size: 34),
                      const SizedBox(width: 9),
                      const Text(
                        'NEBS T',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const Spacer(),
                      if (onBack != null)
                        _GlassCircle(
                          icon: Icons.close_rounded,
                          onTap: onBack!,
                        ),
                    ],
                  ],
                ),
                const Spacer(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutQuart,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.10),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.bottomLeft,
                    children: [
                      for (final child in previous) child,
                      ?current,
                    ],
                  ),
                  child: isSignUp
                      ? const Column(
                          key: ValueKey('sign-up-title'),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Create Something\nNew',
                              style: _kHeroTitle,
                            ),
                          ],
                        )
                      : const Column(
                          key: ValueKey('sign-in-title'),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Welcome Back', style: _kHeroTitle),
                            SizedBox(height: 8),
                            Text(
                              'Pick up right where you left off',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xE6FFFFFF),
                                letterSpacing: 0.1,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _kHeroTitle = TextStyle(
  fontFamily: 'Inter',
  fontSize: 30,
  fontWeight: FontWeight.w800,
  color: Colors.white,
  height: 1.12,
  letterSpacing: -0.8,
);

/// Layered emerald, mint and deep-forest curved bands behind the header.
class _WaveHeaderPainter extends CustomPainter {
  const _WaveHeaderPainter({required this.mode});
  final AuthMode mode;

  static const _mint = Color(0xFFDCFCE7);
  static const _mintSoft = Color(0xFFECFDF5);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    // Base: deep forest to emerald.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kGreenDeep, kGreen, kBrand],
          stops: [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    // Emerald light from the top right.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            kBrand.withValues(alpha: 0.60),
            kBrand.withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromCircle(center: Offset(w * 0.88, h * 0.12), radius: w * 0.66),
        ),
    );

    // Deep forest sweep on the left.
    final forest = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.52, 0)
      ..cubicTo(w * 0.36, h * 0.34, w * 0.20, h * 0.54, 0, h * 0.76)
      ..close();
    canvas.drawPath(
      forest,
      Paint()..color = kGreenDeep.withValues(alpha: 0.55),
    );

    // The waves stay in the lower band, below the title text, so the white
    // headline always sits on the dark emerald and forest area.

    // Soft mint band rising from the bottom left.
    final mint = Path()
      ..moveTo(0, h * 0.84)
      ..cubicTo(w * 0.26, h * 0.74, w * 0.54, h * 0.96, w, h * 0.80)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      mint,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_mint.withValues(alpha: 0.96), _mintSoft.withValues(alpha: 0.72)],
        ).createShader(rect),
    );

    // Emerald ribbon between the waves.
    final ribbon = Path()
      ..moveTo(0, h * 0.76)
      ..cubicTo(w * 0.30, h * 0.66, w * 0.56, h * 0.90, w, h * 0.70)
      ..lineTo(w, h * 0.86)
      ..cubicTo(w * 0.56, h * 1.02, w * 0.30, h * 0.82, 0, h * 0.92)
      ..close();
    canvas.drawPath(
      ribbon,
      Paint()..color = kBrand.withValues(alpha: 0.88),
    );

    // Bright mint highlight near the bottom.
    final highlight = Path()
      ..moveTo(w * 0.14, h * 0.90)
      ..cubicTo(w * 0.40, h * 0.82, w * 0.64, h * 1.00, w, h * 0.86)
      ..lineTo(w, h * 0.94)
      ..cubicTo(w * 0.64, h * 1.04, w * 0.40, h * 0.90, w * 0.14, h * 0.96)
      ..close();
    canvas.drawPath(
      highlight,
      Paint()..color = _mint.withValues(alpha: 0.45),
    );

    // A second thin light arc on the sign-up screen for a richer stack.
    if (mode == AuthMode.signUp) {
      final arc = Path()
        ..moveTo(w * 0.52, 0)
        ..cubicTo(w * 0.72, h * 0.22, w * 0.86, h * 0.30, w, h * 0.34)
        ..lineTo(w, 0)
        ..close();
      canvas.drawPath(
        arc,
        Paint()..color = _mint.withValues(alpha: 0.16),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveHeaderPainter oldDelegate) =>
      oldDelegate.mode != mode;
}

/// White rounded bottom card that holds the form.
class _AuthCard extends StatelessWidget {
  const _AuthCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      boxShadow: [
        BoxShadow(
          color: kBrand.withValues(alpha: 0.10),
          blurRadius: 24,
          offset: const Offset(0, -6),
        ),
      ],
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
      child: child,
    ),
  );
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.18),
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(
        width: 38,
        height: 38,
        child: Icon(icon, size: 16, color: Colors.white),
      ),
    ),
  );
}

/// Rounded input with a leading icon and an emerald focus ring.
class _AuthField extends StatefulWidget {
  const _AuthField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.obscure = false,
    this.onToggleObscure,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscure;
  final VoidCallback? onToggleObscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  bool _focused = false;
  late final FocusNode _node = FocusNode()..addListener(_onFocus);

  void _onFocus() {
    if (!mounted || _focused == _node.hasFocus) return;
    setState(() => _focused = _node.hasFocus);
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 160),
    curve: Curves.easeOut,
    height: 54,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: _focused ? kSurface : kCard,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: _focused ? kBrand : kLine,
        width: _focused ? 1.4 : 1,
      ),
      boxShadow: _focused
          ? [
              BoxShadow(
                color: kBrand.withValues(alpha: 0.14),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ]
          : null,
    ),
    child: Row(
      children: [
        Icon(widget.icon, size: 18, color: _focused ? kBrand : kMuted),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: widget.controller,
            focusNode: _node,
            obscureText: widget.obscure,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            onSubmitted: widget.onSubmitted,
            autocorrect: false,
            enableSuggestions: !widget.obscure,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: kInk,
            ),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: widget.hint,
              hintStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: kMuted,
              ),
            ),
          ),
        ),
        if (widget.onToggleObscure != null)
          IconButton(
            onPressed: widget.onToggleObscure,
            tooltip: widget.obscure ? 'Show password' : 'Hide password',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            iconSize: 18,
            color: kMuted,
            icon: Icon(
              widget.obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
      ],
    ),
  );
}

/// Full-width emerald pill with a tactile press scale and glow reaction.
class _AuthButton extends StatefulWidget {
  const _AuthButton({
    required this.label,
    required this.busy,
    required this.onTap,
  });
  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  State<_AuthButton> createState() => _AuthButtonState();
}

class _AuthButtonState extends State<_AuthButton> {
  bool _down = false;

  void _setDown(bool value) {
    if (!mounted || _down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _down ? 0.96 : 1.0,
    duration: const Duration(milliseconds: 90),
    curve: Curves.easeOut,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: _down ? 0.20 : 0.34),
            blurRadius: _down ? 10 : 20,
            offset: Offset(0, _down ? 3 : 9),
          ),
        ],
      ),
      child: Material(
        color: kBrand,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.busy ? null : widget.onTap,
          onHighlightChanged: _setDown,
          splashColor: Colors.white.withValues(alpha: 0.24),
          highlightColor: Colors.white.withValues(alpha: 0.10),
          child: SizedBox(
            height: 54,
            width: double.infinity,
            child: Center(
              child: widget.busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      widget.label,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.1,
                      ),
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Text link with a short press scale and ripple reaction.
class _PressLink extends StatefulWidget {
  const _PressLink({
    required this.text,
    required this.onTap,
    this.color = kBrand,
    this.fontSize = 12.5,
  });
  final String text;
  final VoidCallback onTap;
  final Color color;
  final double fontSize;

  @override
  State<_PressLink> createState() => _PressLinkState();
}

class _PressLinkState extends State<_PressLink> {
  bool _down = false;

  void _setDown(bool value) {
    if (!mounted || _down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _down ? 0.93 : 1.0,
    duration: const Duration(milliseconds: 90),
    curve: Curves.easeOut,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        splashColor: kBrand.withValues(alpha: 0.14),
        highlightColor: kBrand.withValues(alpha: 0.08),
        onTap: widget.onTap,
        onHighlightChanged: _setDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: Text(
            widget.text,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w700,
              color: widget.color,
            ),
          ),
        ),
      ),
    ),
  );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: Divider(color: kLine, thickness: 1, height: 1)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          'or continue with',
          style: kSmall.copyWith(fontSize: 11.5, fontWeight: FontWeight.w500),
        ),
      ),
      const Expanded(child: Divider(color: kLine, thickness: 1, height: 1)),
    ],
  );
}

class _SocialRow extends StatelessWidget {
  const _SocialRow();

  static const _items = <(String, IconData, double)>[
    ('Google', Icons.g_mobiledata_rounded, 30),
    ('Facebook', Icons.facebook_rounded, 22),
    ('Apple', Icons.apple, 22),
    ('TikTok', Icons.music_note_rounded, 21),
  ];

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final (name, icon, size) in _items)
        _SocialButton(
          icon: icon,
          iconSize: size,
          onTap: () => _showInfo(
            context,
            '$name sign-in is not set up in this demo.',
          ),
        ),
    ],
  );
}

class _SocialButton extends StatefulWidget {
  const _SocialButton({
    required this.icon,
    required this.iconSize,
    required this.onTap,
  });
  final IconData icon;
  final double iconSize;
  final VoidCallback onTap;

  @override
  State<_SocialButton> createState() => _SocialButtonState();
}

class _SocialButtonState extends State<_SocialButton> {
  bool _down = false;

  void _setDown(bool value) {
    if (!mounted || _down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _down ? 0.92 : 1.0,
    duration: const Duration(milliseconds: 90),
    curve: Curves.easeOut,
    child: Material(
      color: kSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: _down ? kBrand : kLine, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: _setDown,
        splashColor: kBrand.withValues(alpha: 0.14),
        highlightColor: kBrand.withValues(alpha: 0.06),
        child: SizedBox(
          width: 62,
          height: 46,
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: _down ? kBrand : kInk,
          ),
        ),
      ),
    ),
  );
}

class _SwitchLine extends StatelessWidget {
  const _SwitchLine({
    required this.prompt,
    required this.action,
    required this.onTap,
  });
  final String prompt;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        prompt,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: kMuted,
        ),
      ),
      const SizedBox(width: 2),
      _PressLink(text: action, onTap: onTap, fontSize: 12.5),
    ],
  );
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    required this.text,
    required this.icon,
    required this.color,
    required this.background,
  });
  final String text;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.25)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
              height: 1.35,
            ),
          ),
        ),
      ],
    ),
  );
}
