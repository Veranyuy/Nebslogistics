import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';

/// Multi-city selector, opened from the Home header.
Future<void> showCitySheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: kSurface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (_) => const CitySheet(),
);

class CitySheet extends StatefulWidget {
  const CitySheet({super.key});

  @override
  State<CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<CitySheet> {
  String? _toast;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _notify(String city) {
    _timer?.cancel();
    setState(() => _toast = 'Notify Me When Live · $city');
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return SafeArea(
      top: false,
      child: Padding(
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
            const Text('Select Your City', style: kTitle),
            const SizedBox(height: 2),
            const Text('NEBS T — Your City Assistant', style: kSmall),
            const SizedBox(height: 8),
            for (final city in state.availableCities)
              _CityRow(
                city: city,
                selected: city.name == state.selectedCity,
                onTap: () {
                  if (city.comingSoon) {
                    _notify(city.name);
                  } else {
                    state.selectCity(city.name);
                    Navigator.of(context).pop();
                  }
                },
              ),
            if (_toast != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: kInk,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _toast!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.city,
    required this.selected,
    required this.onTap,
  });

  final City city;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Text(
            city.name,
            maxLines: 1,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: city.active ? kInk : kMuted,
            ),
          ),
          const Spacer(),
          if (city.comingSoon)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kLine),
              ),
              child: const Text(
                'Coming Soon',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: kMuted,
                ),
              ),
            )
          else ...[
            Text(
              '${city.zones.length} zones live',
              maxLines: 1,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: kGreenDeep,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.check_circle_rounded, size: 17, color: kBrand),
          ],
        ],
      ),
    ),
  );
}
