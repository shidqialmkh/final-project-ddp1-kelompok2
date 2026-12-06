import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pinot_app/app_locale.dart';
import 'package:pinot_app/cashflow_store.dart';
import 'package:pinot_app/forgot_password.dart';
import 'package:pinot_app/main.dart';
import 'package:pinot_app/transaction_sheets.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    AppLocale.instance.setLanguage(PinotLanguage.en);
  });

  testWidgets('PINOT welcome screen renders branding and CTA', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PinotApp());

    expect(find.text('PINOT'), findsOneWidget);
    expect(find.text('QRIS Ready'), findsOneWidget);
    expect(find.text('Get Started  →'), findsOneWidget);
  });

  testWidgets(
    'ForgotPasswordPage explains recovery is unavailable without demo codes',
    (WidgetTester tester) async {
      AppLocale.instance.setLanguage(PinotLanguage.id);
      await tester.pumpWidget(const MaterialApp(home: ForgotPasswordPage()));

      expect(find.text('Pemulihan Kata Sandi'), findsOneWidget);
      expect(
        find.text('Pemulihan kata sandi mandiri belum tersedia.'),
        findsOneWidget,
      );
      expect(find.text('Kembali ke Halaman Masuk'), findsOneWidget);
      expect(find.text('Get Recovery Code'), findsNothing);
    },
  );

  testWidgets(
    'QRIS scanner sheet defaults auto-save off and offers manual entry on empty text',
    (WidgetTester tester) async {
      AppLocale.instance.setLanguage(PinotLanguage.id);
      final store = CashFlowStore.forTesting(PinotPersistenceAdapter());

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showQrisScannerSheet(context, store: store),
                child: const Text('Open Scanner'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Scanner'));
      await tester.pumpAndSettle();

      // Auto-save switch defaults to false so users review OCR results first.
      final switchWidget = tester.widget<Switch>(find.byType(Switch));
      expect(switchWidget.value, isFalse);

      // Tapping extract with empty text shows a clear error and Input Manual CTA.
      final extractBtn = find.text('Ekstrak Teks ke Form Draft');
      await tester.ensureVisible(extractBtn);
      await tester.tap(extractBtn);
      await tester.pumpAndSettle();

      expect(find.text('Input Manual'), findsOneWidget);

      // Tapping Input Manual opens the manual transaction form.
      await tester.ensureVisible(find.text('Input Manual'));
      await tester.tap(find.text('Input Manual'));
      await tester.pumpAndSettle();

      expect(find.text('Tambah Transaksi'), findsOneWidget);
    },
  );

  test('AppLocale formats Indonesian dates, compact Rupiah, and grades consistently', () {
    AppLocale.instance.setLanguage(PinotLanguage.id);
    expect(AppLocale.instance.formatDate(DateTime(2026, 12, 6)), '06 Des 2026');
    expect(formatCompactRupiah(2500000), 'Rp 2,5 jt');
    expect(formatCompactRupiah(38000), 'Rp 38 rb');
    expect(AppLocale.instance.healthGradeLabel('Excellent'), 'Sangat Baik');
    expect(AppLocale.instance.healthGradeLabel('Watchlist'), 'Perlu Perhatian');

    AppLocale.instance.setLanguage(PinotLanguage.en);
    expect(AppLocale.instance.formatDate(DateTime(2026, 12, 6)), '06 Dec 2026');
    expect(formatCompactRupiah(2500000), 'Rp 2.5M');
    expect(formatCompactRupiah(38000), 'Rp 38k');
  });

  testWidgets('transaction form text is readable in light and dark themes', (
    WidgetTester tester,
  ) async {
    final store = CashFlowStore.forTesting(PinotPersistenceAdapter());

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          themeMode: mode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: const ColorScheme.dark(),
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const ValueKey('open-transaction-form'),
                  onPressed: () =>
                      showTransactionFormSheet(context, store: store),
                  child: const Text('Open transaction form'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-transaction-form')));
      await tester.pumpAndSettle();

      final titleLabel = find.text('Merchant / Expense Title');
      final palette = PinotPalette.of(tester.element(titleLabel));
      final titleField = tester.widget<TextField>(find.byType(TextField).first);

      expect(titleField.style?.color, palette.textPrimary);
      expect(titleField.decoration?.fillColor, palette.nestedBg);
      expect(tester.widget<Text>(titleLabel).style?.color, palette.textPrimary);

      Navigator.of(tester.element(titleLabel)).pop();
      await tester.pumpAndSettle();
    }
  });
}
