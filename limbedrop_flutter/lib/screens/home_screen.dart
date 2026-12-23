import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../services/current_location.dart';
import '../theme.dart';
import '../widgets/checkout_sheet.dart';
import '../widgets/city_sheet.dart';
import '../widgets/common.dart';
import '../widgets/item_sheet.dart';
import '../widgets/presenter_demo.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _search = TextEditingController();
  late final AnimationController _entrance;
  late final List<CurvedAnimation> _cardIn;
  late final List<Animation<Offset>> _cardSlide;
  bool _locating = false;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _cardIn = [
      for (var i = 0; i < 6; i++)
        CurvedAnimation(
          parent: _entrance,
          curve: Interval(
            i * 0.08,
            i * 0.08 + 0.55,
            curve: Curves.easeOutCubic,
          ),
        ),
    ];
    _cardSlide = [
      for (final a in _cardIn)
        Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(a),
    ];
    _entrance.forward();
  }

  @override
  void dispose() {
    for (final a in _cardIn) {
      a.dispose();
    }
    _entrance.dispose();
    _search.dispose();
    super.dispose();
  }

  Widget _entranceCard(int index, Widget child) => FadeTransition(
    opacity: _cardIn[index],
    child: SlideTransition(position: _cardSlide[index], child: child),
  );

  /// Reads the real device location, reverse-geocodes it, saves it as the
  /// last location and shows any permission or signal problem inline.
  Future<void> _detectLocation(AppState state) async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    final lookup = await state.locatePresent();
    if (!mounted) return;
    switch (lookup) {
      case LocationFound(:final location):
        setState(() => _locating = false);
        final messenger = ScaffoldMessenger.of(context);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: kInkDark,
              elevation: 0,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, kBottomNavHeight),
              duration: const Duration(seconds: 3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              content: Text(
                'Present location set: ${location.label} · ${location.zoneName}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          );
      case LocationError(:final message):
        setState(() {
          _locating = false;
          _locationError = message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final q = _search.text.trim().toLowerCase();
    final shops = q.isEmpty
        ? state.spotlightVendors
        : state.allVendors
              .where(
                (v) =>
                    v.category != 'gas' &&
                    (v.name.toLowerCase().contains(q) ||
                        v.dishes.any((d) => d.name.toLowerCase().contains(q))),
              )
              .toList();
    final zone = state.lastUsedZoneName ?? state.selectedCity;

    final cards = <Widget>[
      _entranceCard(
        0,
        _ServiceCard(
          image: 'assets/images/services/food_vendors.png',
          title: 'Food Vendors',
          sub: 'Local meals & grills',
          onTap: () => state.openVendor(state.firstVendorId('food')),
        ),
      ),
      _entranceCard(
        1,
        _ServiceCard(
          image: 'assets/images/services/gas_assistance.png',
          title: 'Gas Assistance',
          sub: 'Refill swap & cylinders',
          onTap: () => state.open(AppScreen.gas),
        ),
      ),
      _entranceCard(
        2,
        _ServiceCard(
          image: 'assets/images/services/market_shopping.png',
          title: 'Market Shopping',
          sub: 'Custom market list & pickup',
          onTap: () => state.openParcel(0),
        ),
      ),
      _entranceCard(
        3,
        _ServiceCard(
          image: 'assets/images/services/send_parcel.png',
          title: 'Send a Parcel',
          sub: 'Fast city courier',
          onTap: () => state.openParcel(2),
        ),
      ),
      _entranceCard(
        4,
        _ServiceCard(
          image: 'assets/images/services/local_shops.png',
          title: 'Local Shops',
          sub: 'Supermarkets & provisions',
          onTap: () => state.openVendor(state.firstVendorId('local_shop')),
        ),
      ),
      _entranceCard(
        5,
        _ServiceCard(
          image: 'assets/images/services/pharmacy_errands.png',
          title: 'Pharmacy & Errands',
          sub: 'Medicine pickup & tasks',
          onTap: () => state.openParcel(1),
        ),
      ),
    ];

    final featured = _featuredDishes(state);
    final pastOrders = state.allOrders.where((o) => !o.isLive).toList();

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Row(
            children: [
              GestureDetector(
                onLongPress: () => showPresenterDemoControls(context),
                child: const _BrandBadge(size: 42),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _CityPill(
                    label: state.cityLabel,
                    onTap: () => showCitySheet(context),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _BellButton(onTap: () => state.open(AppScreen.orders)),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Text(
            appTagline,
            style: TextStyle(
              fontSize: 28.5,
              fontWeight: FontWeight.w800,
              height: 1.1,
              color: kInkDark,
              letterSpacing: -1.0,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Hello, ${state.selectedCity}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF475569),
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.waving_hand_rounded,
                    size: 15,
                    color: Color(0xFFF5A524),
                  ),
                ],
              ),
              _WeatherPill(zone: zone),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: _ActionBanner(
            locating: _locating,
            onTap: () => _detectLocation(state),
          ),
        ),
        if (_locationError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: LocationErrorNote(message: _locationError!),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: _SearchField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            onFilter: () => state.selectTab(AppScreen.vendor),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _HomeChip(
                  label: 'All',
                  icon: Icons.apps_rounded,
                  active: true,
                  onTap: () {},
                ),
                _HomeChip(
                  label: 'Food',
                  icon: Icons.restaurant_rounded,
                  onTap: () => state.selectTab(AppScreen.vendor),
                ),
                _HomeChip(
                  label: 'Market',
                  icon: Icons.shopping_basket_rounded,
                  onTap: () => state.openParcel(0),
                ),
                _HomeChip(
                  label: 'Gas',
                  icon: Icons.local_gas_station_rounded,
                  onTap: () => state.open(AppScreen.gas),
                ),
                _HomeChip(
                  label: 'Parcel',
                  icon: Icons.inventory_2_rounded,
                  onTap: () => state.openParcel(2),
                ),
                _HomeChip(
                  label: 'Pharmacy',
                  icon: Icons.medical_services_rounded,
                  onTap: () => state.openParcel(1),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              for (var i = 0; i < cards.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cards[i]),
                      const SizedBox(width: 10),
                      Expanded(child: cards[i + 1]),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (featured.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: SectionHeader(
              title: 'Special offers',
              action: 'See all',
              onAction: () => state.selectTab(AppScreen.vendor),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: featured.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final (vendor, dish) = featured[i];
                  return _FeaturedItemCard(
                    vendor: vendor,
                    dish: dish,
                    onTap: () => showItemSheet(context, vendor, dish),
                    onAdd: () => state.addVendorLine(
                      vendor,
                      CartLine(
                        id: '${vendor.id}-${dish.id}',
                        name: dish.name,
                        price: dish.price,
                        qty: 1,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
        if (pastOrders.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: SectionHeader(
              title: 'Order again',
              action: 'Orders',
              onAction: () => state.open(AppScreen.orders),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SizedBox(
              height: 188,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: pastOrders.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final o = pastOrders[i];
                  return _OrderAgainCard(
                    order: o,
                    image: _orderImage(state, o),
                    onTap: () => state.openOrder(o.id),
                    onReorder: () {
                      final draft = state.draftFrom(o.id);
                      if (draft == null) return;
                      showCheckoutSheet(
                        context,
                        draft,
                        zoneId: state.zoneFor(o.id),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  q.isEmpty
                      ? 'Business Spotlight • ${state.selectedCity}'
                      : 'Shops that match',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: kInkDark,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => state.openVendor(state.firstVendorId('food')),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'See all',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: kGreenDeep,
                      ),
                    ),
                    SizedBox(width: 3),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: kGreenDeep,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            0,
            12,
            0,
            kBottomNavHeight + (state.cartCount > 0 ? 104 : 12),
          ),
          child: shops.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text('No shop matches that search.', style: kSmall),
                )
              : SizedBox(
                  height: 132,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: shops.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => _ShopCard(
                      vendor: shops[i],
                      onTap: () => state.openVendor(shops[i].id),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _BrandBadge extends StatelessWidget {
  const _BrandBadge({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
      ),
      borderRadius: BorderRadius.circular(size * 0.30),
      boxShadow: [
        BoxShadow(
          color: kBrand.withValues(alpha: 0.32),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Text(
      'N',
      style: TextStyle(
        fontSize: size * 0.5,
        fontWeight: FontWeight.w800,
        color: Colors.white,
        height: 1,
      ),
    ),
  );
}

class _CityPill extends StatelessWidget {
  const _CityPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: kBrand.withValues(alpha: 0.08),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: Colors.white.withValues(alpha: 0.82),
      shape: StadiumBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.95)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.fromLTRB(11, 0, 8, 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PulsingDot(size: 8),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                      height: 1.2,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: kMuted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Notifications',
    child: Tooltip(
      message: 'Notifications',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          boxShadow: [
            BoxShadow(
              color: kBrand.withValues(alpha: 0.10),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.white.withValues(alpha: 0.80),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.95)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Stack(
                children: [
                  const Center(
                    child: Icon(
                      Icons.notifications_none_rounded,
                      size: 20,
                      color: kInkDark,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: kBrand,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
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

class _WeatherPill extends StatelessWidget {
  const _WeatherPill({required this.zone});
  final String zone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
      boxShadow: [
        BoxShadow(
          color: kBrand.withValues(alpha: 0.07),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.wb_sunny_rounded,
          size: 13,
          color: Color(0xFFF5A524),
        ),
        const SizedBox(width: 5),
        Text(
          'Sunny, 28°C • $zone',
          maxLines: 1,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: kInkDark,
            height: 1.2,
          ),
        ),
      ],
    ),
  );
}

class _ActionBanner extends StatefulWidget {
  const _ActionBanner({required this.locating, required this.onTap});
  final bool locating;
  final VoidCallback onTap;

  @override
  State<_ActionBanner> createState() => _ActionBannerState();
}

class _ActionBannerState extends State<_ActionBanner> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed ? 0.98 : 1.0,
    duration: const Duration(milliseconds: 120),
    curve: Curves.easeOut,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFFE4F8EC), Color(0xFFD2F3E1)],
            ),
            border: Border.all(
              color: const Color(0xFF9BE7BE).withValues(alpha: 0.7),
            ),
          ),
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: _setPressed,
            splashColor: kBrand.withValues(alpha: 0.10),
            highlightColor: Colors.transparent,
            child: SizedBox(
              height: 50,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.locating
                                  ? 'Locating...'
                                  : 'Fast Delivery Across Limbe • Use Present Location',
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w700,
                                color: kInkDark,
                                letterSpacing: -0.1,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              Icons.location_on_rounded,
                              size: 14,
                              color: Color(0xFFEF4444),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    widget.locating
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: kBrand,
                            ),
                          )
                        : const Icon(
                            Icons.chevron_right_rounded,
                            size: 22,
                            color: kGreenDeep,
                          ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onFilter,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) => Container(
    height: 50,
    padding: const EdgeInsets.fromLTRB(11, 0, 4, 0),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.86),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
      boxShadow: [
        BoxShadow(
          color: kBrand.withValues(alpha: 0.09),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.03),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ],
    ),
    child: Row(
      children: [
        const Icon(Icons.search_rounded, size: 18, color: kBrand),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 12, color: kInkDark),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: 'Order food, send a parcel, request market...',
              hintMaxLines: 1,
              hintStyle: TextStyle(
                fontSize: 11,
                color: kMuted,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            color: kGreenSoft,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kBrand.withValues(alpha: 0.18)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PulsingDot(size: 6),
              SizedBox(width: 4),
              Text(
                'Live',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: kGreenDeep,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Container(width: 1, height: 22, color: kLine),
        const SizedBox(width: 2),
        IconButton(
          tooltip: 'Explore all shops',
          onPressed: onFilter,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 30, height: 36),
          icon: const Icon(Icons.tune_rounded, size: 18, color: kInkDark),
        ),
      ],
    ),
  );
}

class _ServiceCard extends StatefulWidget {
  const _ServiceCard({
    required this.image,
    required this.title,
    required this.sub,
    required this.onTap,
  });
  final String image;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  State<_ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends State<_ServiceCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed ? 0.97 : 1.0,
    duration: const Duration(milliseconds: 130),
    curve: Curves.easeOutBack,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: kInkDark.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Material(
            color: Colors.white.withValues(alpha: 0.80),
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: _setPressed,
              splashColor: kBrand.withValues(alpha: 0.08),
              highlightColor: kBrand.withValues(alpha: 0.04),
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFBBF2D2).withValues(alpha: 0.85),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    // Clean slot: no tint, no filter. The 3D asset shows its own colors.
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        widget.image,
                        width: 58,
                        height: 58,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: kInkDark,
                                letterSpacing: -0.2,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.sub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9.6,
                            fontWeight: FontWeight.w500,
                            color: kMuted,
                            height: 1.25,
                            letterSpacing: -0.2,
                          ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ShopCard extends StatefulWidget {
  const _ShopCard({required this.vendor, required this.onTap});
  final Vendor vendor;
  final VoidCallback onTap;

  @override
  State<_ShopCard> createState() => _ShopCardState();
}

class _ShopCardState extends State<_ShopCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  String get _tag {
    final v = widget.vendor;
    final key = '${v.id} ${v.name}'.toLowerCase();
    if (key.contains('bakery')) return 'Bakery';
    if (key.contains('down-beach') || key.contains('down beach')) {
      return 'Seafood';
    }
    if (v.category == 'local_shop' || key.contains('market')) return 'Market';
    if (v.category == 'gas') return 'Gas';
    return 'Grill';
  }

  @override
  Widget build(BuildContext context) {
    final vendor = widget.vendor;
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutBack,
      child: SizedBox(
        width: 126,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: _setPressed,
            splashColor: kBrand.withValues(alpha: 0.08),
            highlightColor: Colors.transparent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    children: [
                      Image.asset(
                        vendor.img,
                        width: 126,
                        height: 86,
                        fit: BoxFit.cover,
                      ),
                      Positioned(
                        top: 7,
                        left: 7,
                        child: _GlassChip(label: _tag),
                      ),
                      Positioned(
                        bottom: 7,
                        left: 7,
                        child: _GlassChip(
                          icon: Icons.star_rounded,
                          label: vendor.rating.toStringAsFixed(1),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 7),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    vendor.name,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                      height: 1.2,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.location_on_rounded, size: 11, color: kBrand),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        vendor.zone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: kMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// White translucent pill laid over spotlight photos.
class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.label, this.icon});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.9),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 10, color: kBrand),
              const SizedBox(width: 2),
            ],
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 8.8,
                fontWeight: FontWeight.w800,
                color: kInkDark,
                height: 1.1,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Dishes from the Limbe partners, one per shop per round, for the
/// "Featured items" carousel on the Home feed.
List<(Vendor, Dish)> _featuredDishes(AppState state) {
  final foodVendors = state.allVendors
      .where((v) => v.category == 'food' && v.dishes.isNotEmpty)
      .toList();
  foodVendors.sort((a, b) {
    final sa = a.isSpotlight ? 0 : 1;
    final sb = b.isSpotlight ? 0 : 1;
    if (sa != sb) return sa - sb;
    return a.name.compareTo(b.name);
  });
  final featured = <(Vendor, Dish)>[];
  for (var round = 0; featured.length < 10; round++) {
    var added = false;
    for (final v in foodVendors) {
      if (round < v.dishes.length) {
        featured.add((v, v.dishes[round]));
        added = true;
        if (featured.length >= 10) break;
      }
    }
    if (!added) break;
  }
  return featured;
}

/// Uber Eats-style horizontal category chip on the Home feed.
class _HomeChip extends StatelessWidget {
  const _HomeChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.active = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 7),
    child: Material(
      color: active ? kGreen : Colors.white.withValues(alpha: 0.82),
      shape: StadiumBorder(
        side: BorderSide(color: active ? kGreen : kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: active ? Colors.white : kGreenDeep),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                  color: active ? Colors.white : kInkDark,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Photo of the shop or service of a past order, for the Order again rail.
String _orderImage(AppState state, OrderModel o) {
  if (o.kind == OrderKind.gas) return 'assets/img/gas/tradex.jpg';
  if (o.kind == OrderKind.parcel) return 'assets/img/parcel.jpg';
  final pickup = o.pickup.toLowerCase();
  for (final v in state.allVendors) {
    final first = v.name.toLowerCase().split(' ').first;
    if (pickup.contains(v.name.toLowerCase()) || pickup.contains(first)) {
      return v.img;
    }
  }
  if (o.kind == OrderKind.groceries) {
    return 'assets/img/vendors/bota-market.jpg';
  }
  return 'assets/img/vendors/half-mile.jpg';
}

/// Compact "Order again" card in the Home rail: photo, shop, total, reorder.
class _OrderAgainCard extends StatelessWidget {
  const _OrderAgainCard({
    required this.order,
    required this.image,
    required this.onTap,
    required this.onReorder,
  });
  final OrderModel order;
  final String image;
  final VoidCallback onTap;
  final VoidCallback onReorder;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 148,
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: kBrand.withValues(alpha: 0.08),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                image,
                width: 148,
                height: 86,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              order.pickup,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w800,
                color: kInkDark,
                height: 1.25,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${xaf(order.totalXaf)} • ${whenLabel(order.placedAt)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.8,
                fontWeight: FontWeight.w500,
                color: kMuted,
              ),
            ),
            const SizedBox(height: 7),
            Semantics(
              button: true,
              label: 'Reorder from ${order.pickup}',
              child: Material(
                color: kGreenSoft,
                shape: StadiumBorder(
                  side: BorderSide(color: kBrand.withValues(alpha: 0.25)),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onReorder,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      'Reorder',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: kGreenDeep,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Square dish card in the Home "Special offers" carousel.
class _FeaturedItemCard extends StatelessWidget {
  const _FeaturedItemCard({
    required this.vendor,
    required this.dish,
    required this.onTap,
    required this.onAdd,
  });
  final Vendor vendor;
  final Dish dish;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 136,
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: kBrand.withValues(alpha: 0.08),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    dish.img,
                    width: 136,
                    height: 104,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: _FeedAddButton(dishName: dish.name, onTap: onAdd),
                ),
              ],
            ),
            const SizedBox(height: 7),
            SizedBox(
              height: 30,
              child: Text(
                dish.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w700,
                  color: kInkDark,
                  height: 1.25,
                  letterSpacing: -0.1,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              vendor.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.8,
                fontWeight: FontWeight.w500,
                color: kMuted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              xaf(dish.price),
              style: const TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w800,
                color: kGreenDeep,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FeedAddButton extends StatelessWidget {
  const _FeedAddButton({required this.dishName, required this.onTap});
  final String dishName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Add $dishName to cart',
    child: Material(
      color: kGreen,
      shape: const CircleBorder(
        side: BorderSide(color: Colors.white, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.white.withValues(alpha: 0.20),
        child: const SizedBox(
          width: 30,
          height: 30,
          child: Icon(Icons.add_rounded, size: 17, color: Colors.white),
        ),
      ),
    ),
  );
}
