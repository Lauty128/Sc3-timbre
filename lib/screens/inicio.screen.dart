// Dependencias
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pantallas
import '../screens/contactos.screen.dart';
import '../screens/login.screen.dart';
import '../screens/configuracion.screen.dart';

// Servicios
import 'package:timbre/services/contacts.service.dart';
import '../services/timbre.service.dart';
import '../services/location.service.dart';
import '../services/app_config.service.dart';
import '../services/firebase_notification.service.dart';

// Modelos
import '../models/seguimiento.model.dart';

// Utilidades
import '../utils/index.utils.dart';

/// ==========================
/// PANTALLA PRINCIPAL
/// ==========================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  /// Loading general
  bool loading = true;

  /// Usuario logueado
  int? idUsuario;

  /// Timer de actualización
  Timer? _trackingTimer;

  /// Estado del ciclo de vida de la app (solo iniciar FGS en primer plano)
  bool _isAppResumed = true;

  /// Si el usuario detuvo manualmente el servicio de ubicación
  bool _userPausedTracking = false;

  /// Seguimientos activos
  List<TimbreTracking> trackings = [];
  final Set<int> _notificados = {};

  /// hashTelefono -> nombre contacto
  Map<String, String> contactHashMap = {};

  // Configuraciones
  final config = AppConfigService.config;

  bool get _hasActiveEncounters => trackings.any(
    (t) => t.aceptado == 1 && tiempoRelativo(t.fechaLlegada) == '',
  );

  /// ==========================
  /// INIT
  /// ==========================
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _trackingTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = (state == AppLifecycleState.resumed);
    if (_isAppResumed && idUsuario != null && !loading) {
      _loadTrackings();
    }
  }

  /// Aviso claro al usuario antes de pedir permiso de ubicación por primera vez
  Future<bool> _mostrarAvisoUbicacion() async {
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(
                Icons.my_location,
                color: Color.fromRGBO(44, 45, 139, 1),
              ),
              SizedBox(width: 8),
              Expanded(child: Text('Uso de ubicación')),
            ],
          ),
          content: const Text(
            'Timbre utiliza tu ubicación para calcular la distancia estimada con los contactos con los que inicies o aceptes un encuentro.\n\n'
            'Mientras tengas un encuentro activo, se mostrará una notificación fija para seguir actualizando la distancia aunque bloquees el teléfono o cambies de aplicación.\n\n'
            'Cuando el encuentro finaliza o tocás "Detener", dejamos de usar tu ubicación.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromRGBO(44, 45, 139, 1),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Continuar'),
            ),
          ],
        );
      },
    );
    return accepted == true;
  }

  Future<void> _init() async {
    try {
      // Obtener usuario logueado
      final prefs = await SharedPreferences.getInstance();
      idUsuario = prefs.getInt('idusuario');

      if (!mounted) return;

      // No hay sesión
      if (idUsuario == null) {
        setState(() => loading = false);
        return;
      }

      // Mostrar aviso previo si aún no se otorgó el permiso de ubicación
      if (await LocationService.needsLocationDisclosure()) {
        if (!mounted) return;
        final aceptar = await _mostrarAvisoUbicacion();
        if (!mounted) return;
        if (!aceptar) {
          setState(() => loading = false);
          _mostrarErrorUbicacion();
          return;
        }
      }

      // Inicializar ubicación
      final pos = await LocationService.init();

      if (!mounted) return;

      // Si no hay permisos
      if (pos == false) {
        setState(() => loading = false);

        _mostrarErrorUbicacion();
        return;
      }

      // Cargar contactos cacheados
      contactHashMap = await ContactsService.loadValidatedContactsMap();

      // Cargar seguimientos
      await _loadTrackings();

      // Timer cada 20s
      _startTrackingTimer();
    } catch (e) {
      debugPrint('Error init: $e');

      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  /// ==========================
  /// FOREGROUND SERVICE DE UBICACIÓN
  /// ==========================
  Future<void> _syncForegroundTracking() async {
    if (!_hasActiveEncounters) {
      _userPausedTracking = false;
      if (LocationService.isForegroundTrackingActive) {
        await LocationService.stopForegroundTracking();
      }
      return;
    }

    if (_userPausedTracking) return;

    if (!LocationService.isForegroundTrackingActive && _isAppResumed) {
      await LocationService.startForegroundTracking(
        frecuenciaSegundos: config.frecuenciaTimer,
        onPositionUpdate: (_) => _onForegroundPositionSent(),
      );
    }
  }

  /// Ejecutado tras cada envío de ubicación desde el Foreground Service
  /// (incluso con la pantalla bloqueada) para detener el servicio apenas
  /// terminen los encuentros activos.
  Future<void> _onForegroundPositionSent() async {
    final uid = idUsuario;
    if (uid == null) return;

    try {
      final latest = await TimbreService.obtenerSeguimientos(uid);
      final stillActive = latest.any(
        (t) => t.aceptado == 1 && tiempoRelativo(t.fechaLlegada) == '',
      );

      if (mounted) {
        setState(() {
          trackings = latest;
        });
      } else {
        trackings = latest;
      }

      if (!stillActive) {
        _userPausedTracking = false;
        await LocationService.stopForegroundTracking();
      }
    } catch (e) {
      debugPrint('Error sincronizando seguimientos en foreground service: $e');
    }
  }

  Future<void> _detenerTrackingManual() async {
    setState(() => _userPausedTracking = true);
    await LocationService.stopForegroundTracking();
  }

  Future<void> _reanudarTrackingManual() async {
    setState(() => _userPausedTracking = false);
    await _syncForegroundTracking();
  }

  /// ==========================
  /// TIMER
  /// ==========================
  void _startTrackingTimer() {
    _trackingTimer?.cancel();

    debugPrint(config.toString());
    final frecuency = config.frecuenciaTimer;

    _trackingTimer = Timer.periodic(Duration(seconds: frecuency), (_) async {
      if (!mounted) return;
      if (loading) return;

      try {
        /// Actualizar ubicación si el Foreground Service no está corriendo
        if (!LocationService.isForegroundTrackingActive &&
            !_userPausedTracking &&
            _hasActiveEncounters) {
          await TimbreService.actualizarDistancia();
        }

        /// Recargar seguimientos
        await _loadTrackings();
      } catch (e) {
        debugPrint('Error timer tracking: $e');
      }
    });
  }

  /// ==========================
  /// CARGAR TRACKINGS
  /// ==========================
  Future<void> _loadTrackings({bool showLoading = false}) async {
    if (!mounted) return;

    if (showLoading) {
      setState(() => loading = true);
    }

    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario == null) {
      setState(() => loading = false);
      return;
    }

    trackings = await TimbreService.obtenerSeguimientos(idUsuario);

    // Verificar si algun seguimiento llego
    for (var tracking in trackings) {
      final bool llego = (tiempoRelativo(tracking.fechaLlegada) != '');

      if (llego && !_notificados.contains(tracking.id)) {
        _notificados.add(tracking.id);

        // Obtener nombre (Comentado: se maneja vía Push FCM desde el servidor)
        /*
        String nombre =
            (tracking.idUsuarioEmisor == idUsuario)
                ? contactHashMap[tracking.telefonoReceptor] ?? 'Contacto'
                : contactHashMap[tracking.telefonoEmisor] ?? 'Contacto';
        */
      }
    }

    await _syncForegroundTracking();

    if (!mounted) return;

    setState(() => loading = false);
  }

  /// ==========================
  /// LOGOUT
  /// ==========================
  Future<void> _logout() async {
    _trackingTimer?.cancel();
    await LocationService.stopForegroundTracking();

    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario != null) {
      // Intentar desvincular el token de este dispositivo en el servidor antes de borrar la sesión local
      await FirebaseNotificationService.desvincularTokenEnServidor(idUsuario: idUsuario);
    }

    await prefs.remove('user_hash');
    await prefs.remove('idusuario');

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }



  /// ==========================
  /// RESPONDER SEGUIMIENTO
  /// ==========================
  Future<void> _resolverSeguimiento(int idSeguimiento, bool aceptado) async {
    if (loading) return;
    setState(() => loading = true);

    final result = await TimbreService.responderSeguimiento(
      idSeguimiento: idSeguimiento.toString(),
      aceptado: aceptado ? '1' : '0',
    );

    if (!mounted) return;

    if (result.ok) {
      if (aceptado) {
        _userPausedTracking = false;
      }
      await _loadTrackings(showLoading: true);
    } else {
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.error ?? 'No se pudo actualizar el seguimiento.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// ==========================
  /// ELIMINAR SEGUIMIENTO
  /// ==========================
  Future<void> _eliminarSeguimiento(int idSeguimiento) async {
    final ok = await TimbreService.eliminarSeguimiento(
      idSeguimiento,
      idUsuario ?? 0,
    );

    if (ok && mounted) {
      await _loadTrackings(showLoading: true);
    }
  }

  /// ==========================
  /// DIALOG CONFIRM
  /// ==========================
  Future<bool?> _confirmEliminarSeguimiento(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Eliminar seguimiento'),
          content: const Text(
            '¿Estás seguro que querés eliminar este seguimiento?\n\n'
            'Esta acción no se puede deshacer.',
          ),
          actions: [
            TextButton(
              child: const Text('Cancelar'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                'Eliminar',
                style: TextStyle(color: Colors.white),
              ),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );
  }

  /// ==========================
  /// ERROR UBICACIÓN
  /// ==========================
  void _mostrarErrorUbicacion() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder:
            (_) => AlertDialog(
              title: const Text('Ubicación requerida'),
              content: const Text(
                'La aplicación necesita acceso a tu ubicación para funcionar.',
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    Navigator.pop(context);
                  },
                  child: const Text('Aceptar'),
                ),
              ],
            ),
      );
    });
  }

  /// ==========================
  /// UI
  /// ==========================
  @override
  Widget build(BuildContext context) {
    // Si se limpia esto se va a ejecutar el son de notify cada vez que se actualize el listado
    //_notificados.clear();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color.fromRGBO(44, 45, 139, 1),
        title: const Text(
          'Timbres activos',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            color: Colors.white,
            onPressed: () => _loadTrackings(showLoading: true),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            tooltip: 'Opciones',
            onSelected: (value) {
              if (value == 'logout') {
                _logout();
              } else if (value == 'settings') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ConfiguracionScreen(idUsuario: idUsuario ?? 0),
                  ),
                );
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings, color: Colors.black87),
                    SizedBox(width: 8),
                    Text('Configuración'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.black87),
                    SizedBox(width: 8),
                    Text('Cerrar sesión'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),

      /// ==========================
      /// BODY
      /// ==========================
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: LocationService.foregroundTrackingActive,
              builder: (context, isTracking, _) {
                if (isTracking) {
                  return Container(
                    width: double.infinity,
                    color: const Color.fromRGBO(44, 45, 139, 0.08),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.my_location,
                          size: 18,
                          color: Color.fromRGBO(44, 45, 139, 1),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Compartiendo ubicación (activo con pantalla bloqueada)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Color.fromRGBO(44, 45, 139, 1),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _detenerTrackingManual,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red.shade700,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Detener'),
                        ),
                      ],
                    ),
                  );
                }

                if (_hasActiveEncounters && _userPausedTracking) {
                  return Container(
                    width: double.infinity,
                    color: Colors.amber.shade50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_off,
                          size: 18,
                          color: Colors.amber.shade900,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ubicación en pausa para tus encuentros activos',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.amber.shade900,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _reanudarTrackingManual,
                          style: TextButton.styleFrom(
                            foregroundColor: const Color.fromRGBO(
                              44,
                              45,
                              139,
                              1,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Reanudar'),
                        ),
                      ],
                    ),
                  );
                }

                return const SizedBox.shrink();
              },
            ),
            Expanded(
              child:
                  loading
                      ? const Center(child: CircularProgressIndicator())
                      : trackings.isEmpty
                      ? const Center(
                        child: Text(
                          'No hay seguimientos activos',
                          style: TextStyle(fontSize: 18),
                        ),
                      )
                      : GridView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: trackings.length,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 300,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.62,
                ),
                itemBuilder: (_, i) {
                  final t = trackings[i];

                  final bool mostrarAcciones =
                      (t.aceptado == 0) && t.idUsuarioReceptor == idUsuario;

                  final bool esEmisor = (t.idUsuarioEmisor == idUsuario);
                  final bool puedeEliminar = (t.aceptado != 0);
                  final bool llego = (tiempoRelativo(t.fechaLlegada) != '');

                  final String nombre =
                      esEmisor
                          ? contactHashMap[t.telefonoReceptor] ?? 'Contacto'
                          : contactHashMap[t.telefonoEmisor] ?? 'Contacto';

                  String colorCard = config.colorActivo;
                  if (t.aceptado == 0) colorCard = config.colorPendiente;
                  if (llego) colorCard = config.colorFinalizado;

                  Widget card = Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      color: colorFromHex(colorCard),
                      boxShadow: [
                        BoxShadow(
                          // ignore: duplicate_ignore
                          // ignore: deprecated_member_use
                          color: Colors.black.withOpacity(.12),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          /// HEADER
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  nombre,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          /// DISTANCIA
                          if (t.aceptado == 1)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Distancia',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  formatearDistancia(
                                    t.distancia,
                                    config.distanciaLlegada,
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),

                          /// PENDIENTE
                          if (t.aceptado == 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(.18),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: const Text(
                                'Pendiente',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),

                          const Spacer(),

                          /// ACTUALIZACIÓN
                          if (t.aceptado == 1)
                            Text(
                              tiempoRelativo(t.actualizacion),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 15,
                              ),
                            ),

                          const SizedBox(height: 12),

                          /// FOOTER
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              /// BADGE ESTADO
                              (t.aceptado == 1)
                                  ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(.18),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      'Activo',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                  : Container(),

                              /// BOTONES
                              Row(
                                children: [
                                  if (mostrarAcciones) ...[
                                    InkWell(
                                      borderRadius: BorderRadius.circular(30),
                                      onTap:
                                          () =>
                                              _resolverSeguimiento(t.id, false),
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(.20),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),

                                    const SizedBox(width: 10),

                                    InkWell(
                                      borderRadius: BorderRadius.circular(30),
                                      onTap:
                                          () =>
                                              _resolverSeguimiento(t.id, true),
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.green.withOpacity(.20),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.check,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],

                                  if (puedeEliminar) ...[
                                    if (mostrarAcciones)
                                      const SizedBox(width: 10),

                                    InkWell(
                                      borderRadius: BorderRadius.circular(30),
                                      onTap: () async {
                                        final confirm =
                                            await _confirmEliminarSeguimiento(
                                              context,
                                            );

                                        if (confirm == true) {
                                          _eliminarSeguimiento(t.id);
                                        }
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withOpacity(.18),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.delete,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );

                  if (llego) {
                    card = card
                        .animate(
                          onPlay:
                              (controller) => controller.repeat(
                                period: const Duration(seconds: 3),
                              ),
                        )
                        .rotate(begin: 0, end: -0.003, duration: 20.ms)
                        .then()
                        .rotate(begin: -0.003, end: 0.003, duration: 20.ms)
                        .then()
                        .rotate(begin: 0.003, end: -0.003, duration: 20.ms)
                        .then()
                        .rotate(begin: -0.003, end: 0.003, duration: 20.ms)
                        .then()
                        .rotate(begin: 0.003, end: 0, duration: 20.ms)
                        // pausa
                        .then(delay: const Duration(seconds: 2));
                  }

                  return card;
                },
              ),
            ),
          ],
        ),
      ),

      /// ==========================
      /// FAB
      /// ==========================
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color.fromRGBO(44, 45, 139, 1),
        child: const Icon(Icons.contacts, color: Colors.white),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ContactsScreen()),
          ).then((_) async {
            if (mounted) {
              _userPausedTracking = false;
              await _init();
            }
          });
        },
      ),
    );
  }
}
