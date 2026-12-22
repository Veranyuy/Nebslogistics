import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import 'checkout_sheet.dart';
import 'common.dart';

/// Uber Eats-style cart sheet: line items with quantity steppers, subtotal
/// and a "Go to checkout" button that opens the checkout sheet.
Future<void> showCartSheet(BuildContext context) {
  final pageContext = context;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => CartSheet(pageContext: pageContext),
  );
}

class CartSheet extends StatelessWidget {
  const CartSheet({super.key, required this.pageContext});
  final BuildContext pageContext;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final draft = state.draft;
    final lines = draft?.lines ?? const <CartLine>[];
    final subtotal = linesTotal(lines);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.82;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: kLine,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 10, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Cart',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close cart',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: kInkDark,
                  ),
                ),
              ],
            ),
          ),
          if (draft == null || lines.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottomInset),
              child: Column(
                children: [
                  const Icon(
                    Icons.shopping_bag_outlined,
                    size: 34,
                    color: kBrand,
                  ),
                  const SizedBox(height: 10),
                  const Text('Your cart is empty.', style: kSmall),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: 'Browse restaurants',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: kGreenSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      size: 18,
                      color: kGreenDeep,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          draft.pickup,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: kInkDark,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${draft.kind.label} • ${state.selectedCity}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: kMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Text(
                        'Add items',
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
            ),
            const Divider(height: 1, color: kLine),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  children: [
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _CartLineRow(
                          line: line,
                          onMinus: () =>
                              state.setCartQty(line.id, line.qty - 1),
                          onPlus: () => state.setCartQty(line.id, line.qty + 1),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: kCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kLine),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.delivery_dining_rounded,
                            size: 16,
                            color: kGreenDeep,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Delivery fee and drop-off zone are set at checkout.',
                              style: TextStyle(
                                fontSize: 10.8,
                                fontWeight: FontWeight.w500,
                                color: kMuted,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Subtotal',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: kInkDark,
                            ),
                          ),
                        ),
                        Text(
                          xaf(subtotal),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: kInkDark,
                          ),
                        ),
                      ],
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
              child: PrimaryButton(
                label: 'Go to checkout • ${xaf(subtotal)}',
                onTap: () {
                  final current = state.draft;
                  if (current == null) return;
                  Navigator.of(context).pop();
                  if (pageContext.mounted) {
                    showCheckoutSheet(
                      pageContext,
                      current,
                      zoneId: state.defaultZoneId,
                    );
                  }
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CartLineRow extends StatelessWidget {
  const _CartLineRow({
    required this.line,
    required this.onMinus,
    required this.onPlus,
  });
  final CartLine line;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kLine),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: kInkDark,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                xaf(line.price * line.qty),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: kGreenDeep,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        QtyStepper(
          qty: line.qty,
          allowRemove: true,
          onMinus: onMinus,
          onPlus: onPlus,
        ),
      ],
    ),
  );
}
