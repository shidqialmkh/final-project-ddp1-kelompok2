import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinot_app/app_locale.dart';
import 'package:pinot_app/cashflow_store.dart';

class _Request {
  final String method;
  final String path;
  final Map<String, dynamic>? body;

  const _Request(this.method, this.path, this.body);
}

class _FakeAdapter extends PinotPersistenceAdapter {
  final List<_Request> sent = [];
  final List<String> clearedQueues = [];
  PythonApiException? nextError;
  bool online = true;

  @override
  Future<List<Map<String, dynamic>>> loadPendingSyncOps(
    String accountKey,
  ) async => const [];

  @override
  Future<void> savePendingSyncOps(
    String accountKey,
    List<Map<String, dynamic>> ops,
  ) async {}

  @override
  Future<void> clearPendingSyncOps(String accountKey) async {
    clearedQueues.add(accountKey);
  }

  @override
  Future<void> clearSnapshot() async {}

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
    if (method == 'GET') return <String, dynamic>{};
    sent.add(_Request(method, path, body));
    return {'ok': true};
  }
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late _FakeAdapter adapter;
  late CashFlowStore store;

  setUp(() {
    AppLocale.instance.setLanguage(PinotLanguage.en);
    adapter = _FakeAdapter();
    store = CashFlowStore.forTesting(adapter);
  });

  PinotCategory addCoffee() => store.addCustomCategory(
    name: 'Coffee',
    type: TransactionType.expense,
    color: Colors.brown,
    icon: Icons.local_cafe_rounded,
  );

  group('category management', () {
    test('renames a custom category and syncs a PUT', () async {
      final cat = addCoffee();
      await _settle();

      expect(store.renameCustomCategory(cat.id, '  Cafe  '), isNull);
      await _settle();

      expect(
        store.categories.firstWhere((c) => c.id == cat.id).name,
        'Cafe',
      );
      final put = adapter.sent.firstWhere((r) => r.method == 'PUT');
      expect(put.path, '/api/categories/${cat.id}');
      expect(put.body, {'name': 'Cafe'});
    });

    test('rejects empty, duplicate and built-in renames', () async {
      final cat = addCoffee();
      expect(store.renameCustomCategory(cat.id, '   '), isNotNull);
      expect(store.renameCustomCategory(cat.id, 'dining'), isNotNull);
      expect(store.renameCustomCategory('dining', 'Food'), isNotNull);
    });

    test('deleting a used category requires a same-type target', () async {
      final cat = addCoffee();
      store.addTransaction(
        PinotTransaction(
          id: 'tx_cafe_1',
          title: 'Latte',
          amountRp: 30000,
          type: TransactionType.expense,
          categoryId: cat.id,
          date: DateTime(2026, 12, 6, 9, 0),
        ),
      );
      await _settle();

      expect(store.transactionCountForCategory(cat.id), 1);
      expect(store.deleteCustomCategory(cat.id), isNotNull);
      expect(
        store.deleteCustomCategory(cat.id, moveToId: 'allowance'),
        isNotNull,
      );
      expect(store.categories.any((c) => c.id == cat.id), isTrue);

      expect(store.deleteCustomCategory(cat.id, moveToId: 'dining'), isNull);
      await _settle();

      expect(store.categories.any((c) => c.id == cat.id), isFalse);
      expect(
        store.allTransactions.firstWhere((t) => t.id == 'tx_cafe_1').categoryId,
        'dining',
      );
      final del = adapter.sent.firstWhere((r) => r.method == 'DELETE');
      expect(del.path, '/api/categories/${cat.id}?reassign_to=dining');
    });

    test('deleting an unused category needs no target', () async {
      final cat = addCoffee();
      await _settle();
      expect(store.deleteCustomCategory(cat.id), isNull);
      await _settle();
      final del = adapter.sent.firstWhere((r) => r.method == 'DELETE');
      expect(del.path, '/api/categories/${cat.id}');
    });

    test('built-in categories cannot be deleted', () {
      expect(store.deleteCustomCategory('dining', moveToId: 'transport'), isNotNull);
    });
  });

  group('account tools', () {
    test('change password sends both passwords and reports success', () async {
      final error = await store.changePasswordWithPython(
        currentPassword: 'oldpassword1',
        newPassword: 'newpassword1',
      );
      expect(error, isNull);
      expect(adapter.sent.single.path, '/api/auth/change-password');
      expect(adapter.sent.single.body, {
        'current_password': 'oldpassword1',
        'new_password': 'newpassword1',
      });
    });

    test('change password surfaces the server error message', () async {
      adapter.nextError = const PythonApiException(
        'Current password is incorrect.',
      );
      final error = await store.changePasswordWithPython(
        currentPassword: 'wrong',
        newPassword: 'newpassword1',
      );
      expect(error, 'Current password is incorrect.');
    });

    test('change password reports an unreachable server', () async {
      adapter.online = false;
      final error = await store.changePasswordWithPython(
        currentPassword: 'oldpassword1',
        newPassword: 'newpassword1',
      );
      expect(error, isNotNull);
    });

    test('delete account keeps local data when the password is wrong', () async {
      addCoffee();
      adapter.nextError = const PythonApiException('Password is incorrect.');
      final error = await store.deleteAccountWithPython(password: 'nope');
      expect(error, 'Password is incorrect.');
      expect(adapter.clearedQueues, isEmpty);
      expect(store.categories.any((c) => c.isCustom), isTrue);
    });

    test('delete account clears local state and the saved queue', () async {
      addCoffee();
      await _settle();
      adapter.sent.clear();

      final error = await store.deleteAccountWithPython(
        password: 'oldpassword1',
      );
      expect(error, isNull);
      expect(adapter.sent.single.path, '/api/auth/delete-account');
      expect(adapter.sent.single.body, {'password': 'oldpassword1'});
      expect(adapter.clearedQueues, isNotEmpty);
      expect(store.categories.any((c) => c.isCustom), isFalse);
      expect(store.userEmail, isEmpty);
    });
  });
}
