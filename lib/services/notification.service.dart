import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    const settings = InitializationSettings(android: android);

    await _notifications.initialize(settings);
  }

  static Future<void> mostrarLlegada({required String nombre}) async {
    const androidDetails = AndroidNotificationDetails(
      'timbre_llegadas',
      'Llegadas',
      channelDescription: 'Notificaciones de llegada',

      importance: Importance.max,
      priority: Priority.high,

      playSound: true,

      icon: 'ic_stat_timbre',
      largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),

      sound: RawResourceAndroidNotificationSound('timbre'),
    );

    const details = NotificationDetails(android: androidDetails);

    await _notifications.show(1, 'Timbre', '$nombre llegó al lugar', details);
  }
}
