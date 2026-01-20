import 'dart:convert';
import 'package:crypto/crypto.dart';

String generarHashTelefono(String celularFormateado) {
  final raw = '$celularFormateado-timbre';
  return sha256.convert(utf8.encode(raw)).toString();
}

String tiempoRelativo(String fecha) {
  if (fecha.isEmpty) return '';

  // Formato esperado: yyyy-MM-dd HH:mm:ss
  final date = DateTime.parse(fecha.replaceFirst(' ', 'T'));
  final now = DateTime.now();

  final diff = now.difference(date);

  if (diff.inSeconds < 60) {
    return 'ahora';
  }

  if (diff.inMinutes < 60) {
    return 'hace ${diff.inMinutes} minutos';
  }

  if (diff.inHours < 24) {
    return 'hace ${diff.inHours} horas';
  }

  return 'hace ${diff.inDays} días';
}
