import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  static Position? _current;

  /// Pedir permisos + obtener ubicación
  static Future<bool> init() async {
    try {
      /// GPS habilitado
      bool enabled = await Geolocator.isLocationServiceEnabled();

      if (!enabled) {
        return false;
      }

      /// Permisos
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      /// Sin permisos
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return false;
      }

      // Obtener ubicacion actual
      _current = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      /// Todo OK
      return true;
    } catch (e) {
      debugPrint('Location init error: $e');
      return false;
    }
  }

  static double? get lat => _current?.latitude;
  static double? get long => _current?.longitude;
}
