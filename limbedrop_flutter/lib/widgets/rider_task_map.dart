import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data.dart';
import '../theme.dart';
import 'common.dart';
import 'tracking_map.dart';

// Rider map tone matrix, tuned to the rider reference: light warm gray land
// (#E5E4E0), white roads, pale green parks, pale orange main roads and soft
// blue water.
const _kRiderMapToneMatrix = <double>[
  0.2764, 0.1975, 0.0908, 0, 106.5,
  -0.1771, 0.4757, 0.2658, 0, 103.0,
  -0.38, 0.0579, 0.8886, 0, 96.6,
  0, 0, 0, 1, 0,
];

/// Teal used by the rider map pickup pin and callout, from the reference.
const _kRiderTeal = Color(0xFF2F9E9E);

/// Map pin icon for each pickup type.
IconData _pickupKindIcon(OrderKind kind) => kind == OrderKind.gas
    ? Icons.local_gas_station_rounded
    : kind == OrderKind.groceries
    ? Icons.storefront_rounded
    : kind == OrderKind.parcel
    ? Icons.inventory_2_rounded
    : Icons.restaurant_rounded;

/// Opens the full route sheet for one active rider task: real map, pickup and
/// drop-off details, and a Google Maps navigation link to the drop-off.
Future<void> showRiderRouteSheet(
  BuildContext context, {
  required OrderModel order,
  required String zoneName,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: kSurface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
  ),
  builder: (_) => _RiderRouteSheet(order: order, zoneName: zoneName),
);

/// A small street map for a rider task. It shows the pickup, the drop-off,
/// the road route between them, and the rider's live GPS point when known.
class TaskRouteMap extends StatefulWidget {
  const TaskRouteMap({
    super.key,
    required this.order,
    required this.zoneName,
    this.height = 140,
    this.borderRadius = 14,
    this.showLabels = false,
    this.interactive = false,
    this.onTap,
  });

  final OrderModel order;
  final String zoneName;
  final double height;
  final double borderRadius;
  final bool showLabels;
  final bool interactive;
  final VoidCallback? onTap;

  @override
  State<TaskRouteMap> createState() => _TaskRouteMapState();
}

class _TaskRouteMapState extends State<TaskRouteMap> {
  final MapController _map = MapController();
  List<LatLng> _route = const [];
  double _meters = 0;
  String _routeKey = '';
  bool _loadingRoute = true;

  @override
  void initState() {
    super.initState();
    _prepareRoute();
  }

