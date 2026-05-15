import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    // Cofigurar
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    // Inicializar
    await _notifications.initialize(settings);

    // 🔹 DESPUÉS pedir permisos
    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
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

    const details = NotificationDetails(android: androidDetails);

    // Generar id unico de la instancia de notificaiones
    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await _notifications.show(id, 'Timbre', '$nombre llegó al lugar', details);
  }
}
