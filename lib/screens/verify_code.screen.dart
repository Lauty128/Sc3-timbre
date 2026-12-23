import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'inicio.screen.dart';
import '../config/constants.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../services/firebase_notification.service.dart';
import '../widgets/sc3_footer.widget.dart';

class VerifyCodeScreen extends StatefulWidget {
  final String idUser;
  final String celular;

  const VerifyCodeScreen({
    super.key,
    required this.idUser,
    required this.celular,
  });

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  final _codeController = TextEditingController();
  bool _loading = false;

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length != 4) return;

    setState(() => _loading = true);

    final uri = Uri.https(
      AppConstants.apiHost,
      AppConstants.apiPath,
      {
        'fn': 'timVerificarCodigo',
        'iduser': widget.idUser,
        'codigo': code,
      },
    );

    try {
      final res = await http.get(uri);
      if (!mounted) return;

      if (res.statusCode != 200) {
        _error('Error del servidor: Código ${res.statusCode}');
        setState(() => _loading = false);
        return;
      }

      final json = jsonDecode(res.body);

      // Si 'data' no es null significa que la validacion paso
      if (json['data'] != null) {
        debugPrint(json['data'].toString());
        final hash = json['data']['telefono'];
        final int idusuario = int.parse(json['data']['id'].toString());

        // Guardamos el hash en la sesion
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_hash', hash);
        await prefs.setInt('idusuario', idusuario);

        // Registrar token FCM en el servidor
        try {
          final token = await FirebaseMessaging.instance.getToken();
          if (token != null) {
            await FirebaseNotificationService.registrarTokenEnServidor(
              idUsuario: idusuario,
              token: token,
            );
          }
        } catch (e) {
          debugPrint('❌ Error al obtener/registrar FCM token en login: $e');
        }

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      } else {
        _error(json['error'] ?? 'Código incorrecto');
      }
    } catch (e, stack) {
      debugPrint('❌ VERIFY ERROR: $e\n$stack');
      _error('Error de conexión: $e');
    }

    setState(() => _loading = false);
  }

  void _error(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Verificación',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        backgroundColor: Color.fromRGBO(44, 45, 139, 1),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Celular: ' + widget.celular, style: TextStyle(fontSize: 18)),
              const SizedBox(height: 20),
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: 'Código (4 dígitos)',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _verify,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6.0),
                    ),
                  ),
                  child: _loading
                      ? const CircularProgressIndicator()
                      : const Text('Verificar', style: TextStyle(fontSize: 19)),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const Sc3Footer(),
    );
  }
}
