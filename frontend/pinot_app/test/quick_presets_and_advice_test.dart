import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinot_app/app_locale.dart';
import 'package:pinot_app/cashflow_store.dart';
import 'package:pinot_app/home_page.dart';
import 'package:pinot_app/pinot_toast.dart';

class _InMemoryPresetPersistence extends PinotPersistenceAdapter {
  final Map<String, List<Map<String, dynamic>>> _quickPresetsByAccount = {};

  @override
  Future<List<Map<String, dynamic>>> loadQuickPresets(String accountKey) async {
    final saved = _quickPresetsByAccount[accountKey];
    if (saved == null) return const [];
    return saved.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  @override
  Future<void> saveQuickPresets(
    String accountKey,
    List<Map<String, dynamic>> presets,
  ) async {
    _quickPresetsByAccount[accountKey] = presets
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<void> clearQuickPresets(String accountKey) async {
    _quickPresetsByAccount.remove(accountKey);
  }
}

void main() {
  setUp(() {
    AppLocale.instance.setLanguage(PinotLanguage.en);
    dismissPinotToast();
  });

  tearDown(() {
    dismissPinotToast();
  });

  _registerSyncBannerRegressionTest();

  test('custom 1-tap quick presets persist across store instances', () async {
    final persistence = _InMemoryPresetPersistence();
    final store = CashFlowStore.forTesting(persistence, seedInitialData: true);

    expect(store.hasCustomQuickPresets, isFalse);
    expect(store.quickPresets.length, 5);

    const custom = PinotQuickPreset(
      id: 'qp_latte',
      title: 'Iced Latte',
      amountRp: 32000,
      categoryId: 'dining',
      type: TransactionType.expense,
      paymentMethod: 'E-Wallet',
      iconKey: 'coffee',
      note: 'Morning caffeine',
    );
    await store.addQuickPreset(custom);
    expect(store.hasCustomQuickPresets, isTrue);
    expect(store.quickPresets.any((p) => p.id == 'qp_latte'), isTrue);

    // Update price and category
    await store.updateQuickPreset(
      custom.copyWith(amountRp: 36000, categoryId: 'shopping'),
    );

    // Reload into a brand new store using the same persistence adapter
    final reloadedStore = CashFlowStore.forTesting(
      persistence,
      seedInitialData: true,
    );
    await reloadedStore.loadQuickPresets();
    final restored = reloadedStore.quickPresets.firstWhere(
      (p) => p.id == 'qp_latte',
    );
    expect(restored.title, 'Iced Latte');
    expect(restored.amountRp, 36000);
    expect(restored.categoryId, 'shopping');
    expect(restored.paymentMethod, 'E-Wallet');

    // Delete and reset back to defaults
    await reloadedStore.deleteQuickPreset('qp_latte');
    expect(reloadedStore.quickPresets.any((p) => p.id == 'qp_latte'), isFalse);

    await reloadedStore.resetQuickPresetsToDefault();
    expect(reloadedStore.hasCustomQuickPresets, isFalse);
    expect(reloadedStore.quickPresets.length, 5);
  });

  testWidgets(
    'HomePage Smart Advice pill switches to Analytics and scrolls smoothly',
    (tester) async {
      tester.view.physicalSize = const Size(900, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final persistence = _InMemoryPresetPersistence();
      final store = CashFlowStore.forTesting(
        persistence,
        seedInitialData: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(store: store, onOpenCashFlow: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final scrollable = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView).first,
      );
      final initialOffset = scrollable.controller!.offset;
      expect(initialOffset, 0.0);

      // Tap SMART ADVICE floating pill
      await tester.tap(find.text('SMART ADVICE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Analytics header and Advice jump button are visible, and page scrolled down
      expect(find.text('Spending Analytics'), findsOneWidget);
      expect(find.text('Advice'), findsOneWidget);
      expect(scrollable.controller!.offset, greaterThan(0.0));

      // Drain highlight timer cleanly
      await tester.pump(const Duration(milliseconds: 1800));
    },
  );

  testWidgets(
    'Custom 1-tap preset can be created via sheet, tapped to log, and shows modern toast',
    (tester) async {
      tester.view.physicalSize = const Size(600, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final persistence = _InMemoryPresetPersistence();
      final store = CashFlowStore.forTesting(
        persistence,
        seedInitialData: true,
      );
      final initialTxCount = store.allTransactions.length;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(store: store, onOpenCashFlow: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Open Customize manager sheet
      await tester.tap(find.text('Customize'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Customize 1-Tap Quick Log'), findsOneWidget);

      // Open Add Preset editor
      await tester.tap(find.text('Add Preset'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('New 1-Tap Preset'), findsOneWidget);

      // Fill label & price
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Matcha');
      await tester.enterText(fields.at(1), '28000');
      await tester.pump();

      // Save preset
      final saveBtn = find.text('Save Preset');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(store.quickPresets.any((p) => p.title == 'Matcha'), isTrue);

      // Close manager sheet
      await tester.tap(find.byTooltip('Close').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Scroll horizontal preset list if needed and tap the saved preset
      await tester.scrollUntilVisible(
        find.text('Matcha'),
        150,
        scrollable: find.byType(Scrollable).at(1),
      );
      await tester.pump();
      await tester.tap(find.text('Matcha'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(store.allTransactions.length, initialTxCount + 1);
      expect(
        store.allTransactions.any(
          (t) => t.title == 'Matcha' && t.amountRp == 28000,
        ),
        isTrue,
      );
      expect(find.text('Logged Matcha'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Tap Undo on the modern toast
      await tester.tap(find.text('Undo'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.allTransactions.length, initialTxCount);

      dismissPinotToast();
      await tester.pump(const Duration(milliseconds: 100));
    },
  );
}


class _DelayedOnlinePersistence extends _InMemoryPresetPersistence {
  Completer<Map<String, dynamic>?>? pendingCompleter;

  @override
  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 2),
  }) {
    if (pendingCompleter != null) {
      return pendingCompleter!.future;
    }
    return Future.value({'ok': true});
  }
}

void _registerSyncBannerRegressionTest() {
  test(
    'hasSyncIssue stays false during normal in-flight save so top banner never flashes',
    () async {
      final persistence = _DelayedOnlinePersistence();
      final completer = Completer<Map<String, dynamic>?>();
      persistence.pendingCompleter = completer;

      final store = CashFlowStore.forTesting(
        persistence,
        seedInitialData: false,
      );

      final issueStatesSeen = <bool>[];
      store.addListener(() {
        issueStatesSeen.add(store.hasSyncIssue);
      });

      store.addTransaction(
        PinotTransaction(
          id: 'tx_inflight_1',
          title: 'Kopi',
          amountRp: 25000,
          type: TransactionType.expense,
          categoryId: 'dining',
          date: DateTime.now(),
          paymentMethod: 'QRIS',
        ),
      );

      // While HTTP save is in flight: syncing is true, but NO sync issue banner!
      expect(store.isSyncing, isTrue);
      expect(store.hasSyncIssue, isFalse);
      expect(issueStatesSeen.contains(true), isFalse);

      // Complete the server request cleanly
      persistence.pendingCompleter = null;
      completer.complete({'ok': true});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(store.isSyncing, isFalse);
      expect(store.pendingSyncCount, 0);
      expect(store.hasSyncIssue, isFalse);
      expect(issueStatesSeen.contains(true), isFalse);
    },
  );
}
