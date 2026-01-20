import 'dart:convert';
import 'package:http/http.dart' as http;

// Modelos
import '../models/seguimiento.model.dart';

class TimbreService {
  static const _host = '192.168.1.110';
  static const _path = '/timbre/api/app-timbre-api.php';

  static Future<List<TimbreTracking>> obtenerSeguimientos({
    required int idUsuario,
    required List<String> celulares,
  }) async {
    final uri = Uri.http(_host, _path, {
      'fn': 'timObtenerSeguimientos',
      'idusuario': idUsuario.toString(),
      'celulares': celulares.join('||'),
    });

    final res = await http.get(uri);
    final json = jsonDecode(res.body);

    if (json['data'] is List) {
      return (json['data'] as List)
          .map((e) => TimbreTracking.fromJson(e))
          .toList();
    }

    return [];
  }
}
