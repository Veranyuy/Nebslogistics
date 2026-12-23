import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data.dart';
import '../services/rider_gps.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/presenter_demo.dart';
import '../widgets/rider_task_map.dart';
import 'auth_screen.dart';

class RiderScreen extends StatefulWidget {
  const RiderScreen({super.key});

  @override
  State<RiderScreen> createState() => _RiderScreenState();
}

class _RiderScreenState extends State<RiderScreen> {
  int get _tab => AppScope.of(context).riderTab;
  bool _online = true;

  AppState? _app;
  RiderGpsWatch? _gpsWatch;
  List<String> _gpsOrderIds = const [];
  RiderGpsFix? _pendingFix;
  RiderGpsFix? _sentFix;
  DateTime? _lastSentAt;
  Timer? _gpsSendTimer;
  String? _gpsError;

  @override
  void dispose() {
    _gpsSendTimer?.cancel();
    _gpsWatch?.stop();
    super.dispose();
  }

  /// Starts, keeps or stops the location watch so GPS is sent only while a
  /// delivery is on the way.
  void _applyGpsTargets(List<String> orderIds) {
    if (!mounted) return;
    final hadOrders = _gpsOrderIds.isNotEmpty;
    _gpsOrderIds = orderIds;
    if (orderIds.isEmpty) {
      if (hadOrders || _gpsWatch != null) _stopGps(hadOrders);
      return;
    }
    if (_gpsWatch != null) return;
    _gpsError = null;
    _gpsWatch = startRiderGps(onFix: _onGpsFix, onError: _onGpsError);
    setState(() {});
  }

  void _stopGps(bool refresh) {
    _gpsWatch?.stop();
    _gpsWatch = null;
    _gpsSendTimer?.cancel();
    _gpsSendTimer = null;
    _pendingFix = null;
    final hadState = _sentFix != null || _gpsError != null;
    _sentFix = null;
    _lastSentAt = null;
    _gpsError = null;
    if (refresh && hadState && mounted) setState(() {});
  }

  void _onGpsFix(RiderGpsFix fix) {
    if (!mounted) return;
    _pendingFix = fix;
    if (_gpsError != null) setState(() => _gpsError = null);
    _sendPendingFix();
  }

  void _onGpsError(String message) {
    if (!mounted) return;
    setState(() => _gpsError = message);
  }

  /// Sends at most one GPS point every four seconds. Later fixes are kept and
  /// sent when the timer ends, so the customer map stays smooth.
  void _sendPendingFix({bool force = false}) {
    final fix = _pendingFix;
    final app = _app;
    if (fix == null || app == null || _gpsOrderIds.isEmpty || !mounted) return;
    final now = DateTime.now();
    final last = _lastSentAt;
    if (!force &&
        last != null &&
        now.difference(last) < const Duration(seconds: 4)) {
      _gpsSendTimer ??= Timer(const Duration(seconds: 4), () {
        _gpsSendTimer = null;
        if (mounted) _sendPendingFix(force: true);
      });
      return;
    }
    _pendingFix = null;
    _lastSentAt = now;
    final ids = List<String>.from(_gpsOrderIds);
    for (final id in ids) {
      app.sendRiderLocation(id, fix.latitude, fix.longitude).then((ok) {
        if (!mounted) return;
        if (ok) {
          setState(() {
            _sentFix = fix;
            _gpsError = null;
          });
        } else {
          setState(
            () => _gpsError =
                'Could not send the live location. Check the connection.',
          );
        }
      });
    }
  }

