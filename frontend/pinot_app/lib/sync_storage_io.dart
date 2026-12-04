import 'dart:convert';
import 'dart:io';

/// Exception thrown when the Python backend returns a 4xx business/validation error.
class PythonApiException implements Exception {
  final String message;
  final int statusCode;

  const PythonApiException(this.message, {this.statusCode = 400});

  @override
  String toString() => message;
}

/// Desktop & Mobile adapter: communicates directly with the PINOT Python Engine
/// (`python3 backend/cashflow_api.py` on port 8050, with Flask auth fallback on 5001)
/// and keeps a local cache fallback.
class PinotPersistenceAdapter {
  static String get _host => Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
  static String get baseUrl => 'http://$_host:8050';
  static String get flaskAuthBaseUrl => 'http://$_host:5001';

  bool get _isRunningFlutterTest =>
      Platform.environment.containsKey('FLUTTER_TEST');

  File get _cacheFile =>
      File('${Directory.systemTemp.path}/pinot_kelompok2_cache.json');

  Future<String?> loadSnapshot() async {
    if (_isRunningFlutterTest) return null;
    try {
      final file = _cacheFile;
      if (await file.exists()) {
        return await file.readAsString();
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveSnapshot(String jsonPayload) async {
    if (_isRunningFlutterTest) return;
    try {
      await _cacheFile.writeAsString(jsonPayload, flush: true);
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _sendJsonRequest(
    String targetBaseUrl,
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 1200);
    try {
      final uri = Uri.parse('$targetBaseUrl$path');
      final req = await client.openUrl(method, uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (body != null) {
        req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(const Duration(seconds: 2));
      final rawText = await res.transform(utf8.decoder).join();
      final decoded = rawText.isNotEmpty
          ? jsonDecode(rawText) as Map<String, dynamic>
          : <String, dynamic>{};

      if (res.statusCode >= 400 && res.statusCode < 500) {
        throw PythonApiException(
          (decoded['error'] ?? decoded['message'] ?? 'Invalid request')
              .toString(),
          statusCode: res.statusCode,
        );
      }
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return decoded;
      }
      return null;
    } on PythonApiException {
      rethrow;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (_isRunningFlutterTest) return null;
    final primaryResult = await _sendJsonRequest(
      baseUrl,
      method,
      path,
      body: body,
    );
    if (primaryResult != null) {
      return primaryResult;
    }
    if (path == '/api/auth/login' || path == '/api/auth/register') {
      return _sendJsonRequest(flaskAuthBaseUrl, method, path, body: body);
    }
    return null;
  }

  Future<String?> requestPythonText(String path) async {
    if (_isRunningFlutterTest) return null;
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 1200);
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await client.getUrl(uri);
      final res = await req.close().timeout(const Duration(seconds: 2));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return await res.transform(utf8.decoder).join();
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
