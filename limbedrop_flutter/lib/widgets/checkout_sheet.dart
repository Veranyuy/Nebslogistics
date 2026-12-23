import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../services/current_location.dart';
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
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final state = AppScope.of(sheetContext);
      final typed = landmark?.trim() ?? '';
      return CheckoutSheet(
        draft: draft,
        initialZoneId:
            zoneId ??
            state.zoneIdForName(state.lastUsedZoneName) ??
            state.defaultZoneId,
        initialLandmark: typed.isNotEmpty ? typed : state.lastUsedLocationLabel,
        initialPhone: phone,
      );
    },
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
    text: widget.initialLandmark ?? '',
  );
  late final _phone = TextEditingController(
    text: widget.initialPhone ?? '+237 675 22 11 00',
  );
  Payment _payment = Payment.cash;
  bool _detecting = false;
  bool _placing = false;
  bool _showSuggestions = false;
  String? _placeError;
  String? _locationError;
  final _landmarkFocus = FocusNode();
  Timer? _suggestionTimer;

  static const _payments = [Payment.cash, Payment.mtn, Payment.orange];

  @override
  void initState() {
    super.initState();
    _landmarkFocus.addListener(_onLandmarkFocus);
  }

  @override
  void dispose() {
    _suggestionTimer?.cancel();
    _landmarkFocus.removeListener(_onLandmarkFocus);
    _landmarkFocus.dispose();
    _landmark.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _onLandmarkFocus() {
    _suggestionTimer?.cancel();
    if (_landmarkFocus.hasFocus) {
      setState(() => _showSuggestions = true);
    } else {
      // Wait briefly so a tap on a suggestion lands before the list hides.
      _suggestionTimer = Timer(const Duration(milliseconds: 180), () {
        if (mounted) setState(() => _showSuggestions = false);
      });
    }
  }

  void _pickLandmark(AppState state, LimbeLandmark landmark) {
    _suggestionTimer?.cancel();
    setState(() {
      _landmark.text = landmark.address;
      _zoneId = state.zoneIdForName(landmark.zoneName) ?? _zoneId;
      _locationError = null;
      _showSuggestions = false;
    });
    _landmarkFocus.unfocus();
  }

  void _useLastLocation(AppState state) {
    final label = state.lastUsedLocationLabel;
    if (label == null) return;
    setState(() {
      _detecting = false;
      _locationError = null;
      _showSuggestions = false;
      _landmark.text = label;
      _zoneId = state.zoneIdForName(state.lastUsedZoneName) ?? _zoneId;
    });
  }

  /// Reads the real device location, fills the DELIVER TO field with the
  /// fetched address (or coordinates) and picks the nearest zone.
  Future<void> _usePresentLocation(AppState state) async {
    if (_detecting) return;
    setState(() {
      _detecting = true;
      _locationError = null;
    });
    final lookup = await state.locatePresent();
    if (!mounted) return;
    switch (lookup) {
      case LocationFound(:final location):
        setState(() {
          _detecting = false;
          _showSuggestions = false;
          _landmark.text = location.label;
          _zoneId = state.zoneIdForName(location.zoneName) ?? _zoneId;
        });
      case LocationError(:final message):
        setState(() {
          _detecting = false;
          _locationError = message;
        });
    }
  }

  IconData _payIcon(Payment p) => switch (p) {
    Payment.mtn => Icons.phone_android_rounded,
    Payment.orange => Icons.account_balance_wallet_rounded,
    Payment.cash => Icons.payments_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final zones = state.zones.isEmpty ? limbeZones : state.zones;
    final resolvedZoneId = zones.any((z) => z.id == _zoneId)
        ? _zoneId
        : zones.any((z) => z.id == state.defaultZoneId)
        ? state.defaultZoneId
        : zones.first.id;
    final zone = zones.firstWhere(
      (z) => z.id == resolvedZoneId,
      orElse: () => zones.first,
    );
    final vendor = draftAmount(widget.draft);
    final fee = zone.fee;
    final total = vendor + fee;
    final lines = widget.draft.lines;
    final suggestions = _showSuggestions
        ? limbeLandmarkSuggestions(_landmark.text)
        : const <LimbeLandmark>[];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  _RoundButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close checkout',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Checkout',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: kInkDark,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: kGreenSoft,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: kBrand.withValues(alpha: 0.18)),
                    ),
                    child: Text(
                      '${widget.draft.kind.label} • ${state.selectedCity}',
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 9.8,
                        fontWeight: FontWeight.w800,
                        color: kGreenDeep,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const CapsLabel('DELIVER TO'),
              const SizedBox(height: 7),
              InputShell(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 17,
                      color: kGreenDeep,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _landmark,
                        focusNode: _landmarkFocus,
                        maxLines: 1,
                        onChanged: (_) =>
                            setState(() => _showSuggestions = true),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: 'Search or enter a Limbe landmark',
                          hintMaxLines: 1,
                          hintStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: kMuted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_showSuggestions) ...[
                const SizedBox(height: 6),
                if (suggestions.isEmpty)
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
                    child: const Text(
                      'No matching Limbe landmark. Keep typing or use your present location.',
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w500,
                        color: kMuted,
                        height: 1.35,
                      ),
                    ),
                  )
                else
                  _LandmarkSuggestions(
                    suggestions: suggestions,
                    onPick: (landmark) => _pickLandmark(state, landmark),
                  ),
              ],
              const SizedBox(height: 8),
              _PresentLocationButton(
                detecting: _detecting,
                onTap: () => _usePresentLocation(state),
              ),
              if (_locationError != null) ...[
                const SizedBox(height: 8),
                LocationErrorNote(message: _locationError!),
              ],
              if (state.lastUsedLocationLabel != null) ...[
                const SizedBox(height: 8),
                _LastLocationCard(
                  label: state.lastUsedLocationLabel!,
                  onTap: () => _useLastLocation(state),
                ),
              ],
              const SizedBox(height: 14),
              const CapsLabel('DROP-OFF ZONE'),
              const SizedBox(height: 7),
              InputShell(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.map_rounded, size: 17, color: kGreenDeep),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: resolvedZoneId,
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
                                  '${z.name} • ${xaf(z.fee)} delivery',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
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
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const CapsLabel('CONTACT PHONE'),
              const SizedBox(height: 7),
              InputShell(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.phone_rounded,
                      size: 17,
                      color: kGreenDeep,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _phone,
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
              const SizedBox(height: 14),
              const CapsLabel('PAYMENT METHOD'),
              const SizedBox(height: 7),
              for (final p in _payments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: _PayRow(
                    label: p.label,
                    icon: _payIcon(p),
                    active: _payment == p,
                    onTap: () => setState(() => _payment = p),
                  ),
                ),
              const SizedBox(height: 7),
              const CapsLabel('ORDER SUMMARY'),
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
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                '${line.qty} × ${line.name}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: kInk,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              xaf(line.price * line.qty),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (lines.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                widget.draft.note ??
                                    '${widget.draft.kind.label} request',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: kInk,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              xaf(vendor),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Divider(height: 18, color: kLine),
                    _CostRow(
                      label: 'Vendor / Item Pass-Through',
                      value: xaf(vendor),
                    ),
                    const SizedBox(height: 6),
                    _CostRow(
                      label: 'Delivery fee • ${zone.name}',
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
              if (_placeError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _placeError!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: kRed,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                decoration: BoxDecoration(
                  color: kSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kLine),
                  boxShadow: [
                    BoxShadow(
                      color: kInkDark.withValues(alpha: 0.06),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: kMuted,
                            ),
                          ),
                          const SizedBox(height: 1),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              xaf(total),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: kInkDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: PrimaryButton(
                        label: _placing ? 'Placing order...' : 'Place order',
                        height: 46,
                        onTap: _placing
                            ? null
                            : () async {
                                setState(() {
                                  _placing = true;
                                  _placeError = null;
                                });
                                final ok = await state.placeOrder(
                                  widget.draft,
                                  zoneId: zone.id,
                                  payment: _payment,
                                  landmark: _landmark.text.trim(),
                                  phone: _phone.text.trim(),
                                );
                                if (!context.mounted) return;
                                if (ok) {
                                  Navigator.of(context).pop();
                                } else {
                                  setState(() {
                                    _placing = false;
                                    _placeError =
                                        state.lastError ??
                                        'Could not place the order.';
                                  });
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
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
    child: Material(
      color: kCard,
      shape: const CircleBorder(side: BorderSide(color: kLine)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 18, color: kInkDark),
        ),
      ),
    ),
  );
}

class _PresentLocationButton extends StatelessWidget {
  const _PresentLocationButton({required this.detecting, required this.onTap});

  final bool detecting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: kGreenSoft,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: detecting ? null : onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kBrand),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (detecting)
              const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(strokeWidth: 2, color: kBrand),
              )
            else
              const Icon(Icons.my_location_rounded, size: 17, color: kBrand),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                detecting ? 'Locating...' : 'Use Present Location',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: kGreenDeep,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _LandmarkSuggestions extends StatelessWidget {
  const _LandmarkSuggestions({required this.suggestions, required this.onPick});

  final List<LimbeLandmark> suggestions;
  final ValueChanged<LimbeLandmark> onPick;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: kSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: kLine),
    ),
    child: Column(
      children: [
        for (var i = 0; i < suggestions.length; i++) ...[
          if (i > 0) Container(height: 1, color: kLine),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onPick(suggestions[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: kGreenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: kGreenDeep,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            suggestions[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w700,
                              color: kInk,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${suggestions[i].address} · ${suggestions[i].zoneName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w500,
                              color: kMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.north_west_rounded,
                      size: 13,
                      color: kMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _LastLocationCard extends StatelessWidget {
  const _LastLocationCard({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: kSurface,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kLine),
        ),
        child: Row(
          children: [
            const Icon(Icons.history_rounded, size: 17, color: kBrand),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Use Last Location: $label',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: kInk,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PayRow extends StatelessWidget {
  const _PayRow({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? kGreenSoft : kSurface,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? kGreen : kLine,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: active ? Colors.white : kCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kLine),
              ),
              child: Icon(icon, size: 16, color: active ? kGreenDeep : kMuted),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? kGreenDeep : kInkDark,
                ),
              ),
            ),
            Icon(
              active
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: active ? kGreen : kMuted,
            ),
          ],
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
        style: TextStyle(
          fontSize: strong ? 13 : 12,
          fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
          color: strong ? kGreenDeep : kInk,
        ),
      ),
    ],
  );
}
