// Dependencias
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Pantallas
import '../screens/contactos.screen.dart';
import '../screens/login.screen.dart';
// Widgets
import '../widgets/user_card.widget.dart';
// Servicios
import '../services/contacts.service.dart';
import '../services/timbre.service.dart';
// Modelos
import '../models/seguimiento.model.dart';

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

  /// Seguimientos activos
  List<TimbreTracking> trackings = [];

  /// celular_normalizado -> nombre agendado
  Map<String, String> localContacts = {};

  @override
  void initState() {
    super.initState();
    _loadTrackings();
  }

  /// ==========================
  /// CARGA PRINCIPAL
  /// ==========================
  Future<void> _loadTrackings() async {
    setState(() => loading = true);

    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario == null) {
      setState(() => loading = false);
      return;
    }

    final celulares = localContacts.keys.toList();

    if (celulares.isEmpty) {
      setState(() => loading = false);
      return;
    }

    /// API
    trackings = await TimbreService.obtenerSeguimientos(
      idUsuario: idUsuario,
      celulares: celulares,
    );

    setState(() => loading = false);
  }

  /// ==========================
  /// LOGOUT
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
          IconButton(
            icon: const Icon(Icons.contacts),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ContactsScreen()),
              ).then((_) => _loadTrackings());
            },
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : trackings.isEmpty
          ? const Center(
              child: Text(
                'No hay seguimientos activos',
                style: TextStyle(fontSize: 16),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: trackings.length,
              itemBuilder: (_, i) {
                final t = trackings[i];

                final nombre = localContacts[t.celular] ?? t.celularFormateado;

                return UserCard(
                  name: nombre,
                  distance: '${t.distancia} m',
                  //subtitle: 'Actualizado: ${t.updatedAt}',
                );
              },
            ),

      floatingActionButton: FloatingActionButton(
        onPressed: _logout,
        child: const Icon(Icons.logout),
      ),
    );
  }
}
