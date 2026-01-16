// Dependencias
import 'package:flutter/material.dart';
// Pantallas
import 'screens/inicio.screen.dart';

void main() {
  runApp(const TimbreApp());
}

class TimbreApp extends StatelessWidget {
  const TimbreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Timbre App',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      home: const HomeScreen(),
    );
  }
}
