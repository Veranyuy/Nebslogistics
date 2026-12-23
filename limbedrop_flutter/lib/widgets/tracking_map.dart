import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../data.dart';
import '../theme.dart';
import 'common.dart';

// Saturation 0.32 with a small brightness lift: turns the standard OSM tiles
// into pale roads, soft green parks and muted water, close to the calm street
// map style used by Uber Eats.
const kMapToneMatrix = <double>[
  0.4878, 0.5107, 0.0516, 0, 4,
  0.1518, 0.8467, 0.0516, 0, 4,
  0.1518, 0.5107, 0.3876, 0, 4,
  0, 0, 0, 1, 0,
];

// ---- Limbe coordinates (real places, WGS84) -------------------------------

const _halfMile = LatLng(4.0150, 9.2075);
const _downBeach = LatLng(4.0027, 9.2114);
const _mile1 = LatLng(4.0262, 9.2094);
const _mile2 = LatLng(4.0358, 9.2143);
const _mile4 = LatLng(4.0577, 9.2244);
const _bota = LatLng(4.0322, 9.1940);
const _ngeme = LatLng(4.0124, 9.1510);
const _limbeCentre = LatLng(4.0232, 9.2058);
const _limbeMarket = LatLng(4.0196, 9.2036);
const _botanicGarden = LatLng(4.0130, 9.2003);

/// Where a vendor or pickup landmark sits in Limbe.
LatLng limbePickupPoint(String pickup) {
  final p = pickup.toLowerCase();
  final LatLng base;
  if (p.contains('bota bakery')) {
    base = _halfMile;
  } else if (p.contains('bota fresh') ||
      p.contains('bota care') ||
      p.contains('bota')) {
    base = _bota;
  } else if (p.contains('ngeme')) {
    base = _ngeme;
  } else if (p.contains('down beach')) {
    base = _downBeach;
  } else if (p.contains('mile 4')) {
    base = _mile4;
  } else if (p.contains('tradex')) {
    base = _halfMile;
  } else if (p.contains('total')) {
    base = _mile2;
  } else if (p.contains('post office') || p.contains('mile 1')) {
    base = _mile1;
  } else if (p.contains('mile 2')) {
    base = _mile2;
  } else if (p.contains('half mile') || p.contains('half-mile')) {
    base = _halfMile;
  } else if (p.contains('main market') || p.contains('limbe market')) {
    base = _limbeMarket;
  } else if (p.contains('botanic')) {
    base = _botanicGarden;
  } else {
    base = _limbeCentre;
  }
  return _jitter(base, pickup);
}

/// The drop-off point for a Limbe zone.
LatLng limbeZonePoint(String? zoneId, {String? zoneName}) {
  switch (zoneId) {
    case 'half-mile':
      return _halfMile;
    case 'down-beach':
      return _downBeach;
    case 'mile-1':
      return _mile1;
    case 'mile-2':
      return _mile2;
    case 'mile-4':
      return _mile4;
    case 'bota':
      return _bota;
    case 'ngeme':
      return _ngeme;
  }
  switch ((zoneName ?? '').toLowerCase()) {
    case 'half mile':
      return _halfMile;
    case 'down beach':
      return _downBeach;
    case 'mile 1':
      return _mile1;
    case 'mile 2':
      return _mile2;
    case 'mile 4':
      return _mile4;
    case 'bota / middle farms':
    case 'bota':
      return _bota;
    case 'ngeme':
      return _ngeme;
  }
  return _limbeCentre;
}

/// Drop-off point for an order: the customer's saved present-location point
/// when they set one, otherwise the centre of the order's zone.
LatLng limbeDropoffPoint(OrderModel o, {String? zoneName}) {
  final lat = o.dropoffLat;
  final lng = o.dropoffLng;
  if (lat != null &&
      lng != null &&
      !lat.isNaN &&
      !lng.isNaN &&
      lat.abs() <= 90 &&
      lng.abs() <= 180 &&
      !(lat == 0 && lng == 0)) {
    return LatLng(lat, lng);
  }
  return limbeZonePoint(o.zoneId, zoneName: zoneName);
}

