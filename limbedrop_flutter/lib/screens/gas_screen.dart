import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/checkout_sheet.dart';
import '../widgets/common.dart';

class GasScreen extends StatefulWidget {
  const GasScreen({super.key});

  @override
  State<GasScreen> createState() => _GasScreenState();
}

class _GasScreenState extends State<GasScreen> {
  String _brandId = 'tradex';
  String _sizeId = '12.5';
  bool _isNew = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final brand = gasBrands.firstWhere((b) => b.id == _brandId);
    final size = gasSizes.firstWhere((s) => s.id == _sizeId);
    final price = size.price + (_isNew ? newCylinderExtra : 0);

    return Column(
      children: [
        ScreenHeader(
          title: 'Gas Assistance • ${state.selectedCity}',
          onBack: state.backHome,
          trailing: const BrandMark(size: 34),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: [
              const CapsLabel('BRAND'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final b in gasBrands)
                    _Pill(
                      label: b.name,
                      active: b.id == _brandId,
                      onTap: () => setState(() => _brandId = b.id),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const CapsLabel('CYLINDER SIZE'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SizeCard(
                      label: '${gasSizes[0].label} • ${xaf(gasSizes[0].price)}',
                      active: _sizeId == gasSizes[0].id,
                      onTap: () => setState(() => _sizeId = gasSizes[0].id),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SizeCard(
                      label: '${gasSizes[1].label} • ${xaf(gasSizes[1].price)}',
                      active: _sizeId == gasSizes[1].id,
                      onTap: () => setState(() => _sizeId = gasSizes[1].id),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const CapsLabel('SERVICE TYPE'),
              const SizedBox(height: 8),
              _ChoiceRow(
                active: !_isNew,
                onTap: () => setState(() => _isNew = false),
                label: 'Empty Cylinder Swap (Refill)',
              ),
              const SizedBox(height: 8),
              _ChoiceRow(
                active: _isNew,
                onTap: () => setState(() => _isNew = true),
                label: 'New Cylinder + Gas',
              ),
              const SizedBox(height: 20),
              const CapsLabel('DELIVERY ZONE & LANDMARK'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kLine),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 17, color: kBrand),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Mile 4, behind Presbyterian Church',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          child: PrimaryButton(
            label: 'Confirm Gas Request • ${xaf(price)}',
            onTap: () {
              state.addLines(OrderKind.gas, '${brand.name} Depot, Half Mile', [
                CartLine(
                  id: 'gas-${brand.id}-${size.id}-${_isNew ? 'new' : 'swap'}',
                  name:
                      '${size.label} ${brand.name} ${_isNew ? 'New Cylinder + Gas' : 'Gas Swap'}',
                  price: price,
                  qty: 1,
                ),
              ]);
              showCheckoutSheet(context, state.draft!);
            },
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? kGreenSoft : kCard,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? kGreen : kLine,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? kGreenDeep : kMuted,
          ),
        ),
      ),
    ),
  );
}

class _SizeCard extends StatelessWidget {
  const _SizeCard({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? kGreenSoft : kCard,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? kGreen : kLine,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            if (active) ...[
              const Icon(Icons.check_circle_rounded, size: 15, color: kGreen),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active ? kInk : kMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.active,
    required this.onTap,
    required this.label,
  });
  final bool active;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? kGreenSoft : kSurface,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? kGreen : kLine,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              active
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked,
              size: 18,
              color: active ? kGreen : kMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: kInk,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