  void _retryGps() => _stopGps(true);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    _app = app;
    if (app.liveMode) {
      if (!app.authChecked) {
        return const Center(
          child: CircularProgressIndicator(strokeWidth: 2.4, color: kBrand),
        );
      }
      if (app.signedInRider == null) {
        return AuthView(onBack: app.backHome);
      }
    }
    final done = app.completedOrders;
    final active = app.activeOrders;
    final earned = app.earningsToday;
    final rider = app.signedInRider;
    final riderName = rider?.name ?? assistantName;
    final online = app.liveMode ? (rider?.isOnline ?? false) : _online;
    final enRouteIds = [
      for (final o in active)
        if (o.status == OrderStatus.enRoute) o.id,
    ];
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _applyGpsTargets(enRouteIds),
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 16, 10),
          child: Row(
            children: [
              CircleBack(onTap: app.backHome),
              const SizedBox(width: 4),
              ClipOval(
                child: Image.asset(
                  'assets/img/avatars/frank.jpg',
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPress: () => showPresenterDemoControls(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NEBS T Assistant',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: kMuted,
                          letterSpacing: 0.3,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          riderName,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: kInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Material(
                color: online ? kGreenSoft : kCard,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    if (app.liveMode) {
                      app.setRiderOnline(!online);
                    } else {
                      setState(() => _online = !_online);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: online ? kBrand : kMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          online
                              ? 'ONLINE • ${app.selectedCity.toUpperCase()}'
                              : 'OFFLINE',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: online ? kGreenDeep : kMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
            children: switch (_tab) {
              1 => _earningsTab(done, earned),
              2 => _fleetTab(context, online),
              _ => _tasksTab(context, active, done, earned, online),
            },
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: kSurface,
            border: Border(top: BorderSide(color: kLine)),
          ),
          padding: const EdgeInsets.only(top: 2, bottom: 2),
          child: Row(
            children: [
              _RiderTab(
                icon: Icons.task_alt_rounded,
                label: 'Tasks',
                active: _tab == 0,
                onTap: () => app.setRiderTab(0),
              ),
              _RiderTab(
                icon: Icons.bar_chart_rounded,
                label: 'Earnings',
                active: _tab == 1,
                onTap: () => app.setRiderTab(1),
              ),
              _RiderTab(
                icon: Icons.public_rounded,
                label: 'Cities & Fleet',
                active: _tab == 2,
                onTap: () => app.setRiderTab(2),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _tasksTab(
    BuildContext context,
    List<OrderModel> active,
    List<OrderModel> done,
    int earned,
    bool online,
  ) {
    final app = AppScope.of(context);
    final delivered = app.lastDelivered;
    return [
      if (delivered != null) ...[
        _DeliveredBanner(
          order: delivered,
          onTap: () => app.openOrder(delivered.id),
        ),
        const SizedBox(height: 12),
      ],
      _todayCard(done, earned),
      const SizedBox(height: 14),
      if (active.any((o) => o.status == OrderStatus.enRoute)) ...[
        _gpsCard(),
        const SizedBox(height: 12),
      ],
      if (!online)
        const _Note(text: 'You are offline. Dispatch will not send new tasks.')
      else if (active.isEmpty)
        const _Note(
          text: 'No live tasks. A new order from the customer app shows here.',
        )
      else
        for (final order in active) ...[
          _offerCard(context, order),
          const SizedBox(height: 12),
        ],
      _Note(
        text: app.liveMode
            ? 'Status buttons update the live order. While a delivery is on the way, your phone shares its GPS position with the customer map.'
            : 'This is a demo. Tap the button to move the task to the next step. While it is on the way, your browser location moves the courier marker on the customer map.',
      ),
    ];
  }

  /// Card that shows whether the console is sharing live GPS with the
  /// customer tracking screen.
  Widget _gpsCard() {
    final error = _gpsError;
    final sharing = _sentFix != null && error == null;
    final waiting = _sentFix == null && error == null;
    final title = sharing
        ? 'Sharing live GPS'
        : waiting
        ? 'Getting your live GPS…'
        : 'Live GPS is off';
    final sub =
        error ??
        (sharing
            ? 'The customer map follows your position while this delivery is on the way.'
            : 'Allow location access in your browser so the customer map can follow you.');
    final icon = sharing
        ? Icons.gps_fixed_rounded
        : error != null
        ? Icons.location_off_rounded
        : Icons.my_location_rounded;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: sharing ? kGreenSoft : kSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: sharing ? kBrand.withValues(alpha: 0.4) : kLine,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: sharing ? kGreen : kSurface,
              shape: BoxShape.circle,
              border: sharing ? null : Border.all(color: kLine),
            ),
            child: Icon(
              icon,
              size: 17,
              color: sharing
                  ? Colors.white
                  : error != null
                  ? const Color(0xFFB45309)
                  : kMuted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: sharing ? kGreenDeep : kInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: sharing ? kGreenDeep : kMuted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (error != null) ...[
            const SizedBox(width: 6),
            TextButton(
              onPressed: _retryGps,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Try again',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: kGreenDeep,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _earningsTab(List<OrderModel> done, int earned) {
    final app = AppScope.of(context);
    return [
      _todayCard(done, earned),
      const SizedBox(height: 14),
      if (done.isEmpty)
        const _Note(
          text:
              'No completed trips yet. Deliver an order to see your earnings.',
        )
      else
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < done.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${done[i].kindLabel} · ${done[i].id}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: kInk,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${whenLabel(done[i].deliveredAt ?? done[i].placedAt)} · ${app.zoneName(done[i])}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: kMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '+ ${xaf(done[i].totalFeeXaf)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: kGreenDeep,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < done.length - 1) Container(height: 1, color: kLine),
              ],
            ],
          ),
        ),
    ];
  }

  List<Widget> _fleetTab(BuildContext context, bool online) {
    final app = AppScope.of(context);
    final rider = app.signedInRider;
    final riders = app.riders;
    final lead =
        riders.where((r) => r.isLead).firstOrNull ??
        (riders.isNotEmpty ? riders.first : fallbackRiders.first);
    return [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rider?.name ?? assistantName,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: kInk,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${rider?.plate ?? lead.plate} · NEBS T Assistant · ${app.selectedCity}',
              style: kSmall,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.phone_outlined, size: 15, color: kBrand),
                const SizedBox(width: 7),
                Text(
                  rider?.phone.isNotEmpty == true
                      ? rider!.phone
                      : lead.phone.isNotEmpty
                      ? lead.phone
                      : '+237 675 22 11 00',
                  style: const TextStyle(fontSize: 12, color: kInk),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < riders.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            riders[i].name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: kInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            riders[i].plate.isEmpty
                                ? 'NEBS T Rider'
                                : '${riders[i].plate} · ${riders[i].phone}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: kMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: riders[i].isOnline ? kGreenSoft : kCard,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        riders[i].isOnline ? 'ONLINE' : 'OFFLINE',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: riders[i].isOnline ? kGreenDeep : kMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (i < riders.length - 1) Container(height: 1, color: kLine),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cities & Fleet',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${app.selectedCity} is live. More cities open next.',
                    style: kSmall,
                  ),
                ],
              ),
            ),
            Switch(
              value: online,
              activeThumbColor: Colors.white,
              activeTrackColor: kGreen,
              onChanged: (v) {
                if (app.liveMode) {
                  app.setRiderOnline(v);
                } else {
                  setState(() => _online = v);
                }
              },
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (app.liveMode)
        OutlineButton(label: 'Sign Out', height: 46, onTap: app.signOutRider)
      else
        OutlineButton(
          label: 'Sign in to NEBS T',
          icon: Icons.person_outline_rounded,
          height: 46,
          onTap: () => openAuthScreen(context),
        ),
    ];
  }

  Widget _todayCard(List<OrderModel> done, int earned) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: kGreen,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'DELIVERY & ERRAND FEES • TODAY',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFFDCFCE7),
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                xaf(earned),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${done.length} Trips',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _offerCard(BuildContext context, OrderModel order) {
    final app = AppScope.of(context);
    final collect = order.payment == Payment.cash;
    final riders = app.riders.isEmpty ? fallbackRiders : app.riders;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: kGreenSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  order.status == OrderStatus.confirmed
                      ? 'NEW TASK'
                      : 'LIVE TASK',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: kGreenDeep,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${order.kindLabel} · #${order.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: kInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: kLine),
          const SizedBox(height: 12),
          _LabelRow(
            icon: Icons.location_on_outlined,
            label: 'PICKUP',
            value: order.pickup,
          ),
          const SizedBox(height: 12),
          _LabelRow(
            icon: Icons.arrow_forward_rounded,
            label: 'DROP-OFF',
            value: app.zoneName(order),
          ),
          const SizedBox(height: 12),
          TaskRouteMap(
            order: order,
            zoneName: app.zoneName(order),
            height: 170,
            borderRadius: 14,
            onTap: () => showRiderRouteSheet(
              context,
              order: order,
              zoneName: app.zoneName(order),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _AmountCell(
                  label: 'VENDOR PASS-THROUGH',
                  value: order.vendorAmountXaf > 0
                      ? xaf(order.vendorAmountXaf)
                      : '—',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AmountCell(
                  label: 'SERVICE FEE',
                  value: xaf(order.totalFeeXaf),
                  highlight: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text('ASSIGN RIDER', style: kCaps),
          const SizedBox(height: 6),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < riders.length && i < 2; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _RiderChoice(
                      name: _riderLabel(riders[i]),
                      active: order.rider == riders[i].name,
                      onTap: () => app.assignRider(order.id, riders[i].name),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          _DelayToggle(
            active: order.delayed,
            onTap: () => app.toggleDelay(order.id),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: switch (order.status) {
              OrderStatus.confirmed => 'ACCEPT TASK',
              OrderStatus.assigned => 'MARK AT DEPOT / SOURCING',
              OrderStatus.sourcing => 'START DELIVERY (EN ROUTE)',
              OrderStatus.enRoute =>
                collect ? 'COMPLETE & COLLECT CASH' : 'COMPLETE DELIVERY',
              OrderStatus.delivered => 'COMPLETED',
            },
            onTap: order.isLive ? () => app.advance(order.id) : null,
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Call Customer',
            icon: Icons.phone_outlined,
            onTap: () async {
              final phone = (order.phone ?? '').replaceAll(
                RegExp('[^0-9+]'),
                '',
              );
              final target = phone.length > 6 ? phone : '+237675221100';
              try {
                await launchUrl(Uri.parse('tel:$target'));
              } catch (_) {
                // The app keeps working when the device cannot open the link.
              }
            },
          ),
        ],
      ),
    );
  }

  String _riderLabel(Rider rider) => rider.isLead || rider.plate.isEmpty
      ? rider.name
      : '${rider.name} — ${rider.plate}';
}

/// Shown in the console after a delivery, so the demo can close the loop.
class _DeliveredBanner extends StatelessWidget {
  const _DeliveredBanner({required this.order, required this.onTap});
  final OrderModel order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kGreenSoft,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kBrand),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle_rounded, size: 16, color: kGreenDeep),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${order.id} delivered',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: kGreenDeep,
                ),
              ),
            ),
            Text(
              '+ ${xaf(order.totalFeeXaf)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: kGreenDeep,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PrimaryButton(
          label: 'See it as the customer',
          height: 40,
          onTap: onTap,
        ),
      ],
    ),
  );
}

