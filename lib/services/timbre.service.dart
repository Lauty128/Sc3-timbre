// Dependencias
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

// Modelos
import '../models/seguimiento.model.dart';

class TimbreService {
  static const _host = '192.168.1.110';
  static const _path = '/timbre/api/app-tim-api.php';

  static Future<List<TimbreTracking>> obtenerSeguimientos(int idUsuario) async {
    final uri = Uri.http(_host, _path, {
      'fn': 'timObtenerSeguimientos',
      'idusuario': idUsuario.toString(),
    });
    debugPrint(uri.toString());

    final res = await http.get(uri);
    final json = jsonDecode(res.body);

    if (json['data'] is List) {
      return (json['data'] as List)
          .map((e) => TimbreTracking.fromJson(e))
          .toList();
    }

    return [];
  }

  static Future<bool> responderSeguimiento({
    required int idSeguimiento,
    required bool aceptado,
  }) async {
    final uri = Uri.http(_host, _path, {
      'fn': 'timResponderSeguimiento',
      'idseguimiento': idSeguimiento,
      'aceptado': aceptado,
    });

    final res = await http.get(uri);
    final json = jsonDecode(res.body);

    return (json['data'] != null);
  }

  static Future<bool> iniciarEncuentro(List<String> celulares) async {
    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario == null || celulares.isEmpty) {
      return false;
    }

    final uri = Uri.http(_host, _path, {
      'fn': 'timIniciarEncuentro',
      'idusuario': idUsuario.toString(),
      'celulares': celulares.join('||'),
    });
    debugPrint(uri.toString());

    try {
      final res = await http.get(uri);
      final json = jsonDecode(res.body);

      return json['data'] != null;
    } catch (_) {
      return false;
    }
  }
}
