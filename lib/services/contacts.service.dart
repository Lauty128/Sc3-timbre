import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
// Modelos
import '../models/contacto.model.dart';
// Utils
import '../utils/index.utils.dart';
// Config
import '../config/constants.dart';

class ContactsService {
  static const _cacheKey = 'cached_valid_contacts';
  static const _cacheTimeKey = 'cached_valid_contacts_time';

  /// ==========================
  /// PUBLICO
  /// ==========================
  static Future<List<TimbreContact>> getValidatedContacts({
    bool forceRefresh = false,
    void Function(int found)? onPartialResult,
    void Function(int current, int total)? onProgress,
  }) async {
    if (!forceRefresh) {
      final cached = await getCachedContacts();
      if (cached != null) return cached;
    }

    /// Permisos
    if (!await FlutterContacts.requestPermission(readonly: true)) {
      return [];
    }

    /// Contactos locales
    final deviceContacts = await FlutterContacts.getContacts(
      withProperties: true,
    );

    /// celular_normalizado -> nombre
    final Map<String, String> localPhones = {};

    for (final c in deviceContacts) {
      for (final p in c.phones) {
        final phone = _normalizePhone(p.number);
        if (phone.isEmpty) continue;
        localPhones[phone] = c.displayName;
      }
    }

    if (localPhones.isEmpty) return [];

    /// API
    final apiContacts = await _checkValidContacts(
      localPhones.keys.toList(),
      onPartialResult: onPartialResult,
      onProgress: onProgress,
    );

    final result = apiContacts
        .where((e) => localPhones.containsKey(e.celular))
        .map(
          (e) => TimbreContact(
            celular: e.celular,
            celularFormateado: e.celularFormateado,
            nombre: localPhones[e.celular]!,
          ),
        )
        .toList();

    await saveCachedContacts(result);

    return result;
  }

  static Future<Map<String, String>> loadValidatedContactsMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cached_valid_contacts');
    if (raw == null) return {};

    final list = jsonDecode(raw) as List;

    final Map<String, String> map = {};

    for (final e in list) {
      final celular = e['celular_formateado'];
      final nombre = e['nombre'];

      final hash = generarHashTelefono(celular);
      map[hash] = nombre;
    }

    return map;
  }

  /// ==========================
  /// API
  /// ==========================

  /// Consultar a la API si los contactos son validos
  static Future<List<_ApiContact>> _checkValidContacts(
    List<String> phones, {
    void Function(int found)? onPartialResult,
    void Function(int current, int total)? onProgress,
  }) async {
    // Cantidad enviada por lote
    const chunkSize = 300;

    final List<_ApiContact> result = [];
    final chunks = _chunk(phones, chunkSize);

    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];

      // Actualizar estado del progreso de lotes
      onProgress?.call(i + 1, chunks.length);

      final uri = Uri.https(
        AppConstants.apiHost,
        AppConstants.apiPath,
        {
          'fn': 'timValidarContactos',
          'celulares': chunk.join('||'),
        },
      );

      try {
        final res = await http.get(uri);
        final json = jsonDecode(res.body);

        if (json['data'] is List) {
          final parcial = (json['data'] as List)
              .map((e) => _ApiContact.fromJson(e))
              .toList();

          result.addAll(parcial);

          // 🔥 AVISO PARCIAL
          onPartialResult?.call(result.length);
        }
      } catch (e) {
        debugPrint('Error validando contactos: $e');
      }
    }

    return result;
  }

  /// ==========================
  /// CACHE
  /// ==========================

  // Guardar contactos en la cache
  static Future<void> saveCachedContacts(List<TimbreContact> list) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _cacheKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );

    await prefs.setInt(_cacheTimeKey, DateTime.now().millisecondsSinceEpoch);
  }

  // Obtener contactos almacenados en cache
  static Future<List<TimbreContact>?> getCachedContacts() async {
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
  /// UTILS
  /// ==========================
  static String _normalizePhone(String phone) {
    return phone.replaceAll(RegExp(r'\D'), '');
  }

  static List<List<T>> _chunk<T>(List<T> list, int size) {
    final chunks = <List<T>>[];
    for (var i = 0; i < list.length; i += size) {
      chunks.add(
        list.sublist(i, i + size > list.length ? list.length : i + size),
      );
    }
    return chunks;
  }
}

/// ==========================
/// MODELO API INTERNO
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
