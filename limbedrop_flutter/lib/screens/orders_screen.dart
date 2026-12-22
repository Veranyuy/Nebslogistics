import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/checkout_sheet.dart';
import '../widgets/common.dart';

IconData _kindIcon(OrderKind kind) => switch (kind) {
  OrderKind.food => Icons.restaurant_rounded,
  OrderKind.groceries => Icons.shopping_basket_rounded,
  OrderKind.gas => Icons.local_gas_station_rounded,
  OrderKind.parcel => Icons.inventory_2_rounded,
};

int _statusStep(OrderStatus status) => switch (status) {
  OrderStatus.confirmed => 0,
  OrderStatus.assigned => 1,
  OrderStatus.sourcing => 1,
  OrderStatus.enRoute => 2,
  OrderStatus.delivered => 3,
};

String _statusHeadline(OrderStatus status) => switch (status) {
  OrderStatus.confirmed => 'Order confirmed',
  OrderStatus.assigned => 'Rider assigned',
  OrderStatus.sourcing => 'Preparing your order',
  OrderStatus.enRoute => 'On the way to you',
  OrderStatus.delivered => 'Delivered',
};

/// Uber Eats-style Orders tab: ongoing cards with live progress on top,
/// then past orders with Reorder buttons.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final orders = state.allOrders;

    if (orders.isEmpty) return _EmptyOrders(onBrowse: () => state.selectTab(AppScreen.vendor));

    final active = orders.where((o) => o.isLive).toList();
    final past = orders.where((o) => !o.isLive).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, kBottomNavHeight + 24),
      children: [
        const Text(
          'Orders',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: kInkDark,
            letterSpacing: -0.8,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${orders.length} order${orders.length == 1 ? '' : 's'} in ${state.selectedCity}',
          style: kSmall,
        ),
        if (active.isNotEmpty) ...[
          const SizedBox(height: 18),
          const SectionHeader(title: 'Ongoing'),
          const SizedBox(height: 10),
          for (final o in active)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ActiveOrderCard(order: o, state: state),
            ),
        ],
        if (past.isNotEmpty) ...[
          const SizedBox(height: 10),
          const SectionHeader(title: 'Past orders'),
          const SizedBox(height: 10),
          for (final o in past)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PastOrderCard(
                order: o,
                zoneName: state.zoneName(o),
                onOpen: () => state.openOrder(o.id),
                onReorder: () {
                  final draft = state.draftFrom(o.id);
                  if (draft == null) return;
                  showCheckoutSheet(
                    context,
                    draft,
                    zoneId: state.zoneFor(o.id),
                  );
                },
              ),
            ),
        ],
      ],
    );
  }
}

class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders({required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
        child: Text(
          'Orders',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: kInkDark,
            letterSpacing: -0.8,
            height: 1.15,
          ),
        ),
      ),
      Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: kGreenSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    size: 28,
                    color: kGreen,
                  ),
                ),
                const SizedBox(height: 14),
                const Text('No orders yet', style: kTitle),
                const SizedBox(height: 6),
                const Text(
                  'When you place an order, it will show here with live tracking.',
                  textAlign: TextAlign.center,
                  style: kSmall,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: 200,
                  child: PrimaryButton(
                    label: 'Browse restaurants',
                    onTap: onBrowse,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class _ActiveOrderCard extends StatelessWidget {
  const _ActiveOrderCard({required this.order, required this.state});
  final OrderModel order;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final step = _statusStep(order.status);
    final progress = (step / 3).clamp(0.08, 1.0);
    final etaMin = ((order.placedAt + 21 * 60000 - DateTime.now().millisecondsSinceEpoch) / 60000).round().clamp(3, 45);
    final summary = order.lines.isEmpty
        ? '${order.kindLabel} errand'
        : order.lines.map((l) => '${l.qty} × ${l.name}').join(', ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLine),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: 0.06),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _KindTile(icon: _kindIcon(order.kind)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.pickup,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: kInkDark,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Order #${order.id} • ${order.kindLabel}',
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
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  _statusHeadline(order.status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: kGreenDeep,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.schedule_rounded, size: 13, color: kBrand),
              const SizedBox(width: 3),
              Text(
                '~$etaMin min',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: kGreenSoft,
              valueColor: const AlwaysStoppedAnimation<Color>(kBrand),
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w500,
                    color: kMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                xaf(order.totalXaf),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => state.cancelOrder(order.id),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                  child: Text(
                    'Cancel order',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: kRed,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              _SmallPillButton(
                label: 'Track order',
                onTap: () => state.openOrder(order.id),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PastOrderCard extends StatelessWidget {
  const _PastOrderCard({
    required this.order,
    required this.zoneName,
    required this.onOpen,
    required this.onReorder,
  });
  final OrderModel order;
  final String zoneName;
  final VoidCallback onOpen;
  final VoidCallback onReorder;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kLine),
    ),
    child: Column(
      children: [
        InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              _KindTile(icon: _kindIcon(order.kind)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.pickup,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: kInkDark,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${whenLabel(order.placedAt)} • $zoneName',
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
              Text(
                xaf(order.totalXaf),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            StateTag(order),
            const Spacer(),
            _SmallPillButton(
              label: 'Details',
              filled: false,
              onTap: onOpen,
            ),
            const SizedBox(width: 6),
            _SmallPillButton(label: 'Reorder', onTap: onReorder),
          ],
        ),
      ],
    ),
  );
}

class _KindTile extends StatelessWidget {
  const _KindTile({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: kGreenSoft,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Icon(icon, size: 20, color: kGreenDeep),
  );
}

class _SmallPillButton extends StatelessWidget {
  const _SmallPillButton({
    required this.label,
    required this.onTap,
    this.filled = true,
  });
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) => Material(
    color: filled ? kGreen : kGreenSoft,
    shape: StadiumBorder(
      side: BorderSide(
        color: filled ? kGreen : kBrand.withValues(alpha: 0.25),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: filled ? Colors.white : kGreenDeep,
          ),
        ),
      ),
    ),
  );
}
