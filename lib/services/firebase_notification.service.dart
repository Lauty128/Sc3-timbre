import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../config/constants.dart';
import 'notification.service.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("📩 FCM Mensaje en Segundo Plano: ${message.messageId}");
}

class FirebaseNotificationService {
  static final String _host = AppConstants.apiHost;
  static final String _path = AppConstants.apiPath;

  /// Inicializa la escucha de notificaciones de Firebase, solicita permisos
  /// y registra/actualiza el token FCM si el usuario tiene sesión activa.
  static Future<void> inicializarYRegistrar() async {
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;

      // Solicitar permisos de notificación (necesario en iOS y Android 13+)
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('🔔 Permisos de Firebase concedidos.');
      } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
        debugPrint('🔔 Permisos de Firebase concedidos de forma provisional.');
      } else {
        debugPrint('❌ Permisos de Firebase denegados.');
        return;
      }

      // Obtener el token de registro de FCM
      String? token = await messaging.getToken();
      if (token != null) {
        debugPrint('🔑 FCM Token: $token');
        await _registrarSiHaySesion(token);
      }

      // Escuchar si el token cambia mientras la app está abierta
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        debugPrint('🔑 FCM Token Actualizado: $newToken');
        await _registrarSiHaySesion(newToken);
      });

      // Escuchar notificaciones en primer plano (foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('📩 Notificación FCM recibida en primer plano: ${message.messageId}');
        final notification = message.notification;
        if (notification != null) {
          NotificationService.mostrarNotificacion(
            titulo: notification.title ?? 'Notificación',
            cuerpo: notification.body ?? '',
          );
        }
      });

      // Escuchar cuando el usuario hace clic sobre la notificación y abre la app
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('📩 El usuario abrió la app desde la notificación FCM: ${message.messageId}');
      });

      // Configurar handler en segundo plano / segundo hilo de ejecución (background)
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    } catch (e) {
      debugPrint('❌ Error al inicializar notificaciones de Firebase: $e');
    }
  }

  /// Verifica si hay una sesión activa de usuario y registra el token.
  static Future<void> _registrarSiHaySesion(String token) async {
    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario != null) {
      await registrarTokenEnServidor(idUsuario: idUsuario, token: token);
    } else {
      debugPrint('⚠️ Token no registrado en backend: Sin sesión activa (idusuario null).');
    }
  }

  static Future<String> _getInstallationId() async {
    final prefs = await SharedPreferences.getInstance();
    String? id = prefs.getString('installation_id');
    if (id == null) {
      final rand = DateTime.now().millisecondsSinceEpoch.toString() +
          (100000 + (DateTime.now().microsecond % 900000)).toString();
      id = rand;
      await prefs.setString('installation_id', id);
    }
    return id;
  }

  /// Envía el token de FCM al backend PHP para asociarlo al usuario.
  static Future<bool> registrarTokenEnServidor({
    required int idUsuario,
    required String token,
  }) async {
    final String installationId = await _getInstallationId();
    final String deviceType = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

    final uri = Uri.https(_host, _path, {
      'fn': 'timRegistrarTokenFcm',
      'idusuario': idUsuario.toString(),
      'token': token,
      'installation_id': installationId,
      'device_type': deviceType,
    });

    debugPrint('📡 Registrando token FCM: $uri');

    try {
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['data'] != null || json['success'] == true) {
          debugPrint('✅ Token FCM registrado con éxito en el servidor.');
          return true;
        }
      }
      debugPrint('❌ Error al registrar token FCM en servidor: ${res.body}');
      return false;
    } catch (e) {
      debugPrint('❌ Error de conexión al registrar token FCM: $e');
      return false;
    }
  }

  /// Solicita al backend PHP que envíe una notificación push a un usuario destino.
  static Future<bool> enviarNotificacionPush({
    required int idUsuarioDestino,
    required String titulo,
    required String cuerpo,
  }) async {
    final uri = Uri.https(_host, _path, {
      'fn': 'timEnviarNotificacionFcm',
      'idusuario_destino': idUsuarioDestino.toString(),
      'titulo': titulo,
      'cuerpo': cuerpo,
    });

    debugPrint('📡 Solicitando envío de notificación: $uri');

    try {
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['data'] != null || json['success'] == true) {
          debugPrint('✅ Solicitud de envío de notificación enviada con éxito.');
          return true;
        }
      }
      debugPrint('❌ Error al solicitar envío de notificación: ${res.body}');
      return false;
    } catch (e) {
      debugPrint('❌ Error de conexión al enviar notificación FCM: $e');
      return false;
    }
  }

  /// Desvincula el token FCM del usuario al cerrar sesión.
  static Future<bool> desvincularTokenEnServidor({
    required int idUsuario,
  }) async {
    final String installationId = await _getInstallationId();
    final uri = Uri.https(_host, _path, {
      'fn': 'timDesvincularTokensFcm',
      'idusuario': idUsuario.toString(),
      'installation_id': installationId,
    });

    debugPrint('📡 Desvinculando token FCM: $uri');

    try {
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['data'] != null || json['success'] == true) {
          debugPrint('✅ Token FCM desvinculado con éxito del servidor.');
          return true;
        }
      }
      debugPrint('❌ Error al desvincular token FCM del servidor: ${res.body}');
      return false;
    } catch (e) {
      debugPrint('❌ Error de conexión al desvincular token FCM: $e');
      return false;
    }
  }
}
