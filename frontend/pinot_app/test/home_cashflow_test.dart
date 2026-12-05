import 'package:flutter_test/flutter_test.dart';
import 'package:pinot_app/cashflow_store.dart';

void main() {
  test('formatRupiah formats positive, negative, and signed amounts cleanly', () {
    expect(formatRupiah(38000), 'Rp 38.000');
    expect(formatRupiah(2500000), 'Rp 2.500.000');
    expect(
      formatRupiah(38000, type: TransactionType.expense),
      '-Rp 38.000',
    );
    expect(
      formatRupiah(1250000, type: TransactionType.income),
      '+Rp 1.250.000',
    );
    expect(formatRupiah(-45000, signed: true), '-Rp 45.000');
  });

  test('CashFlowStore updates monthly totals and category breakdown on CRUD', () {
    final store = CashFlowStore.instance;
    final initialBalance = store.totalBalanceRp;
    final initialExpense = store.monthlyExpenseRp;

    final tx = PinotTransaction(
      id: 'test_tx_999',
      title: 'Test QRIS Lunch',
      amountRp: 50000,
      type: TransactionType.expense,
      categoryId: 'dining',
      date: DateTime.now(),
      paymentMethod: 'QRIS',
    );

    store.addTransaction(tx);
    expect(store.totalBalanceRp, initialBalance - 50000);
    expect(store.monthlyExpenseRp, initialExpense + 50000);
    expect(store.categoryBreakdown.isNotEmpty, isTrue);

    store.deleteTransaction('test_tx_999');
    expect(store.totalBalanceRp, initialBalance);
    expect(store.monthlyExpenseRp, initialExpense);
    expect(store.financialHealthScore, inInclusiveRange(0, 100));
    expect(store.projectedMonthlyExpenseRp, greaterThanOrEqualTo(0));
  });

  test('CashFlowStore computes cross-month recap and local CSV/Excel exports', () {
    final store = CashFlowStore.instance;
    final recap = store.crossMonthRecap;
    expect(recap.length, 6);
    expect(recap.last.isSelected, isTrue);

    final comp = store.monthOverMonthComparison;
    expect(comp.currentLabel, isNotEmpty);
    expect(comp.previousLabel, isNotEmpty);
    expect(comp.currentExpenseRp, store.monthlyExpenseRp);

    final csv = store.buildLocalCsvExport();
    expect(csv, contains('category_name'));
    expect(csv, contains('Kopi Kenangan'));

    final xmlExcel = store.buildLocalExcelXmlExport();
    expect(xmlExcel, contains('Worksheet ss:Name="Transactions"'));
    expect(xmlExcel, contains('Worksheet ss:Name="Monthly Recap"'));

    // Cannot navigate past the current calendar month
    final curr = store.currentCalendarMonth;
    store.selectMonth(curr.year, curr.month);
    expect(store.canGoToNextMonth, isFalse);
    store.shiftMonth(1);
    expect(store.selectedMonth, curr);
    store.selectMonth(curr.year + 1, 1);
    expect(store.selectedMonth, curr);
  });
}
