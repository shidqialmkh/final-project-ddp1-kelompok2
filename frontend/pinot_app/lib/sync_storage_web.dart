import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window.localStorage.removeItem')
external void _jsRemoveItem(JSString key);

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url, [JSObject? options]);

@JS('document')
external JSObject get _jsDocument;

@JS('FileReader')
extension type _JSFileReader._(JSObject _) implements JSObject {
  external factory _JSFileReader();
}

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
    Duration timeout = const Duration(seconds: 2),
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
      ).toDart.timeout(timeout);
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
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final primaryResult = await _sendJsonRequest(
      baseUrl,
      method,
      path,
      body: body,
      timeout: timeout,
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

  Future<Map<String, String>?> pickReceiptFile() async {
    final completer = Completer<Map<String, String>?>();
    try {
      final input = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'input'.toJS,
      );
      input['type'] = 'file'.toJS;
      input['accept'] = 'image/*,application/pdf,.pdf'.toJS;

      input['onchange'] = ((JSAny? _) {
        if (completer.isCompleted) return;
        final files = input['files'] as JSObject?;
        final length = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
        if (files == null || length == 0) {
          completer.complete(null);
          return;
        }
        final file = files.callMethod<JSObject>('item'.toJS, 0.toJS);
        final fileName =
            (file['name'] as JSString?)?.toDart ?? 'receipt_upload.png';

        final reader = _JSFileReader();
        reader['onload'] = ((JSAny? _) {
          if (completer.isCompleted) return;
          final dataUrl = (reader['result'] as JSString?)?.toDart ?? '';
          final b64 = dataUrl.contains(',')
              ? dataUrl.split(',').last
              : dataUrl;
          completer.complete({'filename': fileName, 'base64': b64});
        }).toJS;
        reader['onerror'] = ((JSAny? _) {
          if (!completer.isCompleted) completer.complete(null);
        }).toJS;
        reader.callMethod<JSAny?>('readAsDataURL'.toJS, file);
      }).toJS;

      input['oncancel'] = ((JSAny? _) {
        if (!completer.isCompleted) completer.complete(null);
      }).toJS;

      input.callMethod<JSAny?>('click'.toJS);
      return await completer.future;
    } catch (_) {
      return null;
    }
  }
}
