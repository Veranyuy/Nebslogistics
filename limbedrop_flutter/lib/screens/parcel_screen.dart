import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/checkout_sheet.dart';
import '../widgets/common.dart';

const _markets = ['Limbe Main Market', 'Down Beach Market'];

class ParcelScreen extends StatefulWidget {
  const ParcelScreen({super.key});

  @override
  State<ParcelScreen> createState() => _ParcelScreenState();
}

class _ParcelScreenState extends State<ParcelScreen> {
  final _list = TextEditingController(
    text: 'Fresh tomatoes, plantains, 2kg beef, palm oil',
  );
  final _budget = TextEditingController(text: '10000');
  final _pharmacy = TextEditingController(
    text: 'Nearest Open Pharmacy in Limbe',
  );
  final _meds = TextEditingController(text: 'Malaria test kit + paracetamol');
  final _package = TextEditingController(
    text: 'Small box: phone charger & documents',
  );
  final _senderPhone = TextEditingController(text: '+237 675 22 11 00');
  final _pickupLandmark = TextEditingController(
    text: 'Mile 1, opposite the market gate',
  );
  final _dropLandmark = TextEditingController();
  final _receiverPhone = TextEditingController(text: '+237 677 44 88 21');

  String _market = _markets.first;
  String? _zoneId;
  bool _prescription = false;

  @override
  void dispose() {
    for (final c in [
      _list,
      _budget,
      _pharmacy,
      _meds,
      _package,
      _senderPhone,
      _pickupLandmark,
      _dropLandmark,
      _receiverPhone,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _budgetXaf =>
      int.tryParse(_budget.text.replaceAll(RegExp('[^0-9]'), '')) ?? 0;

  Zone _resolveZone(List<Zone> zones) {
    if (zones.isEmpty) return const Zone('bota', 'Bota / Middle Farms', 1500);
    if (_zoneId != null) {
      for (final z in zones) {
        if (z.id == _zoneId) return z;
      }
    }
    return zones.firstWhere(
      (z) => z.name == 'Bota / Middle Farms',
      orElse: () => zones.first,
    );
  }

  void _submit(BuildContext context, int tab) {
    final state = AppScope.of(context);
    final isMarket = tab == 0;
    final isPharmacy = tab == 1;
    final zone = _resolveZone(state.zones);
    final String pickup;
    final String note;
    if (isMarket) {
      pickup = _market;
      note =
          'Market Shopping · ${_list.text.trim()} · Budget cap ${xaf(_budgetXaf)}';
    } else if (isPharmacy) {
      pickup = _pharmacy.text.trim();
      note =
          'Pharmacy · ${_meds.text.trim()}${_prescription ? ' · Prescription photo attached' : ''}';
    } else {
      pickup = _pickupLandmark.text.trim();
      note =
          'Send Parcel · ${_package.text.trim()} · Sender ${_senderPhone.text.trim()}';
    }
    showCheckoutSheet(
      context,
      Draft(
        kind: OrderKind.parcel,
        serviceType: isMarket
            ? 'market'
            : isPharmacy
            ? 'pharmacy'
            : 'parcel',
        prescriptionUrl: isPharmacy && _prescription ? 'attached' : null,
        pickup: pickup,
        note: note,
        lines: const [],
        budgetXaf: isMarket ? _budgetXaf : 0,
      ),
      zoneId: zone.id,
      landmark: _dropLandmark.text.trim(),
      phone: _receiverPhone.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final tab = state.errandTab;
    final isMarket = tab == 0;
    final isPharmacy = tab == 1;
    final zone = _resolveZone(state.zones);

    return Column(
      children: [
        ScreenHeader(
          title: 'Market Shopping & Errands',
          onBack: state.backHome,
          trailing: const BrandMark(size: 34),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kLine),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < errandTypes.length; i++)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => state.setErrandTab(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: i == tab ? kGreen : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              errandTypes[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: i == tab ? Colors.white : kMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isMarket) ..._marketFields(),
              if (isPharmacy) ..._pharmacyFields(),
              if (!isMarket && !isPharmacy) ..._parcelFields(),
              const SizedBox(height: 16),
              CapsLabel(tab == 2 ? 'DROP-OFF ZONE' : 'DELIVERY ZONE'),
              const SizedBox(height: 7),
              ZoneDropdown(
                value: zone.id,
                zones: state.zones,
                onChanged: (v) => setState(() => _zoneId = v),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kLine),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMarket
                                ? 'Errand Service Fee'
                                : isPharmacy
                                ? 'Pharmacy Errand Fee'
                                : 'Courier Fee',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: kMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(zone.name, maxLines: 1, style: kSmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      xaf(zone.fee),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: kGreenDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
            label: 'Request City Assistant • ${xaf(zone.fee)} Fee',
            onTap: () => _submit(context, tab),
          ),
        ),
      ],
    );
  }

  List<Widget> _marketFields() => [
    const CapsLabel('SHOPPING LIST'),
    const SizedBox(height: 7),
    _MultiField(
      controller: _list,
      minLines: 3,
      maxLines: 4,
      hint: 'What should the rider buy?',
    ),
    const SizedBox(height: 14),
    const CapsLabel('PICKUP MARKET'),
    const SizedBox(height: 7),
    InputShell(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _market,
          isExpanded: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: kMuted,
            size: 20,
          ),
          style: const TextStyle(fontSize: 12.5, color: kInk),
          borderRadius: BorderRadius.circular(14),
          items: [
            for (final m in _markets)
              DropdownMenuItem(
                value: m,
                child: Text(
                  m,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: kInk),
                ),
              ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _market = v);
          },
        ),
      ),
    ),
    const SizedBox(height: 14),
    const CapsLabel('ESTIMATED ITEM BUDGET CAP'),
    const SizedBox(height: 7),
    InputShell(
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _budget,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: kInk,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const Text(
            'XAF',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: kMuted,
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 8),
    const Text(
      'Pay the exact receipt. The rider keeps the cap.',
      style: kSmall,
    ),
  ];

