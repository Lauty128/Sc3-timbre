import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'timbre.service.dart';

class LocationService {
  static Position? _current;
  static StreamSubscription<Position>? _positionSub;
  static DateTime? _lastSentAt;
  static bool _sending = false;

  /// Estado observable del servicio en primer plano de ubicación.
  static final ValueNotifier<bool> foregroundTrackingActive =
      ValueNotifier<bool>(false);

  static bool get isForegroundTrackingActive => foregroundTrackingActive.value;

  /// Indica si aún no se otorgó permiso y conviene mostrar el aviso previo
  /// explicando el uso de ubicación antes del diálogo del sistema.
  static Future<bool> needsLocationDisclosure() async {
    try {
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.denied;
    } catch (_) {
      return false;
    }
  }

  /// Pedir permisos + obtener ubicación inicial
  static Future<bool> init() async {
    try {
      /// GPS habilitado
      bool enabled = await Geolocator.isLocationServiceEnabled();

      if (!enabled) {
        return false;
      }

      /// Permisos (solo primer plano / mientras la app está en uso)
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      /// Sin permisos
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return false;
      }

      // Obtener ubicación actual
      _current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      /// Todo OK
      return true;
    } catch (e) {
      debugPrint('Location init error: $e');
      return false;
    }
  }

  /// Inicia el Foreground Service de ubicación (con notificación fija visible)
  /// para seguir actualizando la distancia durante encuentros activos, incluso
  /// con la app minimizada o la pantalla bloqueada.
  static Future<bool> startForegroundTracking({
    required int frecuenciaSegundos,
    Future<void> Function(Position position)? onPositionUpdate,
  }) async {
    if (_positionSub != null) {
      foregroundTrackingActive.value = true;
      return true;
    }

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return false;

      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return false;
      }

      final int intervalSec = frecuenciaSegundos < 5 ? 5 : frecuenciaSegundos;

      late final LocationSettings settings;
      if (defaultTargetPlatform == TargetPlatform.android) {
        settings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
          intervalDuration: Duration(seconds: intervalSec),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Timbre activo',
            notificationText:
                'Compartiendo tu ubicación para el encuentro en curso',
            notificationChannelName: 'Ubicación de encuentros activos',
            notificationIcon: AndroidResource(
              name: 'ic_launcher',
              defType: 'mipmap',
            ),
            enableWakeLock: true,
            enableWifiLock: true,
            setOngoing: true,
            color: Color.fromRGBO(44, 45, 139, 1),
          ),
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        settings = AppleSettings(
          accuracy: LocationAccuracy.high,
          activityType: ActivityType.otherNavigation,
          distanceFilter: 10,
          pauseLocationUpdatesAutomatically: false,
          showBackgroundLocationIndicator: true,
        );
      } else {
        settings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        );
      }

      _lastSentAt = null;
      _positionSub = Geolocator.getPositionStream(
        locationSettings: settings,
      ).listen(
        (Position position) async {
          _current = position;

          final now = DateTime.now();
          if (_sending) return;
          if (_lastSentAt != null &&
              now.difference(_lastSentAt!).inSeconds < intervalSec) {
            return;
          }

          _sending = true;
          _lastSentAt = now;
          try {
            await TimbreService.enviarUbicacion(
              position.latitude,
              position.longitude,
            );
            if (onPositionUpdate != null) {
              await onPositionUpdate(position);
            }
          } catch (e) {
            debugPrint('Error en actualización de foreground tracking: $e');
          } finally {
            _sending = false;
          }
        },
        onError: (Object error) {
          debugPrint('Error en stream de ubicación foreground: $error');
        },
      );

      foregroundTrackingActive.value = true;
      debugPrint(
        '📍 Foreground location tracking iniciado (cada ${intervalSec}s)',
      );
      return true;
    } catch (e) {
      debugPrint('❌ No se pudo iniciar foreground location tracking: $e');
      await stopForegroundTracking();
      return false;
    }
  }

  /// Detiene el Foreground Service de ubicación y quita la notificación fija.
  static Future<void> stopForegroundTracking() async {
    try {
      await _positionSub?.cancel();
    } catch (e) {
      debugPrint('Error deteniendo foreground location tracking: $e');
    } finally {
      _positionSub = null;
      _lastSentAt = null;
      _sending = false;
      if (foregroundTrackingActive.value) {
        foregroundTrackingActive.value = false;
      }
      debugPrint('🛑 Foreground location tracking detenido');
    }
  }

  static double? get lat => _current?.latitude;
  static double? get long => _current?.longitude;
}
