class AppConfig {
  final int frecuenciaTimer;

  final String colorActivo;
  final String colorInactivo;
  final String colorPendiente;
  final String colorFinalizado;

  AppConfig({
    required this.frecuenciaTimer,
    required this.colorActivo,
    required this.colorInactivo,
    required this.colorPendiente,
    required this.colorFinalizado,
  });

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    return AppConfig(
      frecuenciaTimer: json['frecuencia_timer'] ?? 20,
      colorActivo: json['color_activo'] ?? '#2d2d8c',
      colorInactivo: json['color_inactivo'] ?? '#CFCFCF',
      colorPendiente: json['color_pendiente'] ?? '#FAA352',
      colorFinalizado: json['color_finalizado'] ?? '#a8be34 ',
    );
  }
}