/// Small stable offset so shops in the same quarter do not stack on one dot.
LatLng _jitter(LatLng p, String seed) {
  var h = 7;
  for (final c in seed.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  final dx = ((h % 1000) / 999 - 0.5) * 0.0024;
  final dy = (((h ~/ 1000) % 1000) / 999 - 0.5) * 0.0018;
  return LatLng(p.latitude + dy, p.longitude + dx);
}

// ---- Route helpers --------------------------------------------------------

double _meters(LatLng a, LatLng b) {
  const earth = 6371000.0;
  final lat1 = a.latitude * math.pi / 180;
  final lat2 = b.latitude * math.pi / 180;
  final dLat = (b.latitude - a.latitude) * math.pi / 180;
  final dLng = (b.longitude - a.longitude) * math.pi / 180;
  final h =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) * math.cos(lat2) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * earth * math.asin(math.sqrt(h.clamp(0, 1)));
}

double polylineMeters(List<LatLng> pts) {
  var total = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    total += _meters(pts[i], pts[i + 1]);
  }
  return total;
}

/// A gentle curved line used when the routing service cannot be reached.
List<LatLng> fallbackRoute(LatLng a, LatLng b) {
  final dLat = b.latitude - a.latitude;
  final dLng = b.longitude - a.longitude;
  final ctrl = LatLng(
    a.latitude + dLat * 0.5 - dLng * 0.16,
    a.longitude + dLng * 0.5 + dLat * 0.16,
  );
  const steps = 28;
  final pts = <LatLng>[];
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    final u = 1 - t;
    pts.add(
      LatLng(
        u * u * a.latitude + 2 * u * t * ctrl.latitude + t * t * b.latitude,
        u * u * a.longitude + 2 * u * t * ctrl.longitude + t * t * b.longitude,
      ),
    );
  }
  return pts;
}

({List<LatLng> traveled, List<LatLng> remaining}) _splitRoute(
  List<LatLng> pts,
  double t,
) {
  if (pts.length < 2 || t <= 0) {
    return (traveled: const <LatLng>[], remaining: pts);
  }
  if (t >= 1) return (traveled: pts, remaining: const <LatLng>[]);
  final segs = <double>[];
  var total = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    final d = _meters(pts[i], pts[i + 1]);
    segs.add(d);
    total += d;
  }
  if (total <= 0) return (traveled: const <LatLng>[], remaining: pts);
  final target = total * t;
  final traveled = <LatLng>[pts.first];
  var acc = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    final seg = segs[i];
    if (acc + seg < target) {
      traveled.add(pts[i + 1]);
      acc += seg;
      continue;
    }
    final f = seg <= 0 ? 0.0 : ((target - acc) / seg).clamp(0.0, 1.0);
    final cur = LatLng(
      pts[i].latitude + (pts[i + 1].latitude - pts[i].latitude) * f,
      pts[i].longitude + (pts[i + 1].longitude - pts[i].longitude) * f,
    );
    traveled.add(cur);
    final remaining = <LatLng>[cur, ...pts.sublist(i + 1)];
    return (traveled: traveled, remaining: remaining);
  }
  return (traveled: pts, remaining: const <LatLng>[]);
}

LatLng _pointAt(List<LatLng> pts, double t) {
  if (pts.isEmpty) return _limbeCentre;
  final split = _splitRoute(pts, t);
  if (split.traveled.isNotEmpty) return split.traveled.last;
  return pts.first;
}

