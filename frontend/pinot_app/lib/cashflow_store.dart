import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'sync_storage_stub.dart'
    if (dart.library.io) 'sync_storage_io.dart'
    if (dart.library.js_interop) 'sync_storage_web.dart';

enum TransactionType { income, expense }

enum AnalyticsPeriod { daily, weekly, monthly }

class PinotColors {
  static const Color primary = Color(0xFF2563EB);
  static const Color secondary = Color(0xFF0060AC);
  static const Color background = Color(0xFFF8FAFC);
  static const Color darkNavy = Color(0xFF0F172A);
  static const Color slateText = Color(0xFF6F778E);
  static const Color lightBlue = Color(0xFFE0F2FE);
  static const Color secondaryBlue = Color(0xFF60A5FA);
  static const Color outline = Color(0xFFBEC6E0);
  static const Color cardBorder = Color(0xFFE7EAF2);

  static const Color incomeGreen = Color(0xFF16A34A);
  static const Color incomeBg = Color(0xFFC5FFC9);
  static const Color incomeDark = Color(0xFF166534);

  static const Color expenseRed = Color(0xFFEF4444);
  static const Color expenseBg = Color(0xFFFFEDEB);
  static const Color expenseDark = Color(0xFF991B1B);

  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color warningBg = Color(0xFFFFEEDE);
  static const Color warningDark = Color(0xFF92400E);
}

class PinotCategory {
  final String id;
  final String name;
  final TransactionType type;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final bool isCustom;

  const PinotCategory({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    required this.bgColor,
    this.isCustom = false,
  });
}

class PinotTransaction {
  final String id;
  final String title;
  final int amountRp;
  final TransactionType type;
  final String categoryId;
  final DateTime date;
  final String paymentMethod;
  final String note;
  final bool isAutoScanned;

  const PinotTransaction({
    required this.id,
    required this.title,
    required this.amountRp,
    required this.type,
    required this.categoryId,
    required this.date,
    this.paymentMethod = 'QRIS',
    this.note = '',
    this.isAutoScanned = false,
  });

  PinotTransaction copyWith({
    String? id,
    String? title,
    int? amountRp,
    TransactionType? type,
    String? categoryId,
    DateTime? date,
    String? paymentMethod,
    String? note,
    bool? isAutoScanned,
  }) {
    return PinotTransaction(
      id: id ?? this.id,
      title: title ?? this.title,
      amountRp: amountRp ?? this.amountRp,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      date: date ?? this.date,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      note: note ?? this.note,
      isAutoScanned: isAutoScanned ?? this.isAutoScanned,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'amount_rp': amountRp,
      'type': type == TransactionType.income ? 'income' : 'expense',
      'category_id': categoryId,
      'date': date.toIso8601String(),
      'payment_method': paymentMethod,
      'note': note,
      'is_auto_scanned': isAutoScanned,
    };
  }

  factory PinotTransaction.fromJson(Map<String, dynamic> json) {
    return PinotTransaction(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      amountRp: (json['amount_rp'] as num?)?.toInt() ?? 0,
      type: json['type'] == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      categoryId: (json['category_id'] ?? 'dining').toString(),
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      paymentMethod: (json['payment_method'] ?? 'QRIS').toString(),
      note: (json['note'] ?? '').toString(),
      isAutoScanned: json['is_auto_scanned'] == true,
    );
  }
}

class CategorySpendingItem {
  final PinotCategory category;
  final int amountRp;
  final double percentage;

  const CategorySpendingItem({
    required this.category,
    required this.amountRp,
    required this.percentage,
  });
}

class TrendBarPoint {
  final String label;
  final String fullLabel;
  final int expenseRp;
  final int incomeRp;
  final bool isCurrent;

  const TrendBarPoint({
    required this.label,
    required this.fullLabel,
    required this.expenseRp,
    required this.incomeRp,
    this.isCurrent = false,
  });
}

String formatRupiah(
  int amount, {
  bool signed = false,
  TransactionType? type,
}) {
  final absVal = amount.abs();
  final digits = absVal.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final posFromEnd = digits.length - i;
    buffer.write(digits[i]);
    if (posFromEnd > 1 && posFromEnd % 3 == 1) {
      buffer.write('.');
    }
  }
  final core = 'Rp ${buffer.toString()}';
  if (type == TransactionType.income) {
    return '+$core';
  }
  if (type == TransactionType.expense) {
    return '-$core';
  }
  if (signed) {
    if (amount > 0) return '+$core';
    if (amount < 0) return '-$core';
  } else if (amount < 0) {
    return '-$core';
  }
  return core;
}

