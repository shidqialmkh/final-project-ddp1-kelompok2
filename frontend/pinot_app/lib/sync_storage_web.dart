import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window.localStorage.removeItem')
external void _jsRemoveItem(JSString key);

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
/// (`http://127.0.0.1:8050`) and holds the active session token in memory.
class PinotPersistenceAdapter {
  static const String baseUrl = 'http://127.0.0.1:8050';
  static const String _storageKey = 'pinot_kelompok2_cashflow_v1';
  String? _sessionToken;

  void setSessionToken(String? token) => _sessionToken = token;

  Future<void> clearSnapshot() async {
    try {
      _jsRemoveItem(_storageKey.toJS);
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
      final headers = JSObject();
      if (_sessionToken != null) {
        headers['Authorization'] = 'Bearer $_sessionToken'.toJS;
      }
      if (body != null) {
        headers['Content-Type'] = 'application/json'.toJS;
        opts['body'] = jsonEncode(body).toJS;
      }
      opts['headers'] = headers;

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
    return null;
  }

  Future<String?> requestPythonText(String path) async {
    try {
      final opts = JSObject();
      if (_sessionToken != null) {
        final headers = JSObject();
        headers['Authorization'] = 'Bearer $_sessionToken'.toJS;
        opts['headers'] = headers;
      }
      final res = await _jsFetch(
        '$baseUrl$path'.toJS,
        opts,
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
