import 'dart:convert';
import 'package:crypto/crypto.dart';

String generarHashTelefono(String celularFormateado) {
  final raw = '$celularFormateado-timbre';
  return sha256.convert(utf8.encode(raw)).toString();
}

//
// Formatear la fecha para indicarle al usuario la utlima actualizacion
//
String tiempoRelativo(String fecha) {
  if (fecha.isEmpty) return '';

  // Formato esperado: yyyy-MM-dd HH:mm:ss
  final date = DateTime.parse(fecha.replaceFirst(' ', 'T'));
  final now = DateTime.now();

  final diff = now.difference(date);

  if (diff.inSeconds < 60) {
    return 'Ahora';
  }

  if (diff.inMinutes < 60) {
    return 'hace ${diff.inMinutes} minutos';
  }

  if (diff.inHours < 24) {
    return 'hace ${diff.inHours} horas';
  }

  return 'hace ${diff.inDays} días';
}

//
// Formatear la distancia entre los usuarios
//
String formatearDistancia(double distancia) {
  // Menos de 30 metros ya practicamente esta al lado
  if (distancia < 30) return 'Llego al lugar';

  // Retornarn en metros redondeado de a 10
  if (distancia < 100) {
    final r = (distancia / 10).round() * 10;
    return '$r m';
  }

  // Retornar en metros redondeado de a 50
  if (distancia < 1000) {
    final r = (distancia / 50).round() * 50;
    return '$r m';
  }

  final km = distancia / 1000;

  if (km < 10) {
    return '${km.toStringAsFixed(1)} km';
  }

  return '${km.round()} km';
}
