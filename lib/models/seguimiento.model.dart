// Modelo de seguimiento

class TimbreTracking {
  final int id;
  final int idUsuarioEmisor;
  final int idUsuarioReceptor;
  final String telefonoEmisor;
  final String telefonoReceptor;
  final double distancia;
  final String actualizacion;
  final String fechaLlegada;
  final int aceptado;

  TimbreTracking({
    required this.id,
    required this.idUsuarioEmisor,
    required this.idUsuarioReceptor,
    required this.telefonoEmisor,
    required this.telefonoReceptor,
    required this.distancia,
    required this.actualizacion,
    required this.fechaLlegada,
    required this.aceptado,
  });

  factory TimbreTracking.fromJson(Map<String, dynamic> json) {
    return TimbreTracking(
      id: int.parse(json['id']),
      idUsuarioEmisor: int.parse(json['idusuario_emisor']),
      idUsuarioReceptor: int.parse(json['idusuario_receptor']),
      telefonoEmisor: json['telefono_emisor'],
      telefonoReceptor: json['telefono_receptor'],
      distancia: double.parse(json['distancia']),
      actualizacion: json['actualizacion'],
      fechaLlegada: json['fecha_llegada'],
      aceptado: int.parse(json['aceptado']),
    );
  }
}
