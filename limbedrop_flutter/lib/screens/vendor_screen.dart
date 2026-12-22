import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/item_sheet.dart';

/// Friendly names for the menu category filter chips.
const _categoryLabels = <String, String>{
  'Grills': 'Grills & Fish',
  'Local Dishes': 'Soups & Stews',
  'Bakery': 'Snacks & Sides',
};

String _categoryLabel(String category) => _categoryLabels[category] ?? category;

/// Order of the category chips under the active tab; other categories follow.
const _categoryOrder = ['Grills', 'Local Dishes', 'Bakery', 'Drinks'];

/// Order of the featured partners on the billboard carousel.
const _partnerOrder = [
  'Half Mile Kitchen & Grill',
  'Mama Ngeme Chop House',
  'Down Beach Grill',
  'Bota Bakery & Provisions',
];

const _favoriteRed = Color(0xFFEF4444);

/// Lets the billboard carousel and the merchant strip follow a mouse drag too,
/// so the swipe works on desktop web.
class _DragScrollBehavior extends MaterialScrollBehavior {
  const _DragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };
}

/// The Explore screen: a swipeable billboard carousel of featured Limbe
/// restaurants, a merchant switcher and the menu of the active partner.
class VendorScreen extends StatefulWidget {
  const VendorScreen({super.key});

  @override
  State<VendorScreen> createState() => _VendorScreenState();
}

class _VendorScreenState extends State<VendorScreen> {
  PageController? _page;
  final ScrollController _strip = ScrollController();
  final GlobalKey _stripKey = GlobalKey();
  final Map<String, GlobalKey> _pillKeys = {};
  final Set<String> _favorites = {};

  List<Vendor> _featured = const [];
  String _tab = 'Popular';
  String _category = 'All';

  @override
  void dispose() {
    _page?.dispose();
    _strip.dispose();
    super.dispose();
  }

