import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../data.dart';
import '../theme.dart';

// Light tone matrix for the street tiles, matched to the tracking reference:
// neutral near-white land (#F2F2F2), white roads, pale mint parks (#CDEBD8),
// pale blue water (#A4D4E4), soft gray labels and pale peach main roads.
const _kMapToneMatrix = <double>[
  1.0393, -0.0589, -0.2079, 0, 55.5,
  0.2081, 0.5644, -0.063, 0, 73.0,
  0.0335, 0.3602, 0.3201, 0, 79.0,
  0, 0, 0, 1, 0,
];

/// Key-free street tiles used by the tracking map and the rider task map.
const kMapTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

// Route colours taken from the reference tracking map: a steel blue-gray road
// line for the part still to ride, and a dark green line for the part already
// covered by the courier.
const kRouteRemaining = Color(0xFF16A34A);
const _kRouteTraveled = Color(0xFF1F4A3D);
const _kMarkerInk = Color(0xFF0B0B0B);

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
  const RoadRoute(
    this.points,
    this.meters, {
    this.durationSeconds = 0,
    this.steps = const [],
  });
  final List<LatLng> points;
  final double meters;
  final double durationSeconds;

  /// Turn-by-turn instructions from the same OSRM response, in travel order.
  final List<RouteStep> steps;
}

/// One turn-by-turn step of the road route, taken from the OSRM `steps`.
class RouteStep {
  const RouteStep({
    required this.instruction,
    required this.meters,
    required this.startProgress,
    required this.icon,
  });

  /// Simple English line such as "Turn left onto Foncha Street".
  final String instruction;

  /// Length of this step in metres.
  final double meters;

  /// Where this step starts along the route, 0 (pickup) to 1 (drop-off).
  final double startProgress;

  /// Icon for the maneuver: left arrow, right arrow, flag, and so on.
  final IconData icon;
}

/// Live route snapshot reported to the tracking sheet: the full road route
/// plus how much time and distance the courier still has to go.
class TrackingInfo {
  const TrackingInfo({
    required this.route,
    required this.progress,
    required this.remainingSeconds,
    required this.remainingMeters,
  });
  final RoadRoute route;
  final double progress;
  final double remainingSeconds;
  final double remainingMeters;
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
  // The public OSRM server is sometimes slow on first request. Try twice
  // before falling back to the drawn line.
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final res = await http.get(url).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) continue;
      final info = _parseRoadRoute(res.body);
      if (info == null) continue;
      _routeCache[key] = info;
      return info;
    } catch (_) {
      // Timed out or network error: try again once.
    }
  }
  return null;
}

/// Reads an OSRM route response. Every [lng, lat] pair becomes
/// LatLng(lat, lng), so the line follows each real road bend.
RoadRoute? _parseRoadRoute(String body) {
  final decoded = jsonDecode(body);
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
      pts.add(LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()));
    }
  }
  if (pts.length < 2) return null;
  final dist = first['distance'];
  final dur = first['duration'];
  return RoadRoute(
    pts,
    dist is num ? dist.toDouble() : polylineMeters(pts),
    durationSeconds: dur is num ? dur.toDouble() : 0,
    steps: _parseRouteSteps(first['legs']),
  );
}

/// Reads the OSRM `legs[].steps[]` list into simple turn instructions.
List<RouteStep> _parseRouteSteps(Object? legs) {
  if (legs is! List) return const [];
  final rawSteps = <({String text, IconData icon, double meters})>[];
  for (final leg in legs) {
    final legSteps = leg is Map ? leg['steps'] : null;
    if (legSteps is! List) continue;
    for (final raw in legSteps) {
      if (raw is! Map) continue;
      final maneuver = raw['maneuver'] is Map
          ? raw['maneuver'] as Map
          : const <String, Object?>{};
      final type = (maneuver['type'] as String? ?? '').toLowerCase();
      final modifier = (maneuver['modifier'] as String? ?? '').toLowerCase();
      final name = (raw['name'] as String? ?? '').trim();
      final ref = (raw['ref'] as String? ?? '').trim();
      final road = name.isNotEmpty ? name : ref;
      final exit = maneuver['exit'];
      final distance = raw['distance'];
      final step = _stepInstruction(
        type,
        modifier,
        road,
        exit is num ? exit.toInt() : null,
      );
      if (step.text.isEmpty) continue;
      rawSteps.add((
        text: step.text,
        icon: step.icon,
        meters: distance is num && distance > 0 ? distance.toDouble() : 0,
      ));
    }
  }
  final total = rawSteps.fold<double>(0, (sum, s) => sum + s.meters);
  if (rawSteps.isEmpty || total <= 0) return const [];
  final steps = <RouteStep>[];
  var covered = 0.0;
  for (final s in rawSteps) {
    steps.add(
      RouteStep(
        instruction: s.text,
        meters: s.meters,
        startProgress: (covered / total).clamp(0.0, 1.0),
        icon: s.icon,
      ),
    );
    covered += s.meters;
  }
  return steps;
}

