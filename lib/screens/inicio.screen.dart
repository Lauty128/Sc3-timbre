// Dependencias
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Pantallas
import '../screens/contactos.screen.dart';
import '../screens/login.screen.dart';
// Widgets
import '../widgets/user_card.widget.dart';

/// ==========================
/// PANTALLA PRINCIPAL
/// ==========================
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  final List<Map<String, String>> mockUsers = const [
    {'name': 'Lautaro Silverii', 'distance': '2 km'},
    {'name': 'Juan Perez', 'distance': '1.2 km'},
  ];

  Future<void> logout(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('user_hash');

    if (!context.mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Timbres activos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.contacts),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ContactsScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: mockUsers.length,
        itemBuilder: (context, index) {
          final user = mockUsers[index];
          return UserCard(name: user['name']!, distance: user['distance']!);
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => logout(context),
        child: const Icon(Icons.logout),
      ),
    );
  }
}
