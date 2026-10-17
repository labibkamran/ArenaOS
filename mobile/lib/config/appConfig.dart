// Application constants: default server address, timeouts and sync cadence
class AppConfig {
  static const String defaultServerUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080');
  static const Duration requestTimeout = Duration(seconds: 8);
  static const Duration connectivityProbeInterval = Duration(seconds: 6);
  static const String currency = 'PKR';
}
