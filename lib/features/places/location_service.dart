import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

typedef Coordinates = ({double latitude, double longitude});

enum LocationAction { deviceSettings, appSettings }

class LocationFailure implements Exception {
  const LocationFailure(this.message, [this.action]);

  final String message;
  final LocationAction? action;
}

Future<Coordinates> currentCoordinates() async {
  const disabled = LocationFailure(
    'Turn on location services to find nearby places.',
    LocationAction.deviceSettings,
  );
  const denied = LocationFailure('Allow location access to see nearby places.');
  const blocked = LocationFailure(
    'Enable location permission for Beat the Scroll in Settings.',
    LocationAction.appSettings,
  );

  try {
    if (!await Geolocator.isLocationServiceEnabled()) throw disabled;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) throw blocked;
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw denied;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return (latitude: position.latitude, longitude: position.longitude);
  } on TimeoutException {
    throw const LocationFailure(
      'Finding your location took too long. Try again.',
    );
  } on LocationServiceDisabledException {
    throw disabled;
  } on PermissionDeniedException {
    throw denied;
  } on PlatformException {
    throw const LocationFailure('Your device could not provide a location.');
  } on UnsupportedError {
    throw const LocationFailure('Location is unavailable on this platform.');
  }
}
