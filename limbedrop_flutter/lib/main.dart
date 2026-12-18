import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app_state.dart';
import 'data.dart';
import 'screens/gas_screen.dart';
import 'screens/home_screen.dart';
import 'screens/order_detail_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/parcel_screen.dart';
import 'screens/rider_screen.dart';
import 'screens/vendor_screen.dart';
import 'services/supabase_service.dart';
import 'theme.dart';
import 'widgets/checkout_sheet.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SupabaseService.init();
  } catch (_) {
    // A bad or missing connection keeps the app on its local demo data.
  }
  usePathUrlStrategy();
  runApp(const NebsTApp());
}

class NebsTApp extends StatefulWidget {
  const NebsTApp({super.key});

  @override
  State<NebsTApp> createState() => _NebsTAppState();
}

class _NebsTAppState extends State<NebsTApp> {
  final _state = AppState(service: SupabaseService.instance);

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  Route<dynamic>? _route(RouteSettings settings) {
    final name = settings.name ?? '/';
    final match = RegExp(r'/track/([^/?#]+)').firstMatch(name);
    if (match == null) return null;
    final code = Uri.decodeComponent(match.group(1)!);
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => PhoneFrame(child: _TrackRoute(code: code)),
    );
  }

  @override
  Widget build(BuildContext context) => AppScope(
    state: _state,
    child: MaterialApp(
      title: 'NEBS T — Your City Assistant',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      onGenerateRoute: _route,
      home: const PhoneFrame(child: AppShell()),
    ),
  );
}

/// Public `/track/:trackingCode` route. Opens the live tracking screen.
class _TrackRoute extends StatefulWidget {
  const _TrackRoute({required this.code});
  final String code;

  @override
  State<_TrackRoute> createState() => _TrackRouteState();
}

class _TrackRouteState extends State<_TrackRoute> {
  bool _started = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!_started && !state.loading) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        state.openTrackCode(widget.code);
      });
    }
    return const AppShell();
  }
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
    if (state.loading) {
      return const _AppLoading();
    }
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
                onTap: () => showCheckoutSheet(
                  context,
                  state.draft!,
                  zoneId: state.defaultZoneId,
                ),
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

class _AppLoading extends StatelessWidget {
  const _AppLoading();

  @override
  Widget build(BuildContext context) => const Stack(
    fit: StackFit.expand,
    children: [
      AmbientBackground(),
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandMark(size: 46),
            SizedBox(height: 16),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: kBrand),
            ),
          ],
        ),
      ),
    ],
  );
}