/// Turns one OSRM maneuver into a short English line and a matching icon.
({String text, IconData icon}) _stepInstruction(
  String type,
  String modifier,
  String road,
  int? exit,
) {
  final onto = road.isEmpty ? '' : ' onto $road';
  IconData turnIcon(String dir) => switch (dir) {
    'left' => Icons.turn_left_rounded,
    'slight left' => Icons.turn_slight_left_rounded,
    'sharp left' => Icons.turn_sharp_left_rounded,
    'right' => Icons.turn_right_rounded,
    'slight right' => Icons.turn_slight_right_rounded,
    'sharp right' => Icons.turn_sharp_right_rounded,
    'uturn' => Icons.u_turn_left_rounded,
    _ => Icons.straight_rounded,
  };
  String turnWord(String dir) => switch (dir) {
    'left' => 'Turn left',
    'slight left' => 'Bear left',
    'sharp left' => 'Turn sharp left',
    'right' => 'Turn right',
    'slight right' => 'Bear right',
    'sharp right' => 'Turn sharp right',
    'uturn' => 'Make a U-turn',
    _ => 'Continue straight',
  };
  switch (type) {
    case 'depart':
      return (
        text: road.isEmpty ? 'Start your trip' : 'Start on $road',
        icon: Icons.navigation_rounded,
      );
    case 'arrive':
      return (text: 'Arrive at drop-off', icon: Icons.flag_rounded);
    case 'turn':
      return (text: '${turnWord(modifier)}$onto', icon: turnIcon(modifier));
    case 'end of road':
      final right = modifier.contains('right');
      return (
        text: right
            ? 'At the end of the road, turn right$onto'
            : 'At the end of the road, turn left$onto',
        icon: right ? Icons.turn_right_rounded : Icons.turn_left_rounded,
      );
    case 'fork':
      if (modifier.contains('right')) {
        return (
          text: 'Keep right$onto',
          icon: Icons.turn_slight_right_rounded,
        );
      }
      if (modifier.contains('left')) {
        return (
          text: 'Keep left$onto',
          icon: Icons.turn_slight_left_rounded,
        );
      }
      return (text: 'Keep straight$onto', icon: Icons.straight_rounded);
    case 'merge':
      return (text: 'Merge$onto', icon: Icons.alt_route_rounded);
    case 'on ramp':
      return (text: 'Take the ramp$onto', icon: Icons.alt_route_rounded);
    case 'off ramp':
      return (text: 'Take the exit$onto', icon: Icons.alt_route_rounded);
    case 'roundabout':
    case 'rotary':
    case 'roundabout turn':
      return (
        text: exit != null && exit > 0
            ? 'At the roundabout, take exit $exit$onto'
            : 'Go around the roundabout$onto',
        icon: Icons.rotate_left_rounded,
      );
    case 'exit roundabout':
    case 'exit rotary':
      return (
        text: 'Exit the roundabout$onto',
        icon: Icons.rotate_left_rounded,
      );
    case 'new name':
    case 'continue':
    case 'notification':
      if (modifier.contains('right')) {
        return (
          text: 'Keep right$onto',
          icon: Icons.turn_slight_right_rounded,
        );
      }
      if (modifier.contains('left')) {
        return (
          text: 'Keep left$onto',
          icon: Icons.turn_slight_left_rounded,
        );
      }
      return (text: 'Continue$onto', icon: Icons.straight_rounded);
    default:
      return (
        text: road.isEmpty ? 'Continue' : 'Continue onto $road',
        icon: Icons.straight_rounded,
      );
  }
}

