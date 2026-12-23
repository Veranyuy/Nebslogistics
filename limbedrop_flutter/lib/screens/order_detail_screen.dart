import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tracking_map.dart';

/// The next few turn instructions from the real road route, based on how far
/// the courier has already moved along it.
List<({IconData icon, String text, String distance})> _nextDirections(
  RoadRoute? route,
  double progress,
) {
  if (route == null || route.steps.isEmpty) return const [];
  final next = <({IconData icon, String text, String distance})>[];
  for (final step in route.steps) {
    if (step.startProgress <= progress + 0.002) continue;
    final meters = next.isEmpty
        ? (step.startProgress - progress).clamp(0.0, 1.0) * route.meters
        : step.meters;
    next.add((
      icon: step.icon,
      text: step.instruction,
      distance: _metersLabel(meters),
    ));
    if (next.length == 3) break;
  }
  return next;
}

String _metersLabel(double meters) {
  if (meters < 15) return '';
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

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

/// Bolt Food / Uber Eats style live tracking: full-screen light map behind a
/// draggable bottom sheet. The map frames the active street corridor; the
/// sheet holds status, ETA countdown, courier card and order details.
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  RoadRoute? _routeInfo;
  double _remainingMeters = 0;
  double _progress = 0;
  DateTime? _etaDeadline;
  final ValueNotifier<double> _sheetHeight = ValueNotifier<double>(0);
  final ValueNotifier<bool> _mapExpanded = ValueNotifier<bool>(false);
  final DraggableScrollableController _sheet =
      DraggableScrollableController();

  static const double _sheetMin = 0.16;
  static const double _sheetInitial = 0.44;
  static const double _sheetMax = 0.88;

  @override
  void dispose() {
    _sheetHeight.dispose();
    _mapExpanded.dispose();
    _sheet.dispose();
    super.dispose();
  }

  /// Quick toggle: collapse the sheet to show the map, or open full details.
  void _toggleMap() {
    if (!_sheet.isAttached) return;
    final collapse = _sheet.size > 0.3;
    _sheet.animateTo(
      collapse ? _sheetMin : _sheetMax,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _onTracking(TrackingInfo info) {
    if (!mounted) return;
    final deadline = DateTime.now().add(
      Duration(milliseconds: (info.remainingSeconds * 1000).round()),
    );
    setState(() {
      _routeInfo = info.route;
      _remainingMeters = info.remainingMeters;
      _progress = info.progress;
      _etaDeadline = deadline;
    });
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

    final live = order.isLive && !order.isCancelled;
    final headline = order.isCancelled
        ? 'Order cancelled'
        : order.isDelivered
        ? 'Delivered'
        : switch (order.status) {
            OrderStatus.confirmed => 'Order confirmed',
            OrderStatus.assigned => 'Preparing',
            OrderStatus.sourcing => 'Preparing',
            OrderStatus.enRoute => 'On the way',
            OrderStatus.delivered => 'Delivered',
          };
    final fallbackDeadline = DateTime.now().add(
      Duration(
        seconds: (_routeInfo?.durationSeconds ?? 0) > 0
            ? _routeInfo!.durationSeconds.round()
            : 9 * 60,
      ),
    );
    final deadline = _etaDeadline ?? fallbackDeadline;
    final distanceMeters = _remainingMeters > 0
        ? _remainingMeters
        : (_routeInfo?.meters ?? 0);
    final directions = _nextDirections(_routeInfo, _progress);

    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final bottomInset = MediaQuery.paddingOf(context).bottom;
        return Stack(
          fit: StackFit.expand,
          children: [
            TrackingMap(
              order: order,
              zoneName: zone.name,
              live: live,
              onBack: () => app.open(AppScreen.orders),
              sheetHeight: _sheetHeight,
              mapExpanded: _mapExpanded,
              onToggleMap: _toggleMap,
              onTracking: _onTracking,
            ),
            NotificationListener<DraggableScrollableNotification>(
              onNotification: (n) {
                final px = (n.extent * height).clamp(0.0, height);
                _mapExpanded.value = n.extent <= 0.27;
                if ((px - _sheetHeight.value).abs() > 0.5) {
                  // Update after layout so the recenter button and map fit
                  // see the new sheet height without rebuilding mid-layout.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _sheetHeight.value = px;
                  });
                }
                return false;
              },
              child: DraggableScrollableSheet(
                controller: _sheet,
                initialChildSize: _sheetInitial,
                minChildSize: _sheetMin,
                maxChildSize: _sheetMax,
                snap: true,
                builder: (context, scrollController) => _TrackingSheet(
                  scrollController: scrollController,
                  order: order,
                  zoneName: zone.name,
                  live: live,
                  delivered: order.isDelivered && !order.isCancelled,
                  cancelled: order.isCancelled,
                  headline: headline,
                  steps: steps,
                  deadline: deadline,
                  distanceMeters: distanceMeters,
                  directions: directions,
                  bottomInset: bottomInset,
                  onAdvance: order.isLive && !app.liveMode
                      ? () => app.advance(order.id)
                      : null,
                  onMessage: () => _open(
                    'https://wa.me/237675221100?text=${Uri.encodeComponent('Track ${order.id} live: ${app.trackingLink(order.id)}')}',
                  ),
                  onCall: () => _open('tel:+237675221100'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TrackingSheet extends StatelessWidget {
  const _TrackingSheet({
    required this.scrollController,
    required this.order,
    required this.zoneName,
    required this.live,
    required this.delivered,
    required this.cancelled,
    required this.headline,
    required this.steps,
    required this.deadline,
    required this.distanceMeters,
    required this.directions,
    required this.bottomInset,
    required this.onAdvance,
    required this.onMessage,
    required this.onCall,
  });

  final ScrollController scrollController;
  final OrderModel order;
  final String zoneName;
  final bool live;
  final bool delivered;
  final bool cancelled;
  final String headline;
  final List<(String, String, String)> steps;
  final DateTime deadline;
  final double distanceMeters;
  final List<({IconData icon, String text, String distance})> directions;
  final double bottomInset;
  final VoidCallback? onAdvance;
  final VoidCallback onMessage;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final sheet = Container(
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: kInkDark.withValues(alpha: 0.14),
            blurRadius: 26,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView(
        controller: scrollController,
        padding: EdgeInsets.zero,
        physics: const ClampingScrollPhysics(),
        children: [
          // Pill drag handle.
          Center(
            child: Container(
              width: 42,
              height: 4.5,
              margin: const EdgeInsets.only(top: 10, bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFD8E0E8),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (cancelled || delivered)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          headline,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: kInkDark,
                            letterSpacing: -0.6,
                            height: 1.15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      StateTag(order),
                    ],
                  )
                else ...[
                  // Crisp ETA header: big delivery time with a small label, so
                  // it stays readable when the sheet is half closed.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        clock(deadline.millisecondsSinceEpoch),
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: kInkDark,
                          letterSpacing: -0.8,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 2),
                          child: Text(
                            'Estimated delivery',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: kMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          headline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: kGreenDeep,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StateTag(order),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                if (cancelled)
                  Text(
                    'Cancelled at ${clock(order.cancelledAt ?? order.placedAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: kMuted,
                    ),
                  )
                else if (delivered)
                  Text(
                    'Handed over at ${clock(order.deliveredAt ?? order.placedAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: kMuted,
                    ),
                  )
                else
                  _EtaLine(
                    deadline: deadline,
                    distanceMeters: distanceMeters,
                    zoneName: zoneName,
                  ),
                const SizedBox(height: 12),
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
                  const SizedBox(height: 12),
                ],
                if (!delivered && !cancelled && directions.isNotEmpty) ...[
                  const CapsLabel('DIRECTIONS'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: kCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kLine),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < directions.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: i == 0
                                        ? kGreenSoft
                                        : kSurface,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: kLine),
                                  ),
                                  child: Icon(
                                    directions[i].icon,
                                    size: 16,
                                    color: i == 0 ? kGreenDeep : kMuted,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    directions[i].text,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: i == 0
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: i == 0 ? kInkDark : kMuted,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                                if (directions[i].distance.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    directions[i].distance,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: i == 0 ? kGreenDeep : kMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                const CapsLabel('ORDER PROGRESS'),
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
                const SizedBox(height: 14),
                // ---- Courier card ----
                Container(
                  padding: const EdgeInsets.all(11),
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
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: kGreenSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          _initials(order.rider),
                          style: const TextStyle(
                            fontSize: 13.5,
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
                              'NEBS T courier • motorcycle',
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
                        onTap: onMessage,
                      ),
                      const SizedBox(width: 8),
                      _CourierButton(
                        icon: Icons.phone_rounded,
                        tooltip: 'Call courier',
                        onTap: onCall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // ---- Expandable order details ----
                _OrderDetailsCard(order: order),
                if (live && onAdvance != null) ...[
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      onPressed: onAdvance,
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
                const SizedBox(height: 10),
                const Center(
                  child: Text(
                    'Map data © OpenStreetMap contributors',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                      color: kMuted,
                    ),
                  ),
                ),
                SizedBox(height: bottomInset + 22),
              ],
            ),
          ),
        ],
      ),
    );
    // Let mouse users drag the sheet and scroll its contents on web as well.
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
          PointerDeviceKind.trackpad,
        },
      ),
      child: sheet,
    );
  }
}

/// Live ETA countdown line: minutes left and road distance from OSRM.
class _EtaLine extends StatefulWidget {
  const _EtaLine({
    required this.deadline,
    required this.distanceMeters,
    required this.zoneName,
  });
  final DateTime deadline;
  final double distanceMeters;
  final String zoneName;

  @override
  State<_EtaLine> createState() => _EtaLineState();
}

class _EtaLineState extends State<_EtaLine> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.deadline.difference(DateTime.now());
    final mins = left.inSeconds <= 0 ? 0 : (left.inSeconds / 60).ceil();
    final arrive = mins <= 0 ? 'Arriving now' : 'Arriving in $mins min';
    final meters = widget.distanceMeters;
    final dist = meters <= 0
        ? ''
        : meters >= 1000
        ? ' • ${(meters / 1000).toStringAsFixed(1)} km'
        : ' • ${meters.round()} m';
    return Text(
      '$arrive$dist • ${widget.zoneName}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: kMuted,
      ),
    );
  }
}

