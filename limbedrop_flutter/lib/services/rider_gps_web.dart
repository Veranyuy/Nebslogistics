import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'rider_gps.dart';

/// Browser geolocation watch for the rider console.
RiderGpsWatch startRiderGps({
  required RiderGpsFixCallback onFix,
  required RiderGpsErrorCallback onError,
}) {
  final geo = web.window.navigator.geolocation;
  final int watchId = geo.watchPosition(
    ((web.GeolocationPosition pos) {
      onFix(
        RiderGpsFix(
          latitude: pos.coords.latitude,
          longitude: pos.coords.longitude,
        ),
      );
    }).toJS,
    ((web.GeolocationPositionError err) {
      onError(_messageFor(err.code));
    }).toJS,
    web.PositionOptions(
      enableHighAccuracy: true,
      maximumAge: 2000,
      timeout: 15000,
    ),
  );
  return _WebGpsWatch(geo, watchId);
}

String _messageFor(int code) => switch (code) {
  1 => 'Location permission is blocked. Allow location for this site in your browser, then tap Try again.',
  2 => 'Your device could not find a GPS signal. Move to an open area and tap Try again.',
  3 => 'GPS took too long to answer. Still trying to find your position.',
  _ => 'Could not read your location. Tap Try again.',
};

class _WebGpsWatch implements RiderGpsWatch {
  _WebGpsWatch(this._geo, this._watchId);

  final web.Geolocation _geo;
  final int _watchId;

  @override
  void stop() => _geo.clearWatch(_watchId);
}
