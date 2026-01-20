import 'package:geolocator/geolocator.dart';

class LocationService {
  static Position? _current;

  /// Pedir permisos + obtener ubicación
  static Future<Position?> init() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    _current = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    return _current;
  }

  static double? get lat => _current?.latitude;
  static double? get long => _current?.longitude;
}
