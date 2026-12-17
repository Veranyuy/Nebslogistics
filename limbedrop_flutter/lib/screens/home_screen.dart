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

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final q = _search.text.trim().toLowerCase();
    final shops = q.isEmpty
        ? vendors.take(3).toList()
        : vendors
              .where(
                (v) =>
                    v.name.toLowerCase().contains(q) ||
                    v.dishes.any((d) => d.name.toLowerCase().contains(q)),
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
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () => showCitySheet(context),
                child: Text(
                  state.cityLabel,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                    height: 1.2,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => showCitySheet(context),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: kMuted,
                ),
              ),
              const Spacer(),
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
              color: kCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kLine),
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
                      child: _ServiceCard(
                        icon: Icons.local_fire_department_rounded,
                        title: 'Food Vendors',
                        sub: 'Local meals & grills',
                        onTap: () => state.openVendor('half-mile'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ServiceCard(
                        icon: Icons.local_gas_station_rounded,
                        title: 'Gas Assistance',
                        sub: 'Refill swap & cylinders',
                        onTap: () => state.open(AppScreen.gas),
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
                      child: _ServiceCard(
                        icon: Icons.shopping_cart_rounded,
                        title: 'Market Shopping',
                        sub: 'Custom market list & pickup',
                        onTap: () => state.open(AppScreen.parcel),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ServiceCard(
                        icon: Icons.bolt_rounded,
                        title: 'Send a Parcel',
                        sub: 'Fast city courier',
                        onTap: () => state.open(AppScreen.parcel),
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
                      child: _ServiceCard(
                        icon: Icons.storefront_rounded,
                        title: 'Local Shops',
                        sub: 'Supermarkets & provisions',
                        onTap: () => state.openVendor('bota-market'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ServiceCard(
                        icon: Icons.local_pharmacy_rounded,
                        title: 'Pharmacy & Errands',
                        sub: 'Medicine pickup & tasks',
                        onTap: () => state.open(AppScreen.parcel),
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
                onTap: () => state.openVendor('half-mile'),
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
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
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

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: kCard,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: kGreenSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: kBrand),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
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
              sub,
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
