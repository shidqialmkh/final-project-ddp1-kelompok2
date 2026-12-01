import 'dart:convert';
import 'dart:io';

/// Desktop & Mobile adapter: caches snapshot locally and syncs with Python API
/// (`python3 backend/cashflow_api.py` on port 8050) when running.
class PinotPersistenceAdapter {
  static const String _baseUrl = 'http://127.0.0.1:8050';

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

  Future<void> syncTransactionToPythonApi(
    Map<String, dynamic> txJson, {
    bool isUpdate = false,
  }) async {
    if (_isRunningFlutterTest) return;
    final id = txJson['id'];
    final path = isUpdate ? '/api/transactions/$id' : '/api/transactions';
    await _sendJson(isUpdate ? 'PUT' : 'POST', path, txJson);
  }

  Future<void> deleteFromPythonApi(String id) async {
    if (_isRunningFlutterTest) return;
    await _sendJson('DELETE', '/api/transactions/$id', null);
  }

  Future<void> syncBudgetToPythonApi(int limitRp) async {
    if (_isRunningFlutterTest) return;
    await _sendJson('POST', '/api/budget', {'limit_rp': limitRp});
  }

  Future<void> _sendJson(
    String method,
    String path,
    Map<String, dynamic>? body,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 900);
    try {
      final uri = Uri.parse('$_baseUrl$path');
      final req = await client.openUrl(method, uri);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      if (body != null) {
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close();
      await res.drain<void>();
    } catch (_) {
      // Silently ignore when Python server is offline; local cache remains intact.
    } finally {
      client.close(force: true);
    }
  }
}