/// Projects a live GPS point onto the route. Returns the closest point on the
/// route and how far along the route it sits, 0 (pickup) to 1 (drop-off).
({LatLng point, double progress}) _projectOnRoute(
  List<LatLng> pts,
  LatLng p,
) {
  if (pts.isEmpty) return (point: p, progress: 0);
  if (pts.length == 1) return (point: pts.first, progress: 0);
  const latScale = 111320.0;
  final lngScale = latScale * math.cos(p.latitude * math.pi / 180);
  final segs = <double>[];
  var total = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    final d = _meters(pts[i], pts[i + 1]);
    segs.add(d);
    total += d;
  }
  var bestDist = double.infinity;
  var bestPoint = pts.first;
  var bestAlong = 0.0;
  var acc = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    final ax = (pts[i].longitude - p.longitude) * lngScale;
    final ay = (pts[i].latitude - p.latitude) * latScale;
    final bx = (pts[i + 1].longitude - p.longitude) * lngScale;
    final by = (pts[i + 1].latitude - p.latitude) * latScale;
    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    final f = len2 <= 0
        ? 0.0
        : ((-ax * dx - ay * dy) / len2).clamp(0.0, 1.0);
    final px = ax + dx * f;
    final py = ay + dy * f;
    final dist = math.sqrt(px * px + py * py);
    if (dist < bestDist) {
      bestDist = dist;
      bestPoint = LatLng(
        pts[i].latitude + (pts[i + 1].latitude - pts[i].latitude) * f,
        pts[i].longitude + (pts[i + 1].longitude - pts[i].longitude) * f,
      );
      bestAlong = acc + segs[i] * f;
    }
    acc += segs[i];
  }
  final progress = total <= 0 ? 0.0 : (bestAlong / total).clamp(0.0, 1.0);
  return (point: bestPoint, progress: progress);
}

/// The rider's real GPS point for this order, when one has been sent and the
/// delivery is on the way. Null means use the time-based fallback.
LatLng? _orderGpsPoint(OrderModel o) {
  final lat = o.riderLat;
  final lng = o.riderLng;
  if (lat == null || lng == null) return null;
  if (o.isCancelled || o.isDelivered || o.status != OrderStatus.enRoute) {
    return null;
  }
  if (lat.isNaN || lng.isNaN || lat.abs() > 90 || lng.abs() > 180) return null;
  if (lat == 0 && lng == 0) return null;
  return LatLng(lat, lng);
}

// ---- Road route (OSRM) ----------------------------------------------------

class RoadRoute {
  const RoadRoute(this.points, this.meters, {this.durationSeconds = 0});
  final List<LatLng> points;
  final double meters;
  final double durationSeconds;
}

final Map<String, RoadRoute> _routeCache = {};

Future<RoadRoute?> fetchRoadRoute(LatLng from, LatLng to) async {
  final key =
      '${from.latitude.toStringAsFixed(5)},${from.longitude.toStringAsFixed(5)}'
      ';${to.latitude.toStringAsFixed(5)},${to.longitude.toStringAsFixed(5)}';
  final cached = _routeCache[key];
  if (cached != null) return cached;
  final url = Uri.parse(
    'https://router.project-osrm.org/route/v1/driving/'
    '${from.longitude.toStringAsFixed(6)},${from.latitude.toStringAsFixed(6)};'
    '${to.longitude.toStringAsFixed(6)},${to.latitude.toStringAsFixed(6)}'
    '?overview=full&geometries=geojson&steps=true',
  );
  try {
    final res = await http.get(url).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) return null;
    final routes = decoded['routes'];
    if (routes is! List || routes.isEmpty) return null;
    final first = routes.first;
    if (first is! Map) return null;
    final geometry = first['geometry'];
    final coords = geometry is Map ? geometry['coordinates'] : null;
    if (coords is! List) return null;
    final pts = <LatLng>[];
    for (final c in coords) {
      if (c is List && c.length >= 2 && c[0] is num && c[1] is num) {
        pts.add(
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
        );
      }
    }
    if (pts.length < 2) return null;
    final dist = first['distance'];
    final dur = first['duration'];
    final info = RoadRoute(
      pts,
      dist is num ? dist.toDouble() : polylineMeters(pts),
      durationSeconds: dur is num ? dur.toDouble() : 0,
    );
    _routeCache[key] = info;
    return info;
  } catch (_) {
    return null;
  }
}

// ---- Tracking map widget --------------------------------------------------

