// Modelo de seguimiento
class TimbreTracking {
  final String celular;
  final String celularFormateado;
  final int distancia;
  final String updatedAt;

  TimbreTracking({
    required this.celular,
    required this.celularFormateado,
    required this.distancia,
    required this.updatedAt,
  });

  factory TimbreTracking.fromJson(Map<String, dynamic> json) {
    return TimbreTracking(
      celular: json['celular'],
      celularFormateado: json['celular_formateado'],
      distancia: json['distancia'],
      updatedAt: json['updated_at'],
    );
  }
}
