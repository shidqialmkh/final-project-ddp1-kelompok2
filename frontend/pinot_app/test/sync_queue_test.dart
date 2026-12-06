import 'package:flutter_test/flutter_test.dart';
import 'package:pinot_app/app_locale.dart';
import 'package:pinot_app/cashflow_store.dart';

class _RecordedRequest {
  final String method;
  final String path;
  final Map<String, dynamic>? body;

  const _RecordedRequest(this.method, this.path, this.body);
}

class _FakePersistenceAdapter extends PinotPersistenceAdapter {
  final Map<String, List<Map<String, dynamic>>> persistedQueues = {};
  final List<_RecordedRequest> sentRequests = [];
  bool online = false;
  PythonApiException? nextError;

  @override
  Future<List<Map<String, dynamic>>> loadPendingSyncOps(
    String accountKey,
  ) async {
    final list = persistedQueues[accountKey];
    if (list == null) return const [];
    return list.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  @override
  Future<void> savePendingSyncOps(
    String accountKey,
    List<Map<String, dynamic>> ops,
  ) async {
    if (ops.isEmpty) {
      persistedQueues.remove(accountKey);
    } else {
      persistedQueues[accountKey] = ops
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
  }

  @override
  Future<void> clearPendingSyncOps(String accountKey) async {
    persistedQueues.remove(accountKey);
  }

  @override
  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (nextError != null) {
      final err = nextError!;
      nextError = null;
      throw err;
    }
    if (!online) return null;

    if (method == 'GET' && path.startsWith('/api/bootstrap')) {
      return {
        'user_name': 'Nadia Demo',
        'monthly_budget_rp': 2500000,
        'alert_thresholds': [50, 75, 90, 100],
        'preferences': {
          'language': AppLocale.instance.isIndonesian ? 'id' : 'en',
          'theme_mode': 'system',
        },
        'savings_goals': <dynamic>[],
        'categories': <dynamic>[],
        'transactions': <dynamic>[],
      };
    }
    if (method == 'GET' && path.startsWith('/api/analytics')) {
      return <String, dynamic>{};
    }

    sentRequests.add(
      _RecordedRequest(
        method,
        path,
        body != null ? Map<String, dynamic>.from(body) : null,
      ),
    );
    return {'ok': true};
  }
}

void main() {
  setUp(() {
    AppLocale.instance.setLanguage(PinotLanguage.en);
  });

  test(
    'Pending sync operations persist across restart and flush in FIFO order',
    () async {
      final adapter = _FakePersistenceAdapter()..online = false;

      // Session 1: offline edits queued and persisted under account key.
      final store1 = CashFlowStore.forTesting(adapter);
      await store1.restorePendingSyncQueue('demo.sintetis@example.com');

      final tx1 = PinotTransaction(
        id: 'tx_fifo_1',
        title: 'Kopi Sintetis 1',
        amountRp: 25000,
        type: TransactionType.expense,
        categoryId: 'dining',
        date: DateTime(2026, 12, 6, 9, 0),
      );
      final tx2 = PinotTransaction(
        id: 'tx_fifo_2',
        title: 'MRT Sintetis 2',
        amountRp: 14000,
        type: TransactionType.expense,
        categoryId: 'transport',
        date: DateTime(2026, 12, 6, 10, 0),
      );

      store1.addTransaction(tx1);
      await Future<void>.delayed(Duration.zero);
      store1.addTransaction(tx2);
      await Future<void>.delayed(Duration.zero);
      store1.setMonthlyBudget(3000000);
      await Future<void>.delayed(Duration.zero);

      expect(store1.pendingSyncCount, 3);
      expect(store1.syncStatus, SyncStatus.pending);
      expect(store1.syncStatusLabel, 'Waiting to sync');
      expect(
        adapter.persistedQueues['demo.sintetis@example.com']?.length,
        3,
      );

      // Session 2: app reopened with a fresh store instance, server back online.
      adapter.online = true;
      final store2 = CashFlowStore.forTesting(adapter);
      final flushed = await store2.restorePendingSyncQueue(
        'demo.sintetis@example.com',
      );

      expect(flushed, isTrue);
      expect(store2.pendingSyncCount, 0);
      expect(store2.syncStatus, SyncStatus.synced);
      expect(store2.syncStatusLabel, 'Saved on server');
      expect(adapter.persistedQueues['demo.sintetis@example.com'], isNull);

      expect(adapter.sentRequests.length, 3);
      expect(adapter.sentRequests[0].method, 'POST');
      expect(adapter.sentRequests[0].path, '/api/transactions');
      expect(adapter.sentRequests[0].body?['id'], 'tx_fifo_1');
      expect(adapter.sentRequests[1].method, 'POST');
      expect(adapter.sentRequests[1].path, '/api/transactions');
      expect(adapter.sentRequests[1].body?['id'], 'tx_fifo_2');
      expect(adapter.sentRequests[2].method, 'POST');
      expect(adapter.sentRequests[2].path, '/api/budget');
      expect(adapter.sentRequests[2].body?['limit_rp'], 3000000);
    },
  );

  test(
    'Coalesces offline edits and cancels create+delete to prevent duplicates',
    () async {
      final adapter = _FakePersistenceAdapter()..online = false;
      final store = CashFlowStore.forTesting(adapter);
      await store.restorePendingSyncQueue('coalesce@example.com');

      final tx1 = PinotTransaction(
        id: 'tx_edit_me',
        title: 'Warung Sintetis',
        amountRp: 30000,
        type: TransactionType.expense,
        categoryId: 'dining',
        date: DateTime(2026, 12, 6, 12, 0),
      );
      store.addTransaction(tx1);
      await Future<void>.delayed(Duration.zero);

      // Edit before first POST ever synced -> should update queued POST in place.
      store.updateTransaction(tx1.copyWith(amountRp: 45000));
      await Future<void>.delayed(Duration.zero);

      // Add then delete another transaction while offline -> cancels out completely.
      final txTemp = PinotTransaction(
        id: 'tx_cancel_me',
        title: 'Batal Sintetis',
        amountRp: 12000,
        type: TransactionType.expense,
        categoryId: 'shopping',
        date: DateTime(2026, 12, 6, 13, 0),
      );
      store.addTransaction(txTemp);
      await Future<void>.delayed(Duration.zero);
      store.deleteTransaction('tx_cancel_me');
      await Future<void>.delayed(Duration.zero);

      expect(store.pendingSyncCount, 1);

      adapter.online = true;
      final ok = await store.retryPendingSync();
      expect(ok, isTrue);
      expect(adapter.sentRequests.length, 1);
      expect(adapter.sentRequests.first.method, 'POST');
      expect(adapter.sentRequests.first.path, '/api/transactions');
      expect(adapter.sentRequests.first.body?['id'], 'tx_edit_me');
      expect(adapter.sentRequests.first.body?['amount_rp'], 45000);
    },
  );

  test(
    'Server 4xx error marks op as failed without silently deleting user changes',
    () async {
      final adapter = _FakePersistenceAdapter()
        ..online = true
        ..nextError = const PythonApiException(
          'Session expired',
          statusCode: 401,
        );
      final store = CashFlowStore.forTesting(adapter);
      await store.restorePendingSyncQueue('fail@example.com');

      final tx = PinotTransaction(
        id: 'tx_auth_fail',
        title: 'Transaksi Sintetis',
        amountRp: 20000,
        type: TransactionType.expense,
        categoryId: 'dining',
        date: DateTime(2026, 12, 6, 14, 0),
      );
      store.addTransaction(tx);
      await Future<void>.delayed(Duration.zero);

      // Operation must stay in queue with failed status, never dropped silently.
      expect(store.pendingSyncCount, 1);
      expect(store.failedSyncCount, 1);
      expect(store.syncStatus, SyncStatus.failed);
      expect(store.syncStatusLabel, 'Failed to send');

      AppLocale.instance.setLanguage(PinotLanguage.id);
      expect(store.syncStatusLabel, 'Gagal dikirim');

      // Retry succeeds once error clears.
      final ok = await store.retryPendingSync();
      expect(ok, isTrue);
      expect(store.pendingSyncCount, 0);
      expect(store.failedSyncCount, 0);
      expect(store.syncStatus, SyncStatus.synced);
      expect(store.syncStatusLabel, 'Tersimpan di server');
      expect(adapter.sentRequests.length, 1);
    },
  );

  test(
    'Retry flushes restored legacy and current profile operations in FIFO order',
    () async {
      final adapter = _FakePersistenceAdapter()..online = true;
      adapter.persistedQueues['profile-queue-test'] = [
        {
          'op_id': 'legacy-thresholds',
          'method': 'POST',
          'path': '/api/profile',
          'body': {'alert_thresholds': [50, 75, 90, 100]},
          'status': 'failed',
          'created_at': '2026-12-01T10:00:00',
        },
        {
          'op_id': 'current-preferences',
          'method': 'PUT',
          'path': '/api/profile',
          'body': {
            'preferences': {'sound_enabled': false},
          },
          'status': 'failed',
          'created_at': '2026-12-02T10:00:00',
        },
        {
          'op_id': 'current-display-name',
          'method': 'PUT',
          'path': '/api/profile',
          'body': {'user_name': 'Test User'},
          'status': 'failed',
          'created_at': '2026-12-03T10:00:00',
        },
      ];

      final store = CashFlowStore.forTesting(adapter);
      await store.restorePendingSyncQueue('profile-queue-test');
      expect(store.pendingSyncCount, 3);
      expect(store.failedSyncCount, 3);

      final flushed = await store.retryPendingSync();

      expect(flushed, isTrue);
      expect(store.pendingSyncCount, 0);
      expect(adapter.persistedQueues['profile-queue-test'], isNull);
      expect(
        adapter.sentRequests
            .map((request) => '${request.method} ${request.path}')
            .toList(),
        [
          'POST /api/profile',
          'PUT /api/profile',
          'PUT /api/profile',
        ],
      );
    },
  );
}