/// Real street map for the tracking screen: OpenStreetMap tiles, the driving
/// route from OSRM, pickup and drop-off pins, and a courier badge. While the
/// order is on the way the badge follows the rider's live GPS point; without
/// GPS it moves along the route by time and status as a fallback.
class TrackingMap extends StatefulWidget {
  const TrackingMap({
    super.key,
    required this.order,
    required this.zoneName,
    required this.live,
    required this.onBack,
    this.onRouteInfo,
    this.height = 296,
    this.bottomRadius = 0,
  });

  final OrderModel order;
  final String zoneName;
  final bool live;
  final VoidCallback onBack;
  final ValueChanged<RoadRoute>? onRouteInfo;
  final double height;
  final double bottomRadius;

  @override
  State<TrackingMap> createState() => _TrackingMapState();
}

class _TrackingMapState extends State<TrackingMap> {
  final MapController _map = MapController();
  List<LatLng> _route = const [_halfMile, _limbeCentre];
  double _meters = 0;
  double _durationSeconds = 0;
  String _routeKey = '';
  bool _loadingRoute = true;
  Timer? _ticker;

  // Live GPS marker, eased from the old point to each new fix.
  LatLng? _gpsTarget;
  LatLng? _gpsFrom;
  DateTime _gpsStarted = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _prepareRoute();
    _syncTicker();
    final gps = _orderGpsPoint(widget.order);
    if (gps != null) {
      _gpsTarget = gps;
      _gpsFrom = gps;
      _gpsStarted = DateTime.now();
    }
  }

  @override
  void didUpdateWidget(covariant TrackingMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prepareRoute();
    _syncTicker();
    _syncGps();
  }

  void _syncGps() {
    final target = _orderGpsPoint(widget.order);
    if (target == null) {
      _gpsTarget = null;
      _gpsFrom = null;
      return;
    }
    if (_gpsTarget == null) {
      _gpsTarget = target;
      _gpsFrom = target;
      _gpsStarted = DateTime.now();
      return;
    }
    if (target == _gpsTarget) return;
    final now = DateTime.now();
    _gpsFrom = _gpsShownAt(now) ?? target;
    _gpsTarget = target;
    _gpsStarted = now;
  }

  LatLng? _gpsShownAt(DateTime now) {
    final target = _gpsTarget;
    if (target == null) return null;
    final from = _gpsFrom ?? target;
    final t =
        ((now.millisecondsSinceEpoch - _gpsStarted.millisecondsSinceEpoch) /
                1400)
            .clamp(0.0, 1.0);
    if (t >= 1) return target;
    final e = 1 - (1 - t) * (1 - t);
    return LatLng(
      from.latitude + (target.latitude - from.latitude) * e,
      from.longitude + (target.longitude - from.longitude) * e,
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _map.dispose();
    super.dispose();
  }

  void _syncTicker() {
    final o = widget.order;
    final moving =
        widget.live &&
        !o.isCancelled &&
        o.status == OrderStatus.enRoute;
    if (moving) {
      _ticker ??= Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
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
    _durationSeconds = _fallbackSeconds(_meters);
    _loadingRoute = true;
    final fallbackInfo = RoadRoute(
      fallback,
      _meters,
      durationSeconds: _durationSeconds,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && key == _routeKey) widget.onRouteInfo?.call(fallbackInfo);
    });
    fetchRoadRoute(from, to).then((info) {
      if (!mounted || key != _routeKey) return;
      setState(() {
        _loadingRoute = false;
        if (info != null) {
          _route = info.points;
          _meters = info.meters;
          _durationSeconds = info.durationSeconds > 0
              ? info.durationSeconds
              : _fallbackSeconds(info.meters);
        }
      });
      if (info != null) {
        final roadInfo = RoadRoute(
          _route,
          _meters,
          durationSeconds: _durationSeconds,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _fitRoute();
          widget.onRouteInfo?.call(roadInfo);
        });
      }
    });
  }

  double _fallbackSeconds(double meters) =>
      (meters / 1000 / 22 * 3600).clamp(60, 7200).toDouble();

  CameraFit _fitFor(List<LatLng> route, double topInset) =>
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(route),
        padding: EdgeInsets.fromLTRB(36, topInset + 64, 36, 104),
        maxZoom: 16.8,
      );

  void _fitRoute() {
    if (!mounted) return;
    final topInset = MediaQuery.paddingOf(context).top;
    try {
      _map.fitCamera(_fitFor(_route, topInset));
    } catch (_) {
      // The map may not be attached for a moment; the initial fit is still
      // close to the final route.
    }
  }

  /// How far the courier is along the route, 0 (pickup) to 1 (drop-off).
  double _progressFor(OrderModel o, DateTime now) {
    if (o.isCancelled) return 0;
    if (o.isDelivered) return 1;
    if (o.status != OrderStatus.enRoute) return 0;
    final startMs = o.pickedUpAt ?? (o.placedAt + 8 * 60000);
    final elapsed = now.millisecondsSinceEpoch - startMs;
    // Demo travel time: about two and a half minutes, so movement is visible.
    final frac = (elapsed / (150 * 1000)).clamp(0.0, 1.0);
    return 0.06 + 0.86 * frac;
  }

  String _fmtKm(double meters) {
    if (meters <= 0) return '0.0 km';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _fmtMin(double seconds) {
    final mins = (seconds / 60).ceil();
    return '${mins < 1 ? 1 : mins} min';
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final o = widget.order;
    final cancelled = o.isCancelled;
    final delivered = o.isDelivered && !cancelled;
    final live = widget.live && !delivered && !cancelled;
    final now = DateTime.now();
    final gpsPoint = _gpsShownAt(now);
    final usingGps = gpsPoint != null && !delivered && !cancelled;
    final route = _route;
    final pickupPoint = route.first;
    final dropPoint = route.last;
    final double progress;
    final LatLng courierPoint;
    if (delivered) {
      progress = 1;
      courierPoint = dropPoint;
    } else if (cancelled) {
      progress = 0;
      courierPoint = pickupPoint;
    } else if (usingGps) {
      // Real rider position: place the badge at the GPS point and split the
      // route where the rider is.
      progress = _projectOnRoute(route, gpsPoint).progress;
      courierPoint = gpsPoint;
    } else {
      progress = _progressFor(o, now);
      courierPoint = _pointAt(route, progress);
    }
    final split = _splitRoute(route, progress);
    final pickupName = o.pickup.split(',').first.trim();
    final remainingMeters = polylineMeters(split.remaining);
    final remainingFraction =
        o.status == OrderStatus.enRoute && _meters > 0
        ? remainingMeters / _meters
        : 1.0;
    final etaSeconds = _durationSeconds * remainingFraction;
    final distanceLabel = cancelled
        ? 'Route'
        : delivered
        ? 'Arrived'
        : o.status == OrderStatus.enRoute
        ? '${_fmtKm(remainingMeters)} left · ${_fmtMin(etaSeconds)}'
        : '${_fmtKm(_meters)} · ${_fmtMin(_durationSeconds)}';

    final polylines = <Polyline>[
      // White casing keeps the route clear over any street colour.
      Polyline(points: route, strokeWidth: 10, color: Colors.white),
      if (cancelled)
        Polyline(points: route, strokeWidth: 5, color: kMuted)
      else
        Polyline(points: route, strokeWidth: 5.5, color: kBrand),
    ];

    final markers = <Marker>[
      Marker(
        point: dropPoint,
        width: 150,
        height: 96,
        child: _pin(
          icon: Icons.home_rounded,
          label: widget.zoneName,
          filled: true,
        ),
      ),
      Marker(
        point: pickupPoint,
        width: 150,
        height: 96,
        child: _pin(
          icon: o.kind == OrderKind.gas
              ? Icons.local_gas_station_rounded
              : o.kind == OrderKind.groceries
              ? Icons.storefront_rounded
              : o.kind == OrderKind.parcel
              ? Icons.inventory_2_rounded
              : Icons.restaurant_rounded,
          label: pickupName,
          filled: false,
        ),
      ),
      if (!delivered && !cancelled)
        Marker(
          point: courierPoint,
          width: 66,
          height: 66,
          child: const _CourierBadge(),
        ),
    ];

    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(widget.bottomRadius),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCameraFit: _fitFor(route, topInset),
                    backgroundColor: const Color(0xFFEDF2EE),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    minZoom: 10,
                    maxZoom: 18,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'cm.nebst.app',
                      tileDisplay: const TileDisplay.fadeIn(
                        duration: Duration(milliseconds: 180),
                      ),
                      // Soften the standard OSM colours towards the calm,
                      // pale street map look of the Uber Eats tracking map.
                      tileBuilder: (context, tileWidget, tile) => ColorFiltered(
                        colorFilter: const ColorFilter.matrix(kMapToneMatrix),
                        child: tileWidget,
                      ),
                    ),
                    PolylineLayer(polylines: polylines),
                    MarkerLayer(markers: markers),
                  ],
                ),
                // Soft mint wash ties the street map to the NEBS T palette.
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          kBrand.withValues(alpha: 0.05),
                          Colors.white.withValues(alpha: 0.0),
                          kBrand.withValues(alpha: 0.03),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Top controls.
          Positioned(
            top: topInset + 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                _MapRoundButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back to Orders',
                  onTap: widget.onBack,
                ),
                const SizedBox(width: 8),
                _MapLabel(
                  child: Text(
                    'Order #${o.id}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                    ),
                  ),
                ),
                const Spacer(),
                _MapLabel(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (live) ...[
                        const PulsingDot(size: 6),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        live
                            ? (usingGps ? 'Live GPS' : 'Live tracking')
                            : delivered
                            ? 'Delivered'
                            : 'Route',
                        style: const TextStyle(
                          fontSize: 10.5,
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
          // Distance chip, clear of the sheet overlap at the bottom.
          Positioned(
            left: 16,
            bottom: 32,
            child: _MapLabel(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_loadingRoute)
                    const SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: kBrand,
                      ),
                    )
                  else
                    const Icon(Icons.route_rounded, size: 12, color: kGreenDeep),
                  const SizedBox(width: 5),
                  Text(
                    distanceLabel,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Map credit.
          Positioned(
            right: 14,
            bottom: 32,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(
                  fontSize: 7.5,
                  fontWeight: FontWeight.w600,
                  color: kMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pin({
    required IconData icon,
    required String label,
    required bool filled,
  }) => Align(
    alignment: Alignment.center,
    child: Transform.translate(
      offset: const Offset(0, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: filled ? kGreen : kSurface,
              shape: BoxShape.circle,
              border: Border.all(
                color: filled ? Colors.white : kInkDark,
                width: filled ? 2.5 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: kInkDark.withValues(alpha: 0.18),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 17,
              color: filled ? Colors.white : kInkDark,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: kInkDark.withValues(alpha: 0.10),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.4,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Courier badge with a soft pulsing halo, centred on the courier point.
class _CourierBadge extends StatefulWidget {
  const _CourierBadge();

  @override
  State<_CourierBadge> createState() => _CourierBadgeState();
}

class _CourierBadgeState extends State<_CourierBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulse,
    builder: (context, child) {
      final t = _pulse.value;
      final halo = 30 + 26 * t;
      return Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: halo,
            height: halo,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kBrand.withValues(alpha: 0.30 * (1 - t)),
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.96),
              boxShadow: [
                BoxShadow(
                  color: kInkDark.withValues(alpha: 0.20),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kGreen,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: kBrand.withValues(alpha: 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.two_wheeler_rounded,
              size: 18,
              color: Colors.white,
            ),
          ),
        ],
      );
    },
  );
}

class _MapLabel extends StatelessWidget {
  const _MapLabel({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.08),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );
}

class _MapRoundButton extends StatelessWidget {
  const _MapRoundButton({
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
        color: Colors.white.withValues(alpha: 0.96),
        elevation: 2,
        shadowColor: kInkDark.withValues(alpha: 0.20),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 19, color: kInkDark),
          ),
        ),
      ),
    ),
  );
}
