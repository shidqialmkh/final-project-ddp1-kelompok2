/// Fallback no-op persistence adapter.
class PinotPersistenceAdapter {
  Future<String?> loadSnapshot() async => null;

  Future<void> saveSnapshot(String jsonPayload) async {}

  Future<void> syncTransactionToPythonApi(
    Map<String, dynamic> txJson, {
    bool isUpdate = false,
  }) async {}

  Future<void> deleteFromPythonApi(String id) async {}

  Future<void> syncBudgetToPythonApi(int limitRp) async {}
}
