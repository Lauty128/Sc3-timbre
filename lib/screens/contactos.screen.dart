import 'package:flutter/material.dart';

/// ==========================
/// PANTALLA DE CONTACTOS
/// ==========================
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final List<Map<String, dynamic>> mockContacts = [
    {'name': 'Lautaro Silverii', 'selected': false},
    {'name': 'Juan Perez', 'selected': false},
    {'name': 'Maria Gomez', 'selected': false},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contactos')),
      body: ListView.builder(
        itemCount: mockContacts.length,
        itemBuilder: (context, index) {
          final contact = mockContacts[index];
          return CheckboxListTile(
            title: Text(contact['name']),
            value: contact['selected'],
            onChanged: (value) {
              setState(() {
                contact['selected'] = value;
              });
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          // Por ahora no hace nada (boceto)
          Navigator.pop(context);
        },
        label: const Text('Tocar Timbre'),
        icon: const Icon(Icons.my_location),
      ),
    );
  }
}
