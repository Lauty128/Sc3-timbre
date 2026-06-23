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

  static Future<bool> actualizarDistancia() async {
    final prefs = await SharedPreferences.getInstance();
    final idUsuario = prefs.getInt('idusuario');

    if (idUsuario == null) return false;

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final uri = Uri.https(_host, _path, {
        'fn': 'timActualizarUbicacion',
        'idusuario': idUsuario.toString(),
        'lat': position.latitude.toString(),
        'long': position.longitude.toString(),
      });

      debugPrint(uri.toString());

      try {
        debugPrint(
          '📍 BG LOCATION: ${position.latitude}, ${position.longitude}',
        );
        await http.get(uri);
        return true;
      } catch (_) {
        return false;
      }
    } catch (e) {
      debugPrint('Error obteniendo ubicación: $e');
      return false;
    }
  }

  static Future<bool> responderSeguimiento({
    required String idSeguimiento,
    required String aceptado,
  }) async {
    if (LocationService.lat == null) {
      return false;
    }

    final uri = Uri.https(_host, _path, {
      'fn': 'timActualizarEstadoSeguimiento',
      'idseguimiento': idSeguimiento.toString(),
      'aceptado': aceptado,
      'lat': LocationService.lat!.toString(),
      'long': LocationService.long!.toString(),
    });

    final res = await http.get(uri);
    final json = jsonDecode(res.body);

    return (json['data'] != null);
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

    final res = await http.get(uri);
    final json = jsonDecode(res.body);

    return (json['data'] != null);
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
