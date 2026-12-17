import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'data.dart';
import 'screens/gas_screen.dart';
import 'screens/home_screen.dart';
import 'screens/order_detail_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/parcel_screen.dart';
import 'screens/rider_screen.dart';
import 'screens/vendor_screen.dart';
import 'theme.dart';
import 'widgets/checkout_sheet.dart';
import 'widgets/common.dart';

void main() {
  runApp(const NebsTApp());
}

class NebsTApp extends StatefulWidget {
  const NebsTApp({super.key});

  @override
  State<NebsTApp> createState() => _NebsTAppState();
}

class _NebsTAppState extends State<NebsTApp> {
  final _state = AppState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    state: _state,
    child: MaterialApp(
      title: 'NEBS T — Your City Assistant',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const PhoneFrame(child: AppShell()),
    ),
  );
}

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

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  Widget _body(AppScreen screen) {
    switch (screen) {
      case AppScreen.home:
        return const HomeScreen();
      case AppScreen.vendor:
        return const VendorScreen();
      case AppScreen.gas:
        return const GasScreen();
      case AppScreen.parcel:
        return const ParcelScreen();
      case AppScreen.order:
        return const OrderDetailScreen();
      case AppScreen.orders:
        return const OrdersScreen();
      case AppScreen.rider:
        return const RiderScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final showCart =
        (state.screen == AppScreen.vendor || state.screen == AppScreen.gas) &&
        state.cartCount > 0;
    final showNav =
        state.screen == AppScreen.home ||
        state.screen == AppScreen.vendor ||
        state.screen == AppScreen.order ||
        state.screen == AppScreen.orders;

    return Scaffold(
      backgroundColor: kSurface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AmbientBackground(),
          _body(state.screen),
          if (showCart)
            Positioned(
              left: 0,
              right: 0,
              bottom: showNav ? kBottomNavHeight : 0,
              child: CartBar(
                count: state.cartCount,
                total: state.cartTotal,
                onTap: () => showCheckoutSheet(context, state.draft!),
              ),
            ),
          if (showNav)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: BottomNav(
                current: state.screen,
                onSelect: state.selectTab,
              ),
            ),
        ],
      ),
    );
  }
}
