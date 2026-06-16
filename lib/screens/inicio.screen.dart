// Dependencias
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pantallas
import '../screens/contactos.screen.dart';
import '../screens/login.screen.dart';

// Servicios
import 'package:timbre/services/contacts.service.dart';
import '../services/timbre.service.dart';
import '../services/location.service.dart';
import '../services/app_config.service.dart';
import '../services/notification.service.dart';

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

class _HomeScreenState extends State<HomeScreen> {
  /// Loading general
  bool loading = true;

  /// Usuario logueado
  int? idUsuario;

  /// Timer de actualización
  Timer? _trackingTimer;

  /// Seguimientos activos
  List<TimbreTracking> trackings = [];
  final Set<int> _notificados = {};

  /// hashTelefono -> nombre contacto
  Map<String, String> contactHashMap = {};

  // Configuraciones
  final config = AppConfigService.config;

  /// ==========================
  /// INIT
  /// ==========================
  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _trackingTimer?.cancel();
    super.dispose();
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
        /// Actualizar ubicación
        await TimbreService.actualizarDistancia();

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

        // Obtener nombre
        String nombre =
            (tracking.idUsuarioEmisor == idUsuario)
                ? contactHashMap[tracking.telefonoReceptor] ?? 'Contacto'
                : contactHashMap[tracking.telefonoEmisor] ?? 'Contacto';

        // Ejecutar notificacion
        NotificationService.mostrarLlegada(nombre: nombre);
      }
    }

    if (!mounted) return;

    setState(() => loading = false);
  }

  /// ==========================
  /// LOGOUT
  /// ==========================
  Future<void> _logout() async {
    _trackingTimer?.cancel();

    final prefs = await SharedPreferences.getInstance();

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
  /// ELIMINAR CUENTA
  /// ==========================
  Future<void> _confirmarEliminarCuenta() async {
    final confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.red),
              SizedBox(width: 8),
              Text('Eliminar cuenta'),
            ],
          ),
          content: const Text(
            '¿Estás seguro de que deseas eliminar tu cuenta?\n\n'
            'Esta acción es definitiva y borrará de forma permanente tus datos, contactos asociados y todos los seguimientos. No podrás deshacer esta acción.',
          ),
          actions: [
            TextButton(
              child: const Text('Cancelar'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Eliminar cuenta'),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );

    if (confirm == true && mounted) {
      setState(() => loading = true);
      final ok = await TimbreService.eliminarCuenta(idUsuario ?? 0);
      
      if (!mounted) return;
      setState(() => loading = false);

      if (ok) {
        // Deslogueo local completo
        _trackingTimer?.cancel();
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('user_hash');
        await prefs.remove('idusuario');

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tu cuenta ha sido eliminada correctamente.'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo eliminar la cuenta. Inténtalo de nuevo más tarde.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// ==========================
  /// RESPONDER SEGUIMIENTO
  /// ==========================
  Future<void> _resolverSeguimiento(int idSeguimiento, bool aceptado) async {
    final ok = await TimbreService.responderSeguimiento(
      idSeguimiento: idSeguimiento.toString(),
      aceptado: aceptado ? '1' : '0',
    );

    if (ok) {
      await _loadTrackings(showLoading: true);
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
              } else if (value == 'delete_account') {
                _confirmarEliminarCuenta();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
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
              const PopupMenuItem<String>(
                value: 'delete_account',
                child: Row(
                  children: [
                    Icon(Icons.delete_forever, color: Colors.red),
                    SizedBox(width: 8),
                    Text(
                      'Eliminar cuenta',
                      style: TextStyle(color: Colors.red),
                    ),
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
      body:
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
              await _init();
            }
          });
        },
      ),
    );
  }
}