/// Expandable "Order details" card inside the scrollable sheet.
class _OrderDetailsCard extends StatefulWidget {
  const _OrderDetailsCard({required this.order});
  final OrderModel order;

  @override
  State<_OrderDetailsCard> createState() => _OrderDetailsCardState();
}

class _OrderDetailsCardState extends State<_OrderDetailsCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Container(
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Semantics(
            button: true,
            label: 'Order details',
            child: InkWell(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: kGreenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        size: 15,
                        color: kGreenDeep,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Order details',
                        style: TextStyle(
                          fontSize: 14,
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
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: const Icon(
                        Icons.expand_more_rounded,
                        size: 20,
                        color: kMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1, color: kLine),
                        const SizedBox(height: 8),
                        for (final line in order.lines)
                          _SumRow(
                            label:
                                '${line.qty > 1 ? '${line.qty} × ' : ''}${line.name}',
                            value: xaf(line.price * line.qty),
                          ),
                        if (order.note != null)
                          _SumRow(
                            label: 'Notes',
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
                        _SumRow(
                          label: 'Vendor / Item Amount',
                          value: xaf(order.vendorAmountXaf),
                        ),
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
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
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
                if (reached || active) ...[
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
        Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 2, left: 6),
            child: Text(
              time,
              style: TextStyle(
                fontSize: 10,
                fontWeight: reached || active
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: reached || active ? kInk : kMuted,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
