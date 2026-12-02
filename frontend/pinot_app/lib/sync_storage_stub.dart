/// Exception thrown when the Python backend returns a 4xx business/validation error.
class PythonApiException implements Exception {
  final String message;
  final int statusCode;

  const PythonApiException(this.message, {this.statusCode = 400});

  @override
  String toString() => message;
}

/// Fallback no-op persistence adapter.
class PinotPersistenceAdapter {
  static const String baseUrl = 'http://127.0.0.1:8050';

  Future<String?> loadSnapshot() async => null;

  Future<void> saveSnapshot(String jsonPayload) async {}

  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async => null;

  Future<String?> requestPythonText(String path) async => null;
}
