import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/timbre.service.dart';
import '../services/location.service.dart';
import 'login.screen.dart';
import 'politica_privacidad.screen.dart';
import '../widgets/sc3_footer.widget.dart';

class ConfiguracionScreen extends StatefulWidget {
  final int idUsuario;

  const ConfiguracionScreen({super.key, required this.idUsuario});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen> {
  bool loading = false;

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
      final ok = await TimbreService.eliminarCuenta(widget.idUsuario);
      
      if (!mounted) return;
      setState(() => loading = false);

      if (ok) {
        // Detener cualquier servicio de ubicación activo
        await LocationService.stopForegroundTracking();

        // Limpiar SharedPreferences locales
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

        // Volver al login limpiando la pila de navegación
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color.fromRGBO(44, 45, 139, 1),
        title: const Text(
          'Configuración',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        children: [
          SafeArea(
            top: false,
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.privacy_tip_outlined,
                    color: Color.fromRGBO(44, 45, 139, 1),
                    size: 28,
                  ),
                  title: const Text(
                    'Política de Privacidad',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: const Text(
                    'Cómo recopilamos, usamos y protegemos tus datos',
                    style: TextStyle(fontSize: 13),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PoliticaPrivacidadScreen(),
                      ),
                    );
                  },
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.delete_forever, color: Colors.red, size: 28),
                  title: const Text(
                    'Eliminar mi cuenta',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: const Text(
                    'Borra permanentemente tu usuario, contactos y seguimientos',
                    style: TextStyle(fontSize: 13),
                  ),
                  onTap: _confirmarEliminarCuenta,
                ),
                const Divider(indent: 16, endIndent: 16),
              ],
            ),
          ),
          if (loading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Color.fromRGBO(44, 45, 139, 1),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: const Sc3Footer(),
    );
  }
}
