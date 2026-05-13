// Dependencias
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pantallas
import '../screens/contactos.screen.dart';
import '../screens/login.screen.dart';

// Servicios
import 'package:timbre/services/contacts.service.dart';
import '../services/timbre.service.dart';
import '../services/location.service.dart';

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

  /// hashTelefono -> nombre contacto
  Map<String, String> contactHashMap = {};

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
      if (pos == null) {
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

    _trackingTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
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
  /// RESPONDER SEGUIMIENTO
  /// ==========================
  Future<void> _resolverSeguimiento(int idSeguimiento, bool aceptado) async {
    final ok = await TimbreService.responderSeguimiento(
      idSeguimiento: idSeguimiento.toString(),
      aceptado: aceptado ? '1' : '0',
    );

    if (ok) {
      await _loadTrackings();
    }
  }

  /// ==========================
  /// ELIMINAR SEGUIMIENTO
  /// ==========================
  Future<void> _eliminarSeguimiento(int idSeguimiento) async {
    final ok = await TimbreService.eliminarSeguimiento(idSeguimiento);

    if (ok && mounted) {
      await _loadTrackings();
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
        builder: (_) => AlertDialog(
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
            onPressed: _loadTrackings,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            color: Colors.white,
            onPressed: _logout,
          ),
        ],
      ),

      /// ==========================
      /// BODY
      /// ==========================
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
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: .78,
              ),
              itemBuilder: (_, i) {
                final t = trackings[i];

                final bool mostrarAcciones =
                    (t.aceptado == 0) && t.idUsuarioReceptor == idUsuario;

                final bool esEmisor = t.idUsuarioEmisor == idUsuario;

                final bool puedeEliminar = t.aceptado != 0;

                final String nombre = esEmisor
                    ? contactHashMap[t.telefonoReceptor] ?? 'Contacto'
                    : contactHashMap[t.telefonoEmisor] ?? 'Contacto';

                return Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SingleChildScrollView(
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

                          /// Distancia
                          if (t.aceptado == 1)
                            Text(
                              formatearDistancia(t.distancia),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),

                          const SizedBox(height: 6),

                          /// Actualización
                          if (t.aceptado == 1)
                            Text(
                              'Actualizado:\n'
                              '${tiempoRelativo(t.actualizacion)}',
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey.shade600,
                              ),
                            ),

                          const SizedBox(height: 12),

                          /// Pendiente
                          if (t.aceptado == 0)
                            const Text(
                              'Pendiente',
                              style: TextStyle(color: Colors.orange),
                            ),

                          const SizedBox(height: 12),

                          /// Acciones aceptar/rechazar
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

                          /// Estado activo
                          if (t.aceptado == 1)
                            const Text(
                              'Activo',
                              style: TextStyle(color: Colors.green),
                            ),

                          /// Eliminar
                          if (puedeEliminar)
                            Align(
                              alignment: Alignment.bottomRight,
                              child: IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                tooltip: 'Eliminar seguimiento',
                                onPressed: () async {
                                  final confirm =
                                      await _confirmEliminarSeguimiento(
                                        context,
                                      );

                                  if (confirm == true) {
                                    _eliminarSeguimiento(t.id);
                                  }
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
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
