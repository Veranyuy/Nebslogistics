import 'dart:async';

import 'rider_gps.dart';

/// Fallback for builds that are not on the web.
RiderGpsWatch startRiderGps({
  required RiderGpsFixCallback onFix,
  required RiderGpsErrorCallback onError,
}) {
  scheduleMicrotask(
    () => onError('Live GPS works in the web app on a phone or computer.'),
  );
  return _NoGpsWatch();
}

class _NoGpsWatch implements RiderGpsWatch {
  @override
  void stop() {}
}
