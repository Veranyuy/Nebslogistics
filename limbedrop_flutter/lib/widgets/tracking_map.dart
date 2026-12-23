import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../data.dart';
import '../theme.dart';
import 'common.dart';

// Gentle tone matrix still used by the rider task map (kept here so that
// screen keeps its pale street look).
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
  );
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
        route: RoadRoute(_route, _meters, durationSeconds: _durationSeconds),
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
    final top = topInset + 88;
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
        final live = widget.live && !delivered && !cancelled;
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

        // Cased route: dark emerald casing under the bright #16A34A line,
        // both drawn with rounded caps and joins.
        final polylines = <Polyline>[
          Polyline(
            points: route,
            strokeWidth: 7,
            color: cancelled ? const Color(0xFFCBD5E1) : kGreenDeep,
            strokeCap: StrokeCap.round,
            strokeJoin: StrokeJoin.round,
          ),
          Polyline(
            points: route,
            strokeWidth: 4.5,
            color: cancelled ? kMuted : const Color(0xFF16A34A),
            strokeCap: StrokeCap.round,
            strokeJoin: StrokeJoin.round,
          ),
        ];

        final markers = <Marker>[
          // Restaurant / depot pickup thumbnail above the pickup point.
          Marker(
            point: pickupPoint,
            width: 48,
            height: 48,
            child: Transform.translate(
              offset: const Offset(0, -46),
              child: _PickupThumb(asset: pickupThumbFor(o)),
            ),
          ),
          // Destination pin with dark ETA callout.
          Marker(
            point: dropPoint,
            width: 150,
            height: 96,
            alignment: Alignment.bottomCenter,
            child: _DropoffMarker(label: dropLabel),
          ),
          // Courier motorcycle marker gliding along the route.
          if (!delivered && !cancelled)
            Marker(
              point: courierPoint,
              width: 72,
              height: 72,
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
                // Key-free street tiles (Esri World Street Map) with the app's
                // pale tone filter, like the rider task map. Streets and place
                // names stay readable inland where the gray base is blank, and
                // the emerald route still reads clearly like Bolt / Uber Eats.
                TileLayer(
                  urlTemplate:
                      'https://server.arcgisonline.com/ArcGIS/rest/services/'
                      'World_Street_Map/MapServer/tile/{z}/{y}/{x}',
                  userAgentPackageName: 'cm.nebst.app',
                  maxNativeZoom: 16,
                  maxZoom: 19,
                  tileDisplay: const TileDisplay.fadeIn(
                    duration: Duration(milliseconds: 150),
                  ),
                  tileBuilder: (context, tileWidget, tile) => ColorFiltered(
                    colorFilter: const ColorFilter.matrix(kMapToneMatrix),
                    child: tileWidget,
                  ),
                ),
                PolylineLayer(polylines: polylines),
                MarkerLayer(markers: markers),
              ],
            ),
            // Soft top fade so the top controls stay readable on the map.
            IgnorePointer(
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  height: topInset + 92,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.62),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Top-left back button and top-center order pill.
            Positioned(
              top: topInset + 12,
              left: 14,
              right: 14,
              child: SizedBox(
                height: 40,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _MapRoundButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back to Orders',
                        onTap: widget.onBack,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 48),
                      child: _TopPill(
                        label: delivered
                            ? 'Order #${o.id} • Delivered'
                            : cancelled
                            ? 'Order #${o.id} • Cancelled'
                            : 'Order #${o.id} • Live tracking',
                        live: live,
                      ),
                    ),
                  ],
                ),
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

/// Circular thumbnail of the restaurant / depot shown at the pickup point.
class _PickupThumb extends StatelessWidget {
  const _PickupThumb({required this.asset});
  final String asset;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: kSurface,
      border: Border.all(color: Colors.white, width: 2.5),
      boxShadow: [
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.24),
          blurRadius: 10,
          offset: const Offset(0, 4),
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
            size: 18,
            color: kGreenDeep,
          ),
        ),
      ),
    ),
  );
}

/// Destination pin with a dark ETA callout bubble above it.
class _DropoffMarker extends StatelessWidget {
  const _DropoffMarker({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: kInkDark,
            borderRadius: BorderRadius.circular(11),
            boxShadow: [
              BoxShadow(
                color: kInkDark.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          width: 40,
          height: 42,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Icon(
                Icons.location_on_rounded,
                size: 42,
                color: kGreen,
              ),
              const Padding(
                padding: EdgeInsets.only(top: 9),
                child: Icon(Icons.home_rounded, size: 13, color: Colors.white),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Courier motorcycle badge with a soft pulsing halo, centred on the courier.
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
      final halo = 34 + 24 * t;
      return Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: halo,
            height: halo,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kBrand.withValues(alpha: 0.28 * (1 - t)),
            ),
          ),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.98),
              boxShadow: [
                BoxShadow(
                  color: kInkDark.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
          ),
          Container(
            width: 38,
            height: 38,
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
              size: 19,
              color: Colors.white,
            ),
          ),
        ],
      );
    },
  );
}

class _TopPill extends StatelessWidget {
  const _TopPill({required this.label, required this.live});
  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.97),
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: kInkDark.withValues(alpha: 0.12),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (live) ...[const PulsingDot(size: 6), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: kInkDark,
              letterSpacing: -0.1,
            ),
          ),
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
