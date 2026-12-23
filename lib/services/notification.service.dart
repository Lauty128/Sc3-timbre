import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    // Cofigurar
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);

    // Inicializar
    await _notifications.initialize(settings);

    // Pre-crear canal de ubicación activa con Importance.low para que la
    // notificación fija del Foreground Service de geolocator sea visible en
    // la barra de estado sin emitir sonido en cada actualización.
    final androidPlugin =
        _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

    const foregroundLocationChannel = AndroidNotificationChannel(
      'geolocator_channel_01',
      'Ubicación de encuentros activos',
      description:
          'Mantiene activa la actualización de distancia mientras tenés un encuentro en curso.',
      importance: Importance.low,
    );
    await androidPlugin?.createNotificationChannel(foregroundLocationChannel);

    //-------- DESPUÉS pedir permisos
    /// 🔹 ANDROID 13+
    await androidPlugin?.requestNotificationsPermission();

    /// 🔹 IOS
    await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  static Future<void> mostrarLlegada({required String nombre}) async {
    const androidDetails = AndroidNotificationDetails(
      'timbre_llegadas_v0.1',
      'Llegadas',
      channelDescription: 'Notificaciones de llegada',

      importance: Importance.max,
      priority: Priority.high,

      playSound: true,

      //icon: 'ic_stat_timbre',
      //largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      //sound: RawResourceAndroidNotificationSound('pocardo'),
    );

    /// IOS
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,

      // sound: 'timbre.wav',
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    // Generar id unico de la instancia de notificaiones
    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await _notifications.show(id, 'Timbre', '$nombre llegó al lugar', details);
  }

  static Future<void> mostrarNotificacion({
    required String titulo,
    required String cuerpo,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'timbre_general_v0.1',
      'General',
      channelDescription: 'Notificaciones generales',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await _notifications.show(id, titulo, cuerpo, details);
  }
}
