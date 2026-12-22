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
  String? _brandId;
  String? _optionId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final brands = state.gasVendors;
    final brand = brands.isEmpty
        ? fallbackGasVendors.first
        : brands.firstWhere(
            (b) => b.id == _brandId,
            orElse: () => brands.first,
          );
    final options = brand.dishes.isEmpty ? fallbackGasOptions : brand.dishes;
    final option = options.firstWhere(
      (o) => o.id == _optionId,
      orElse: () => options.first,
    );
    final price = option.price;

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
                  for (final b
                      in (brands.isEmpty ? fallbackGasVendors : brands))
                    _Pill(
                      label: b.name,
                      active: b.id == brand.id,
                      onTap: () => setState(() {
                        _brandId = b.id;
                        _optionId = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const CapsLabel('CYLINDER OPTION'),
              const SizedBox(height: 8),
              for (final o in options) ...[
                _OptionCard(
                  label: '${o.name} • ${xaf(o.price)}',
                  active: o.id == option.id,
                  onTap: () => setState(() => _optionId = o.id),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 12),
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
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 17,
                      color: kBrand,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.lastUsedLocationLabel ??
                            'Mile 4, behind Presbyterian Church',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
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
            label: 'Confirm Gas Request • ${xaf(price)}',
            onTap: () {
              state.addLines(
                OrderKind.gas,
                '${brand.name} Depot, ${brand.zone}',
                [
                  CartLine(
                    id: 'gas-${brand.id}-${option.id}',
                    name: '${option.name} · ${brand.name}',
                    price: price,
                    qty: 1,
                  ),
                ],
                serviceType: 'gas',
              );
              showCheckoutSheet(
                context,
                state.draft!,
                zoneId: state.defaultZoneId,
              );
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

class _OptionCard extends StatelessWidget {
  const _OptionCard({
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
                    fontSize: 12,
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
