import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Filter pills in showcase order; any other category follows them.
const _categoryOrder = ['Local Dishes', 'Grills', 'Drinks'];

class VendorScreen extends StatefulWidget {
  const VendorScreen({super.key});

  @override
  State<VendorScreen> createState() => _VendorScreenState();
}

class _VendorScreenState extends State<VendorScreen> {
  String _category = 'Popular';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final vendor = state.vendor;
    final available = {for (final d in vendor.dishes) d.category};
    final categories = [
      'Popular',
      ..._categoryOrder.where(available.contains),
      ...available.where((c) => !_categoryOrder.contains(c)),
    ];
    final dishes = _category == 'Popular'
        ? vendor.dishes
        : vendor.dishes.where((d) => d.category == _category).toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(vendor.img, fit: BoxFit.cover),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [Color(0x55000000), Color(0x00000000)],
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 12,
                  child: CircleBack(onTap: state.backHome, onImage: true),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vendor.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: kInk,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Participating Partner',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: kMuted,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: kGreenSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 12, color: kBrand),
                      const SizedBox(width: 4),
                      Text(
                        '${vendor.rating}',
                        style: const TextStyle(
                          fontSize: 11,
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
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final c in categories)
                  GestureDetector(
                    onTap: () => setState(() => _category = c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: c == _category ? kGreen : kCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: c == _category ? kGreen : kLine,
                        ),
                      ),
                      child: Text(
                        c,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: c == _category
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: c == _category ? Colors.white : kMuted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Column(
              children: [
                if (dishes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('Nothing in this category yet.', style: kSmall),
                  )
                else
                  for (final dish in dishes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _DishRow(
                        dish: dish,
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
          SizedBox(
            height: state.cartCount > 0
                ? kBottomNavHeight + 96
                : kBottomNavHeight + 12,
          ),
        ],
      ),
    );
  }
}

class _DishRow extends StatelessWidget {
  const _DishRow({required this.dish, required this.onAdd});
  final Dish dish;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kLine),
    ),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset(
            dish.img,
            width: 78,
            height: 78,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dish.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: kInk,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                xaf(dish.price),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: kGreenDeep,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: kGreen,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onAdd,
            child: SizedBox(
              width: 32,
              height: 32,
              child: Semantics(
                button: true,
                label: 'Add ${dish.name}',
                child: const Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