  @override
  void didUpdateWidget(covariant TaskRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prepareRoute();
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _prepareRoute() {
    final o = widget.order;
    final from = limbePickupPoint(o.pickup);
    final to = limbeDropoffPoint(o, zoneName: widget.zoneName);
    final key =
        '${o.pickup}|${to.latitude.toStringAsFixed(6)},${to.longitude.toStringAsFixed(6)}';
    if (key == _routeKey) return;
    _routeKey = key;
    final fallback = fallbackRoute(from, to);
    _route = fallback;
    _meters = polylineMeters(fallback);
    _loadingRoute = true;
    fetchRoadRoute(from, to).then((info) {
      if (!mounted || key != _routeKey) return;
      setState(() {
        _loadingRoute = false;
        if (info != null) {
          _route = info.points;
          _meters = info.meters;
        }
      });
      if (info != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          try {
            _map.fitCamera(_fitFor(_route));
          } catch (_) {
            // The map may not be attached for a frame; the first fit is close.
          }
        });
      }
    });
  }

  CameraFit _fitFor(List<LatLng> route) => CameraFit.coordinates(
    coordinates: route,
    padding: widget.showLabels
        ? const EdgeInsets.fromLTRB(88, 76, 88, 70)
        : const EdgeInsets.fromLTRB(70, 60, 70, 48),
    maxZoom: widget.showLabels ? 16.2 : 15.6,
  );

  void _recenter() {
    if (_route.isEmpty) return;
    try {
      _map.fitCamera(_fitFor(_route));
    } catch (_) {
      // The map may not be attached for a frame; ignore the tap.
    }
  }

  LatLng? get _riderPoint {
    final o = widget.order;
    final lat = o.riderLat;
    final lng = o.riderLng;
    if (lat == null || lng == null) return null;
    if (o.isCancelled || o.isDelivered) return null;
    if (lat.isNaN || lng.isNaN || lat.abs() > 90 || lng.abs() > 180) return null;
    if (lat == 0 && lng == 0) return null;
    return LatLng(lat, lng);
  }

  String _fmtMeters(double meters) {
    if (meters <= 0) return '0 m';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _etaLabel(double meters) {
    final mins = (meters / 1000 / 22 * 60).clamp(1, 999).round();
    return '$mins min';
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final route = _route.isEmpty
        ? [
            limbePickupPoint(o.pickup),
            limbeDropoffPoint(o, zoneName: widget.zoneName),
          ]
        : _route;
    final pickupPoint = route.first;
    final dropPoint = route.last;
    final riderPoint = _riderPoint;
    final pickupName = o.pickup.split(',').first.trim();
    final compact = !widget.showLabels;

    final pickupIcon = _pickupKindIcon(o.kind);

    final markers = <Marker>[
      // Drop-off: a clean home pin on the zone point (with its name on the
      // full route sheet).
      Marker(
        point: dropPoint,
        width: widget.showLabels ? 140 : 38,
        height: widget.showLabels ? 90 : 38,
        alignment: Alignment.topCenter,
        child: Transform.translate(
          offset: Offset(0, widget.showLabels ? 38 : 13.5),
          child: _DropMarker(
            label: widget.zoneName,
            showLabel: widget.showLabels,
          ),
        ),
      ),
      // Pickup: the teal stop pin under the white "Pick up from" callout,
      // like the rider map reference.
      Marker(
        point: pickupPoint,
        width: widget.showLabels ? 172 : 150,
        height: widget.showLabels ? 110 : 98,
        alignment: Alignment.topCenter,
        child: Transform.translate(
          offset: Offset(0, widget.showLabels ? 15 : 13.5),
          child: _PickupMarker(
            icon: pickupIcon,
            label: pickupName,
            compact: compact,
          ),
        ),
      ),
      if (riderPoint != null)
        Marker(
          point: riderPoint,
          width: 42,
          height: 42,
          alignment: Alignment.center,
          child: const _RiderDot(),
        ),
    ];

    final map = ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCameraFit: _fitFor(route),
              backgroundColor: const Color(0xFFE5E4E0),
              interactionOptions: InteractionOptions(
                flags: widget.interactive
                    ? InteractiveFlag.all & ~InteractiveFlag.rotate
                    : InteractiveFlag.none,
              ),
              minZoom: 10,
              maxZoom: 18,
            ),
            children: [
              TileLayer(
                urlTemplate: kMapTileUrl,
                userAgentPackageName: 'cm.nebst.app',
                maxNativeZoom: 19,
                maxZoom: 19,
                tileDisplay: const TileDisplay.fadeIn(
                  duration: Duration(milliseconds: 180),
                ),
                tileBuilder: (context, tileWidget, tile) => ColorFiltered(
                  colorFilter: const ColorFilter.matrix(_kRiderMapToneMatrix),
                  child: tileWidget,
                ),
              ),
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: route,
                    strokeWidth: 6,
                    color: Colors.white,
                    strokeCap: StrokeCap.round,
                    strokeJoin: StrokeJoin.round,
                  ),
                  Polyline(
                    points: route,
                    strokeWidth: 2.8,
                    color: kRouteRemaining,
                    strokeCap: StrokeCap.round,
                    strokeJoin: StrokeJoin.round,
                  ),
                ],
              ),
              MarkerLayer(markers: markers),
            ],
          ),
          // Tap layer for the compact preview. It sits under the buttons so
          // each round button still gets its own tap.
          if (widget.onTap != null)
            Positioned.fill(
              child: Semantics(
                button: true,
                label: 'Open route map to ${widget.zoneName}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTap,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          // White round menu button (top-left) and bell (top-right), like
          // the rider map reference.
          if (widget.onTap != null) ...[
            Positioned(
              top: 8,
              left: 8,
              child: _RoundMapButton(
                icon: Icons.menu_rounded,
                tooltip: 'Open route map',
                onTap: widget.onTap!,
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: _RoundMapButton(
                icon: Icons.notifications_rounded,
                tooltip: 'Task alerts',
                onTap: () {},
              ),
            ),
          ],
          // White round recenter button (bottom-right).
          Positioned(
            right: 8,
            bottom: 8,
            child: _RoundMapButton(
              icon: Icons.gps_fixed_rounded,
              tooltip: 'Recenter map',
              onTap: _recenter,
            ),
          ),
          // Route distance chip (bottom-left) and map credit (bottom-centre).
          Positioned(
            left: 8,
            bottom: 8,
            child: _MapChip(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_loadingRoute)
                    const SizedBox(
                      width: 9,
                      height: 9,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: kBrand,
                      ),
                    )
                  else
                    const Icon(
                      Icons.route_rounded,
                      size: 11,
                      color: kGreenDeep,
                    ),
                  const SizedBox(width: 4),
                  Text(
                    '${_fmtMeters(_meters)} · ${_etaLabel(_meters)}',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 5,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '© OpenStreetMap contributors',
                  style: TextStyle(
                    fontSize: 6.8,
                    fontWeight: FontWeight.w600,
                    color: kMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return SizedBox(height: widget.height, child: map);
  }

}

/// Round map pin with a white ring and a soft shadow.
class _MapPin extends StatelessWidget {
  const _MapPin({
    required this.icon,
    required this.color,
    required this.size,
    this.iconSize,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.2),
      boxShadow: [
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.2),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Icon(icon, size: iconSize ?? size * 0.5, color: Colors.white),
  );
}

/// Pickup marker from the rider map reference: a white rounded callout that
/// reads "Pick up from" and the shop name in teal, over a teal stop pin.
class _PickupMarker extends StatelessWidget {
  const _PickupMarker({
    required this.icon,
    required this.label,
    required this.compact,
  });

  final IconData icon;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6.5 : 9,
            vertical: compact ? 4 : 5,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFCFCFC),
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: kInkDark.withValues(alpha: 0.16),
                blurRadius: 7,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? 120 : 158),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Pick up from',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 7.4 : 8.6,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF6B7280),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: compact ? 9.3 : 10.8,
                    fontWeight: FontWeight.w800,
                    color: _kRiderTeal,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        _MapPin(
          icon: icon,
          color: _kRiderTeal,
          size: compact ? 27 : 30,
          iconSize: compact ? 13 : 15,
        ),
      ],
    ),
  );
}

