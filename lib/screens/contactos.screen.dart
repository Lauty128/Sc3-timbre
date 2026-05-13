// Dependencias
import 'package:flutter/material.dart';

// Modelos
import '../models/contacto.model.dart';

// Servicios
import '../services/contacts.service.dart';
import '../services/timbre.service.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  bool loading = true;
  int foundCount = 0;
  int currentChunk = 0;
  int totalChunks = 0;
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
    setState(() {
      loading = true;
      foundCount = 0;
    });

    contacts = await ContactsService.getValidatedContacts(
      forceRefresh: forceRefresh,
      onPartialResult: (found) {
        if (!mounted) return;
        setState(() => foundCount = found);
      },
      onProgress: (current, total) {
        if (!mounted) return;
        setState(() {
          currentChunk = current;
          totalChunks = total;
        });
      },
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
        toolbarTextStyle: TextStyle(color: Colors.white),
        title: const Text(
          'Contactos con Timbre',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Color.fromRGBO(44, 45, 139, 1),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            color: Colors.white,
            onPressed: () => _loadContacts(forceRefresh: true),
          ),
        ],
      ),

      body: loading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    foundCount == 0
                        ? 'Buscando contactos...'
                        : 'Contactos encontrados: $foundCount',
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (totalChunks > 0)
                    Text(
                      'Lote $currentChunk de $totalChunks',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                ],
              ),
            )
          : (contacts.isEmpty)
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
                  title: Text(c.nombre, style: TextStyle(fontSize: 20)),
                  subtitle: Text(c.celular, style: TextStyle(fontSize: 15)),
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
            onPressed: () async {
              final selected = contacts
                  .where(
                    (c) =>
                        c.selected &&
                        c.celularFormateado != null &&
                        c.celularFormateado!.isNotEmpty,
                  )
                  .map((c) => c.celularFormateado!)
                  .toList();

              if (selected.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('No hay contactos válidos seleccionados'),
                  ),
                );
                return;
              }

              try {
                final ok = await TimbreService.iniciarEncuentro(selected);

                if (!mounted) return;

                if (ok) {
                  Navigator.popUntil(context, (route) => route.isFirst);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('No se pudo iniciar el encuentro'),
                    ),
                  );
                }
              } catch (e) {
                debugPrint("❌ERROR TROLO: ${e.toString()}");

                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            },
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6.0),
              ),
            ),
            child: const Text(
              'Iniciar encuentro',
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      ),
    );
  }
}
