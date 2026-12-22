import 'rider_gps_stub.dart'
    if (dart.library.js_interop) 'rider_gps_web.dart' as impl;

/// One position fix from the rider's device.
class RiderGpsFix {
  const RiderGpsFix({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// A running location watch. Call [stop] to release the device GPS.
abstract class RiderGpsWatch {
  void stop();
}

typedef RiderGpsFixCallback = void Function(RiderGpsFix fix);
typedef RiderGpsErrorCallback = void Function(String message);

/// Starts watching the rider's device position (browser geolocation on web).
/// Calls [onFix] for each new position and [onError] with a short, readable
/// reason when the position cannot be read.
RiderGpsWatch startRiderGps({
  required RiderGpsFixCallback onFix,
  required RiderGpsErrorCallback onError,
}) => impl.startRiderGps(onFix: onFix, onError: onError);
