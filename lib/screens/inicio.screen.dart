// Dependencias
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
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
  bool loading = true;

  int? idUsuario; // 👈 CLAVE

  List<TimbreTracking> trackings = [];

  /// hashTelefono -> nombre contacto
  Map<String, String> contactHashMap = {};

  @override
  void initState() {
    super.initState();
    _init();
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
    // await checkAndInitLocation();

    contactHashMap = await ContactsService.loadValidatedContactsMap();
    await _loadTrackings();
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
    debugPrint(trackings.toString());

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

      if (permission == LocationPermission.always) {
        await initializeLocationBackgroundService();
      }
    });
  }

  Future<void> stopAllBackgroundServices() async {
    final service = FlutterBackgroundService();
    final isRunning = await service.isRunning();

    if (isRunning) {
      service.invoke("stopService");
    }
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

  /// ==========================
  /// UI
  /// ==========================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Timbres activos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTrackings,
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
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
                childAspectRatio: .9, // 👈 ajusta altura/ancho
              ),
              itemBuilder: (_, i) {
                final t = trackings[i];

                final String nombre;
                final mostrarAcciones =
                    (t.aceptado == 0) && t.idUsuarioReceptor == idUsuario;
                final esEmisor = t.idUsuarioEmisor == idUsuario;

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

                        if (t.aceptado == 1) const Spacer(),

                        /// Estado / acciones
                        if ((t.aceptado == 0))
                          const Text(
                            'Pendiente',
                            style: TextStyle(color: Colors.orange),
                          ),

                        if (t.aceptado == 0) const Spacer(),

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
                      ],
                    ),
                  ),
                );
              },
            ),

      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          /// 🔄 ACTUALIZAR UBICACIÓN
          FloatingActionButton(
            heroTag: 'update_location',
            onPressed: () async {
              await TimbreService.actualizarDistancia();
              await _loadTrackings();
            },
            backgroundColor: Color.fromRGBO(44, 45, 139, 1),
            child: const Icon(Icons.my_location, color: Colors.white),
          ),

          const SizedBox(height: 12),
          FloatingActionButton(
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
        ],
      ),
    );
  }
}
