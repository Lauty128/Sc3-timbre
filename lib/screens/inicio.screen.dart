// Dependencias
import 'dart:async';
import 'package:flutter/material.dart';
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

// Widgets
import '../widgets/tracking_card.widget.dart';
import '../widgets/sc3_footer.widget.dart';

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
  /// ELIMINAR / CANCELAR SEGUIMIENTO
  /// ==========================
  Future<void> _eliminarSeguimiento(
    int idSeguimiento, {
    bool esCancelacion = false,
  }) async {
    if (loading) return;
    setState(() => loading = true);

    final ok = await TimbreService.eliminarSeguimiento(
      idSeguimiento,
      idUsuario ?? 0,
    );

    if (!mounted) return;

    if (ok) {
      await _loadTrackings(showLoading: true);
    } else {
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            esCancelacion
                ? 'No se pudo cancelar la solicitud. Intentá de nuevo.'
                : 'No se pudo eliminar el seguimiento. Intentá de nuevo.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// ==========================
  /// DIALOGS CONFIRM
  /// ==========================
  Future<bool?> _confirmCancelarSolicitud(
    BuildContext context,
    String nombre,
  ) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cancelar solicitud'),
          content: Text(
            '¿Querés cancelar la solicitud de seguimiento enviada a $nombre?',
          ),
          actions: [
            TextButton(
              child: const Text('Volver'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                'Cancelar solicitud',
                style: TextStyle(color: Colors.white),
              ),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );
  }

  Future<bool?> _confirmEliminarSeguimiento(
    BuildContext context,
    String nombre,
  ) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Eliminar seguimiento'),
          content: Text(
            '¿Estás seguro que querés eliminar el seguimiento con $nombre?\n\n'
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
      backgroundColor: const Color(0xFFF6F7FB),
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
        bottom: false,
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
                          style: TextStyle(
                            fontSize: 16,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      )
                      : _buildTrackingsList(),
            ),
          ],
        ),
      ),

      bottomNavigationBar: const Sc3Footer(),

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

  Widget _buildTrackingsList() {
    final activos = trackings.where((t) => t.aceptado != 0).toList();
    final pendientes = trackings.where((t) => t.aceptado == 0).toList();

    final colorActivo = colorFromHex(config.colorActivo);
    final colorPendiente = colorFromHex(config.colorPendiente);
    final colorFinalizado = colorFromHex(config.colorFinalizado);

    Widget buildCard(TimbreTracking t) {
      final bool esEmisor = (t.idUsuarioEmisor == idUsuario);
      final String nombre =
          esEmisor
              ? contactHashMap[t.telefonoReceptor] ?? 'Contacto'
              : contactHashMap[t.telefonoEmisor] ?? 'Contacto';

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TrackingCard(
          tracking: t,
          nombre: nombre,
          esEmisor: esEmisor,
          distanciaLlegada: config.distanciaLlegada,
          colorActivo: colorActivo,
          colorPendiente: colorPendiente,
          colorFinalizado: colorFinalizado,
          onAceptar: () => _resolverSeguimiento(t.id, true),
          onRechazar: () => _resolverSeguimiento(t.id, false),
          onCancelar: () async {
            final confirm = await _confirmCancelarSolicitud(context, nombre);
            if (confirm == true) {
              _eliminarSeguimiento(t.id, esCancelacion: true);
            }
          },
          onEliminar: () async {
            final confirm = await _confirmEliminarSeguimiento(context, nombre);
            if (confirm == true) {
              _eliminarSeguimiento(t.id);
            }
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadTrackings(showLoading: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
        children: [
          if (activos.isNotEmpty) ...[
            _buildSectionHeader('ACTIVOS (${activos.length})'),
            ...activos.map(buildCard),
          ],
          if (pendientes.isNotEmpty) ...[
            if (activos.isNotEmpty) const SizedBox(height: 8),
            _buildSectionHeader('PENDIENTES (${pendientes.length})'),
            ...pendientes.map(buildCard),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF6B7280),
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}
