class AppConstants {
  static const String apiHost = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'timbre.sc3.com.ar',
  );

  static const String apiPath = '/api/app-tim-api.php';
}
