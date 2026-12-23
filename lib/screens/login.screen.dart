import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'verify_code.screen.dart';
import 'politica_privacidad.screen.dart';
import '../config/constants.dart';
import '../widgets/sc3_footer.widget.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  bool _loading = false;

  Future<void> _login() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) return;

    setState(() => _loading = true);

    final uri = Uri.https(
      AppConstants.apiHost,
      AppConstants.apiPath,
      {
        'fn': 'timLogin',
        'telefono': phone,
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
      debugPrint(json.toString());

      if (json['data'] != null) {
        final idUser = json['data']['idusuario'].toString();
        final celular = json['data']['celular'].toString();

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VerifyCodeScreen(idUser: idUser, celular: celular),
          ),
        );
      } else {
        _error(json['error'] ?? 'No se pudo enviar el código');
      }
    } catch (e, stack) {
      debugPrint('❌ LOGIN ERROR: $e\n$stack');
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
        title: const Text('Login', style: TextStyle(color: Colors.white)),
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
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono',
                  hintText: 'Cod. área + número',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6.0),
                    ),
                  ),
                  child:
                      _loading
                          ? const CircularProgressIndicator()
                          : const Text(
                            'Enviar código',
                            style: TextStyle(fontSize: 19),
                          ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PoliticaPrivacidadScreen(),
                    ),
                  );
                },
                child: const Text('Política de Privacidad'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const Sc3Footer(),
    );
  }
}
