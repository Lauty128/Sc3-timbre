// Dependencias
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
// Pantallas
import '../screens/contactos.screen.dart';
import '../screens/login.screen.dart';
// Servicios
import 'package:timbre/services/contacts.service.dart';
import '../services/timbre.service.dart';
import '../services/location.service.dart';
import '../services/location_background.service.dart';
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
  // Is loading
  bool loading = true;
  // Servicio corriendo
  bool locationServiceRunning = false;
  // Id de usuario loguedo
  int? idUsuario; // 👈 CLAVE
  // Timer de seguimientos/timbres
  Timer? _trackingTimer;
  List<TimbreTracking> trackings = [];

  /// hashTelefono -> nombre contacto
  Map<String, String> contactHashMap = {};

  // Abrir aplicacion
  @override
  void initState() {
    super.initState();
    _init();
  }

  // Cerrar/minimizar aplicacion
  @override
  void dispose() {
    // Cancelar timer que actualiza los seguimientos
    _trackingTimer?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    // Almacenar id del usuario en la clase
    final prefs = await SharedPreferences.getInstance();
    idUsuario = prefs.getInt('idusuario');

    // SI ya esta montado no se vuelven a hacer todas las consultas
    if (!mounted) return;

    if (idUsuario == null) {
      setState(() => loading = false);
      return;
    }

    // Solicitar permisos de ubicacion
    final pos = await LocationService.init();

    if (!mounted) return;

    if (pos == null) {
      _mostrarErrorUbicacion();
      return;
    }

    // Solicitar permisos de geolocalizacion e iniciar foregroun background (para enviar ubicacion en segundo plano)
    await checkAndInitLocation();

    contactHashMap = await ContactsService.loadValidatedContactsMap();
    await _loadTrackings();

    // Inicializar timer para actualizar seguimientos cada 20s
    _startTrackingTimer();
  }

  Future<void> _loadTrackings() async {
    if (!mounted) return;
    setState(() => loading = true);

    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario == null) {
      setState(() => loading = false);
      return;
    }

    trackings = await TimbreService.obtenerSeguimientos(idUsuario);
    // Detectar si existe por lo menos un seguimiento activo
    final tieneSeguimientosActivos = trackings.any((t) => t.aceptado == 1);

    // Revisar permisos de ubicacion
    LocationPermission permission = await Geolocator.checkPermission();

    if (tieneSeguimientosActivos) {
      if (permission == LocationPermission.always) {
        // Si existe se abre/mantiene el servicio activo
        await LocationBackgroundService.start(intervalSeconds: 30);
      }
    } else {
      // Sino se cierra, en caso de estar abierto
      await LocationBackgroundService.stop();
    }
    setState(() => loading = false);
  }

  Future<void> checkAndInitLocation() async {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(seconds: 1));

      if (!mounted) return;

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        return;
      }

      if (permission == LocationPermission.whileInUse) {
        // Mostrar explicación clara
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Permitir ubicación siempre'),
            content: const Text(
              'Para que Timbre funcione correctamente, necesitás permitir '
              'la ubicación en segundo plano.\n\n'
              'Ajustes > Ubicación > Permitir siempre.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Geolocator.openAppSettings();
                },
                child: const Text('Ir a ajustes'),
              ),
            ],
          ),
        );
      }
    });
  }

  void _startTrackingTimer() {
    _trackingTimer?.cancel(); // por seguridad

    _trackingTimer = Timer.periodic(const Duration(seconds: 20), (timer) async {
      if (!mounted) return;
      if (loading) return; // evita solapamientos

      await _loadTrackings();
    });
  }

  /// ==========================
  /// ACCIONES
  /// ==========================
  Future<void> _logout() async {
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

  Future<void> _resolverSeguimiento(int idSeguimiento, bool aceptado) async {
    final ok = await TimbreService.responderSeguimiento(
      idSeguimiento: idSeguimiento.toString(),
      aceptado: (aceptado) ? '1' : '0',
    );

    if (ok) {
      _loadTrackings();
    }
  }

  void _mostrarErrorUbicacion() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text('Ubicación requerida'),
          content: const Text(
            'La aplicación necesita acceso a tu ubicación para funcionar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Geolocator.openAppSettings(),
              child: const Text('Abrir ajustes'),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _eliminarSeguimiento(int idSeguimiento) async {
    final ok = await TimbreService.eliminarSeguimiento(idSeguimiento);

    if (ok && mounted) {
      await _loadTrackings();
    }
  }

  //=============================
  // COMPONENTES
  //=============================

  Future<bool?> _confirmEliminarSeguimiento(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Eliminar seguimiento'),
          content: const Text(
            '¿Estás seguro que querés eliminar este seguimiento?\n'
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
  /// UI
  /// ==========================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Timbres activos',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Color.fromRGBO(44, 45, 139, 1),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            color: Colors.white,
            onPressed: _loadTrackings,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            color: Colors.white,
            onPressed: _logout,
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : trackings.isEmpty
          ? const Center(
              child: Text(
                'No hay seguimientos activos',
                style: TextStyle(fontSize: 18),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: trackings.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, // 👈 2 por fila
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: .8, // 👈 ajusta altura/ancho
              ),
              itemBuilder: (_, i) {
                final t = trackings[i];

                final String nombre;
                final mostrarAcciones =
                    (t.aceptado == 0) && t.idUsuarioReceptor == idUsuario;
                final esEmisor = t.idUsuarioEmisor == idUsuario;
                final puedeEliminar = t.aceptado != 0;

                if (esEmisor) {
                  nombre = contactHashMap[t.telefonoReceptor] ?? 'Contacto';
                } else {
                  nombre = contactHashMap[t.telefonoEmisor] ?? 'Contacto';
                }

                return Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        /// Nombre
                        Text(
                          nombre,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),

                        const SizedBox(height: 6),

                        if (t.aceptado == 1)
                          Text(
                            formatearDistancia(t.distancia),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),

                        const SizedBox(height: 6),

                        if (t.aceptado == 1)
                          /// Última actualización
                          Text(
                            'Actualizado:\n${tiempoRelativo(t.actualizacion)}',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.grey.shade600,
                            ),
                          ),

                        if (t.aceptado == 1) const SizedBox(height: 12),

                        /// Estado / acciones
                        if ((t.aceptado == 0))
                          const Text(
                            'Pendiente',
                            style: TextStyle(color: Colors.orange),
                          ),

                        if (t.aceptado == 0) const SizedBox(height: 12),

                        if (mostrarAcciones)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.red,
                                ),
                                onPressed: () =>
                                    _resolverSeguimiento(t.id, false),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.check,
                                  color: Colors.green,
                                ),
                                onPressed: () =>
                                    _resolverSeguimiento(t.id, true),
                              ),
                            ],
                          ),

                        if (t.aceptado == 1)
                          const Text(
                            'Activo',
                            style: TextStyle(color: Colors.green),
                          ),

                        if (puedeEliminar)
                          Align(
                            alignment: Alignment.bottomRight,
                            child: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              tooltip: 'Eliminar seguimiento',
                              onPressed: () async {
                                final confirm =
                                    await _confirmEliminarSeguimiento(context);
                                if (confirm == true) {
                                  _eliminarSeguimiento(t.id);
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ContactsScreen()),
          ).then((_) {
            if (mounted) {
              _init();
            }
          });
        },
        child: const Icon(Icons.contacts),
      ),
    );
  }
}
