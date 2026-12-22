import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../data.dart';
import '../widgets/tracking_map.dart' show limbeZonePoint;

/// A real device position turned into a Limbe delivery spot.
class PresentLocation {
  const PresentLocation({
    required this.latitude,
    required this.longitude,
    required this.label,
    required this.zoneName,
  });

  final double latitude;
  final double longitude;

  /// Readable address from reverse geocoding, or clean coordinates when the
  /// address lookup fails.
  final String label;

  /// The nearest Limbe delivery zone for these coordinates.
  final String zoneName;
}

sealed class LocationLookup {
  const LocationLookup();
}

class LocationFound extends LocationLookup {
  const LocationFound(this.location);
  final PresentLocation location;
}

class LocationError extends LocationLookup {
  const LocationError(this.message);
  final String message;
}

const _serviceOffMessage =
    'Location is off. Turn on location (GPS) in your device settings, then try again.';
const _permissionNeededMessage =
    'Location permission is needed. Allow location access when asked, then try again.';
const _permissionBlockedMessage =
    'Location permission is blocked. Allow location for this app in your device or browser settings, then try again.';
const _timeoutMessage =
    'Getting your location took too long. Move to an open area and try again.';
const _noFixMessage =
    'Could not find your position. Check that location is on and try again.';

/// Reads the real device position with `geolocator`, reverse-geocodes it and
/// picks the nearest Limbe zone. Never falls back to a demo spot: every
/// failure returns a readable [LocationError] instead.
Future<LocationLookup> lookupPresentLocation({
  required String cityName,
  required List<Zone> zones,
}) async {
  try {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) return const LocationError(_serviceOffMessage);

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission().timeout(
        const Duration(seconds: 25),
      );
    }
    if (permission == LocationPermission.denied) {
      return const LocationError(_permissionNeededMessage);
    }
    if (permission == LocationPermission.deniedForever) {
      return const LocationError(_permissionBlockedMessage);
    }

    // The platform time limit covers native builds; the outer timeout keeps
    // web from waiting forever when no fix arrives.
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    ).timeout(const Duration(seconds: 20));

    final lat = pos.latitude;
    final lng = pos.longitude;
    if (lat.isNaN || lng.isNaN || lat.abs() > 90 || lng.abs() > 180) {
      return const LocationError(_noFixMessage);
    }
    if (lat == 0 && lng == 0) {
      return const LocationError(_noFixMessage);
    }

    final address = await _reverseGeocode(lat, lng, cityName: cityName);
    final label = address ??
        '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)} — $cityName';
    final zone = _nearestZone(lat, lng, zones);
    return LocationFound(
      PresentLocation(
        latitude: lat,
        longitude: lng,
        label: label,
        zoneName: zone.name,
      ),
    );
  } on TimeoutException {
    return const LocationError(_timeoutMessage);
  } on PermissionDeniedException {
    return const LocationError(_permissionNeededMessage);
  } on LocationServiceDisabledException {
    return const LocationError(_serviceOffMessage);
  } on PositionUpdateException {
    return const LocationError(_noFixMessage);
  } catch (_) {
    return const LocationError(_noFixMessage);
  }
}

/// Reverse-geocodes coordinates with OpenStreetMap Nominatim and returns a
/// short readable address, or null when the lookup fails.
Future<String?> _reverseGeocode(
  double lat,
  double lng, {
  required String cityName,
}) async {
  final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
    'format': 'jsonv2',
    'lat': lat.toStringAsFixed(6),
    'lon': lng.toStringAsFixed(6),
    'zoom': '18',
    'addressdetails': '1',
    'accept-language': 'en',
  });
  try {
    final res = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) return null;

    final parts = <String>[];
    void add(dynamic value) {
      final text = (value ?? '').toString().trim();
      if (text.isEmpty) return;
      final plain = _plain(text);
      if (parts.any((p) => _plain(p) == plain)) return;
      parts.add(text);
    }

    final a = decoded['address'];
    if (a is Map<String, dynamic>) {
      final house = _component(a, const ['house_number']);
      final road = _component(a, const [
        'road',
        'pedestrian',
        'footway',
        'path',
        'residential',
      ]);
      final area = _component(a, const [
        'neighbourhood',
        'suburb',
        'quarter',
        'village',
        'hamlet',
        'isolated_dwelling',
      ]);
      final town = _component(a, const [
        'city',
        'town',
        'municipality',
        'county',
      ]);
      if (road.isNotEmpty) {
        add(house.isNotEmpty ? '$house $road' : road);
      } else if (area.isNotEmpty) {
        add(area);
      }
      if (area.isNotEmpty) add(area);
      if (town.isNotEmpty) add(town);
    }

    if (parts.isEmpty) {
      final display = decoded['display_name'];
      if (display is String) {
        for (final piece in display.split(',')) {
          add(piece);
          if (parts.length >= 3) break;
        }
      }
    }
    if (parts.isEmpty) return null;

    final city = _plain(cityName);
    if (!parts.any((p) => _plain(p).contains(city))) add(cityName);
    final label = parts
        .take(3)
        .join(', ')
        .replaceAll(RegExp('Limbé', caseSensitive: false), 'Limbe');
    return label.isEmpty ? null : label;
  } catch (_) {
    return null;
  }
}

String _component(Map<String, dynamic> address, List<String> keys) {
  for (final key in keys) {
    final value = (address[key] ?? '').toString().trim();
    if (value.isNotEmpty) return value;
  }
  return '';
}

String _plain(String value) => value
    .toLowerCase()
    .replaceAll('é', 'e')
    .replaceAll('è', 'e')
    .replaceAll('ê', 'e')
    .replaceAll('á', 'a')
    .replaceAll('à', 'a');

/// Picks the Limbe delivery zone whose centre is closest to the position.
Zone _nearestZone(double lat, double lng, List<Zone> zones) {
  final list = zones.isEmpty ? limbeZones : zones;
  var best = list.first;
  var bestMeters = double.infinity;
  for (final zone in list) {
    final center = limbeZonePoint(zone.id, zoneName: zone.name);
    final meters = _haversineMeters(lat, lng, center.latitude, center.longitude);
    if (meters < bestMeters) {
      bestMeters = meters;
      best = zone;
    }
  }
  return best;
}

double _haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const earth = 6371000.0;
  final p1 = lat1 * math.pi / 180;
  final p2 = lat2 * math.pi / 180;
  final dLat = (lat2 - lat1) * math.pi / 180;
  final dLng = (lng2 - lng1) * math.pi / 180;
  final h =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(p1) * math.cos(p2) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * earth * math.asin(math.sqrt(h.clamp(0, 1)));
}
