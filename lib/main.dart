// Dependencias
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';

// Pantallas
import 'screens/inicio.screen.dart';
import 'screens/login.screen.dart';

// Servicios
import 'services/app_config.service.dart';
import 'services/notification.service.dart';
import 'services/firebase_notification.service.dart';

// Background
//import 'background/workmanager.callback.dart';

/** 
* Iniciar notificaciones obteniendo el token del usuario para poder enviar notificaciones por Firebase
*/
Future<void> initNotificationsFB() async {
  await FirebaseNotificationService.inicializarYRegistrar();
}

void main() async {
  // Asegurar la inicialización de los bindings nativos
  WidgetsFlutterBinding.ensureInitialized();

  // Cargar configuraciones desde la API
  await AppConfigService.load();

  // Carga de los sonidos de notificaciones
  await NotificationService.init();

  // Firebase para notificaciones
  await Firebase.initializeApp();
  
  // Inicializar notificaciones Firebase
  await initNotificationsFB();

  // Ejecutar app
  runApp(const TimbreApp());
}

class TimbreApp extends StatelessWidget {
  const TimbreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Timbre App',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Color.fromRGBO(145, 169, 62, 1)),
      home: const SessionValidator(),
      debugShowCheckedModeBanner: false,
    );
  }
}

/// ==========================
/// VALIDADOR DE SESIÓN
/// ==========================
class SessionValidator extends StatefulWidget {
  const SessionValidator({super.key});

  @override
  State<SessionValidator> createState() => _SessionValidatorState();
}

class _SessionValidatorState extends State<SessionValidator> {
  bool? _hasSession;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString('user_hash');

    setState(() {
      _hasSession = hash != null && hash.isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSession == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return _hasSession! ? const HomeScreen() : const LoginScreen();
  }
}
