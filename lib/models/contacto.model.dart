class TimbreContact {
  final String celular;
  final String celularFormateado;
  final String nombre;
  bool selected;

  TimbreContact({
    required this.celular,
    required this.celularFormateado,
    required this.nombre,
    this.selected = false,
  });

  Map<String, dynamic> toJson() => {
    'celular': celular,
    'celular_formateado': celularFormateado,
    'nombre': nombre,
    'selected': selected,
  };

  factory TimbreContact.fromJson(Map<String, dynamic> json) {
    return TimbreContact(
      celular: json['celular'],
      celularFormateado: json['celular_formateado'],
      nombre: json['nombre'],
      selected: json['selected'] ?? false,
    );
  }
}
