// Dependencias
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
// Modelos
import '../models/app_config.model.dart';
// Config
import '../config/constants.dart';

class AppConfigService {
  static AppConfig? _config;

  static AppConfig get config {
    if (_config == null) {
      throw Exception('Configuración no inicializada');
    }

    return _config!;
  }

  static Future<void> load() async {
    if (_config != null) return;

    final uri = Uri.https(
      AppConstants.apiHost,
      AppConstants.apiPath,
      {'fn': 'timObtenerParametros'},
    );
    debugPrint(uri.toString());

    final response = await http.get(uri);
    final data = jsonDecode(response.body);

    _config = AppConfig.fromJson(data['data']);
  }

  static Color hexToColor(String hex) {
    final buffer = StringBuffer();

    if (hex.length == 7) {
      buffer.write('ff');
    }

    buffer.write(hex.replaceFirst('#', ''));

    return Color(int.parse(buffer.toString(), radix: 16));
  }
}
