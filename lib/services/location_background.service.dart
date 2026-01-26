import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_background_service_android/flutter_background_service_android.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

final FlutterLocalNotificationsPlugin _notifications =
    FlutterLocalNotificationsPlugin();

/// ===============================
/// INIT DESDE LA APP
/// ===============================
Future<void> initializeLocationBackgroundService() async {
  final service = FlutterBackgroundService();

  final isRunning = await service.isRunning();
  if (isRunning) {
    debugPrint('🟡 Servicio ya estaba corriendo');
    return;
  }

  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  await _notifications.initialize(
    const InitializationSettings(android: androidInit),
  );

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      autoStart: false, // 🔴 CLAVE
      autoStartOnBoot: false,
      isForegroundMode: true,
      onStart: locationServiceEntryPoint,
      notificationChannelId: 'timbre_location',
      initialNotificationTitle: 'Timbre',
      initialNotificationContent: 'Inicializando...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(),
  );

  await service.startService();
}

/// ===============================
/// ENTRY POINT
/// ===============================
@pragma('vm:entry-point')
void locationServiceEntryPoint(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();

  if (service is AndroidServiceInstance) {
    service.setForegroundNotificationInfo(
      title: 'Timbre activo',
      content: 'Ubicación en segundo plano',
    );
  }

  Timer.periodic(const Duration(seconds: 30), (timer) async {
    final permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.always) {
      debugPrint('⛔ Sin permiso ALWAYS');
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario == null) return;

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final uri = Uri.https('timbre.sc3.com.ar', '/api/app-timbre-api.php', {
        'fn': 'timActualizarUbicacion',
        'idusuario': idUsuario.toString(),
        'lat': position.latitude.toString(),
        'long': position.longitude.toString(),
      });

      try {
        debugPrint(
          '📍 BG LOCATION: ${position.latitude}, ${position.longitude}',
        );
        await http.get(uri);
      } catch (_) {}
    } catch (e) {
      debugPrint('Error obteniendo ubicación: $e');
    }

    /// 👉 ACÁ mandás la ubicación al backend
  });

  service.on('stop').listen((_) {
    service.stopSelf();
  });
}
