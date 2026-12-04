import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window.localStorage.getItem')
external JSString? _jsGetItem(JSString key);

@JS('window.localStorage.setItem')
external void _jsSetItem(JSString key, JSString value);

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url, [JSObject? options]);

/// Exception thrown when the Python backend returns a 4xx business/validation error.
class PythonApiException implements Exception {
  final String message;
  final int statusCode;

  const PythonApiException(this.message, {this.statusCode = 400});

  @override
  String toString() => message;
}

/// Browser Web adapter: communicates with the PINOT Python Engine over `fetch`
/// (`http://127.0.0.1:8050`) and keeps `window.localStorage` as offline cache.
class PinotPersistenceAdapter {
  static const String baseUrl = 'http://127.0.0.1:8050';
  static const String flaskAuthBaseUrl = 'http://127.0.0.1:5001';
  static const String _storageKey = 'pinot_kelompok2_cashflow_v1';

  Future<String?> loadSnapshot() async {
    try {
      final raw = _jsGetItem(_storageKey.toJS);
      return raw?.toDart;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSnapshot(String jsonPayload) async {
    try {
      _jsSetItem(_storageKey.toJS, jsonPayload.toJS);
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _sendJsonRequest(
    String targetBaseUrl,
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final opts = JSObject();
      opts['method'] = method.toJS;
      if (body != null) {
        final headers = JSObject();
        headers['Content-Type'] = 'application/json'.toJS;
        opts['headers'] = headers;
        opts['body'] = jsonEncode(body).toJS;
      }

      final res = await _jsFetch(
        '$targetBaseUrl$path'.toJS,
        opts,
      ).toDart.timeout(const Duration(seconds: 2));
      final status = (res['status'] as JSNumber).toDartInt;
      final textPromise = res.callMethod<JSPromise<JSString>>('text'.toJS);
      final rawText = (await textPromise.toDart).toDart;
      final decoded = rawText.isNotEmpty
          ? jsonDecode(rawText) as Map<String, dynamic>
          : <String, dynamic>{};

      if (status >= 400 && status < 500) {
        throw PythonApiException(
          (decoded['error'] ?? decoded['message'] ?? 'Invalid request')
              .toString(),
          statusCode: status,
        );
      }
      if (status >= 200 && status < 300) {
        return decoded;
      }
      return null;
    } on PythonApiException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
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
    try {
      final res = await _jsFetch(
        '$baseUrl$path'.toJS,
      ).toDart.timeout(const Duration(seconds: 2));
      final status = (res['status'] as JSNumber).toDartInt;
      if (status >= 200 && status < 300) {
        final textPromise = res.callMethod<JSPromise<JSString>>('text'.toJS);
        return (await textPromise.toDart).toDart;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
