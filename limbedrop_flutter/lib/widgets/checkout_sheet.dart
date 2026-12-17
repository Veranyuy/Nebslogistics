import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import 'common.dart';

/// Cost-split checkout, used by Food, Gas and Errands.
Future<void> showCheckoutSheet(
  BuildContext context,
  Draft draft, {
  String? zoneId,
  String? landmark,
  String? phone,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => CheckoutSheet(
      draft: draft,
      initialZoneId: zoneId ?? 'mile-4',
      initialLandmark: landmark,
      initialPhone: phone,
    ),
  );
}

class CheckoutSheet extends StatefulWidget {
  const CheckoutSheet({
    super.key,
    required this.draft,
    required this.initialZoneId,
    this.initialLandmark,
    this.initialPhone,
  });

  final Draft draft;
  final String initialZoneId;
  final String? initialLandmark;
  final String? initialPhone;

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  late String _zoneId = widget.initialZoneId;
  late final _landmark = TextEditingController(
    text: widget.initialLandmark ?? 'Mile 4, behind Presbyterian Church',
  );
  late final _phone = TextEditingController(
    text: widget.initialPhone ?? '+237 675 22 11 00',
  );
  Payment _payment = Payment.cash;

  static const _payments = [Payment.cash, Payment.mtn, Payment.orange];

  @override
  void dispose() {
    _landmark.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final zones = state.zones;
    final zone = zoneById(_zoneId, state.selectedCity);
    final vendor = draftAmount(widget.draft);
    final fee = zone.fee;
    final total = vendor + fee;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: kLine,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Review & Pay',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: kTitle,
                    ),
                  ),
                  Text(
                    '${widget.draft.kind.label} · ${state.selectedCity}',
                    maxLines: 1,
                    style: kSmall,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const CapsLabel('DROP-OFF ZONE'),
              const SizedBox(height: 7),
              InputShell(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _zoneId,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: kMuted,
                      size: 20,
                    ),
                    style: const TextStyle(fontSize: 12.5, color: kInk),
                    borderRadius: BorderRadius.circular(14),
                    items: [
                      for (final z in zones)
                        DropdownMenuItem(
                          value: z.id,
                          child: Text(
                            z.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: kInk,
                            ),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _zoneId = v);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const CapsLabel('LANDMARK & PHONE'),
              const SizedBox(height: 7),
              InputShell(
                child: TextField(
                  controller: _landmark,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 12.5, color: kInk),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              InputShell(
                child: TextField(
                  controller: _phone,
                  maxLines: 1,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(fontSize: 12.5, color: kInk),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const CapsLabel('PAYMENT METHOD'),
              const SizedBox(height: 7),
              Row(
                children: [
                  for (final p in _payments) ...[
                    Expanded(
                      child: _PayPill(
                        label: p.label,
                        active: _payment == p,
                        onTap: () => setState(() => _payment = p),
                      ),
                    ),
                    if (p != _payments.last) const SizedBox(width: 7),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              const CapsLabel('COST BREAKDOWN'),
              const SizedBox(height: 7),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kLine),
                ),
                child: Column(
                  children: [
                    _CostRow(
                      label: 'Vendor / Item Pass-Through',
                      value: xaf(vendor),
                    ),
                    const SizedBox(height: 6),
                    _CostRow(
                      label: 'NEBS T Delivery / Errand Fee',
                      value: xaf(fee),
                    ),
                    const Divider(height: 18, color: kLine),
                    _CostRow(
                      label: 'Total Payable',
                      value: xaf(total),
                      strong: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Place NEBS T Order',
                onTap: () {
                  Navigator.of(context).pop();
                  state.placeOrder(
                    widget.draft,
                    zoneId: _zoneId,
                    payment: _payment,
                    landmark: _landmark.text.trim(),
                    phone: _phone.text.trim(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PayPill extends StatelessWidget {
  const _PayPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? kGreenSoft : kSurface,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? kGreen : kLine,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w600,
            color: active ? kGreenDeep : kMuted,
          ),
        ),
      ),
    ),
  );
}

class _CostRow extends StatelessWidget {
  const _CostRow({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: strong ? 12.5 : 11.5,
            fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
            color: strong ? kInk : kMuted,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        value,
        maxLines: 1,
        style: TextStyle(
          fontSize: strong ? 14 : 12,
          fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
          color: strong ? kGreenDeep : kInk,
        ),
      ),
    ],
  );
}
