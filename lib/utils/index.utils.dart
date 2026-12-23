import 'dart:convert';
import 'dart:ui';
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
String formatearDistancia(double distancia, double maximaLlegada) {
  // Menos de 30m → llegó
  if (distancia <= maximaLlegada) {
    return 'Llegó al lugar';
  }

  // Menos de 1km → metros redondeados cada 50m
  if (distancia < 1000) {
    final r = (distancia / 50).round() * 50;
    return '$r m';
  }

  // Aqui ya entramos en el rango de KM
  final km = distancia / 1000;

  // Entre 1km y 10km → 1 decimal
  if (km < 10) {
    return '${km.toStringAsFixed(1)} km';
  }

  // Entre 10km y 100km → redondear cada 5km
  if (km < 100) {
    final r = (km / 5).round() * 5;
    return '$r km';
  }

  // Arriba de 100km → redondear cada 10km
  final r = (km / 10).round() * 10;
  return '$r km';
}

/** 
 * Devolver color en base a hexadecimal
*/
Color colorFromHex(String hex) {
  final cleaned = hex.trim().replaceFirst('#', '');
  final buffer = StringBuffer();

  if (cleaned.length == 6) {
    buffer.write('ff');
  }

  buffer.write(cleaned);

  return Color(int.parse(buffer.toString(), radix: 16));
}
