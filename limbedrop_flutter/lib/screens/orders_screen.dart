import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/checkout_sheet.dart';
import '../widgets/common.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final orders = state.allOrders;

    if (orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: kGreenSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  size: 26,
                  color: kGreen,
                ),
              ),
              const SizedBox(height: 14),
              const Text('No orders yet', style: kTitle),
              const SizedBox(height: 6),
              const Text(
                'Your orders will show here after you place one.',
                textAlign: TextAlign.center,
                style: kSmall,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 160,
                child: PrimaryButton(
                  label: 'Go to Home',
                  onTap: state.backHome,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${orders.length} order${orders.length == 1 ? '' : 's'}',
                style: kSmall,
              ),
              const SizedBox(height: 2),
              const Text('My Orders', style: kTitle),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              16,
              4,
              16,
              20 + kBottomNavHeight,
            ),
            children: [
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < orders.length; i++) ...[
                      _OrderRow(
                        order: orders[i],
                        zoneName: state.zoneName(orders[i]),
                        onOpen: () => state.openOrder(orders[i].id),
                        onCancel: () => state.cancelOrder(orders[i].id),
                        onReorder: () {
                          final draft = state.draftFrom(orders[i].id);
                          if (draft == null) return;
                          showCheckoutSheet(
                            context,
                            draft,
                            zoneId: state.zoneFor(orders[i].id),
                          );
                        },
                      ),
                      if (i < orders.length - 1)
                        Container(height: 1, color: kLine),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.order,
    required this.zoneName,
    required this.onOpen,
    required this.onCancel,
    required this.onReorder,
  });
  final OrderModel order;
  final String zoneName;
  final VoidCallback onOpen;
  final VoidCallback onCancel;
  final VoidCallback onReorder;

  @override
  Widget build(BuildContext context) {
    final live = order.isLive;

    return Column(
      children: [
        InkWell(
          onTap: onOpen,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${order.kindLabel} · #${order.id}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${whenLabel(order.placedAt)} · $zoneName',
                        style: const TextStyle(fontSize: 10.5, color: kMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  xaf(order.totalXaf),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 10, 8),
          child: Row(
            children: [
              StateTag(order),
              const Spacer(),
              TextButton(
                onPressed: live ? onCancel : onReorder,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  live ? 'Cancel order' : 'Reorder',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: live ? kRed : kGreenDeep,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
