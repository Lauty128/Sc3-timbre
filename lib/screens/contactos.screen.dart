import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  bool loading = true;
  List<TimbreContact> contacts = [];

  static const _cacheKey = 'cached_valid_contacts';
  static const _cacheTimeKey = 'cached_valid_contacts_time';

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  /// ==========================
  /// FLUJO PRINCIPAL
  /// ==========================
  Future<void> _loadContacts({bool forceRefresh = false}) async {
    setState(() => loading = true);

    final cached = await _getCachedContacts();
    if (cached != null && !forceRefresh) {
      contacts = cached;
      setState(() => loading = false);
      return;
    }

    if (!await FlutterContacts.requestPermission()) {
      _showError('Permiso de contactos denegado');
      setState(() => loading = false);
      return;
    }

    final deviceContacts = await FlutterContacts.getContacts(
      withProperties: true,
    );

    /// celular_normalizado -> nombre agendado
    final Map<String, String> localPhones = {};

    for (final c in deviceContacts) {
      for (final p in c.phones) {
        final phone = _normalizePhone(p.number);
        if (phone.isEmpty) continue;

        localPhones[phone] = c.displayName;
      }
    }

    if (localPhones.isEmpty) {
      setState(() => loading = false);
      return;
    }

    final apiContacts = await _checkValidContacts(localPhones.keys.toList());

    contacts = apiContacts
        .where((e) => localPhones.containsKey(e.celular))
        .map(
          (e) => TimbreContact(
            celular: e.celular,
            celularFormateado: e.celularFormateado,
            nombre: localPhones[e.celular]!,
          ),
        )
        .toList();

    await _saveCachedContacts(contacts);

    setState(() => loading = false);
  }

  /// ==========================
  /// API
  /// ==========================
  Future<List<_ApiContact>> _checkValidContacts(List<String> phones) async {
    final uri = Uri.http('192.168.1.110', '/timbre/api/app-tim-api.php', {
      'fn': 'timValidarContactos',
      'celulares': phones.join('||'),
    });

    final res = await http.get(uri);
    final json = jsonDecode(res.body);

    if (json['data'] is List) {
      return (json['data'] as List)
          .map((e) => _ApiContact.fromJson(e))
          .toList();
    }

    return [];
  }

  /// ==========================
  /// ===== NORMALIZACIÓN ======
  /// ==========================
  String _normalizePhone(String phone) {
    return phone.replaceAll(RegExp(r'\D'), '');
  }

  /// ==========================
  /// CACHE
  /// ==========================
  Future<void> _saveCachedContacts(List<TimbreContact> list) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _cacheKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );

    await prefs.setInt(_cacheTimeKey, DateTime.now().millisecondsSinceEpoch);
  }

  Future<List<TimbreContact>?> _getCachedContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final ts = prefs.getInt(_cacheTimeKey);

    if (ts == null) return null;

    final diff = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(ts))
        .inHours;

    if (diff > 24) return null;

    final raw = prefs.getString(_cacheKey);
    if (raw == null) return null;

    final list = jsonDecode(raw) as List;
    return list.map((e) => TimbreContact.fromJson(e)).toList();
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
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

/// ==========================
/// MODELOS
/// ==========================
class _ApiContact {
  final String celular;
  final String celularFormateado;

  _ApiContact({required this.celular, required this.celularFormateado});

  factory _ApiContact.fromJson(Map<String, dynamic> json) {
    return _ApiContact(
      celular: json['celular'],
      celularFormateado: json['celular_formateado'],
    );
  }
}

class TimbreContact {
  final String celular;
  final String celularFormateado;
  final String nombre;
  bool selected;

  TimbreContact({
    required this.celular,
    required this.celularFormateado,
    required this.nombre,
    this.selected = false,
  });

  Map<String, dynamic> toJson() => {
    'celular': celular,
    'celular_formateado': celularFormateado,
    'nombre': nombre,
    'selected': selected,
  };

  factory TimbreContact.fromJson(Map<String, dynamic> json) {
    return TimbreContact(
      celular: json['celular'],
      celularFormateado: json['celular_formateado'],
      nombre: json['nombre'],
      selected: json['selected'] ?? false,
    );
  }
}