/// Thumbnail shown on the restaurant / depot pickup marker.
String pickupThumbFor(OrderModel o) {
  if (o.kind == OrderKind.gas) return 'assets/img/gas/tradex.jpg';
  if (o.kind == OrderKind.parcel) return 'assets/img/parcel.jpg';
  final p = o.pickup.toLowerCase();
  if (o.kind == OrderKind.groceries || p.contains('bota')) {
    return 'assets/img/vendors/bota-market.jpg';
  }
  if (p.contains('down beach')) return 'assets/img/vendors/down-beach.jpg';
  if (p.contains('nama')) return 'assets/img/vendors/nama.jpg';
  return 'assets/img/vendors/half-mile.jpg';
}

// ---- Tracking map widget --------------------------------------------------

/// Full-screen live tracking map, built like the Bolt Food / Uber Eats
/// tracking map: clean light street tiles, a cased emerald route that hugs
/// every real road, a pickup thumbnail, a destination pin with a dark ETA
/// callout and a courier marker that glides along the route.
class TrackingMap extends StatefulWidget {
  const TrackingMap({
    super.key,
    required this.order,
    required this.zoneName,
    required this.live,
    required this.onBack,
    required this.sheetHeight,
    required this.mapExpanded,
    required this.onToggleMap,
    this.onTracking,
  });

  final OrderModel order;
  final String zoneName;
  final bool live;
  final VoidCallback onBack;

  /// Current height of the draggable sheet in logical pixels. The map uses it
  /// to frame the route above the sheet and to keep the recenter button just
  /// above the sheet edge.
  final ValueNotifier<double> sheetHeight;

  /// True when the sheet is collapsed and the map fills the screen. Drives the
  /// Expand / Show details toggle next to the recenter button.
  final ValueListenable<bool> mapExpanded;
  final VoidCallback onToggleMap;
  final ValueChanged<TrackingInfo>? onTracking;

  @override
  State<TrackingMap> createState() => _TrackingMapState();
}