/// Drop-off home pin: a green circle, with its zone name on the full route
/// sheet.
class _DropMarker extends StatelessWidget {
  const _DropMarker({required this.label, required this.showLabel});

  final String label;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final pin = _MapPin(
      icon: Icons.home_rounded,
      color: kGreen,
      size: showLabel ? 30 : 27,
      iconSize: showLabel ? 15 : 13,
    );
    if (!showLabel) {
      return Align(alignment: Alignment.bottomCenter, child: pin);
    }
    return Align(
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          pin,
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFCFCFC),
              borderRadius: BorderRadius.circular(9),
              boxShadow: [
                BoxShadow(
                  color: kInkDark.withValues(alpha: 0.14),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8.8,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Teal navigation dot for the rider's live GPS point.
class _RiderDot extends StatelessWidget {
  const _RiderDot();

  @override
  Widget build(BuildContext context) => const Center(
    child: _MapPin(
      icon: Icons.navigation_rounded,
      color: _kRiderTeal,
      size: 28,
      iconSize: 14,
    ),
  );
}

/// White round map button from the rider map reference.
class _RoundMapButton extends StatelessWidget {
  const _RoundMapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFFFCFCFC),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: kInkDark.withValues(alpha: 0.16),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Icon(icon, size: 17, color: const Color(0xFF1F2937)),
          ),
        ),
      ),
    ),
  );
}

class _MapChip extends StatelessWidget {
  const _MapChip({required this.child, required this.padding});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.95),
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.08),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: child,
  );
}

class _RiderRouteSheet extends StatelessWidget {
  const _RiderRouteSheet({required this.order, required this.zoneName});
  final OrderModel order;
  final String zoneName;

  Future<void> _openGoogleMaps(BuildContext context) async {
    final dest = limbeDropoffPoint(order, zoneName: zoneName);
    final url = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination':
          '${dest.latitude.toStringAsFixed(6)},${dest.longitude.toStringAsFixed(6)}',
      'travelmode': 'driving',
      'dir_action': 'navigate',
    });
    try {
      final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) _showLinkProblem(context);
    } catch (_) {
      if (context.mounted) _showLinkProblem(context);
    }
  }

  void _showLinkProblem(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Could not open Google Maps on this device.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          backgroundColor: kGreenDeep,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.9;
    final dropPoint = limbeDropoffPoint(order, zoneName: zoneName);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD8E0E8),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Drop-off route',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: kInkDark,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$zoneName · #${order.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: kSmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close route map',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: kInkDark,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 16 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TaskRouteMap(
                    order: order,
                    zoneName: zoneName,
                    height: 300,
                    borderRadius: 18,
                    showLabels: true,
                    interactive: true,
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
                        _StopRow(
                          icon: _pickupKindIcon(order.kind),
                          color: kInkDark,
                          background: kCard,
                          label: 'PICKUP',
                          title: order.pickup,
                          detail: 'Limbe · pick up the order here',
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Container(height: 1, color: kLine),
                        ),
                        _StopRow(
                          icon: Icons.home_rounded,
                          color: kGreenDeep,
                          background: kGreenSoft,
                          label: 'DROP-OFF',
                          title: zoneName,
                          detail: (order.landmark ?? '').trim().isNotEmpty
                              ? order.landmark!.trim()
                              : 'Limbe · ${dropPoint.latitude.toStringAsFixed(4)}, ${dropPoint.longitude.toStringAsFixed(4)}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: 'Open route in Google Maps',
                    icon: Icons.navigation_rounded,
                    onTap: () => _openGoogleMaps(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.icon,
    required this.color,
    required this.background,
    required this.label,
    required this.title,
    this.detail,
  });
  final IconData icon;
  final Color color;
  final Color background;
  final String label;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: 16, color: color),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: kCaps),
            const SizedBox(height: 2),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: kInk,
                height: 1.3,
              ),
            ),
            if (detail != null && detail!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(detail!, style: kSmall),
            ],
          ],
        ),
      ),
    ],
  );
}
