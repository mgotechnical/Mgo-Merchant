import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../errors/app_exception.dart';

abstract interface class LocationService {
  /// This phone's latitude and longitude.
  Future<(double, double)> current();
}

class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  @override
  Future<(double, double)> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const AppException(
          AppErrorKind.forbidden,
          'Turn on location services, then try again.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const AppException(
          AppErrorKind.forbidden,
          'Allow location access in your phone settings to set the shop '
          'location.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      // About 10 cm; the server keeps seven decimals.
      double round(double v) => double.parse(v.toStringAsFixed(6));
      return (round(position.latitude), round(position.longitude));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException(
        AppErrorKind.unknown,
        'Your location could not be read. Please try again.',
      );
    }
  }
}

final locationServiceProvider = Provider<LocationService>(
  (_) => const DeviceLocationService(),
);