class _TrackingMapState extends State<TrackingMap>
    with SingleTickerProviderStateMixin {
  final MapController _map = MapController();
  List<LatLng> _route = const [_halfMile, _limbeCentre];
  List<RouteStep> _steps = const [];
  double _meters = 0;
  double _durationSeconds = 0;
  String _routeKey = '';
  bool _loadingRoute = true;
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;

  // Smooth courier progress along the route, eased toward the live GPS point
  // (or the time-based fallback when no GPS has arrived yet).
  double _displayedProgress = 0;
  bool _progressInit = false;
  int _lastReportMs = 0;

  // Last layout size, so the initial fit and the recenter button use the same
  // padding that matches the visible map area above the sheet.
  double _viewHeight = 0;
  double _topInset = 0;

  @override
  void initState() {
    super.initState();
    _prepareRoute();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant TrackingMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prepareRoute();
    _syncTicker();
    if (!identical(oldWidget.order, widget.order)) {
      _lastReportMs = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => _reportTracking());
    }
  }

  @override
  void dispose() {
    _ticker?.stop();
    _ticker?.dispose();
    _ticker = null;
    _map.dispose();
    super.dispose();
  }

  void _syncTicker() {
    final o = widget.order;
    final moving =
        widget.live &&
        !o.isCancelled &&
        !o.isDelivered &&
        o.status == OrderStatus.enRoute;
    if (moving) {
      _ticker ??= createTicker(_onTick)..start();
    } else {
      _ticker?.stop();
      _ticker?.dispose();
      _ticker = null;
      _lastTick = Duration.zero;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.25);
    _lastTick = elapsed;
    if (!mounted) return;
    final now = DateTime.now();
    final target = _targetProgress(now);
    if (!_progressInit) {
      _displayedProgress = target;
      _progressInit = true;
    } else {
      // Ease toward the newest GPS position so the marker glides on roads.
      final k = (dt * 2.4).clamp(0.02, 0.6);
      final next = _displayedProgress + (target - _displayedProgress) * k;
      _displayedProgress = (next - target).abs() < 0.0002 ? target : next;
    }
    setState(() {});
    final ms = now.millisecondsSinceEpoch;
    if (_lastReportMs == 0 || ms - _lastReportMs > 900) {
      _lastReportMs = ms;
      _reportTracking();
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
    _steps = const [];
    _meters = polylineMeters(fallback);
    _durationSeconds = _fallbackSeconds(_meters);
    _loadingRoute = true;
    _progressInit = false;
    _displayedProgress = 0;
    _lastReportMs = 0;
    final fallbackInfo = RoadRoute(
      fallback,
      _meters,
      durationSeconds: _durationSeconds,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || key != _routeKey) return;
      widget.onTracking?.call(
        TrackingInfo(
          route: fallbackInfo,
          progress: _currentProgress(DateTime.now()),
          remainingSeconds: fallbackInfo.durationSeconds,
          remainingMeters: fallbackInfo.meters,
        ),
      );
    });
    fetchRoadRoute(from, to).then((info) {
      if (!mounted || key != _routeKey) return;
      setState(() {
        _loadingRoute = false;
        if (info != null) {
          _route = info.points;
          _steps = info.steps;
          _meters = info.meters;
          _durationSeconds = info.durationSeconds > 0
              ? info.durationSeconds
              : _fallbackSeconds(info.meters);
          _progressInit = false;
          _displayedProgress = 0;
        }
      });
      if (info != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || key != _routeKey) return;
          _fitRoute();
          _lastReportMs = DateTime.now().millisecondsSinceEpoch;
          _reportTracking();
        });
      }
    });
  }

  double _fallbackSeconds(double meters) =>
      (meters / 1000 / 22 * 3600).clamp(60, 7200).toDouble();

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

  /// Target progress driven by the live rider coordinates projected on the
  /// OSRM route, with a time-based fallback when no GPS is available.
  double _targetProgress(DateTime now) {
    final o = widget.order;
    if (o.isCancelled) return 0;
    if (o.isDelivered) return 1;
    if (o.status != OrderStatus.enRoute) return 0;
    final gps = _orderGpsPoint(o);
    if (gps != null && _route.length >= 2) {
      return _projectOnRoute(_route, gps).progress;
    }
    return _progressFor(o, now);
  }

  double _currentProgress(DateTime now) {
    final o = widget.order;
    if (o.isCancelled) return 0;
    if (o.isDelivered) return 1;
    if (o.status != OrderStatus.enRoute) return 0;
    if (!_progressInit) return _targetProgress(now);
    return _displayedProgress.clamp(0.0, 1.0);
  }

  void _reportTracking() {
    if (!mounted) return;
    final o = widget.order;
    final now = DateTime.now();
    final progress = _currentProgress(now);
    final remainingFraction = o.isCancelled
        ? 1.0
        : o.isDelivered
        ? 0.0
        : (1 - progress).clamp(0.0, 1.0);
    widget.onTracking?.call(
      TrackingInfo(
        route: RoadRoute(
          _route,
          _meters,
          durationSeconds: _durationSeconds,
          steps: _steps,
        ),
        progress: progress,
        remainingSeconds: _durationSeconds * remainingFraction,
        remainingMeters: _meters * remainingFraction,
      ),
    );
  }

  double _sheetPx(double height) {
    final h = widget.sheetHeight.value;
    return h > 0 ? h : height * 0.44;
  }

  /// Bottom padding matched to the sheet height so the whole route sits in
  /// the map area visible above the sheet.
  EdgeInsets _fitPadding(double height, double topInset) {
    final top = topInset + 64;
    final bottom = math.min(
      _sheetPx(height) + 24,
      math.max(92.0, height - top - 150),
    );
    // Side padding keeps the full destination callout inside the screen
    // edge on 360 px wide phones too.
    return EdgeInsets.fromLTRB(76, top, 76, bottom);
  }

  CameraFit _fitFor(List<LatLng> route, double topInset, double height) =>
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(route),
        padding: _fitPadding(height, topInset),
        maxZoom: 16.8,
      );

  void _fitRoute() {
    if (!mounted) return;
    final height = _viewHeight;
    if (height <= 0) return;
    try {
      _map.fitCamera(_fitFor(_route, _topInset, height));
    } catch (_) {
      // The map may not be attached for a moment; the next build refits.
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final topInset = MediaQuery.paddingOf(context).top;
        _viewHeight = height;
        _topInset = topInset;

        final o = widget.order;
        final cancelled = o.isCancelled;
        final delivered = o.isDelivered && !cancelled;
        final now = DateTime.now();
        final route = _route;
        final pickupPoint = route.first;
        final dropPoint = route.last;

        final progress = _currentProgress(now);
        final courierPoint = delivered || cancelled
            ? dropPoint
            : _pointAt(route, progress);

        final split = _splitRoute(route, progress);
        final remainingMeters = delivered
            ? 0.0
            : polylineMeters(split.remaining);
        final remainingFraction = _meters > 0
            ? (remainingMeters / _meters).clamp(0.0, 1.0)
            : 0.0;
        final etaTime = now.add(
          Duration(seconds: (_durationSeconds * remainingFraction).round()),
        );

        final String dropLabel;
        if (delivered) {
          dropLabel = 'Delivered';
        } else if (cancelled) {
          dropLabel = 'Cancelled';
        } else {
          dropLabel = 'Dropoff by ${clock(etaTime.millisecondsSinceEpoch)}';
        }

        // Route line: a white road casing, an emerald green line still to
        // ride, and a dark green line for the part the courier has already
        // covered.
        final remainingColor = cancelled
            ? const Color(0xFFCBD5E1)
            : kRouteRemaining;
        final traveledColor = cancelled ? kMuted : _kRouteTraveled;
        final polylines = <Polyline>[
          if (route.length >= 2)
            Polyline(
              points: route,
              strokeWidth: 9,
              color: Colors.white,
              strokeCap: StrokeCap.round,
              strokeJoin: StrokeJoin.round,
            ),
          if (split.remaining.length >= 2)
            Polyline(
              points: split.remaining,
              strokeWidth: 5,
              color: remainingColor,
              strokeCap: StrokeCap.round,
              strokeJoin: StrokeJoin.round,
            ),
          if (split.traveled.length >= 2)
            Polyline(
              points: split.traveled,
              strokeWidth: 5,
              color: traveledColor,
              strokeCap: StrokeCap.round,
              strokeJoin: StrokeJoin.round,
            ),
        ];

        final markers = <Marker>[
          // Restaurant / depot photo floating above the pickup point.
          Marker(
            point: pickupPoint,
            width: 54,
            height: 54,
            child: Transform.translate(
              offset: const Offset(0, -48),
              child: _PickupThumb(asset: pickupThumbFor(o)),
            ),
          ),
          // Small green stop dot at the pickup point on the route.
          Marker(
            point: pickupPoint,
            width: 18,
            height: 18,
            child: const _PickupDot(),
          ),
          // Destination marker: dark dot under the black Dropoff by bubble.
          Marker(
            point: dropPoint,
            width: 168,
            height: 92,
            alignment: Alignment.bottomCenter,
            child: Transform.translate(
              offset: const Offset(0, 8),
              child: _DropoffMarker(label: dropLabel),
            ),
          ),
          // Courier motorcycle silhouette at the end of the traveled route.
          if (!delivered && !cancelled)
            Marker(
              point: courierPoint,
              width: 46,
              height: 46,
              child: const _CourierBadge(),
            ),
        ];

        return Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCameraFit: _fitFor(route, topInset, height),
                backgroundColor: const Color(0xFFECECEC),
                interactionOptions: const InteractionOptions(
                  flags:
                      InteractiveFlag.drag |
                      InteractiveFlag.pinchMove |
                      InteractiveFlag.pinchZoom |
                      InteractiveFlag.doubleTapZoom |
                      InteractiveFlag.flingAnimation |
                      InteractiveFlag.scrollWheelZoom,
                ),
                minZoom: 9,
                maxZoom: 19,
              ),
              children: [
                // Key-free OpenStreetMap street tiles with the reference
                // tone: near-white land, white roads, pale mint parks, pale
                // blue water and pale peach main roads.
                TileLayer(
                  urlTemplate: kMapTileUrl,
                  userAgentPackageName: 'cm.nebst.app',
                  maxNativeZoom: 19,
                  maxZoom: 19,
                  tileDisplay: const TileDisplay.fadeIn(
                    duration: Duration(milliseconds: 150),
                  ),
                  tileBuilder: (context, tileWidget, tile) => ColorFiltered(
                    colorFilter: const ColorFilter.matrix(_kMapToneMatrix),
                    child: tileWidget,
                  ),
                ),
                PolylineLayer(polylines: polylines),
                MarkerLayer(markers: markers),
              ],
            ),
            // Top-left back button, like the reference tracking map.
            Positioned(
              top: topInset + 12,
              left: 14,
              child: _MapRoundButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back to Orders',
                onTap: widget.onBack,
              ),
            ),
            // Map buttons float just above the sheet edge. When the sheet is
            // tall, the toggle docks in the header row and Recenter hides.
            ValueListenableBuilder<double>(
              valueListenable: widget.sheetHeight,
              builder: (context, sheetPx, _) {
                final px = sheetPx > 0 ? sheetPx : height * 0.44;
                final docked = px > height * 0.62;
                return Positioned(
                  top: docked ? topInset + 12 : null,
                  right: 14,
                  bottom: docked ? null : px + 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ValueListenableBuilder<bool>(
                        valueListenable: widget.mapExpanded,
                        builder: (context, expanded, _) => _MapRoundButton(
                          icon: expanded
                              ? Icons.close_fullscreen_rounded
                              : Icons.open_in_full_rounded,
                          tooltip: expanded
                              ? 'Show order details'
                              : 'Expand map',
                          onTap: widget.onToggleMap,
                        ),
                      ),
                      if (!docked) ...[
                        const SizedBox(height: 8),
                        _MapRoundButton(
                          icon: Icons.my_location_rounded,
                          tooltip: 'Recenter map',
                          onTap: _fitRoute,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            if (_loadingRoute)
              Positioned(
                left: 0,
                right: 0,
                top: topInset + 64,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: kInkDark.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: kBrand,
                          ),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Finding the best road route',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: kInkDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Circular photo of the restaurant / depot, like the round pickup photo in
/// the reference map (white ring, soft shadow, sits above the pickup dot).
class _PickupThumb extends StatelessWidget {
  const _PickupThumb({required this.asset});
  final String asset;

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: kSurface,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: [
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.22),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: ClipOval(
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const ColoredBox(
          color: kGreenSoft,
          child: Icon(
            Icons.storefront_rounded,
            size: 20,
            color: kGreenDeep,
          ),
        ),
      ),
    ),
  );
}

/// Small dark green stop dot with a white centre at the pickup point.
class _PickupDot extends StatelessWidget {
  const _PickupDot();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: _kRouteTraveled, width: 3),
      ),
    ),
  );
}

