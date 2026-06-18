class AppConstants {
  static const String apiHost = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'timbre3.com.ar/gestion',
  );

  static const String apiPath = '/api/app-tim-api.php';
}
