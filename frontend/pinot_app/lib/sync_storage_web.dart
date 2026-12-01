import 'dart:js_interop';

@JS('window.localStorage.getItem')
external JSString? _jsGetItem(JSString key);

@JS('window.localStorage.setItem')
external void _jsSetItem(JSString key, JSString value);

/// Browser Web adapter: persists transactions & budget in window.localStorage
/// so data survives page reloads without external pubspec dependencies.
class PinotPersistenceAdapter {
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

  Future<void> syncTransactionToPythonApi(
    Map<String, dynamic> txJson, {
    bool isUpdate = false,
  }) async {}

  Future<void> deleteFromPythonApi(String id) async {}

  Future<void> syncBudgetToPythonApi(int limitRp) async {}
}
