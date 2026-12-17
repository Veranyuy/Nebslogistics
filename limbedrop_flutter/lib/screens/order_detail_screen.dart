import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';

class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key});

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
      return const Center(child: Text('No order selected.', style: kSmall));
    }
    final zone = zoneById(order.zoneId, order.city);
    final pickupLabel = order.kind == OrderKind.parcel
        ? 'Picked up at ${order.pickup}'
        : order.pickup;

    final steps = [
      (
        'Order Confirmed',
        'Paid with ${order.payment.label}',
        clock(order.placedAt),
      ),
      (
        'Assigned to ${order.rider}',
        'NEBS T Logistics • motorcycle',
        clock(order.placedAt + 3 * 60000),
      ),
      (
        'Sourcing at Depot / Vendor',
        pickupLabel,
        clock(order.placedAt + 11 * 60000),
      ),
      (
        'En Route to Drop-off',
        'Rider is riding to ${zone.name}',
        clock(order.placedAt + 16 * 60000),
      ),
      ('Completed', 'Handed over to you', clock(order.placedAt + 21 * 60000)),
    ];

    final items = order.vendorAmountXaf;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 16, 8),
          child: Row(
            children: [
              CircleBack(onTap: () => app.open(AppScreen.orders)),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Order #${order.id} • ${app.cityLabel}',
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: kInk,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${order.kind.label} • placed ${clock(order.placedAt)}',
                        maxLines: 1,
                        softWrap: false,
                        style: kSmall,
                      ),
                    ),
                  ],
                ),
              ),
              StateTag(order),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
            children: [
              if (order.delayed) ...[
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
                  child: const Text(
                    delayNotice,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF8A4B08),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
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
              const CapsLabel('ORDER PROGRESS'),
              const SizedBox(height: 6),
              for (var i = 0; i < steps.length; i++)
                _TimelineStep(
                  label: steps[i].$1,
                  detail: steps[i].$2,
                  time: steps[i].$3,
                  reached:
                      i < order.status.index ||
                      (order.isDelivered && i <= order.status.index),
                  active: i == order.status.index && !order.isDelivered,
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
              if (order.isLive) ...[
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
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16 + kBottomNavHeight),
          child: Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Call Assistant',
                  icon: Icons.phone_outlined,
                  height: 46,
                  onTap: () => _open('tel:+237675221100'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlineButton(
                  label: 'WhatsApp',
                  icon: Icons.chat_bubble_outline_rounded,
                  height: 46,
                  onTap: () => _open('https://wa.me/237675221100'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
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