/// Destination marker from the reference map: a black rounded bubble that
/// reads "Dropoff by" over the bold time, a small pointer, and a dark ring dot
/// that sits on the drop-off point.
class _DropoffMarker extends StatelessWidget {
  const _DropoffMarker({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final isEta = label.startsWith('Dropoff by ');
    final time = isEta ? label.substring('Dropoff by '.length) : label;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _kMarkerInk,
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                BoxShadow(
                  color: _kMarkerInk.withValues(alpha: 0.22),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: isEta
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Dropoff by',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                          height: 1.15,
                          letterSpacing: 0.1,
                        ),
                      ),
                      Text(
                        time,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                    ],
                  )
                : Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.15,
                    ),
                  ),
          ),
          // Small pointer under the bubble.
          CustomPaint(
            size: const Size(10, 5),
            painter: _CaretPainter(_kMarkerInk),
          ),
          const SizedBox(height: 4),
          // Dark ring dot on the drop-off point.
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: _kMarkerInk, width: 4),
            ),
          ),
        ],
      ),
    );
  }
}

class _CaretPainter extends CustomPainter {
  const _CaretPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CaretPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Dark green motorcycle silhouette that rides along the route, like the
/// courier icon on the reference tracking map.
class _CourierBadge extends StatelessWidget {
  const _CourierBadge();

  @override
  Widget build(BuildContext context) => Center(
    child: Icon(
      Icons.two_wheeler_rounded,
      size: 32,
      color: _kRouteTraveled,
      shadows: [
        Shadow(
          color: Colors.white.withValues(alpha: 0.95),
          blurRadius: 4,
        ),
      ],
    ),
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
        color: Colors.white.withValues(alpha: 0.98),
        elevation: 2,
        shadowColor: kInkDark.withValues(alpha: 0.22),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: kInkDark),
          ),
        ),
      ),
    ),
  );
}