  List<Widget> _pharmacyFields() => [
    const CapsLabel('PHARMACY'),
    const SizedBox(height: 7),
    InputShell(
      child: TextField(
        controller: _pharmacy,
        maxLines: 1,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: kInk,
        ),
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    ),
    const SizedBox(height: 14),
    const CapsLabel('MEDICATION / ITEM REQUEST'),
    const SizedBox(height: 7),
    _MultiField(
      controller: _meds,
      minLines: 3,
      maxLines: 4,
      hint: 'What should the rider collect?',
    ),
    const SizedBox(height: 14),
    Material(
      color: _prescription ? kGreenSoft : kSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _prescription = !_prescription),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _prescription ? kGreen : kLine,
              width: _prescription ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                _prescription
                    ? Icons.check_circle_rounded
                    : Icons.add_photo_alternate_outlined,
                size: 18,
                color: _prescription ? kGreen : kBrand,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _prescription
                      ? 'Prescription photo attached'
                      : 'Attach Prescription Photo (Optional)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _prescription ? kGreenDeep : kInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ];

  List<Widget> _parcelFields() => [
    const CapsLabel('PACKAGE DESCRIPTION'),
    const SizedBox(height: 7),
    _MultiField(
      controller: _package,
      minLines: 2,
      maxLines: 3,
      hint: 'What are we sending?',
    ),
    const SizedBox(height: 14),
    Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _IconLabel(icon: Icons.location_on_outlined, text: 'PICKUP'),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: TextField(
              controller: _pickupLandmark,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: kInk,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const _IconLabel(icon: Icons.phone_outlined, text: 'SENDER PHONE'),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: TextField(
              controller: _senderPhone,
              maxLines: 1,
              keyboardType: TextInputType.phone,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: kInk,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const Divider(height: 22, color: kLine),
          const _IconLabel(
            icon: Icons.arrow_forward_rounded,
            text: 'DROP-OFF LANDMARK',
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: TextField(
              controller: _dropLandmark,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: kInk,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'Enter your drop-off landmark',
                hintMaxLines: 1,
                hintStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: kMuted,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const _IconLabel(
            icon: Icons.phone_in_talk_outlined,
            text: 'RECEIVER PHONE',
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: TextField(
              controller: _receiverPhone,
              maxLines: 1,
              keyboardType: TextInputType.phone,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: kInk,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    ),
  ];
}

class _IconLabel extends StatelessWidget {
  const _IconLabel({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: kBrand),
      const SizedBox(width: 10),
      Text(text, style: kCaps),
    ],
  );
}

class _MultiField extends StatelessWidget {
  const _MultiField({
    required this.controller,
    required this.minLines,
    required this.maxLines,
    required this.hint,
  });

  final TextEditingController controller;
  final int minLines;
  final int maxLines;
  final String hint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    constraints: const BoxConstraints(minHeight: 92),
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: kLine),
    ),
    child: TextField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 12.5, color: kInk, height: 1.5),
      decoration: InputDecoration(
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
        hintText: hint,
        hintStyle: kSmall,
      ),
    ),
  );
}