String formatCompactRupiah(int amount) {
  final absVal = amount.abs();
  if (absVal >= 1000000) {
    final jt = absVal / 1000000;
    final formatted = jt == jt.roundToDouble()
        ? jt.toInt().toString()
        : jt.toStringAsFixed(1);
    return 'Rp ${formatted}M';
  }
  if (absVal >= 1000) {
    final rb = (absVal / 1000).round();
    return 'Rp ${rb}k';
  }
  return 'Rp $absVal';
}

class CashFlowStore extends ChangeNotifier {
  CashFlowStore._internal() {
    _seedInitialData();
    unawaited(_restoreSnapshot());
  }

  static final CashFlowStore instance = CashFlowStore._internal();

  final PinotPersistenceAdapter _persistence = PinotPersistenceAdapter();

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  AnalyticsPeriod _analyticsPeriod = AnalyticsPeriod.weekly;
  int _monthlyBudgetRp = 2500000;
  String _userName = 'Nadia Kusuma';

  final List<PinotCategory> _categories = [
    const PinotCategory(
      id: 'dining',
      name: 'Dining',
      type: TransactionType.expense,
      icon: Icons.local_cafe_rounded,
      color: Color(0xFF2563EB),
      bgColor: Color(0xFFE0F2FE),
    ),
    const PinotCategory(
      id: 'transport',
      name: 'Transport',
      type: TransactionType.expense,
      icon: Icons.directions_transit_rounded,
      color: Color(0xFF0EA5E9),
      bgColor: Color(0xFFE0F2FE),
    ),
    const PinotCategory(
      id: 'shopping',
      name: 'Shopping',
      type: TransactionType.expense,
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFF8B5CF6),
      bgColor: Color(0xFFEDE9FE),
    ),
    const PinotCategory(
      id: 'bills',
      name: 'Bills & Utilities',
      type: TransactionType.expense,
      icon: Icons.bolt_rounded,
      color: Color(0xFFF59E0B),
      bgColor: Color(0xFFFFEEDE),
    ),
    const PinotCategory(
      id: 'entertainment',
      name: 'Lifestyle',
      type: TransactionType.expense,
      icon: Icons.movie_filter_rounded,
      color: Color(0xFFEC4899),
      bgColor: Color(0xFFFCE7F3),
    ),
    const PinotCategory(
      id: 'allowance',
      name: 'Allowance / Salary',
      type: TransactionType.income,
      icon: Icons.account_balance_wallet_rounded,
      color: Color(0xFF16A34A),
      bgColor: Color(0xFFC5FFC9),
    ),
    const PinotCategory(
      id: 'freelance',
      name: 'Freelance & Bonus',
      type: TransactionType.income,
      icon: Icons.work_outline_rounded,
      color: Color(0xFF0D9488),
      bgColor: Color(0xFFCCFBF1),
    ),
  ];

  final List<PinotTransaction> _transactions = [];

  DateTime get selectedMonth => _selectedMonth;
  AnalyticsPeriod get analyticsPeriod => _analyticsPeriod;
  int get monthlyBudgetRp => _monthlyBudgetRp;
  String get userName => _userName;
  List<PinotCategory> get categories => List.unmodifiable(_categories);

  List<PinotCategory> categoriesByType(TransactionType type) {
    return _categories.where((c) => c.type == type).toList();
  }

  PinotCategory getCategoryById(String id) {
    return _categories.firstWhere(
      (c) => c.id == id,
      orElse: () => _categories.first,
    );
  }

  void setUserName(String name) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      _userName = trimmed;
      _saveLocalSnapshot();
      notifyListeners();
    }
  }

  void setAnalyticsPeriod(AnalyticsPeriod period) {
    if (_analyticsPeriod != period) {
      _analyticsPeriod = period;
      notifyListeners();
    }
  }

  void shiftMonth(int deltaMonths) {
    _selectedMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + deltaMonths,
    );
    notifyListeners();
  }

  void setMonthlyBudget(int newLimitRp) {
    if (newLimitRp >= 0) {
      _monthlyBudgetRp = newLimitRp;
      _saveLocalSnapshot();
      unawaited(_persistence.syncBudgetToPythonApi(newLimitRp));
      notifyListeners();
    }
  }

  PinotCategory addCustomCategory({
    required String name,
    required TransactionType type,
    required Color color,
    required IconData icon,
  }) {
    final newCat = PinotCategory(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      type: type,
      icon: icon,
      color: color,
      bgColor: color.withValues(alpha: 0.14),
      isCustom: true,
    );
    _categories.add(newCat);
    notifyListeners();
    return newCat;
  }

  void addTransaction(PinotTransaction tx) {
    _transactions.insert(0, tx);
    _sortTransactions();
    _saveLocalSnapshot();
    unawaited(_persistence.syncTransactionToPythonApi(tx.toJson()));
    notifyListeners();
  }

  void updateTransaction(PinotTransaction updated) {
    final index = _transactions.indexWhere((t) => t.id == updated.id);
    if (index != -1) {
      _transactions[index] = updated;
      _sortTransactions();
      _saveLocalSnapshot();
      unawaited(
        _persistence.syncTransactionToPythonApi(
          updated.toJson(),
          isUpdate: true,
        ),
      );
      notifyListeners();
    }
  }

  void deleteTransaction(String id) {
    _transactions.removeWhere((t) => t.id == id);
    _saveLocalSnapshot();
    unawaited(_persistence.deleteFromPythonApi(id));
    notifyListeners();
  }

  Future<void> _restoreSnapshot() async {
    final raw = await _persistence.loadSnapshot();
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final savedBudget = (decoded['monthly_budget_rp'] as num?)?.toInt();
      final savedUser = decoded['user_name']?.toString();
      final items = decoded['transactions'] as List<dynamic>?;

      if (savedBudget != null && savedBudget >= 0) {
        _monthlyBudgetRp = savedBudget;
      }
      if (savedUser != null && savedUser.trim().isNotEmpty) {
        _userName = savedUser.trim();
      }
      if (items != null && items.isNotEmpty) {
        _transactions
          ..clear()
          ..addAll(
            items.map(
              (e) => PinotTransaction.fromJson(Map<String, dynamic>.from(e as Map)),
            ),
          );
        _sortTransactions();
      }
      notifyListeners();
    } catch (_) {}
  }

  void _saveLocalSnapshot() {
    final payload = jsonEncode({
      'user_name': _userName,
      'monthly_budget_rp': _monthlyBudgetRp,
      'transactions': _transactions.map((t) => t.toJson()).toList(),
    });
    unawaited(_persistence.saveSnapshot(payload));
  }

  void _sortTransactions() {
    _transactions.sort((a, b) => b.date.compareTo(a.date));
  }

  String get selectedMonthLabel {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[_selectedMonth.month - 1]} ${_selectedMonth.year}';
  }

  List<PinotTransaction> get allTransactions =>
      List.unmodifiable(_transactions);

  List<PinotTransaction> get monthlyTransactions {
    return _transactions.where((t) {
      return t.date.year == _selectedMonth.year &&
          t.date.month == _selectedMonth.month;
    }).toList();
  }

  int get totalBalanceRp {
    int total = 0;
    for (final tx in _transactions) {
      if (tx.type == TransactionType.income) {
        total += tx.amountRp;
      } else {
        total -= tx.amountRp;
      }
    }
    return total;
  }

  int get monthlyIncomeRp {
    return monthlyTransactions
        .where((t) => t.type == TransactionType.income)
        .fold(0, (sum, t) => sum + t.amountRp);
  }

  int get monthlyExpenseRp {
    return monthlyTransactions
        .where((t) => t.type == TransactionType.expense)
        .fold(0, (sum, t) => sum + t.amountRp);
  }

  int get netMonthlyCashFlowRp => monthlyIncomeRp - monthlyExpenseRp;

  double get budgetUsageRatio {
    if (_monthlyBudgetRp <= 0) return 0;
    return monthlyExpenseRp / _monthlyBudgetRp;
  }

  int get budgetUsagePercent => (budgetUsageRatio * 100).round();

  int get budgetRemainingRp => _monthlyBudgetRp - monthlyExpenseRp;

  bool get isBudgetWarning =>
      _monthlyBudgetRp > 0 && budgetUsagePercent >= 80 && budgetUsagePercent <= 100;

  bool get isOverBudget => _monthlyBudgetRp > 0 && budgetUsagePercent > 100;

  List<CategorySpendingItem> get categoryBreakdown {
    final totalExp = monthlyExpenseRp;
    if (totalExp <= 0) return [];

    final Map<String, int> totals = {};
    for (final tx in monthlyTransactions) {
      if (tx.type == TransactionType.expense) {
        totals[tx.categoryId] = (totals[tx.categoryId] ?? 0) + tx.amountRp;
      }
    }

    final items = totals.entries.map((entry) {
      final cat = getCategoryById(entry.key);
      final pct = (entry.value * 100.0) / totalExp;
      return CategorySpendingItem(
        category: cat,
        amountRp: entry.value,
        percentage: pct,
      );
    }).toList();

    items.sort((a, b) => b.amountRp.compareTo(a.amountRp));
    return items;
  }

  List<TrendBarPoint> get trendBars {
    final now = DateTime.now();
    final isCurrentSelectedMonth = _selectedMonth.year == now.year &&
        _selectedMonth.month == now.month;
    final anchorDay = isCurrentSelectedMonth
        ? now
        : DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);

    if (_analyticsPeriod == AnalyticsPeriod.daily) {
      // Last 7 days ending on anchorDay
      const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final List<TrendBarPoint> bars = [];
      for (int i = 6; i >= 0; i--) {
        final d = DateTime(anchorDay.year, anchorDay.month, anchorDay.day - i);
        int exp = 0;
        int inc = 0;
        for (final tx in _transactions) {
          if (tx.date.year == d.year &&
              tx.date.month == d.month &&
              tx.date.day == d.day) {
            if (tx.type == TransactionType.expense) {
              exp += tx.amountRp;
            } else {
              inc += tx.amountRp;
            }
          }
        }
        bars.add(
          TrendBarPoint(
            label: weekdayNames[d.weekday - 1],
            fullLabel: '${weekdayNames[d.weekday - 1]}, ${d.day}/${d.month}',
            expenseRp: exp,
            incomeRp: inc,
            isCurrent: i == 0,
          ),
        );
      }
      return bars;
    }

    if (_analyticsPeriod == AnalyticsPeriod.weekly) {
      // 4 weeks in selectedMonth
      final List<TrendBarPoint> weeks = [];
      final daysInMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
      final ranges = [
        [1, 7],
        [8, 14],
        [15, 21],
        [22, daysInMonth],
      ];
      for (int idx = 0; idx < ranges.length; idx++) {
        final startDay = ranges[idx][0];
        final endDay = ranges[idx][1];
        int exp = 0;
        int inc = 0;
        for (final tx in monthlyTransactions) {
          if (tx.date.day >= startDay && tx.date.day <= endDay) {
            if (tx.type == TransactionType.expense) {
              exp += tx.amountRp;
            } else {
              inc += tx.amountRp;
            }
          }
        }
        final isCurr = isCurrentSelectedMonth &&
            now.day >= startDay &&
            now.day <= endDay;
        weeks.add(
          TrendBarPoint(
            label: 'W${idx + 1}',
            fullLabel: 'Week ${idx + 1} ($startDay–$endDay $selectedMonthLabel)',
            expenseRp: exp,
            incomeRp: inc,
            isCurrent: isCurr || (!isCurrentSelectedMonth && idx == 3),
          ),
        );
      }
      return weeks;
    }

    // Monthly: last 6 months ending at selectedMonth
    const monthShort = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final List<TrendBarPoint> months = [];
    for (int i = 5; i >= 0; i--) {
      final mDate = DateTime(_selectedMonth.year, _selectedMonth.month - i);
      int exp = 0;
      int inc = 0;
      for (final tx in _transactions) {
        if (tx.date.year == mDate.year && tx.date.month == mDate.month) {
          if (tx.type == TransactionType.expense) {
            exp += tx.amountRp;
          } else {
            inc += tx.amountRp;
          }
        }
      }
      months.add(
        TrendBarPoint(
          label: monthShort[mDate.month - 1],
          fullLabel: '${monthShort[mDate.month - 1]} ${mDate.year}',
          expenseRp: exp,
          incomeRp: inc,
          isCurrent: i == 0,
        ),
      );
    }
    return months;
  }

  void _seedInitialData() {
    final now = DateTime.now();
    DateTime d(int dayOffset, [int hour = 12, int minute = 0]) {
      final base = now.subtract(Duration(days: dayOffset));
      return DateTime(base.year, base.month, base.day, hour, minute);
    }

    // Synthetic demo transactions (safe non-personal sample data)
    _transactions.addAll([
      PinotTransaction(
        id: 'tx_1',
        title: 'Kopi Kenangan',
        amountRp: 38000,
        type: TransactionType.expense,
        categoryId: 'dining',
        date: d(0, 9, 42),
        paymentMethod: 'QRIS',
        note: 'Iced Kopi Kenangan Mantan',
        isAutoScanned: true,
      ),
      PinotTransaction(
        id: 'tx_2',
        title: 'MRT Jakarta',
        amountRp: 14000,
        type: TransactionType.expense,
        categoryId: 'transport',
        date: d(0, 8, 15),
        paymentMethod: 'QRIS',
        note: 'Lebak Bulus - Bundaran HI',
      ),
      PinotTransaction(
        id: 'tx_3',
        title: 'Monthly Allowance',
        amountRp: 3500000,
        type: TransactionType.income,
        categoryId: 'allowance',
        date: d(1, 10, 0),
        paymentMethod: 'Bank Transfer',
        note: 'Monthly living allowance',
      ),
      PinotTransaction(
        id: 'tx_4',
        title: 'Superindo Groceries',
        amountRp: 245000,
        type: TransactionType.expense,
        categoryId: 'shopping',
        date: d(1, 19, 20),
        paymentMethod: 'QRIS',
        note: 'Weekly fruits, milk & snacks',
        isAutoScanned: true,
      ),
      PinotTransaction(
        id: 'tx_5',
        title: 'PLN Electricity & Wi-Fi',
        amountRp: 420000,
        type: TransactionType.expense,
        categoryId: 'bills',
        date: d(2, 14, 10),
        paymentMethod: 'E-Wallet',
        note: 'Prepaid electricity token + internet share',
      ),
      PinotTransaction(
        id: 'tx_6',
        title: 'UI Design Freelance',
        amountRp: 1250000,
        type: TransactionType.income,
        categoryId: 'freelance',
        date: d(3, 16, 45),
        paymentMethod: 'Bank Transfer',
        note: 'Landing page mockup project',
      ),
      PinotTransaction(
        id: 'tx_7',
        title: 'GrabFood Makan Siang',
        amountRp: 56000,
        type: TransactionType.expense,
        categoryId: 'dining',
        date: d(3, 12, 30),
        paymentMethod: 'E-Wallet',
        note: 'Lunch with study group',
      ),
      PinotTransaction(
        id: 'tx_8',
        title: 'Gramedia Campus Store',
        amountRp: 185000,
        type: TransactionType.expense,
        categoryId: 'shopping',
        date: d(5, 15, 0),
        paymentMethod: 'QRIS',
        note: 'Notebook & stationery',
      ),
      PinotTransaction(
        id: 'tx_9',
        title: 'Cinema XXI',
        amountRp: 65000,
        type: TransactionType.expense,
        categoryId: 'entertainment',
        date: d(6, 20, 0),
        paymentMethod: 'QRIS',
        note: 'Weekend movie ticket',
      ),
      // Previous month sample entries so Monthly chart & month switcher have rich history
      PinotTransaction(
        id: 'tx_10',
        title: 'November Allowance',
        amountRp: 3500000,
        type: TransactionType.income,
        categoryId: 'allowance',
        date: DateTime(now.year, now.month - 1, 2, 9, 0),
        paymentMethod: 'Bank Transfer',
      ),
      PinotTransaction(
        id: 'tx_11',
        title: 'Kost Utilities & Laundry',
        amountRp: 580000,
        type: TransactionType.expense,
        categoryId: 'bills',
        date: DateTime(now.year, now.month - 1, 10, 18, 0),
        paymentMethod: 'Bank Transfer',
      ),
      PinotTransaction(
        id: 'tx_12',
        title: 'Campus Canteen & Coffee',
        amountRp: 890000,
        type: TransactionType.expense,
        categoryId: 'dining',
        date: DateTime(now.year, now.month - 1, 18, 13, 0),
        paymentMethod: 'QRIS',
      ),
      PinotTransaction(
        id: 'tx_13',
        title: 'Commuter Line & Ride-hail',
        amountRp: 340000,
        type: TransactionType.expense,
        categoryId: 'transport',
        date: DateTime(now.year, now.month - 1, 24, 8, 30),
        paymentMethod: 'E-Wallet',
      ),
    ]);

    _sortTransactions();
  }
}
