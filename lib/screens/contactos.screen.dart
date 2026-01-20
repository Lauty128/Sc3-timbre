// Dependencias
import 'package:flutter/material.dart';

// Modelos
import '../models/contacto.model.dart';

// Servicios
import '../services/contacts.service.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  bool loading = true;
  List<TimbreContact> contacts = [];

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  /// ==========================
  /// CARGA
  /// ==========================
  Future<void> _loadContacts({bool forceRefresh = false}) async {
    setState(() => loading = true);

    contacts = await ContactsService.getValidatedContacts(
      forceRefresh: forceRefresh,
    );

    setState(() => loading = false);
  }

  /// ==========================
  /// UI
  /// ==========================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contactos con Timbre'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _loadContacts(forceRefresh: true),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : contacts.isEmpty
          ? const Center(child: Text('No hay contactos con Timbre'))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 90),
              itemCount: contacts.length,
              itemBuilder: (_, i) {
                final c = contacts[i];
                return CheckboxListTile(
                  value: c.selected,
                  onChanged: (v) {
                    setState(() => c.selected = v ?? false);
                  },
                  title: Text(c.nombre),
                  subtitle: Text(c.celularFormateado),
                );
              },
            ),

      bottomNavigationBar: _buildBottomButton(),
    );
  }

  /// ==========================
  /// BOTÓN INFERIOR
  /// ==========================
  Widget? _buildBottomButton() {
    final selected = contacts.where((c) => c.selected).toList();

    if (selected.isEmpty) return null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          height: 50,
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text('Iniciar encuentro'),
          ),
        ),
      ),
    );
  }
}