  /// The featured food partners in showcase order. The active vendor is
  /// always in the list, so the menu and the carousel never go out of sync.
  List<Vendor> _featuredFor(AppState state) {
    final active = state.vendor;
    final food = state.allVendors
        .where((v) => v.category == 'food' && v.dishes.isNotEmpty)
        .toList();
    int rank(Vendor v) {
      final i = _partnerOrder.indexOf(v.name);
      return i < 0 ? _partnerOrder.length : i;
    }

    food.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.name.compareTo(b.name);
    });
    if (!food.any((v) => v.id == active.id)) food.insert(0, active);
    return food;
  }

  /// Drops a filter that the new vendor cannot show, so the menu stays full.
  void _fitFilters(Vendor v) {
    final cats = {for (final d in v.dishes) d.category};
    if (_category != 'All' && !cats.contains(_category)) _category = 'All';
    if (_tab == 'Local Dishes' && !cats.contains('Local Dishes')) {
      _tab = 'Popular';
      _category = 'All';
    }
  }

  void _onPageChanged(AppState state, int index) {
    if (index < 0 || index >= _featured.length) return;
    final v = _featured[index];
    final switching = v.id != state.vendor.id;
    if (switching) {
      setState(() => _fitFilters(v));
      state.openVendor(v.id);
    }
    final id = v.id;
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealPill(id));
  }

  void _selectVendor(AppState state, Vendor v, int index) {
    if (v.id != state.vendor.id) {
      setState(() => _fitFilters(v));
      state.openVendor(v.id);
    }
    final page = _page;
    if (page != null && page.hasClients) {
      page.animateToPage(
        index,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealPill(v.id));
  }

  /// Scrolls the merchant strip so the active pill sits in the middle.
  void _revealPill(String id) {
    if (!mounted || !_strip.hasClients) return;
    final pill = _pillKeys[id]?.currentContext?.findRenderObject();
    final viewport = _stripKey.currentContext?.findRenderObject();
    if (pill is! RenderBox || viewport is! RenderBox) return;
    if (!pill.attached || !viewport.attached) return;
    final pillLeft = pill.localToGlobal(Offset.zero).dx;
    final viewLeft = viewport.localToGlobal(Offset.zero).dx;
    final target =
        _strip.offset +
        (pillLeft - viewLeft) +
        pill.size.width / 2 -
        viewport.size.width / 2;
    final pos = _strip.position;
    final clamped = target
        .clamp(pos.minScrollExtent, pos.maxScrollExtent)
        .toDouble();
    if ((clamped - _strip.offset).abs() > 1) {
      _strip.animateTo(
        clamped,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _share(Vendor v) async {
    await Clipboard.setData(
      ClipboardData(
        text:
            '${v.name} on NEBS T — ${v.zone}, Limbe. '
            'Food and errands across Limbe, delivered fast.',
      ),
    );
    if (!mounted) return;
    _toast('Share text for ${v.name} copied.');
  }

  void _toggleFavorite(Vendor v) {
    setState(() {
      if (!_favorites.remove(v.id)) _favorites.add(v.id);
    });
    _toast(
      _favorites.contains(v.id)
          ? 'Saved ${v.name} to favorites.'
          : 'Removed ${v.name} from favorites.',
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: kInkDark,
          elevation: 0,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, kBottomNavHeight),
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      );
  }

  int _qtyInCart(AppState state, Vendor vendor, Dish dish) {
    final id = '${vendor.id}-${dish.id}';
    var total = 0;
    for (final line in state.cartLines) {
      if (line.id == id) total += line.qty;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    _featured = _featuredFor(state);
    final vendor = state.vendor;
    var activeIndex = _featured.indexWhere((v) => v.id == vendor.id);
    if (activeIndex < 0) activeIndex = 0;
    _page ??= PageController(viewportFraction: 0.92, initialPage: activeIndex);

    // Tab dishes only. The category chips narrow this list further.
    final tabDishes = _tab == 'Local Dishes'
        ? vendor.dishes.where((d) => d.category == 'Local Dishes').toList()
        : vendor.dishes;
    final cats = <String>[];
    for (final d in tabDishes) {
      if (!cats.contains(d.category)) cats.add(d.category);
    }
    cats.sort((a, b) {
      final ia = _categoryOrder.indexOf(a);
      final ib = _categoryOrder.indexOf(b);
      final ra = ia < 0 ? _categoryOrder.length : ia;
      final rb = ib < 0 ? _categoryOrder.length : ib;
      final r = ra.compareTo(rb);
      return r != 0 ? r : a.compareTo(b);
    });
    final activeCat = _category != 'All' && cats.contains(_category)
        ? _category
        : 'All';
    final dishes = activeCat == 'All'
        ? tabDishes
        : tabDishes.where((d) => d.category == activeCat).toList();
    final isFavorite = _favorites.contains(vendor.id);
    final topInset = MediaQuery.paddingOf(context).top;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- Featured billboard carousel ----
          SizedBox(
            height: 256,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ScrollConfiguration(
                    behavior: const _DragScrollBehavior(),
                    child: PageView.builder(
                      controller: _page,
                      itemCount: _featured.length,
                      onPageChanged: (i) => _onPageChanged(state, i),
                      itemBuilder: (context, i) => _BillboardSlide(
                        vendor: _featured[i],
                        active: i == activeIndex,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: topInset + 12,
                  left: 26,
                  right: 26,
                  child: Row(
                    children: [
                      _GlassCircleButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back to Home',
                        onTap: state.backHome,
                      ),
                      const Spacer(),
                      _GlassCircleButton(
                        icon: Icons.share_rounded,
                        tooltip: 'Share ${vendor.name}',
                        onTap: () => _share(vendor),
                      ),
                      const SizedBox(width: 8),
                      _GlassCircleButton(
                        icon: isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isFavorite ? _favoriteRed : kInkDark,
                        tooltip: isFavorite
                            ? 'Remove ${vendor.name} from favorites'
                            : 'Save ${vendor.name} to favorites',
                        onTap: () => _toggleFavorite(vendor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // ---- Pagination dots ----
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _featured.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == activeIndex ? 20 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == activeIndex
                          ? kBrand
                          : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
          // ---- Partner label ----
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                const Icon(Icons.verified_rounded, size: 13, color: kBrand),
                const SizedBox(width: 5),
                const Expanded(
                  child: Text(
                    'Participating Partner • Limbe, Cameroon',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.6,
                      fontWeight: FontWeight.w800,
                      color: kGreenDeep,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: kGreenSoft,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: kBrand.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 11, color: kBrand),
                      const SizedBox(width: 3),
                      Text(
                        vendor.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: kGreenDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // ---- Merchant selector strip ----
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: SizedBox(
              height: 38,
              child: ScrollConfiguration(
                behavior: const _DragScrollBehavior(),
                child: ListView.separated(
                  key: _stripKey,
                  controller: _strip,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: _featured.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final v = _featured[i];
                    return _MerchantPill(
                      key: _pillKeys.putIfAbsent(v.id, GlobalKey.new),
                      label: v.name,
                      active: v.id == vendor.id,
                      onTap: () => _selectVendor(state, v, i),
                    );
                  },
                ),
              ),
            ),
          ),
          // ---- Menu tabs ----
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              children: [
                _TabSwitch(
                  tab: _tab,
                  onChanged: (t) => setState(() {
                    _tab = t;
                    _category = 'All';
                  }),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: kGreenSoft,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: kBrand.withValues(alpha: 0.18)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PulsingDot(size: 5),
                      SizedBox(width: 4),
                      Text(
                        'Live menu',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: kGreenDeep,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // ---- Category filter row ----
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(
              height: 32,
              child: ScrollConfiguration(
                behavior: const _DragScrollBehavior(),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _CategoryChip(
                      label: 'All',
                      active: activeCat == 'All',
                      onTap: () => setState(() => _category = 'All'),
                    ),
                    for (final c in cats) ...[
                      const SizedBox(width: 7),
                      _CategoryChip(
                        label: _categoryLabel(c),
                        active: activeCat == c,
                        onTap: () => setState(() => _category = c),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // ---- Menu cards ----
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Column(
              children: [
                if (dishes.isEmpty)
                  _EmptyMenu(
                    message: _tab == 'Local Dishes'
                        ? 'No local dishes at ${vendor.name} yet.'
                        : 'Nothing in this filter yet.',
                    onReset: () => setState(() {
                      _tab = 'Popular';
                      _category = 'All';
                    }),
                  )
                else
                  for (final dish in dishes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MenuCard(
                        vendor: vendor,
                        dish: dish,
                        qty: _qtyInCart(state, vendor, dish),
                        onAdd: () => state.addVendorLine(
                          vendor,
                          CartLine(
                            id: '${vendor.id}-${dish.id}',
                            name: dish.name,
                            price: dish.price,
                            qty: 1,
                          ),
                        ),
                      ),
                    ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: kCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kLine),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        size: 15,
                        color: kGreenDeep,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${vendor.name} does not use a tablet. The rider calls ahead and buys at the counter.',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: kMuted,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Clear the floating nav bar and the cart bar above it.
          SizedBox(
            height: state.cartCount > 0
                ? kBottomNavHeight + 104
                : kBottomNavHeight + 16,
          ),
        ],
      ),
    );
  }
}

/// One photo slide of the billboard carousel.
class _BillboardSlide extends StatelessWidget {
  const _BillboardSlide({required this.vendor, required this.active});
  final Vendor vendor;
  final bool active;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: active ? 1.0 : 0.96,
    alignment: Alignment.centerLeft,
    duration: const Duration(milliseconds: 240),
    curve: Curves.easeOutCubic,
    child: Padding(
      padding: const EdgeInsets.only(right: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              vendor.img,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.3, 0.55, 1.0],
                  colors: [
                    Color(0x4D000000),
                    Color(0x00000000),
                    Color(0x14000000),
                    Color(0x99000000),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: _SlideInfoPill(vendor: vendor),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Frosted glass pill on the photo: name, rating and the swipe hint.
class _SlideInfoPill extends StatelessWidget {
  const _SlideInfoPill({required this.vendor});
  final Vendor vendor;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.84),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.94),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: kInkDark.withValues(alpha: 0.12),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    vendor.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                      letterSpacing: -0.2,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: kGreenSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 11, color: kBrand),
                      const SizedBox(width: 2),
                      Text(
                        vendor.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: kGreenDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  size: 11,
                  color: kBrand,
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    '${vendor.zone}, Limbe',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: kMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.swipe_rounded, size: 12, color: kGreenDeep),
                const SizedBox(width: 3),
                const Text(
                  'Swipe to explore',
                  style: TextStyle(
                    fontSize: 9.6,
                    fontWeight: FontWeight.w800,
                    color: kGreenDeep,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Small frosted round button used for the back, share and favorite controls.
class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.color = kInkDark,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: kInkDark.withValues(alpha: 0.14),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Material(
              color: Colors.white.withValues(alpha: 0.86),
              shape: CircleBorder(
                side: BorderSide(
                  color: Colors.white.withValues(alpha: 0.95),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(icon, size: 17, color: color),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pill in the horizontal merchant selector strip.
class _MerchantPill extends StatelessWidget {
  const _MerchantPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    decoration: BoxDecoration(
      color: active ? kGreen : Colors.white.withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: active ? kGreen : kLine, width: 1),
      boxShadow: active
          ? [
              BoxShadow(
                color: kBrand.withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ]
          : null,
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: kBrand.withValues(alpha: 0.10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active
                    ? Icons.restaurant_rounded
                    : Icons.restaurant_outlined,
                size: 12,
                color: active ? Colors.white : kMuted,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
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

/// The "Popular" / "Local Dishes" tab switch.
class _TabSwitch extends StatelessWidget {
  const _TabSwitch({required this.tab, required this.onChanged});
  final String tab;
  final ValueChanged<String> onChanged;

  static const _tabs = ['Popular', 'Local Dishes'];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: kLine),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final t in _tabs)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(t),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: t == tab ? kGreen : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                boxShadow: t == tab
                    ? [
                        BoxShadow(
                          color: kBrand.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                t,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: t == tab ? FontWeight.w800 : FontWeight.w600,
                  color: t == tab ? Colors.white : kMuted,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Chip in the compact category filter row.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: active ? kGreenSoft : kCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: active ? kBrand : kLine),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.2,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          color: active ? kGreenDeep : kMuted,
        ),
      ),
    ),
  );
}

/// Uber Eats-style menu card: text on the left, square photo on the right
/// with the emerald plus button over its corner. Tapping opens the item sheet.
class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.vendor,
    required this.dish,
    required this.qty,
    required this.onAdd,
  });
  final Vendor vendor;
  final Dish dish;
  final int qty;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final description = dish.description?.trim() ?? '';
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: kInkDark.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showItemSheet(context, vendor, dish),
          splashColor: kBrand.withValues(alpha: 0.06),
          highlightColor: kBrand.withValues(alpha: 0.03),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFBBF2D2).withValues(alpha: 0.75),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dish.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: kInkDark,
                          height: 1.25,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        description.isNotEmpty
                            ? description
                            : '${_categoryLabel(dish.category)} • Made fresh in ${vendor.zone}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: kMuted,
                          height: 1.32,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Text(
                            xaf(dish.price),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: kGreenDeep,
                            ),
                          ),
                          if (qty > 0) ...[
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: kGreenSoft,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: kBrand.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Text(
                                '×$qty in cart',
                                style: const TextStyle(
                                  fontSize: 9.2,
                                  fontWeight: FontWeight.w800,
                                  color: kGreenDeep,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 88,
                  height: 88,
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          dish.img,
                          width: 88,
                          height: 88,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: _AddButton(dishName: dish.name, onTap: onAdd),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Emerald plus control that adds the dish to the cart through AppState.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.dishName, required this.onTap});
  final String dishName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Add $dishName',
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

/// Shown when the active tab and category have no dishes.
class _EmptyMenu extends StatelessWidget {
  const _EmptyMenu({required this.message, required this.onReset});
  final String message;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
    decoration: BoxDecoration(
      color: kCard,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kLine),
    ),
    child: Column(
      children: [
        const Icon(Icons.restaurant_menu_rounded, size: 22, color: kGreenDeep),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: kSmall),
        const SizedBox(height: 10),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onReset,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: kGreenSoft,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kBrand.withValues(alpha: 0.3)),
            ),
            child: const Text(
              'Show full menu',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: kGreenDeep,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
