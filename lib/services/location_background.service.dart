import 'package:flutter/services.dart';

class LocationBackgroundService {
  static const MethodChannel _channel = MethodChannel(
    'location_background_service',
  );

  static Future<void> start({int intervalSeconds = 30}) async {
    await _channel.invokeMethod('start', {'interval': intervalSeconds});
  }

  static Future<void> stop() async {
    await _channel.invokeMethod('stop');
  }
}
