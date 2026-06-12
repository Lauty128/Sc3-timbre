import 'package:workmanager/workmanager.dart';
import 'package:geolocator/geolocator.dart';

import '../services/timbre.service.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await TimbreService.actualizarDistancia();

      return Future.value(true);
    } catch (e) {
      return Future.value(false);
    }
  });
}
