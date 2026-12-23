import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tracking_map.dart';

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'NT';
  final first = parts.first[0];
  final second = parts.length > 1 ? parts[1][0] : '';
  return (first + second).toUpperCase();
}

int _statusStep(OrderStatus status) => switch (status) {
  OrderStatus.confirmed => 0,
  OrderStatus.assigned => 1,
  OrderStatus.sourcing => 1,
  OrderStatus.enRoute => 2,
  OrderStatus.delivered => 3,
};

/// Uber Eats-style live tracking: map header with route, ETA headline,
/// horizontal status bar, courier card and order details.
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  RoadRoute? _routeInfo;

  void _onRouteInfo(RoadRoute info) {
    if (!mounted) return;
    setState(() => _routeInfo = info);
  }

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url));
    } catch (_) {
      // The prototype keeps working when the device cannot open the link.
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final order = app.trackedOrder;
    if (order == null) {
      if (app.trackedLoading) {
        return const Center(
          child: CircularProgressIndicator(strokeWidth: 2.4, color: kBrand),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            app.trackedMissing
                ? 'Order not found. Check the tracking link.'
                : 'No order selected.',
            textAlign: TextAlign.center,
            style: kSmall,
          ),
        ),
      );
    }
    final zone = app.zoneForOrder(order);
    final pickupLabel = order.kind == OrderKind.parcel
        ? 'Picked up at ${order.pickup}'
        : order.pickup;

    final delivered = order.deliveredAt;
    int cappedEstimate(int ms) =>
        delivered != null && ms > delivered ? delivered : ms;
    final assignedAt =
        order.acceptedAt ?? cappedEstimate(order.placedAt + 3 * 60000);
    final sourcingAt =
        order.pickedUpAt ?? cappedEstimate(order.placedAt + 11 * 60000);
    final pickedUp = order.pickedUpAt;
    final enRouteAt = pickedUp != null
        ? (delivered != null && delivered > pickedUp
              ? pickedUp + (delivered - pickedUp) ~/ 2
              : pickedUp)
        : cappedEstimate(order.placedAt + 16 * 60000);
    final completedAt = delivered ?? order.placedAt + 21 * 60000;

    final steps = [
      (
        'Order Confirmed',
        'Paid with ${order.payment.label}',
        clock(order.placedAt),
      ),
      (
        'Assigned to ${order.rider}',
        'NEBS T Logistics • motorcycle',
        clock(assignedAt),
      ),
      ('Sourcing at Depot / Vendor', pickupLabel, clock(sourcingAt)),
      (
        'En Route to Drop-off',
        'Rider is riding to ${zone.name}',
        clock(enRouteAt),
      ),
      ('Completed', 'Handed over to you', clock(completedAt)),
    ];

    final items = order.vendorAmountXaf;
    final live = order.isLive && !order.isCancelled;
    final routeSeconds = _routeInfo?.durationSeconds ?? 0;
    final etaMin = routeSeconds > 0
        ? (routeSeconds / 60).ceil().clamp(1, 999)
        : ((order.placedAt + 21 * 60000 - DateTime.now().millisecondsSinceEpoch) /
                  60000)
              .round()
              .clamp(3, 45);
    final stepIndex = order.isCancelled ? 0 : _statusStep(order.status);
    final headline = order.isCancelled
        ? 'Order cancelled'
        : order.isDelivered
        ? 'Delivered'
        : switch (order.status) {
            OrderStatus.confirmed => 'Order confirmed',
            OrderStatus.assigned => 'Rider assigned',
            OrderStatus.sourcing => 'Preparing your order',
            OrderStatus.enRoute => 'Your rider is on the way',
            OrderStatus.delivered => 'Delivered',
          };
    final sub = order.isCancelled
        ? 'Cancelled at ${clock(order.cancelledAt!)}'
        : order.isDelivered
        ? 'Handed over at ${clock(delivered ?? order.placedAt)}'
        : 'Arriving in $etaMin min • ${zone.name}';

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        TrackingMap(
          order: order,
          zoneName: zone.name,
          live: live,
          onRouteInfo: _onRouteInfo,
          onBack: () => app.open(AppScreen.orders),
        ),
        Transform.translate(
          offset: const Offset(0, -22),
          child: Container(
            decoration: const BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8E0E8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          headline,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: kInkDark,
                            letterSpacing: -0.6,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          sub,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: kMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  StateTag(order),
                ],
              ),
              const SizedBox(height: 14),
              _StepBar(
                stepIndex: stepIndex,
                cancelled: order.isCancelled,
              ),
              if (order.delayed) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF2C98A)),
                  ),
                  child: Text(
                    order.delayNote ?? delayNotice,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF8A4B08),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              // ---- Courier card ----
              Container(
                padding: const EdgeInsets.all(12),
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
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: kGreenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        _initials(order.rider),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: kGreenDeep,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.rider,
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
                            order.kind == OrderKind.parcel
                                ? 'NEBS T courier • motorcycle'
                                : 'Your NEBS T courier • motorcycle',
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
                    const SizedBox(width: 6),
                    _CourierButton(
                      icon: Icons.chat_rounded,
                      tooltip: 'Message on WhatsApp',
                      onTap: () => _open(
                        'https://wa.me/237675221100?text=${Uri.encodeComponent('Track ${order.id} live: ${app.trackingLink(order.id)}')}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CourierButton(
                      icon: Icons.phone_rounded,
                      tooltip: 'Call courier',
                      onTap: () => _open('tel:+237675221100'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // ---- Order details ----
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Order details',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: kInkDark,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        Text(
                          'Order #${order.id}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: kMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final line in order.lines)
                      _SumRow(
                        label:
                            '${line.qty > 1 ? '${line.qty} × ' : ''}${line.name}',
                        value: xaf(line.price * line.qty),
                      ),
                    if (order.note != null)
                      _SumRow(
                        label: 'Details',
                        value: order.note!,
                        muted: true,
                        block: true,
                      ),
                    if (order.landmark != null)
                      _SumRow(
                        label: 'Landmark',
                        value: order.landmark!,
                        muted: true,
                        block: true,
                      ),
                    if (order.phone != null)
                      _SumRow(
                        label: 'Contact',
                        value: order.phone!,
                        muted: true,
                        block: true,
                      ),
                    _SumRow(label: 'Vendor / Item Amount', value: xaf(items)),
                    const Divider(height: 18, color: kLine),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'NEBS T Delivery Fee',
                            style: TextStyle(fontSize: 11.5, color: kMuted),
                          ),
                        ),
                        Text(
                          xaf(order.deliveryFeeXaf),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: kInk,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Expanded(
                          child: Text(
                            'Total to pay',
                            style: TextStyle(fontSize: 11.5, color: kMuted),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              xaf(order.totalXaf),
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: kGreenDeep,
                              ),
                            ),
                            Text(
                              order.payment.label,
                              style: const TextStyle(
                                fontSize: 10,
                                color: kMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const CapsLabel('ORDER UPDATES'),
              const SizedBox(height: 8),
              for (var i = 0; i < steps.length; i++)
                _TimelineStep(
                  label: steps[i].$1,
                  detail: steps[i].$2,
                  time: steps[i].$3,
                  reached:
                      i < order.status.index ||
                      (order.isDelivered && i <= order.status.index),
                  active:
                      i == order.status.index &&
                      !order.isDelivered &&
                      !order.isCancelled,
                  last: i == steps.length - 1,
                ),
              if (order.cancelledAt != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDECEC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Order cancelled at ${clock(order.cancelledAt!)}.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: kRed,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              if (order.isLive && !app.liveMode) ...[
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    onPressed: () => app.advance(order.id),
                    child: const Text(
                      'Advance delivery step (demo)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: kMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: kBottomNavHeight + 24),
            ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CourierButton extends StatelessWidget {
  const _CourierButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: kGreenSoft,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 18, color: kGreenDeep),
          ),
        ),
      ),
    ),
  );
}

/// Horizontal status steps: Confirmed, Preparing, On the way, Delivered.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.stepIndex, required this.cancelled});
  final int stepIndex;
  final bool cancelled;

  static const _steps = [
    (Icons.receipt_long_rounded, 'Confirmed'),
    (Icons.restaurant_rounded, 'Preparing'),
    (Icons.two_wheeler_rounded, 'On the way'),
    (Icons.home_rounded, 'Delivered'),
  ];

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < _steps.length; i++)
        Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: i == 0
                            ? Colors.transparent
                            : (stepIndex >= i && !cancelled ? kBrand : kLine),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: stepIndex >= i && !cancelled ? kGreen : kSurface,
                      border: Border.all(
                        color: stepIndex >= i && !cancelled ? kGreen : kLine,
                        width: 1.5,
                      ),
                      boxShadow: i == stepIndex && !cancelled
                          ? [
                              BoxShadow(
                                color: kBrand.withValues(alpha: 0.30),
                                spreadRadius: 4,
                                blurRadius: 0,
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      _steps[i].$1,
                      size: 16,
                      color: stepIndex >= i && !cancelled
                          ? Colors.white
                          : kMuted,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: i == _steps.length - 1
                            ? Colors.transparent
                            : (stepIndex > i && !cancelled ? kBrand : kLine),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                _steps[i].$2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.2,
                  fontWeight: i == stepIndex
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: i == stepIndex ? kGreenDeep : kMuted,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _SumRow extends StatelessWidget {
  const _SumRow({
    required this.label,
    required this.value,
    this.muted = false,
    this.block = false,
  });
  final String label;
  final String value;
  final bool muted;
  final bool block;

  @override
  Widget build(BuildContext context) => block
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: kMuted,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: kMuted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        )
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                flex: 5,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: muted ? kMuted : kInk,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                flex: 4,
                child: Align(
                  alignment: Alignment.topRight,
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: muted ? kMuted : kInk,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.detail,
    required this.time,
    required this.reached,
    required this.active,
    required this.last,
  });

  final String label;
  final String detail;
  final String time;
  final bool reached;
  final bool active;
  final bool last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 22,
          child: Column(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: reached ? kGreen : kSurface,
                  border: Border.all(
                    color: reached || active ? kGreen : kLine,
                    width: 1.5,
                  ),
                ),
                child: reached
                    ? const Icon(
                        Icons.check_rounded,
                        size: 12,
                        color: Colors.white,
                      )
                    : active
                    ? Center(
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: kGreen,
                          ),
                        ),
                      )
                    : null,
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 1.5,
                    color: reached || active ? kBrand : kLine,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active
                        ? kGreenDeep
                        : reached
                        ? kInk
                        : kMuted,
                    height: 1.35,
                  ),
                ),
                if (reached) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: kMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (reached || active)
          Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 2, left: 6),
              child: Text(
                time,
                style: const TextStyle(fontSize: 10, color: kMuted),
              ),
            ),
          ),
      ],
    ),
  );
}
