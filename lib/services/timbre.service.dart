// Dependencias
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
// Modelos
import '../models/seguimiento.model.dart';
// Servicios
import '../services/location.service.dart';
// Config
import '../config/constants.dart';

class TimbreService {
  static final String _host = AppConstants.apiHost;
  static final String _path = AppConstants.apiPath;

  static Future<List<TimbreTracking>> obtenerSeguimientos(int idUsuario) async {
    final uri = Uri.https(_host, _path, {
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

  static Future<bool> enviarUbicacion(double lat, double long) async {
    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario == null) return false;

    final uri = Uri.https(_host, _path, {
      'fn': 'timActualizarUbicacion',
      'idusuario': idUsuario.toString(),
      'lat': lat.toString(),
      'long': long.toString(),
    });

    debugPrint(uri.toString());

    try {
      debugPrint('📍 LOCATION SENT: $lat, $long');
      final res = await http.get(uri);
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('Error enviando ubicación: $e');
      return false;
    }
  }

  static Future<bool> actualizarDistancia() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      return await enviarUbicacion(position.latitude, position.longitude);
    } catch (e) {
      debugPrint('Error obteniendo ubicación: $e');
      return false;
    }
  }

  static Future<({bool ok, String? error})> responderSeguimiento({
    required String idSeguimiento,
    required String aceptado,
  }) async {
    if (LocationService.lat == null || LocationService.long == null) {
      await LocationService.init();
    }

    if (LocationService.lat == null || LocationService.long == null) {
      debugPrint('❌ responderSeguimiento: sin ubicación disponible');
      return (
        ok: false,
        error: 'No se pudo obtener tu ubicación actual. Activá el GPS e intentá de nuevo.',
      );
    }

    final uri = Uri.https(_host, _path, {
      'fn': 'timActualizarEstadoSeguimiento',
      'idseguimiento': idSeguimiento.toString(),
      'aceptado': aceptado,
      'lat': LocationService.lat!.toString(),
      'long': LocationService.long!.toString(),
    });

    debugPrint('📡 RESPONDER SEGUIMIENTO: $uri');

    try {
      final res = await http.get(uri);
      debugPrint(
        '📩 RESPONDER SEGUIMIENTO [${res.statusCode}]: ${res.body}',
      );

      if (res.statusCode != 200) {
        return (
          ok: false,
          error: 'Error del servidor (HTTP ${res.statusCode}).',
        );
      }

      final json = jsonDecode(res.body);
      final serverError = (json['error'] ?? '').toString().trim();
      final serverMsg = (json['msg'] ?? json['message'] ?? '').toString().trim();

      final bool isOk =
          serverError.isEmpty &&
          ((json['data'] != null && json['data'] != false) ||
              json['success'] == true);

      if (isOk) {
        return (ok: true, error: null);
      }

      return (
        ok: false,
        error:
            serverError.isNotEmpty
                ? serverError
                : (serverMsg.isNotEmpty
                    ? serverMsg
                    : 'El servidor no pudo actualizar el seguimiento.'),
      );
    } catch (e) {
      debugPrint('❌ Error en responderSeguimiento: $e');
      return (ok: false, error: 'Error de conexión al responder el seguimiento.');
    }
  }

  static Future<bool> iniciarEncuentro(List<String> celulares) async {
    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    debugPrint(idUsuario.toString());
    debugPrint(celulares.toString());
    debugPrint(LocationService.lat.toString());

    if (idUsuario == null || celulares.isEmpty || LocationService.lat == null) {
      return false;
    }

    debugPrint("📍LATITUD: ${LocationService.lat!}");
    debugPrint("LONGITUD: ${LocationService.long!}");
    final uri = Uri.https(_host, _path, {
      'fn': 'timIniciarEncuentro',
      'idusuario': idUsuario.toString(),
      'celulares': celulares.join('||'),
      'lat': LocationService.lat!.toString(),
      'long': LocationService.long!.toString(),
    });

    try {
      final res = await http.get(uri);
      final json = jsonDecode(res.body);

      return json['data'] != null;
    } catch (e) {
      debugPrint(e.toString());
      return false;
    }
  }

  static Future<bool> eliminarSeguimiento(
    int idSeguimiento,
    int idUsuario,
  ) async {
    final uri = Uri.https(_host, _path, {
      'fn': 'timEliminarSeguimiento',
      'idseguimiento': idSeguimiento.toString(),
      'idusuario': idUsuario.toString(),
    });

    try {
      final res = await http.get(uri);
      if (res.statusCode != 200) {
        return false;
      }
      final json = jsonDecode(res.body);
      return (json['data'] != null && json['data'] != false);
    } catch (e) {
      debugPrint('Error al eliminar seguimiento: $e');
      return false;
    }
  }

  static Future<bool> eliminarCuenta(int idUsuario) async {
    final uri = Uri.https(_host, _path, {
      'fn': 'timEliminarCuenta',
      'idusuario': idUsuario.toString(),
    });

    try {
      final res = await http.get(uri);
      final json = jsonDecode(res.body);
      return (json['data'] != null && json['success'] == true);
    } catch (e) {
      debugPrint('Error al eliminar cuenta: $e');
      return false;
    }
  }
}
