import 'dart:convert';
import 'package:crypto/crypto.dart';

String generarHashTelefono(String celularFormateado) {
  final raw = '$celularFormateado-timbre';
  return sha256.convert(utf8.encode(raw)).toString();
}
