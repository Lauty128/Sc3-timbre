import 'package:flutter/material.dart';

class AppConfig {
  final int frecuenciaTimer;
  final double distanciaLlegada;

  final String colorActivo;
  final String colorInactivo;
  final String colorPendiente;
  final String colorFinalizado;

  AppConfig({
    required this.frecuenciaTimer,
    required this.distanciaLlegada,
    required this.colorActivo,
    required this.colorInactivo,
    required this.colorPendiente,
    required this.colorFinalizado,
  });

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    debugPrint(json.toString());
    return AppConfig(
      frecuenciaTimer: json['frecuencia_timer'] ?? 20,
      distanciaLlegada:
          json['distancia_llegada'] != null
              ? (json['distancia_llegada'] as num).toDouble()
              : 120,
      colorActivo: json['color_activo'] ?? '#2d2d8c',
      colorInactivo: json['color_inactivo'] ?? '#CFCFCF',
      colorPendiente: json['color_pendiente'] ?? '#FAA352',
      colorFinalizado: json['color_finalizado'] ?? '#a8be34 ',
    );
  }
}
