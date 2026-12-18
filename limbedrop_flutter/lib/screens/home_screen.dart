import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/city_sheet.dart';
import '../widgets/common.dart';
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

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Row(
            children: [
              GestureDetector(
                onLongPress: () => showPresenterDemoControls(context),
                child: const BrandMark(size: 38),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => showCitySheet(context),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(9, 7, 7, 7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.80),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: kBrand.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const PulsingDot(size: 7),
                          const SizedBox(width: 7),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                state.cityLabel,
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: kInk,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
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
              ),
              const SizedBox(width: 8),
              _IconBox(
                icon: Icons.notifications_none_rounded,
                onTap: () => state.open(AppScreen.orders),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Text(appTagline, style: kHello),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
              boxShadow: [
                BoxShadow(
                  color: kBrand.withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 17, color: kMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 12, color: kInk),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Order food, send a parcel, request market shopping...',
                      hintStyle: TextStyle(fontSize: 11.5, color: kMuted),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: kGreenSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PulsingDot(size: 6),
                      SizedBox(width: 5),
                      Text(
                        'Live',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: kGreenDeep,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _entranceCard(
                        0,
                        _ServiceCard(
                          image: 'assets/images/services/food_vendors.png',
                          title: 'Food Vendors',
                          sub: 'Local meals & grills',
                          onTap: () =>
                              state.openVendor(state.firstVendorId('food')),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _entranceCard(
                        1,
                        _ServiceCard(
                          image: 'assets/images/services/gas_assistance.png',
                          title: 'Gas Assistance',
                          sub: 'Refill swap & cylinders',
                          onTap: () => state.open(AppScreen.gas),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _entranceCard(
                        2,
                        _ServiceCard(
                          image: 'assets/images/services/market_shopping.png',
                          title: 'Market Shopping',
                          sub: 'Custom market list & pickup',
                          onTap: () => state.openParcel(0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _entranceCard(
                        3,
                        _ServiceCard(
                          image: 'assets/images/services/send_parcel.png',
                          title: 'Send a Parcel',
                          sub: 'Fast city courier',
                          onTap: () => state.openParcel(2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _entranceCard(
                        4,
                        _ServiceCard(
                          image: 'assets/images/services/local_shops.png',
                          title: 'Local Shops',
                          sub: 'Supermarkets & provisions',
                          onTap: () => state.openVendor(
                            state.firstVendorId('local_shop'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _entranceCard(
                        5,
                        _ServiceCard(
                          image: 'assets/images/services/pharmacy_errands.png',
                          title: 'Pharmacy & Errands',
                          sub: 'Medicine pickup & tasks',
                          onTap: () => state.openParcel(1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Row(
            children: [
              Text(
                q.isEmpty
                    ? 'Business Spotlight • ${state.selectedCity}'
                    : 'Shops that match',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: kInk,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => state.openVendor(state.firstVendorId('food')),
                child: const Text(
                  'See all',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: kGreenDeep,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20 + kBottomNavHeight),
          child: shops.isEmpty
              ? const Text('No shop matches that search.', style: kSmall)
              : SizedBox(
                  height: 176,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: shops.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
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

class _IconBox extends StatelessWidget {
  const _IconBox({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: kCard,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: kLine),
    ),
    child: InkWell(
      customBorder: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      onTap: onTap,
      child: SizedBox(
        width: 38,
        height: 38,
        child: Icon(icon, size: 17, color: kInk),
      ),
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
    scale: _pressed ? 0.96 : 1.0,
    duration: const Duration(milliseconds: 130),
    curve: Curves.easeOutBack,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.onTap,
          onHighlightChanged: _setPressed,
          splashColor: kBrand.withValues(alpha: 0.08),
          highlightColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: kBrand.withValues(alpha: 0.14),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: kBrand.withValues(alpha: 0.12),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.asset(
                      widget.image,
                      width: 48,
                      height: 48,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: kInk,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.sub,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: kMuted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.vendor, required this.onTap});
  final Vendor vendor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 148,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset(
              vendor.img,
              width: 148,
              height: 96,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            vendor.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: kInk,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              const Icon(Icons.star_rounded, size: 12, color: kBrand),
              const SizedBox(width: 3),
              Text(
                '${vendor.rating} • ${vendor.zone}',
                style: const TextStyle(fontSize: 10.5, color: kMuted),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