class _RiderChoice extends StatelessWidget {
  const _RiderChoice({
    required this.name,
    required this.active,
    required this.onTap,
  });
  final String name;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? kGreenSoft : kCard,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? kGreen : kLine,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Text(
          name,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? kGreenDeep : kMuted,
          ),
        ),
      ),
    ),
  );
}

class _DelayToggle extends StatelessWidget {
  const _DelayToggle({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? const Color(0xFFFFF4E5) : kCard,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? const Color(0xFFF2C98A) : kLine),
        ),
        child: Row(
          children: [
            Icon(
              active ? Icons.warning_amber_rounded : Icons.schedule_rounded,
              size: 15,
              color: active ? const Color(0xFFB45309) : kMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                active ? delayNotice : 'Stop / Delay Alert (+15 mins)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: active ? const Color(0xFF8A4B08) : kInk,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AmountCell extends StatelessWidget {
  const _AmountCell({
    required this.label,
    required this.value,
    this.highlight = false,
  });
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    decoration: BoxDecoration(
      color: kCard,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              color: kMuted,
              letterSpacing: 0.4,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: highlight ? kGreenDeep : kInk,
          ),
        ),
      ],
    ),
  );
}

class _LabelRow extends StatelessWidget {
  const _LabelRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 16, color: kBrand),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: kCaps),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: kInk,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _RiderTab extends StatelessWidget {
  const _RiderTab({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: active ? kBrand : kMuted),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? kGreenDeep : kMuted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: kGreenSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, color: kGreenDeep, height: 1.4),
    ),
  );
}
