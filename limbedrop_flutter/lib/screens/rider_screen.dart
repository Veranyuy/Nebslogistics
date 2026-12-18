import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/presenter_demo.dart';

class RiderScreen extends StatefulWidget {
  const RiderScreen({super.key});

  @override
  State<RiderScreen> createState() => _RiderScreenState();
}

class _RiderScreenState extends State<RiderScreen> {
  int get _tab => AppScope.of(context).riderTab;
  bool _online = true;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.liveMode) {
      if (!app.authChecked) {
        return const Center(
          child: CircularProgressIndicator(strokeWidth: 2.4, color: kBrand),
        );
      }
      if (app.signedInRider == null) {
        return _SignInGate(state: app);
      }
    }
    final done = app.completedOrders;
    final active = app.activeOrders;
    final earned = app.earningsToday;
    final rider = app.signedInRider;
    final riderName = rider?.name ?? assistantName;
    final online = app.liveMode ? (rider?.isOnline ?? false) : _online;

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
            ? 'Status buttons update the live order. The customer tracking screen follows in real time.'
            : 'This is a demo. Tap the button to move the task to the next step.',
      ),
    ];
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
      if (app.liveMode) ...[
        const SizedBox(height: 14),
        OutlineButton(label: 'Sign Out', height: 46, onTap: app.signOutRider),
      ],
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

/// Rider sign-in gate for the live Assistant Console.
class _SignInGate extends StatefulWidget {
  const _SignInGate({required this.state});
  final AppState state;

  @override
  State<_SignInGate> createState() => _SignInGateState();
}

class _SignInGateState extends State<_SignInGate> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.state;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleBack(onTap: app.backHome),
              const Spacer(),
              const BrandMark(size: 34),
            ],
          ),
          const SizedBox(height: 28),
          const Text('Assistant Sign In', style: kTitle),
          const SizedBox(height: 4),
          const Text(
            'Sign in with your NEBS T rider account to open the live console.',
            style: kSmall,
          ),
          const SizedBox(height: 20),
          const CapsLabel('EMAIL'),
          const SizedBox(height: 7),
          InputShell(
            child: TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: const TextStyle(fontSize: 12.5, color: kInk),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'rider@example.com',
                hintStyle: kSmall,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const CapsLabel('PASSWORD'),
          const SizedBox(height: 7),
          InputShell(
            child: TextField(
              controller: _password,
              obscureText: true,
              style: const TextStyle(fontSize: 12.5, color: kInk),
              onSubmitted: (_) => _submit(app),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'Your password',
                hintStyle: kSmall,
              ),
            ),
          ),
          if (app.authError != null) ...[
            const SizedBox(height: 12),
            Text(
              app.authError!,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: kRed,
              ),
            ),
          ],
          const SizedBox(height: 18),
          PrimaryButton(
            label: app.authBusy ? 'Signing in...' : 'Sign In',
            onTap: app.authBusy ? null : () => _submit(app),
          ),
          const SizedBox(height: 14),
          const _Note(
            text: 'Rider accounts are created in Supabase Auth and linked to the riders table.',
          ),
        ],
      ),
    );
  }

  void _submit(AppState app) {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) return;
    app.signInRider(email, password);
  }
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
