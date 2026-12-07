import 'dart:typed_data';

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

  void setSessionToken(String? token) {}

  Future<void> clearSnapshot() async {}

  Future<List<Map<String, dynamic>>> loadPendingSyncOps(
    String accountKey,
  ) async => const [];

  Future<void> savePendingSyncOps(
    String accountKey,
    List<Map<String, dynamic>> ops,
  ) async {}

  Future<void> clearPendingSyncOps(String accountKey) async {}

  Future<List<Map<String, dynamic>>> loadQuickPresets(
    String accountKey,
  ) async => const [];

  Future<void> saveQuickPresets(
    String accountKey,
    List<Map<String, dynamic>> presets,
  ) async {}

  Future<void> clearQuickPresets(String accountKey) async {}

  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 2),
  }) async => null;

  Future<String?> requestPythonText(String path) async => null;

  Future<Uint8List?> requestPythonBytes(String path) async => null;

  Future<String?> saveExportFile({
    required String filename,
    required Uint8List bytes,
    required String mimeType,
  }) async => null;

  Future<Map<String, String>?> pickReceiptFile() async => null;

  Future<Map<String, String>?> captureReceiptCamera() async => null;

  void playFeedbackSound(String kind) {}
}
