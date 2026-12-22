import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import 'common.dart';

const _itemCategoryLabels = <String, String>{
  'Grills': 'Grills & Fish',
  'Local Dishes': 'Soups & Stews',
  'Bakery': 'Snacks & Sides',
};

String _itemCategoryLabel(String category) =>
    _itemCategoryLabels[category] ?? category;

/// Uber Eats-style item detail sheet: large photo, name, price, description
/// and a quantity stepper with an "Add to cart" button.
Future<void> showItemSheet(BuildContext context, Vendor vendor, Dish dish) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ItemSheet(vendor: vendor, dish: dish),
  );
}

class ItemSheet extends StatefulWidget {
  const ItemSheet({super.key, required this.vendor, required this.dish});
  final Vendor vendor;
  final Dish dish;

  @override
  State<ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<ItemSheet> {
  int _qty = 1;

  void _add(AppState state) {
    state.addVendorLine(
      widget.vendor,
      CartLine(
        id: '${widget.vendor.id}-${widget.dish.id}',
        name: widget.dish.name,
        price: widget.dish.price,
        qty: _qty,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final vendor = widget.vendor;
    final dish = widget.dish;
    final label = _itemCategoryLabel(dish.category);
    final description = dish.description?.trim() ?? '';
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        child: Image.asset(
                          dish.img,
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '$label • ${vendor.zone}',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w800,
                              color: kInkDark,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        right: 16,
                        child: Tooltip(
                          message: 'Close item',
                          child: Material(
                            color: Colors.white.withValues(alpha: 0.92),
                            shape: const CircleBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => Navigator.of(context).pop(),
                              child: const SizedBox(
                                width: 34,
                                height: 34,
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: kInkDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dish.name,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: kInkDark,
                            height: 1.2,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              xaf(dish.price),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: kGreenDeep,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'from ${vendor.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: kMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          description.isNotEmpty
                              ? description
                              : 'Freshly made at ${vendor.name}, ${vendor.zone}. '
                                    'Your rider picks it up hot and brings it to your door.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: kMuted,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: kGreenSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: kBrand.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.local_fire_department_rounded,
                                size: 16,
                                color: kBrand,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Popular at ${vendor.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: kGreenDeep,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: kBrand,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                vendor.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: kGreenDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + bottomInset),
            decoration: BoxDecoration(
              color: kSurface,
              border: const Border(top: BorderSide(color: kLine)),
              boxShadow: [
                BoxShadow(
                  color: kInkDark.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Row(
              children: [
                QtyStepper(
                  qty: _qty,
                  onMinus: () =>
                      setState(() => _qty = _qty > 1 ? _qty - 1 : 1),
                  onPlus: () => setState(() => _qty++),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Add to cart • ${xaf(dish.price * _qty)}',
                    height: 48,
                    onTap: () => _add(state),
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
