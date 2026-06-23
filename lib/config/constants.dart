class AppConstants {
  static const String _rawHost = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'timbre3.com.ar/gestion',
  );

  static String get apiHost {
    final slashIndex = _rawHost.indexOf('/');
    if (slashIndex == -1) return _rawHost;
    return _rawHost.substring(0, slashIndex);
  }

  static String get apiPath {
    final slashIndex = _rawHost.indexOf('/');
    if (slashIndex == -1) return '/api/app-tim-api.php';
    final prefix = _rawHost.substring(slashIndex);
    return '$prefix/api/app-tim-api.php';
  }
}
