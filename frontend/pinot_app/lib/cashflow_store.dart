import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'app_locale.dart';
import 'sync_storage_stub.dart'
    if (dart.library.io) 'sync_storage_io.dart'
    if (dart.library.js_interop) 'sync_storage_web.dart';

export 'sync_storage_stub.dart'
    if (dart.library.io) 'sync_storage_io.dart'
    if (dart.library.js_interop) 'sync_storage_web.dart'
    show PinotPersistenceAdapter, PythonApiException;

enum TransactionType { income, expense }

enum AnalyticsPeriod { daily, weekly, monthly }

enum SyncStatus { synced, syncing, pending, failed }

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

/// Material Design 3 adaptive surface & desaturated accent palette for PINOT.
/// Avoids pure `#000000` / `#FFFFFF`, uses surface brightness for elevation
/// (`#121212` -> `#1E1E1E` -> `#262626` -> `#2C2C2C`), and softens accent
/// saturation in Dark Mode for comfortable long-session reading.
class PinotPalette {
  final bool isDark;
  final Color scaffoldBg;
  final Color cardBg;
  final Color nestedBg;
  final Color modalBg;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color accentSoftBg;
  final Color income;
  final Color incomeSoftBg;
  final Color expense;
  final Color expenseSoftBg;
  final Color warning;
  final Color warningSoftBg;

  const PinotPalette({
    required this.isDark,
    required this.scaffoldBg,
    required this.cardBg,
    required this.nestedBg,
    required this.modalBg,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentSoftBg,
    required this.income,
    required this.incomeSoftBg,
    required this.expense,
    required this.expenseSoftBg,
    required this.warning,
    required this.warningSoftBg,
  });

  static const PinotPalette light = PinotPalette(
    isDark: false,
    scaffoldBg: PinotColors.background,
    cardBg: Colors.white,
    nestedBg: Color(0xFFF8FAFC),
    modalBg: Colors.white,
    border: PinotColors.cardBorder,
    textPrimary: PinotColors.darkNavy,
    textSecondary: PinotColors.slateText,
    accent: PinotColors.primary,
    accentSoftBg: PinotColors.lightBlue,
    income: PinotColors.incomeGreen,
    incomeSoftBg: PinotColors.incomeBg,
    expense: PinotColors.expenseRed,
    expenseSoftBg: PinotColors.expenseBg,
    warning: PinotColors.warningAmber,
    warningSoftBg: PinotColors.warningBg,
  );

  static const PinotPalette dark = PinotPalette(
    isDark: true,
    scaffoldBg: Color(0xFF121212),
    cardBg: Color(0xFF1E1E1E),
    nestedBg: Color(0xFF262626),
    modalBg: Color(0xFF2C2C2C),
    border: Color(0xFF333333),
    textPrimary: Color(0xFFE0E0E0),
    textSecondary: Color(0xFF9E9E9E),
    accent: Color(0xFF7AA7F7),
    accentSoftBg: Color(0xFF233044),
    income: Color(0xFF6EE7B7),
    incomeSoftBg: Color(0xFF1B3329),
    expense: Color(0xFFFCA5A5),
    expenseSoftBg: Color(0xFF382022),
    warning: Color(0xFFFCD34D),
    warningSoftBg: Color(0xFF362C1A),
  );

  static PinotPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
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
      date:
          DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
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

  factory TrendBarPoint.fromJson(Map<String, dynamic> json) {
    return TrendBarPoint(
      label: (json['label'] ?? '').toString(),
      fullLabel: (json['full_label'] ?? '').toString(),
      expenseRp: (json['expense_rp'] as num?)?.toInt() ?? 0,
      incomeRp: (json['income_rp'] as num?)?.toInt() ?? 0,
      isCurrent: json['is_current'] == true,
    );
  }
}

class MonthlyRecapPoint {
  final int year;
  final int month;
  final String label;
  final String fullLabel;
  final int incomeRp;
  final int expenseRp;
  final int netCashFlowRp;
  final int savingsRatePercent;
  final int transactionCount;
  final bool isSelected;

  const MonthlyRecapPoint({
    required this.year,
    required this.month,
    required this.label,
    required this.fullLabel,
    required this.incomeRp,
    required this.expenseRp,
    required this.netCashFlowRp,
    required this.savingsRatePercent,
    required this.transactionCount,
    this.isSelected = false,
  });

  factory MonthlyRecapPoint.fromJson(Map<String, dynamic> json) {
    return MonthlyRecapPoint(
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
      label: (json['label'] ?? '').toString(),
      fullLabel: (json['full_label'] ?? '').toString(),
      incomeRp: (json['income_rp'] as num?)?.toInt() ?? 0,
      expenseRp: (json['expense_rp'] as num?)?.toInt() ?? 0,
      netCashFlowRp: (json['net_cashflow_rp'] as num?)?.toInt() ?? 0,
      savingsRatePercent: (json['savings_rate_percent'] as num?)?.toInt() ?? 0,
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
      isSelected: json['is_selected'] == true,
    );
  }
}

class MonthComparisonSummary {
  final String currentLabel;
  final String previousLabel;
  final int currentIncomeRp;
  final int previousIncomeRp;
  final int incomeDeltaRp;
  final double? incomeDeltaPercent;
  final int currentExpenseRp;
  final int previousExpenseRp;
  final int expenseDeltaRp;
  final double? expenseDeltaPercent;
  final int currentNetRp;
  final int previousNetRp;
  final int netDeltaRp;

  const MonthComparisonSummary({
    required this.currentLabel,
    required this.previousLabel,
    required this.currentIncomeRp,
    required this.previousIncomeRp,
    required this.incomeDeltaRp,
    required this.incomeDeltaPercent,
    required this.currentExpenseRp,
    required this.previousExpenseRp,
    required this.expenseDeltaRp,
    required this.expenseDeltaPercent,
    required this.currentNetRp,
    required this.previousNetRp,
    required this.netDeltaRp,
  });

  factory MonthComparisonSummary.fromJson(Map<String, dynamic> json) {
    return MonthComparisonSummary(
      currentLabel: (json['current_label'] ?? '').toString(),
      previousLabel: (json['previous_label'] ?? '').toString(),
      currentIncomeRp: (json['current_income_rp'] as num?)?.toInt() ?? 0,
      previousIncomeRp: (json['previous_income_rp'] as num?)?.toInt() ?? 0,
      incomeDeltaRp: (json['income_delta_rp'] as num?)?.toInt() ?? 0,
      incomeDeltaPercent: (json['income_delta_percent'] as num?)?.toDouble(),
      currentExpenseRp: (json['current_expense_rp'] as num?)?.toInt() ?? 0,
      previousExpenseRp: (json['previous_expense_rp'] as num?)?.toInt() ?? 0,
      expenseDeltaRp: (json['expense_delta_rp'] as num?)?.toInt() ?? 0,
      expenseDeltaPercent: (json['expense_delta_percent'] as num?)?.toDouble(),
      currentNetRp: (json['current_net_rp'] as num?)?.toInt() ?? 0,
      previousNetRp: (json['previous_net_rp'] as num?)?.toInt() ?? 0,
      netDeltaRp: (json['net_delta_rp'] as num?)?.toInt() ?? 0,
    );
  }
}

class PinotSavingsGoal {
  final String id;
  final String title;
  final int targetRp;
  final int savedRp;
  final Color color;
  final IconData icon;

  const PinotSavingsGoal({
    required this.id,
    required this.title,
    required this.targetRp,
    required this.savedRp,
    required this.color,
    required this.icon,
  });

  double get progress =>
      targetRp <= 0 ? 0.0 : (savedRp / targetRp).clamp(0.0, 1.0);
  int get percent => targetRp <= 0 ? 0 : ((savedRp * 100) / targetRp).round();
  bool get isCompleted => targetRp > 0 && savedRp >= targetRp;

  PinotSavingsGoal copyWith({
    String? title,
    int? targetRp,
    int? savedRp,
    Color? color,
    IconData? icon,
  }) {
    return PinotSavingsGoal(
      id: id,
      title: title ?? this.title,
      targetRp: targetRp ?? this.targetRp,
      savedRp: savedRp ?? this.savedRp,
      color: color ?? this.color,
      icon: icon ?? this.icon,
    );
  }
}

class BudgetAlertNotification {
  final String id;
  final int thresholdPercent;
  final int usagePercent;
  final int spentRp;
  final int limitRp;
  final String monthLabel;
  final DateTime createdAt;
  final bool isRead;

  const BudgetAlertNotification({
    required this.id,
    required this.thresholdPercent,
    required this.usagePercent,
    required this.spentRp,
    required this.limitRp,
    required this.monthLabel,
    required this.createdAt,
    this.isRead = false,
  });

  BudgetAlertNotification copyWith({bool? isRead}) {
    return BudgetAlertNotification(
      id: id,
      thresholdPercent: thresholdPercent,
      usagePercent: usagePercent,
      spentRp: spentRp,
      limitRp: limitRp,
      monthLabel: monthLabel,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }
}

class PinotQuickPreset {
  final String id;
  final String title;
  final int amountRp;
  final String categoryId;
  final TransactionType type;
  final String paymentMethod;
  final String iconKey;
  final String note;

  const PinotQuickPreset({
    required this.id,
    required this.title,
    required this.amountRp,
    required this.categoryId,
    this.type = TransactionType.expense,
    this.paymentMethod = 'QRIS',
    this.iconKey = 'coffee',
    this.note = '',
  });

  static const Map<String, IconData> iconOptions = {
    'coffee': Icons.coffee_rounded,
    'restaurant': Icons.restaurant_rounded,
    'transit': Icons.directions_transit_rounded,
    'parking': Icons.local_parking_rounded,
    'snack': Icons.bakery_dining_rounded,
    'groceries': Icons.local_grocery_store_rounded,
    'shopping': Icons.shopping_bag_rounded,
    'bills': Icons.receipt_long_rounded,
    'health': Icons.medical_services_rounded,
    'entertainment': Icons.movie_rounded,
    'wallet': Icons.account_balance_wallet_rounded,
    'work': Icons.work_rounded,
  };

  IconData get icon => iconOptions[iconKey] ?? Icons.bolt_rounded;

  PinotQuickPreset copyWith({
    String? id,
    String? title,
    int? amountRp,
    String? categoryId,
    TransactionType? type,
    String? paymentMethod,
    String? iconKey,
    String? note,
  }) {
    return PinotQuickPreset(
      id: id ?? this.id,
      title: title ?? this.title,
      amountRp: amountRp ?? this.amountRp,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      iconKey: iconKey ?? this.iconKey,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'amount_rp': amountRp,
    'category_id': categoryId,
    'type': type == TransactionType.income ? 'income' : 'expense',
    'payment_method': paymentMethod,
    'icon_key': iconKey,
    'note': note,
  };

  factory PinotQuickPreset.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] ?? 'expense').toString().toLowerCase();
    final rawAmount = (json['amount_rp'] as num?)?.toInt() ?? 0;
    final rawTitle = (json['title'] ?? '').toString().trim();
    final rawCategory = (json['category_id'] ?? 'dining').toString().trim();
    final rawMethod = (json['payment_method'] ?? 'QRIS').toString().trim();
    final rawIcon = (json['icon_key'] ?? 'coffee').toString().trim();
    final rawId = (json['id'] ?? '').toString().trim();
    return PinotQuickPreset(
      id: rawId.isEmpty ? 'qp_${DateTime.now().microsecondsSinceEpoch}' : rawId,
      title: rawTitle.isEmpty ? 'Preset' : rawTitle,
      amountRp: rawAmount < 0 ? 0 : rawAmount,
      categoryId: rawCategory.isEmpty ? 'dining' : rawCategory,
      type: rawType == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      paymentMethod: rawMethod.isEmpty ? 'QRIS' : rawMethod,
      iconKey: iconOptions.containsKey(rawIcon) ? rawIcon : 'coffee',
      note: (json['note'] ?? '').toString().trim(),
    );
  }
}

String formatRupiah(int amount, {bool signed = false, TransactionType? type}) {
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
  final isId = AppLocale.instance.isIndonesian;
  if (absVal >= 1000000) {
    final jt = absVal / 1000000;
    final formatted = jt == jt.roundToDouble()
        ? jt.toInt().toString()
        : (isId
              ? jt.toStringAsFixed(1).replaceAll('.', ',')
              : jt.toStringAsFixed(1));
    return isId ? 'Rp $formatted jt' : 'Rp ${formatted}M';
  }
  if (absVal >= 1000) {
    final rb = (absVal / 1000).round();
    return isId ? 'Rp $rb rb' : 'Rp ${rb}k';
  }
  return 'Rp $absVal';
}

Color _parseHexColor(String hex, {Color fallback = PinotColors.primary}) {
  final cleaned = hex.replaceAll('#', '').trim();
  if (cleaned.length == 6) {
    final parsed = int.tryParse('FF$cleaned', radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return fallback;
}

String _colorToHex(Color color) {
  final r = (color.r * 255.0)
      .round()
      .clamp(0, 255)
      .toRadixString(16)
      .padLeft(2, '0');
  final g = (color.g * 255.0)
      .round()
      .clamp(0, 255)
      .toRadixString(16)
      .padLeft(2, '0');
  final b = (color.b * 255.0)
      .round()
      .clamp(0, 255)
      .toRadixString(16)
      .padLeft(2, '0');
  return '#${(r + g + b).toUpperCase()}';
}

class _PendingSyncOp {
  final String opId;
  final String method;
  final String path;
  final Map<String, dynamic>? body;
  final bool refreshAnalytics;
  final String status; // 'pending' | 'failed'
  final String? errorMessage;
  final String createdAt;

  const _PendingSyncOp({
    required this.opId,
    required this.method,
    required this.path,
    this.body,
    this.refreshAnalytics = false,
    this.status = 'pending',
    this.errorMessage,
    required this.createdAt,
  });

  bool get isFailed => status == 'failed';

  _PendingSyncOp copyWith({
    String? method,
    String? path,
    Map<String, dynamic>? body,
    bool? refreshAnalytics,
    String? status,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return _PendingSyncOp(
      opId: opId,
      method: method ?? this.method,
      path: path ?? this.path,
      body: body ?? this.body,
      refreshAnalytics: refreshAnalytics ?? this.refreshAnalytics,
      status: status ?? this.status,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'op_id': opId,
      'method': method,
      'path': path,
      if (body != null) 'body': body,
      'refresh_analytics': refreshAnalytics,
      'status': status,
      if (errorMessage != null) 'error_message': errorMessage,
      'created_at': createdAt,
    };
  }

  factory _PendingSyncOp.fromJson(Map<String, dynamic> json) {
    final rawBody = json['body'];
    return _PendingSyncOp(
      opId:
          (json['op_id'] ??
                  'op_${DateTime.now().microsecondsSinceEpoch}_${json['path']}')
              .toString(),
      method: (json['method'] ?? 'POST').toString().toUpperCase(),
      path: (json['path'] ?? '').toString(),
      body: rawBody is Map ? Map<String, dynamic>.from(rawBody) : null,
      refreshAnalytics: json['refresh_analytics'] == true,
      status: json['status'] == 'failed' ? 'failed' : 'pending',
      errorMessage: json['error_message']?.toString(),
      createdAt: (json['created_at'] ?? DateTime.now().toIso8601String())
          .toString(),
    );
  }
}

class CashFlowStore extends ChangeNotifier {
  CashFlowStore._internal({
    PinotPersistenceAdapter? persistence,
    bool seedInitialData = true,
  }) : _persistence = persistence ?? PinotPersistenceAdapter() {
    if (seedInitialData) {
      _seedInitialData();
    }
    unawaited(_persistence.clearSnapshot());
    unawaited(loadQuickPresets());
  }

  @visibleForTesting
  factory CashFlowStore.forTesting(
    PinotPersistenceAdapter persistence, {
    bool seedInitialData = false,
  }) {
    return CashFlowStore._internal(
      persistence: persistence,
      seedInitialData: seedInitialData,
    );
  }

  static final CashFlowStore instance = CashFlowStore._internal();

  final PinotPersistenceAdapter _persistence;

  static const List<int> availableAlertThresholds = [50, 75, 90, 100];

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  AnalyticsPeriod _analyticsPeriod = AnalyticsPeriod.weekly;
  int _monthlyBudgetRp = 2500000;
  final Set<int> _alertThresholds = {50, 75, 90, 100};
  final List<BudgetAlertNotification> _notifications = [];
  BudgetAlertNotification? _pendingPopupAlert;
  bool _soundEnabled = true;
  bool _hideBalance = false;
  bool _onboardingCompleted = false;
  String _lastBudgetConfirmedMonth = '';
  ThemeMode _themeMode = ThemeMode.system;
  final ValueNotifier<ThemeMode> themeModeListenable = ValueNotifier<ThemeMode>(
    ThemeMode.system,
  );
  bool _userPickedThemeBeforeAuth = false;
  bool _budgetAlertsEnabled = true;
  bool _transactionRemindersEnabled = false;
  final List<PinotSavingsGoal> _savingsGoals = [];
  List<PinotQuickPreset>? _customQuickPresets;
  int _quickPresetsVersion = 0;
  String _userName = '';
  String _userEmail = '';
  bool _isPythonEngineConnected = false;
  Map<String, dynamic>? _pythonAnalytics;
  final List<_PendingSyncOp> _pendingSyncOps = [];
  bool _isFlushingSync = false;
  bool _isSyncing = false;
  String? _inFlightOpId;
  String? _lastSyncError;
  String _activeAccountKey = 'local';
  int _opSequence = 0;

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
      id: 'transfer',
      name: 'Transfer & Others',
      type: TransactionType.expense,
      icon: Icons.swap_horiz_rounded,
      color: Color(0xFF6366F1),
      bgColor: Color(0xFFE0E7FF),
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
  Set<int> get alertThresholds => Set.unmodifiable(_alertThresholds);
  List<BudgetAlertNotification> get notifications =>
      List.unmodifiable(_notifications);
  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;
  bool get hasPendingPopupAlert => _pendingPopupAlert != null;
  bool get soundEnabled => _soundEnabled;
  bool get budgetAlertsEnabled => _budgetAlertsEnabled;
  bool get transactionRemindersEnabled => _transactionRemindersEnabled;
  bool get shouldShowTransactionReminder {
    final now = DateTime.now();
    if (_selectedMonth.year != now.year || _selectedMonth.month != now.month) {
      return false;
    }
    return shouldShowTransactionReminderOn(now);
  }

  bool shouldShowTransactionReminderOn(DateTime date) {
    if (!_transactionRemindersEnabled) return false;
    return !_transactions.any(
      (transaction) =>
          transaction.date.year == date.year &&
          transaction.date.month == date.month &&
          transaction.date.day == date.day,
    );
  }

  bool get hideBalance => _hideBalance;
  bool get onboardingCompleted => _onboardingCompleted;
  String get lastBudgetConfirmedMonth => _lastBudgetConfirmedMonth;
  String get currentMonthKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  /// True for returning members when a new calendar month has started and
  /// they haven't confirmed whether to keep last month's budget or set a custom one.
  bool get needsNewMonthBudgetPrompt =>
      _onboardingCompleted &&
      _lastBudgetConfirmedMonth.isNotEmpty &&
      _lastBudgetConfirmedMonth != currentMonthKey;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  List<PinotSavingsGoal> get savingsGoals => List.unmodifiable(_savingsGoals);
  String get userName => _userName;
  String get userEmail => _userEmail;

  int get pendingSyncCount => _pendingSyncOps.length;
  int get failedSyncCount => _pendingSyncOps.where((op) => op.isFailed).length;
  int get waitingSyncCount =>
      _pendingSyncOps.where((op) => !op.isFailed).length;
  bool get isSyncing => _isSyncing;
  String? get lastSyncError => _lastSyncError;
  bool get hasSyncIssue =>
      _lastSyncError != null ||
      failedSyncCount > 0 ||
      (!_isSyncing && _pendingSyncOps.isNotEmpty);

  SyncStatus get syncStatus {
    if (_isSyncing) return SyncStatus.syncing;
    if (failedSyncCount > 0) return SyncStatus.failed;
    if (_pendingSyncOps.isNotEmpty) return SyncStatus.pending;
    if (_lastSyncError != null && !_isPythonEngineConnected) {
      return SyncStatus.failed;
    }
    return SyncStatus.synced;
  }

  String get syncStatusLabel {
    return switch (syncStatus) {
      SyncStatus.synced => tr('Saved on server', 'Tersimpan di server'),
      SyncStatus.syncing => tr('Syncing...', 'Menyinkronkan...'),
      SyncStatus.pending => tr('Waiting to sync', 'Menunggu dikirim'),
      SyncStatus.failed => tr('Failed to send', 'Gagal dikirim'),
    };
  }

  void clearSyncError() {
    if (_lastSyncError == null) return;
    _lastSyncError = null;
    notifyListeners();
  }

  Future<void> _persistPendingQueue() async {
    final serialized = _pendingSyncOps.map((op) => op.toJson()).toList();
    await _persistence.savePendingSyncOps(_activeAccountKey, serialized);
  }

  void _applyPendingTransactionsLocally() {
    for (final op in _pendingSyncOps) {
      if (op.method == 'POST' &&
          op.path == '/api/transactions' &&
          op.body != null) {
        final tx = PinotTransaction.fromJson(op.body!);
        final idx = _transactions.indexWhere((t) => t.id == tx.id);
        if (idx >= 0) {
          _transactions[idx] = tx;
        } else {
          _transactions.insert(0, tx);
        }
      } else if (op.method == 'PUT' &&
          op.path.startsWith('/api/transactions/') &&
          op.body != null) {
        final tx = PinotTransaction.fromJson(op.body!);
        final idx = _transactions.indexWhere((t) => t.id == tx.id);
        if (idx >= 0) {
          _transactions[idx] = tx;
        } else {
          _transactions.insert(0, tx);
        }
      } else if (op.method == 'DELETE' &&
          op.path.startsWith('/api/transactions/')) {
        final id = op.path.substring('/api/transactions/'.length);
        _transactions.removeWhere((t) => t.id == id);
      } else if (op.method == 'POST' &&
          op.path == '/api/budget' &&
          op.body?['limit_rp'] is num) {
        _monthlyBudgetRp = (op.body!['limit_rp'] as num).toInt();
      }
    }
    _sortTransactions();
  }

  /// Restores any persisted unsynced operations for [accountKey] after restart
  /// or re-login, applies pending local changes in memory, and attempts to flush.
  Future<bool> restorePendingSyncQueue(String accountKey) async {
    _activeAccountKey = accountKey.trim().isEmpty
        ? 'local'
        : accountKey.trim().toLowerCase();
    final savedRaw = await _persistence.loadPendingSyncOps(_activeAccountKey);
    if (savedRaw.isEmpty) return true;

    final existingIds = _pendingSyncOps.map((e) => e.opId).toSet();
    for (final raw in savedRaw) {
      final op = _PendingSyncOp.fromJson(raw);
      if (op.path.isEmpty || existingIds.contains(op.opId)) continue;
      _pendingSyncOps.add(op);
      existingIds.add(op.opId);
    }

    _applyPendingTransactionsLocally();
    if (failedSyncCount > 0) {
      final firstFailed = _pendingSyncOps.firstWhere((op) => op.isFailed);
      _lastSyncError =
          firstFailed.errorMessage ??
          tr(
            'Some changes failed to sync. Tap Retry to try again.',
            'Sebagian perubahan gagal dikirim. Ketuk Coba Lagi untuk mencoba ulang.',
          );
    }
    notifyListeners();
    if (waitingSyncCount > 0) {
      return _flushPendingSync();
    }
    return false;
  }

  /// Explicitly discards only the head failed operation (never called silently)
  /// and refreshes state from the server.
  Future<void> discardFailedSyncOp() async {
    if (_pendingSyncOps.isEmpty || !_pendingSyncOps.first.isFailed) return;
    _pendingSyncOps.removeAt(0);
    await _persistPendingQueue();
    if (_pendingSyncOps.isEmpty) {
      _lastSyncError = null;
    } else if (_pendingSyncOps.first.isFailed) {
      _lastSyncError = _pendingSyncOps.first.errorMessage;
    } else {
      _lastSyncError = null;
    }
    notifyListeners();
    if (_pendingSyncOps.isNotEmpty && !_pendingSyncOps.first.isFailed) {
      await _flushPendingSync();
    } else {
      await refreshFromPythonEngine();
    }
  }

  void _enqueueAndSync(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool refreshAnalytics = false,
  }) {
    final normMethod = method.toUpperCase();
    final copiedBody = body != null ? Map<String, dynamic>.from(body) : null;

    // Coalesce queued (non-in-flight) operations to preserve FIFO order and
    // prevent duplicate requests for the same entity.
    bool coalesced = false;
    if (normMethod == 'POST' &&
        path == '/api/transactions' &&
        copiedBody?['id'] != null) {
      final txId = copiedBody!['id'].toString();
      final idx = _pendingSyncOps.indexWhere(
        (op) =>
            op.opId != _inFlightOpId &&
            op.method == 'POST' &&
            op.path == '/api/transactions' &&
            op.body?['id']?.toString() == txId,
      );
      if (idx >= 0) {
        _pendingSyncOps[idx] = _pendingSyncOps[idx].copyWith(
          body: copiedBody,
          refreshAnalytics:
              _pendingSyncOps[idx].refreshAnalytics || refreshAnalytics,
          status: 'pending',
          clearErrorMessage: true,
        );
        coalesced = true;
      }
    } else if (normMethod == 'PUT' &&
        path.startsWith('/api/transactions/') &&
        copiedBody != null) {
      final txId = path.substring('/api/transactions/'.length);
      final postIdx = _pendingSyncOps.indexWhere(
        (op) =>
            op.opId != _inFlightOpId &&
            op.method == 'POST' &&
            op.path == '/api/transactions' &&
            op.body?['id']?.toString() == txId,
      );
      if (postIdx >= 0) {
        _pendingSyncOps[postIdx] = _pendingSyncOps[postIdx].copyWith(
          body: copiedBody,
          refreshAnalytics:
              _pendingSyncOps[postIdx].refreshAnalytics || refreshAnalytics,
          status: 'pending',
          clearErrorMessage: true,
        );
        coalesced = true;
      } else {
        final putIdx = _pendingSyncOps.indexWhere(
          (op) =>
              op.opId != _inFlightOpId && op.method == 'PUT' && op.path == path,
        );
        if (putIdx >= 0) {
          _pendingSyncOps[putIdx] = _pendingSyncOps[putIdx].copyWith(
            body: copiedBody,
            refreshAnalytics:
                _pendingSyncOps[putIdx].refreshAnalytics || refreshAnalytics,
            status: 'pending',
            clearErrorMessage: true,
          );
          coalesced = true;
        }
      }
    } else if (normMethod == 'DELETE' &&
        path.startsWith('/api/transactions/')) {
      final txId = path.substring('/api/transactions/'.length);
      final postIdx = _pendingSyncOps.indexWhere(
        (op) =>
            op.opId != _inFlightOpId &&
            op.method == 'POST' &&
            op.path == '/api/transactions' &&
            op.body?['id']?.toString() == txId,
      );
      if (postIdx >= 0) {
        _pendingSyncOps.removeWhere(
          (op) =>
              op.opId != _inFlightOpId &&
              ((op.method == 'POST' &&
                      op.path == '/api/transactions' &&
                      op.body?['id']?.toString() == txId) ||
                  (op.method == 'PUT' && op.path == '/api/transactions/$txId')),
        );
        coalesced = true;
      }
    } else if (normMethod == 'POST' && path == '/api/budget') {
      final idx = _pendingSyncOps.indexWhere(
        (op) =>
            op.opId != _inFlightOpId &&
            op.method == 'POST' &&
            op.path == '/api/budget',
      );
      if (idx >= 0) {
        _pendingSyncOps[idx] = _pendingSyncOps[idx].copyWith(
          body: copiedBody,
          refreshAnalytics: true,
          status: 'pending',
          clearErrorMessage: true,
        );
        coalesced = true;
      }
    }

    if (!coalesced) {
      final opId =
          'op_${DateTime.now().microsecondsSinceEpoch}_${++_opSequence}';
      _pendingSyncOps.add(
        _PendingSyncOp(
          opId: opId,
          method: normMethod,
          path: path,
          body: copiedBody,
          refreshAnalytics: refreshAnalytics,
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
    }

    unawaited(_persistPendingQueue());
    if (_pendingSyncOps.isEmpty) {
      _lastSyncError = null;
      notifyListeners();
      return;
    }
    unawaited(_flushPendingSync());
  }

  Future<bool> _flushPendingSync({bool retryFailed = false}) async {
    if (_isFlushingSync) return false;
    if (_pendingSyncOps.isEmpty) return true;
    _isFlushingSync = true;
    _isSyncing = true;
    notifyListeners();

    bool needAnalyticsRefresh = false;
    bool allSucceeded = true;

    try {
      while (_pendingSyncOps.isNotEmpty) {
        var op = _pendingSyncOps.first;
        if (op.isFailed) {
          if (!retryFailed) {
            allSucceeded = false;
            break;
          }
          op = op.copyWith(status: 'pending', clearErrorMessage: true);
          _pendingSyncOps[0] = op;
        }

        _inFlightOpId = op.opId;
        try {
          final res = await _persistence.requestPythonJson(
            op.method,
            op.path,
            body: op.body,
          );
          _inFlightOpId = null;
          if (res == null) {
            _isPythonEngineConnected = false;
            _lastSyncError = tr(
              'Changes saved locally and waiting for server. Start backend/cashflow_api.py and tap Retry.',
              'Perubahan disimpan lokal dan menunggu server. Jalankan backend/cashflow_api.py lalu ketuk Coba Lagi.',
            );
            await _persistPendingQueue();
            allSucceeded = false;
            break;
          }
          _isPythonEngineConnected = true;
          _pendingSyncOps.removeWhere((item) => item.opId == op.opId);
          await _persistPendingQueue();
          if (op.refreshAnalytics) {
            needAnalyticsRefresh = true;
          }
        } on PythonApiException catch (e) {
          _inFlightOpId = null;
          final errText = e.statusCode == 401
              ? tr(
                  'Session expired. Sign in again, then tap Retry to send saved changes.',
                  'Sesi berakhir. Masuk kembali lalu ketuk Coba Lagi untuk mengirim perubahan tersimpan.',
                )
              : e.message;
          final idx = _pendingSyncOps.indexWhere(
            (item) => item.opId == op.opId,
          );
          if (idx >= 0) {
            _pendingSyncOps[idx] = _pendingSyncOps[idx].copyWith(
              status: 'failed',
              errorMessage: errText,
            );
          }
          _lastSyncError = errText;
          await _persistPendingQueue();
          allSucceeded = false;
          break;
        } catch (_) {
          _inFlightOpId = null;
          _isPythonEngineConnected = false;
          _lastSyncError = tr(
            'Connection lost while saving changes. Tap Retry to sync.',
            'Koneksi terputus saat menyimpan perubahan. Ketuk Coba Lagi untuk sinkronisasi.',
          );
          await _persistPendingQueue();
          allSucceeded = false;
          break;
        }
      }

      if (_pendingSyncOps.isEmpty && allSucceeded) {
        _lastSyncError = null;
      }
    } finally {
      _inFlightOpId = null;
      _isFlushingSync = false;
      _isSyncing = false;
      notifyListeners();
    }

    if (needAnalyticsRefresh && _pendingSyncOps.isEmpty) {
      await _refreshPythonAnalyticsOnly();
    }
    return allSucceeded;
  }

  /// Retries all queued unsynced operations (including previously failed ones)
  /// and refreshes data from SQLite once the queue is empty.
  Future<bool> retryPendingSync() async {
    final flushed = await _flushPendingSync(retryFailed: true);
    if (!flushed) return false;
    return refreshFromPythonEngine();
  }

  void _syncPreferencesPatch(Map<String, dynamic> patch) {
    _enqueueAndSync('PUT', '/api/profile', body: {'preferences': patch});
  }

  void setLanguage(PinotLanguage lang) {
    AppLocale.instance.setLanguage(lang);
    _syncPreferencesPatch({'language': lang == PinotLanguage.id ? 'id' : 'en'});
  }

  void toggleLanguage() {
    final next = AppLocale.instance.isIndonesian
        ? PinotLanguage.en
        : PinotLanguage.id;
    setLanguage(next);
  }

  void markOnboardingCompleted() {
    _onboardingCompleted = true;
    _lastBudgetConfirmedMonth = currentMonthKey;
    _syncPreferencesPatch({
      'onboarding_completed': true,
      'last_budget_confirmed_month': _lastBudgetConfirmedMonth,
    });
    notifyListeners();
  }

  void confirmMonthlyBudgetForCurrentMonth({int? customLimitRp}) {
    if (customLimitRp != null && customLimitRp >= 0) {
      setMonthlyBudget(customLimitRp);
    }
    _lastBudgetConfirmedMonth = currentMonthKey;
    _syncPreferencesPatch({
      'last_budget_confirmed_month': _lastBudgetConfirmedMonth,
    });
    notifyListeners();
  }

  void toggleHideBalance() {
    _hideBalance = !_hideBalance;
    _syncPreferencesPatch({'hide_balance': _hideBalance});
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    themeModeListenable.value = mode;
    final modeStr = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    if (_userEmail.isEmpty && _activeAccountKey == 'local') {
      _userPickedThemeBeforeAuth = true;
    } else {
      _syncPreferencesPatch({'theme_mode': modeStr});
    }
    notifyListeners();
  }

  void setDarkMode(bool enabled) {
    setThemeMode(enabled ? ThemeMode.dark : ThemeMode.light);
  }

  void toggleDarkMode() => setDarkMode(!isDarkMode);

  void addSavingsGoal({
    required String title,
    required int targetRp,
    int initialSavedRp = 0,
    Color color = const Color(0xFF2563EB),
    IconData icon = Icons.savings_rounded,
  }) {
    final cleaned = title.trim();
    if (cleaned.isEmpty || targetRp <= 0) return;
    final goal = PinotSavingsGoal(
      id: 'goal_${DateTime.now().microsecondsSinceEpoch}',
      title: cleaned,
      targetRp: targetRp,
      savedRp: initialSavedRp.clamp(0, targetRp),
      color: color,
      icon: icon,
    );
    _savingsGoals.insert(0, goal);
    playSound('success');
    _enqueueAndSync(
      'POST',
      '/api/savings-goals',
      body: {
        'id': goal.id,
        'title': goal.title,
        'target_rp': goal.targetRp,
        'saved_rp': goal.savedRp,
        'color_hex': _colorToHex(goal.color),
      },
    );
    notifyListeners();
  }

  void contributeToSavingsGoal(String goalId, int amountRp) {
    if (amountRp <= 0) return;
    final idx = _savingsGoals.indexWhere((g) => g.id == goalId);
    if (idx == -1) return;
    final current = _savingsGoals[idx];
    _savingsGoals[idx] = current.copyWith(savedRp: current.savedRp + amountRp);
    playSound('success');
    _enqueueAndSync(
      'POST',
      '/api/savings-goals/$goalId/contribute',
      body: {'amount_rp': amountRp},
    );
    notifyListeners();
  }

  void updateSavingsGoal({
    required String goalId,
    required String title,
    required int targetRp,
    required int savedRp,
    Color? color,
    IconData? icon,
  }) {
    final cleaned = title.trim();
    if (cleaned.isEmpty || targetRp <= 0) return;
    final idx = _savingsGoals.indexWhere((g) => g.id == goalId);
    if (idx == -1) return;
    final current = _savingsGoals[idx];
    final safeSaved = savedRp < 0 ? 0 : savedRp;
    final updated = current.copyWith(
      title: cleaned,
      targetRp: targetRp,
      savedRp: safeSaved,
      color: color ?? current.color,
      icon: icon ?? current.icon,
    );
    _savingsGoals[idx] = updated;
    playSound('success');
    _enqueueAndSync(
      'PUT',
      '/api/savings-goals/$goalId',
      body: {
        'id': updated.id,
        'title': updated.title,
        'target_rp': updated.targetRp,
        'saved_rp': updated.savedRp,
        'color_hex': _colorToHex(updated.color),
      },
    );
    notifyListeners();
  }

  void restoreSavingsGoal(PinotSavingsGoal goal) {
    if (_savingsGoals.any((g) => g.id == goal.id)) return;
    _savingsGoals.insert(0, goal);
    _enqueueAndSync(
      'POST',
      '/api/savings-goals',
      body: {
        'id': goal.id,
        'title': goal.title,
        'target_rp': goal.targetRp,
        'saved_rp': goal.savedRp,
        'color_hex': _colorToHex(goal.color),
      },
    );
    notifyListeners();
  }

  void deleteSavingsGoal(String goalId) {
    _savingsGoals.removeWhere((g) => g.id == goalId);
    _enqueueAndSync('DELETE', '/api/savings-goals/$goalId');
    notifyListeners();
  }

  void setSoundEnabled(bool enabled) {
    if (_soundEnabled == enabled) return;
    _soundEnabled = enabled;
    if (enabled) {
      _persistence.playFeedbackSound('success');
    }
    _syncPreferencesPatch({'sound_enabled': enabled});
    notifyListeners();
  }

  void setBudgetAlertsEnabled(bool enabled) {
    if (_budgetAlertsEnabled == enabled) return;
    _budgetAlertsEnabled = enabled;
    if (!enabled) _pendingPopupAlert = null;
    _syncPreferencesPatch({'budget_alerts_enabled': enabled});
    notifyListeners();
  }

  void setTransactionRemindersEnabled(bool enabled) {
    if (_transactionRemindersEnabled == enabled) return;
    _transactionRemindersEnabled = enabled;
    _syncPreferencesPatch({'transaction_reminders_enabled': enabled});
    notifyListeners();
  }

  void playSound(String kind) {
    if (_soundEnabled) {
      _persistence.playFeedbackSound(kind);
    }
  }

  bool get isPythonEngineConnected => _isPythonEngineConnected;
  List<PinotCategory> get categories => List.unmodifiable(_categories);

  List<PinotQuickPreset> get defaultQuickPresets => [
    PinotQuickPreset(
      id: 'default_coffee',
      title: tr('Coffee', 'Kopi'),
      amountRp: 25000,
      categoryId: 'dining',
      paymentMethod: 'QRIS',
      iconKey: 'coffee',
    ),
    PinotQuickPreset(
      id: 'default_lunch',
      title: tr('Lunch', 'Makan Siang'),
      amountRp: 35000,
      categoryId: 'dining',
      paymentMethod: 'QRIS',
      iconKey: 'restaurant',
    ),
    PinotQuickPreset(
      id: 'default_commute',
      title: tr('Commute', 'Transport'),
      amountRp: 15000,
      categoryId: 'transport',
      paymentMethod: 'QRIS',
      iconKey: 'transit',
    ),
    PinotQuickPreset(
      id: 'default_parking',
      title: tr('Parking', 'Parkir'),
      amountRp: 5000,
      categoryId: 'transport',
      paymentMethod: 'Cash',
      iconKey: 'parking',
    ),
    PinotQuickPreset(
      id: 'default_snack',
      title: tr('Snack', 'Jajan'),
      amountRp: 12000,
      categoryId: 'dining',
      paymentMethod: 'QRIS',
      iconKey: 'snack',
    ),
  ];

  List<PinotQuickPreset> get quickPresets =>
      List.unmodifiable(_customQuickPresets ?? defaultQuickPresets);

  bool get hasCustomQuickPresets => _customQuickPresets != null;

  Future<void> loadQuickPresets([String? accountKey]) async {
    final loadVersion = _quickPresetsVersion;
    final key = (accountKey ?? _activeAccountKey).trim().isEmpty
        ? 'local'
        : (accountKey ?? _activeAccountKey).trim().toLowerCase();
    final rawList = await _persistence.loadQuickPresets(key);
    if (_quickPresetsVersion != loadVersion) return;
    if (rawList.isEmpty) {
      _customQuickPresets = null;
    } else {
      _customQuickPresets = rawList
          .map(PinotQuickPreset.fromJson)
          .where((p) => p.amountRp > 0 && p.title.trim().isNotEmpty)
          .toList();
      if (_customQuickPresets!.isEmpty) {
        _customQuickPresets = null;
      }
    }
    notifyListeners();
  }

  Future<void> _persistQuickPresets() async {
    final list = _customQuickPresets;
    if (list == null) {
      await _persistence.clearQuickPresets(_activeAccountKey);
      return;
    }
    await _persistence.saveQuickPresets(
      _activeAccountKey,
      list.map((e) => e.toJson()).toList(),
    );
  }

  Future<void> addQuickPreset(PinotQuickPreset preset) async {
    _quickPresetsVersion++;
    final list = List<PinotQuickPreset>.from(quickPresets);
    list.add(preset);
    _customQuickPresets = list;
    notifyListeners();
    await _persistQuickPresets();
  }

  Future<void> updateQuickPreset(PinotQuickPreset preset) async {
    _quickPresetsVersion++;
    final list = List<PinotQuickPreset>.from(quickPresets);
    final idx = list.indexWhere((item) => item.id == preset.id);
    if (idx >= 0) {
      list[idx] = preset;
    } else {
      list.add(preset);
    }
    _customQuickPresets = list;
    notifyListeners();
    await _persistQuickPresets();
  }

  Future<void> deleteQuickPreset(String id) async {
    _quickPresetsVersion++;
    final list = List<PinotQuickPreset>.from(quickPresets)
      ..removeWhere((item) => item.id == id);
    _customQuickPresets = list;
    notifyListeners();
    await _persistQuickPresets();
  }

  Future<void> resetQuickPresetsToDefault() async {
    _quickPresetsVersion++;
    _customQuickPresets = null;
    notifyListeners();
    await _persistence.clearQuickPresets(_activeAccountKey);
  }

  String get _periodParam => switch (_analyticsPeriod) {
    AnalyticsPeriod.daily => 'daily',
    AnalyticsPeriod.weekly => 'weekly',
    AnalyticsPeriod.monthly => 'monthly',
  };

  List<PinotCategory> categoriesByType(TransactionType type) {
    return _categories.where((c) => c.type == type).toList();
  }

  PinotCategory getCategoryById(String id) {
    return _categories.firstWhere(
      (c) => c.id == id,
      orElse: () => _categories.first,
    );
  }

  void _resetAccountData() {
    _transactions.clear();
    _categories.removeWhere((category) => category.isCustom);
    _monthlyBudgetRp = 2500000;
    _alertThresholds
      ..clear()
      ..addAll(availableAlertThresholds);
    _notifications.clear();
    _pendingPopupAlert = null;
    _savingsGoals.clear();
    _customQuickPresets = null;
    _budgetAlertsEnabled = true;
    _transactionRemindersEnabled = false;
    _userName = '';
    _userEmail = '';
    _isPythonEngineConnected = false;
    _pythonAnalytics = null;
    _pendingSyncOps.clear();
    _isSyncing = false;
    _lastSyncError = null;
    notifyListeners();
  }

  /// Primary initializer: pulls transactions, profile, categories, and Python-computed
  /// analytics from `backend/cashflow_api.py`.
  Future<bool> refreshFromPythonEngine() async {
    try {
      final path =
          '/api/bootstrap?year=${_selectedMonth.year}&month=${_selectedMonth.month}&period=$_periodParam';
      final data = await _persistence.requestPythonJson('GET', path);
      if (data == null) {
        if (_isPythonEngineConnected) {
          _isPythonEngineConnected = false;
          _pythonAnalytics = null;
          notifyListeners();
        }
        return false;
      }

      _isPythonEngineConnected = true;
      final pyUser = data['user_name']?.toString();
      if (pyUser != null && pyUser.trim().isNotEmpty) {
        _userName = pyUser.trim();
      }
      final pyBudget = (data['monthly_budget_rp'] as num?)?.toInt();
      if (pyBudget != null && pyBudget >= 0) {
        _monthlyBudgetRp = pyBudget;
      }

      final pyThresholds = data['alert_thresholds'] as List<dynamic>?;
      if (pyThresholds != null) {
        _alertThresholds
          ..clear()
          ..addAll(
            pyThresholds
                .map((e) => (e as num?)?.toInt())
                .whereType<int>()
                .where((v) => v >= 1 && v <= 200),
          );
      }

      final pyPrefs = data['preferences'] as Map?;
      if (pyPrefs != null) {
        if (!_userPickedThemeBeforeAuth) {
          final mode = pyPrefs['theme_mode']?.toString();
          if (mode == 'light') {
            _themeMode = ThemeMode.light;
          } else if (mode == 'dark') {
            _themeMode = ThemeMode.dark;
          } else if (mode == 'system') {
            _themeMode = ThemeMode.system;
          }
          themeModeListenable.value = _themeMode;
        }
        final lang = pyPrefs['language']?.toString();
        if (lang == 'id') {
          AppLocale.instance.setLanguage(PinotLanguage.id);
        } else if (lang == 'en') {
          AppLocale.instance.setLanguage(PinotLanguage.en);
        }
        if (pyPrefs['sound_enabled'] is bool) {
          _soundEnabled = pyPrefs['sound_enabled'] as bool;
        }
        if (pyPrefs['budget_alerts_enabled'] is bool) {
          _budgetAlertsEnabled = pyPrefs['budget_alerts_enabled'] as bool;
        }
        if (pyPrefs['transaction_reminders_enabled'] is bool) {
          _transactionRemindersEnabled =
              pyPrefs['transaction_reminders_enabled'] as bool;
        }
        if (pyPrefs['hide_balance'] is bool) {
          _hideBalance = pyPrefs['hide_balance'] as bool;
        }
        if (pyPrefs['onboarding_completed'] is bool) {
          _onboardingCompleted = pyPrefs['onboarding_completed'] as bool;
        }
        final confirmedMonth =
            pyPrefs['last_budget_confirmed_month']?.toString() ?? '';
        _lastBudgetConfirmedMonth = confirmedMonth;
      }

      final rawGoals =
          (data['savings_goals'] as List<dynamic>?) ??
          (pyPrefs?['savings_goals'] as List<dynamic>?);
      if (rawGoals != null) {
        _savingsGoals
          ..clear()
          ..addAll(
            rawGoals
                .whereType<Map>()
                .map((g) {
                  final m = Map<String, dynamic>.from(g);
                  return PinotSavingsGoal(
                    id: (m['id'] ?? '').toString(),
                    title: (m['title'] ?? '').toString(),
                    targetRp: (m['target_rp'] as num?)?.toInt() ?? 0,
                    savedRp: (m['saved_rp'] as num?)?.toInt() ?? 0,
                    color: _parseHexColor(
                      (m['color_hex'] ?? '#2563EB').toString(),
                    ),
                    icon: Icons.savings_rounded,
                  );
                })
                .where((g) => g.title.isNotEmpty && g.targetRp > 0),
          );
      }

      final pyCats = data['categories'] as List<dynamic>?;
      if (pyCats != null) {
        for (final rawCat in pyCats) {
          final m = Map<String, dynamic>.from(rawCat as Map);
          final cid = (m['id'] ?? '').toString();
          if (cid.isNotEmpty && !_categories.any((c) => c.id == cid)) {
            final cColor = _parseHexColor(
              (m['color_hex'] ?? '#2563EB').toString(),
            );
            _categories.add(
              PinotCategory(
                id: cid,
                name: (m['name'] ?? cid).toString(),
                type: m['type'] == 'income'
                    ? TransactionType.income
                    : TransactionType.expense,
                icon: Icons.label_rounded,
                color: cColor,
                bgColor: cColor.withValues(alpha: 0.14),
                isCustom: m['is_custom'] == true,
              ),
            );
          }
        }
      }

      final pyTxs = data['transactions'] as List<dynamic>?;
      if (pyTxs != null) {
        _transactions
          ..clear()
          ..addAll(
            pyTxs.map(
              (e) => PinotTransaction.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            ),
          );
        if (_pendingSyncOps.isNotEmpty) {
          _applyPendingTransactionsLocally();
        } else {
          _sortTransactions();
        }
      }

      final analyticsMap = data['analytics'];
      if (analyticsMap is Map) {
        _pythonAnalytics = Map<String, dynamic>.from(analyticsMap);
      }

      notifyListeners();
      return true;
    } catch (_) {
      _isPythonEngineConnected = false;
      return false;
    }
  }

  Future<void> _refreshPythonAnalyticsOnly() async {
    try {
      final path =
          '/api/analytics?year=${_selectedMonth.year}&month=${_selectedMonth.month}&period=$_periodParam';
      final data = await _persistence.requestPythonJson('GET', path);
      if (data != null) {
        _isPythonEngineConnected = true;
        _pythonAnalytics = data;
        notifyListeners();
      } else {
        _isPythonEngineConnected = false;
      }
    } catch (_) {
      _isPythonEngineConnected = false;
    }
  }

  void setUserName(String name) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      _userName = trimmed;
      _enqueueAndSync('PUT', '/api/profile', body: {'user_name': trimmed});
      notifyListeners();
    }
  }

  /// Authenticates or registers a user via Python's PBKDF2 Auth Engine (`backend/auth_engine.py`).
  /// Returns `null` on success, or an error string if Python rejects the credentials.
  Future<String?> authenticateWithPython({
    required bool isLogin,
    String fullName = '',
    required String email,
    required String password,
  }) async {
    final endpoint = isLogin ? '/api/auth/login' : '/api/auth/register';
    try {
      final res = await _persistence.requestPythonJson(
        'POST',
        endpoint,
        body: {
          if (!isLogin) 'full_name': fullName.trim(),
          'email': email.trim(),
          'password': password,
        },
      );
      if (res != null) {
        final token = res['token']?.toString();
        if (token == null || token.isEmpty) {
          return 'The server did not create a sign-in session.';
        }
        _persistence.setSessionToken(token);
        _resetAccountData();
        final normalizedEmail = email.trim().toLowerCase();
        _activeAccountKey = normalizedEmail.isEmpty ? 'local' : normalizedEmail;
        final userMap = res['user'] as Map?;
        final resolvedName =
            userMap?['full_name']?.toString() ?? fullName.trim();
        final resolvedEmail = userMap?['email']?.toString() ?? '';
        if (resolvedName.isNotEmpty) {
          _userName = resolvedName;
        }
        _userEmail = resolvedEmail.trim();
        final loaded = await refreshFromPythonEngine();
        if (!loaded) {
          await logoutFromPython();
          return tr(
            'Signed in, but PINOT could not load this account. Please try again.',
            'Berhasil masuk, tetapi PINOT belum dapat memuat data akun ini. Silakan coba lagi.',
          );
        }
        if (_userPickedThemeBeforeAuth) {
          _userPickedThemeBeforeAuth = false;
          final modeStr = switch (_themeMode) {
            ThemeMode.light => 'light',
            ThemeMode.dark => 'dark',
            ThemeMode.system => 'system',
          };
          _syncPreferencesPatch({'theme_mode': modeStr});
        }
        final restoredFlushed = await restorePendingSyncQueue(
          _activeAccountKey,
        );
        await loadQuickPresets(_activeAccountKey);
        if (restoredFlushed && _pendingSyncOps.isEmpty) {
          await refreshFromPythonEngine();
        }
        return null;
      }
      return tr(
        'PINOT could not reach the Python server. Start backend/cashflow_api.py and try again.',
        'PINOT tidak dapat terhubung ke server Python. Jalankan backend/cashflow_api.py lalu coba lagi.',
      );
    } on PythonApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> updateProfileWithPython({
    required String fullName,
    required String email,
  }) async {
    try {
      final response = await _persistence.requestPythonJson(
        'PUT',
        '/api/profile',
        body: {'full_name': fullName.trim(), 'email': email.trim()},
      );
      if (response == null) {
        return 'PINOT could not reach the server. Please try again.';
      }

      final user = response['user'];
      if (user is! Map ||
          user['full_name'] is! String ||
          user['email'] is! String) {
        return 'The server returned an invalid profile response.';
      }
      _userName = (user['full_name'] as String).trim();
      _userEmail = (user['email'] as String).trim();
      notifyListeners();
      return null;
    } on PythonApiException catch (e) {
      return e.message;
    }
  }

  /// Generates a 6-digit password recovery code via Python's Auth Engine.
  Future<Map<String, dynamic>?> requestPasswordResetWithPython(
    String email,
  ) async {
    return _persistence.requestPythonJson(
      'POST',
      '/api/auth/forgot-password',
      body: {'email': email.trim()},
    );
  }

  Future<Map<String, dynamic>?> resetPasswordWithPython({
    required String email,
    required String code,
    required String newPassword,
  }) {
    return _persistence.requestPythonJson(
      'POST',
      '/api/auth/reset-password',
      body: {
        'email': email.trim(),
        'token': code.trim(),
        'new_password': newPassword,
      },
    );
  }

  Future<void> logoutFromPython() async {
    try {
      await _persistence.requestPythonJson('POST', '/api/auth/logout');
    } catch (_) {
      // Expired or unavailable sessions still need local cleanup.
    } finally {
      _persistence.setSessionToken(null);
      await _persistence.clearSnapshot();
      _resetAccountData();
    }
  }

  /// Changes the signed-in account's password.
  /// Returns `null` on success, or a user-facing error message.
  Future<String?> changePasswordWithPython({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final res = await _persistence.requestPythonJson(
        'POST',
        '/api/auth/change-password',
        body: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
      if (res == null) {
        return tr(
          'PINOT could not reach the server. Please try again.',
          'PINOT tidak dapat terhubung ke server. Silakan coba lagi.',
        );
      }
      return null;
    } on PythonApiException catch (e) {
      return e.message;
    }
  }

  /// Permanently deletes the signed-in account and all of its data on the
  /// server, then clears everything stored on this device.
  /// Returns `null` on success, or a user-facing error message.
  Future<String?> deleteAccountWithPython({required String password}) async {
    try {
      final res = await _persistence.requestPythonJson(
        'POST',
        '/api/auth/delete-account',
        body: {'password': password},
      );
      if (res == null) {
        return tr(
          'PINOT could not reach the server. Your account was not deleted.',
          'PINOT tidak dapat terhubung ke server. Akunmu belum dihapus.',
        );
      }
      final deletedAccountKey = _activeAccountKey;
      _persistence.setSessionToken(null);
      await _persistence.clearSnapshot();
      await _persistence.clearPendingSyncOps(deletedAccountKey);
      await _persistence.clearQuickPresets(deletedAccountKey);
      _resetAccountData();
      return null;
    } on PythonApiException catch (e) {
      return e.message;
    }
  }

  /// Opens the platform file chooser to pick a receipt image or PDF.
  Future<Map<String, String>?> pickReceiptFile() {
    return _persistence.pickReceiptFile();
  }

  /// Opens live camera / webcam viewfinder (or camera capture dialog) to snap a physical receipt.
  Future<Map<String, String>?> captureReceiptCamera() {
    return _persistence.captureReceiptCamera();
  }

  /// Sends a base64-encoded receipt screenshot or PDF to `/api/scan-receipt`
  /// for OCR extraction and optional automatic expense logging.
  Future<Map<String, dynamic>> scanReceiptFile({
    required String filename,
    required String fileBase64,
    bool autoSave = false,
    double autoSaveMinConfidence = 0.58,
  }) async {
    final res = await _persistence.requestPythonJson(
      'POST',
      '/api/scan-receipt',
      body: {
        'filename': filename,
        'image_base64': fileBase64,
        'auto_save': autoSave,
        'auto_save_min_confidence': autoSaveMinConfidence,
      },
      timeout: const Duration(seconds: 25),
    );
    if (res == null) {
      throw const PythonApiException(
        'Server Python belum terhubung atau sesi habis. Pastikan backend/cashflow_api.py aktif dan sudah Sign In.',
      );
    }
    _isPythonEngineConnected = true;
    if (autoSave && res['saved_transaction'] != null) {
      final now = DateTime.now();
      final prevPct = _expensePercentForMonth(now.year, now.month);
      await refreshFromPythonEngine();
      _checkThresholdCrossing(
        year: now.year,
        month: now.month,
        previousPercent: prevPct,
      );
      if (_pendingPopupAlert != null) {
        notifyListeners();
      } else {
        playSound('success');
      }
    }
    return res;
  }

  /// Parses raw QRIS receipt text using Python's `backend/qris_parser.py` engine.
  Future<Map<String, dynamic>> parseQrisReceipt(String rawText) async {
    try {
      final pyDraft = await _persistence.requestPythonJson(
        'POST',
        '/api/parse-qris',
        body: {'text': rawText},
      );
      if (pyDraft != null) {
        _isPythonEngineConnected = true;
        return pyDraft;
      }
    } catch (_) {}

    // Offline fallback parser
    final numMatch = RegExp(r'(\d[\d\.,]{2,})').firstMatch(rawText);
    int amount = 25000;
    if (numMatch != null) {
      final digits = numMatch.group(1)!.replaceAll(RegExp(r'[^0-9]'), '');
      amount = int.tryParse(digits) ?? 25000;
    }
    final cleanedTitle = rawText
        .replaceAll(RegExp(r'Rp\s*[\d\.,]+', caseSensitive: false), '')
        .replaceAll(RegExp(r'QRIS|berhasil|sukses', caseSensitive: false), '')
        .trim();
    return {
      'title': cleanedTitle.isEmpty ? 'Scanned QRIS Merchant' : cleanedTitle,
      'amount_rp': amount,
      'category_id': 'dining',
      'payment_method': 'QRIS',
    };
  }

  Future<String?> fetchPythonReportText() async {
    return _persistence.requestPythonText(
      '/api/report.txt?year=${_selectedMonth.year}&month=${_selectedMonth.month}',
    );
  }

  Future<String?> fetchPythonCsvExport({bool selectedMonthOnly = false}) async {
    final query = selectedMonthOnly
        ? '?year=${_selectedMonth.year}&month=${_selectedMonth.month}'
        : '';
    return _persistence.requestPythonText('/api/export.csv$query');
  }

  Future<Uint8List?> fetchPythonXlsxExport({
    bool selectedMonthOnly = false,
  }) async {
    final query = selectedMonthOnly
        ? '?year=${_selectedMonth.year}&month=${_selectedMonth.month}'
        : '';
    return _persistence.requestPythonBytes('/api/export.xlsx$query');
  }

  String _sanitizeSpreadsheetCell(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty &&
        (trimmed.startsWith('=') ||
            trimmed.startsWith('+') ||
            trimmed.startsWith('-') ||
            trimmed.startsWith('@'))) {
      return "'$trimmed";
    }
    return trimmed;
  }

  String _escapeCsvField(String raw) {
    final safe = _sanitizeSpreadsheetCell(raw);
    if (safe.contains(',') || safe.contains('"') || safe.contains('\n')) {
      return '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }

  String _escapeXml(String raw) {
    return raw
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// Generates a sanitized CSV string directly from in-memory transactions as an offline fallback.
  String buildLocalCsvExport({bool selectedMonthOnly = false}) {
    final source = selectedMonthOnly ? monthlyTransactions : _transactions;
    final buf = StringBuffer();
    buf.writeln(
      'id,date,type,title,category_id,category_name,amount_rp,payment_method,is_qris_scanned,note',
    );
    for (final tx in source) {
      final cat = getCategoryById(tx.categoryId);
      final row = [
        _escapeCsvField(tx.id),
        _escapeCsvField(tx.date.toIso8601String()),
        tx.type == TransactionType.income ? 'income' : 'expense',
        _escapeCsvField(tx.title),
        _escapeCsvField(tx.categoryId),
        _escapeCsvField(cat.name),
        tx.amountRp.toString(),
        _escapeCsvField(tx.paymentMethod),
        tx.isAutoScanned ? 'yes' : 'no',
        _escapeCsvField(tx.note),
      ];
      buf.writeln(row.join(','));
    }
    return buf.toString();
  }

  /// Generates an Excel-compatible SpreadsheetML workbook (.xls) if the Python API is offline.
  String buildLocalExcelXmlExport({bool selectedMonthOnly = false}) {
    final source = selectedMonthOnly ? monthlyTransactions : _transactions;
    final recap = crossMonthRecap;

    String strCell(String value, {String? styleId}) {
      final safe = _escapeXml(_sanitizeSpreadsheetCell(value));
      final attr = styleId != null ? ' ss:StyleID="$styleId"' : '';
      return '<Cell$attr><Data ss:Type="String">$safe</Data></Cell>';
    }

    String numCell(int value, {String? styleId}) {
      final attr = styleId != null ? ' ss:StyleID="$styleId"' : '';
      return '<Cell$attr><Data ss:Type="Number">$value</Data></Cell>';
    }

    final txRows = StringBuffer();
    txRows.writeln(
      '<Row>'
      '${strCell("Date", styleId: "hdr")}'
      '${strCell("Type", styleId: "hdr")}'
      '${strCell("Title / Merchant", styleId: "hdr")}'
      '${strCell("Category", styleId: "hdr")}'
      '${strCell("Amount (Rp)", styleId: "hdr")}'
      '${strCell("Payment Method", styleId: "hdr")}'
      '${strCell("Auto QRIS", styleId: "hdr")}'
      '${strCell("Note", styleId: "hdr")}'
      '</Row>',
    );
    for (final tx in source) {
      final cat = getCategoryById(tx.categoryId);
      final dateStr =
          '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')} '
          '${tx.date.hour.toString().padLeft(2, '0')}:${tx.date.minute.toString().padLeft(2, '0')}';
      txRows.writeln(
        '<Row>'
        '${strCell(dateStr)}'
        '${strCell(tx.type == TransactionType.income ? "Income" : "Expense")}'
        '${strCell(tx.title)}'
        '${strCell(cat.name)}'
        '${numCell(tx.amountRp, styleId: "num")}'
        '${strCell(tx.paymentMethod)}'
        '${strCell(tx.isAutoScanned ? "Yes" : "No")}'
        '${strCell(tx.note)}'
        '</Row>',
      );
    }

    final recapRows = StringBuffer();
    recapRows.writeln(
      '<Row>'
      '${strCell("Month", styleId: "hdr")}'
      '${strCell("Income (Rp)", styleId: "hdr")}'
      '${strCell("Expense (Rp)", styleId: "hdr")}'
      '${strCell("Net Cash Flow (Rp)", styleId: "hdr")}'
      '${strCell("Savings Rate (%)", styleId: "hdr")}'
      '${strCell("Transactions", styleId: "hdr")}'
      '</Row>',
    );
    for (final m in recap) {
      recapRows.writeln(
        '<Row>'
        '${strCell(m.fullLabel)}'
        '${numCell(m.incomeRp, styleId: "num")}'
        '${numCell(m.expenseRp, styleId: "num")}'
        '${numCell(m.netCashFlowRp, styleId: "num")}'
        '${numCell(m.savingsRatePercent, styleId: "num")}'
        '${numCell(m.transactionCount, styleId: "num")}'
        '</Row>',
      );
    }

    return '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<?mso-application progid="Excel.Sheet"?>\n'
        '<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" '
        'xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">\n'
        '<Styles>\n'
        '<Style ss:ID="hdr"><Font ss:Bold="1" ss:Color="#FFFFFF"/>'
        '<Interior ss:Color="#2563EB" ss:Pattern="Solid"/></Style>\n'
        '<Style ss:ID="num"><NumberFormat ss:Format="#,##0"/></Style>\n'
        '</Styles>\n'
        '<Worksheet ss:Name="Transactions"><Table>\n$txRows</Table></Worksheet>\n'
        '<Worksheet ss:Name="Monthly Recap"><Table>\n$recapRows</Table></Worksheet>\n'
        '</Workbook>';
  }

  /// Downloads / saves a CSV file (uses Python API if connected, otherwise local CSV).
  Future<String?> exportCsvFile({bool selectedMonthOnly = false}) async {
    final csvText =
        await fetchPythonCsvExport(selectedMonthOnly: selectedMonthOnly) ??
        buildLocalCsvExport(selectedMonthOnly: selectedMonthOnly);
    final suffix = selectedMonthOnly
        ? '${_selectedMonth.year}_${_selectedMonth.month.toString().padLeft(2, '0')}'
        : 'all';
    final filename = 'pinot_cashflow_$suffix.csv';
    final saved = await _persistence.saveExportFile(
      filename: filename,
      bytes: Uint8List.fromList(utf8.encode('\uFEFF$csvText')),
      mimeType: 'text/csv;charset=utf-8',
    );
    if (saved != null) playSound('success');
    return saved;
  }

  /// Downloads / saves an Excel workbook (.xlsx from Python API, or .xls fallback offline).
  Future<String?> exportExcelFile({bool selectedMonthOnly = false}) async {
    final suffix = selectedMonthOnly
        ? '${_selectedMonth.year}_${_selectedMonth.month.toString().padLeft(2, '0')}'
        : 'all';
    final pyBytes = await fetchPythonXlsxExport(
      selectedMonthOnly: selectedMonthOnly,
    );
    if (pyBytes != null && pyBytes.isNotEmpty) {
      final saved = await _persistence.saveExportFile(
        filename: 'pinot_cashflow_$suffix.xlsx',
        bytes: pyBytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (saved != null) playSound('success');
      return saved;
    }
    final xmlFallback = buildLocalExcelXmlExport(
      selectedMonthOnly: selectedMonthOnly,
    );
    final saved = await _persistence.saveExportFile(
      filename: 'pinot_cashflow_$suffix.xls',
      bytes: Uint8List.fromList(utf8.encode(xmlFallback)),
      mimeType: 'application/vnd.ms-excel',
    );
    if (saved != null) playSound('success');
    return saved;
  }

  DateTime get currentCalendarMonth {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  /// True only when the selected month is strictly before the current calendar month.
  /// Future months (e.g. next month before it actually begins) cannot be opened.
  bool get canGoToNextMonth => _selectedMonth.isBefore(currentCalendarMonth);

  void selectMonth(int year, int month) {
    final maxMonth = currentCalendarMonth;
    var target = DateTime(year, month);
    if (target.isAfter(maxMonth)) {
      target = maxMonth;
    }
    if (_selectedMonth.year == target.year &&
        _selectedMonth.month == target.month) {
      return;
    }
    _selectedMonth = target;
    _pythonAnalytics = null;
    notifyListeners();
    unawaited(_refreshPythonAnalyticsOnly());
  }

  void setAnalyticsPeriod(AnalyticsPeriod period) {
    if (_analyticsPeriod != period) {
      _analyticsPeriod = period;
      _pythonAnalytics = null;
      notifyListeners();
      unawaited(_refreshPythonAnalyticsOnly());
    }
  }

  void shiftMonth(int deltaMonths) {
    final maxMonth = currentCalendarMonth;
    var target = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + deltaMonths,
    );
    if (target.isAfter(maxMonth)) {
      target = maxMonth;
    }
    if (_selectedMonth.year == target.year &&
        _selectedMonth.month == target.month) {
      return;
    }
    _selectedMonth = target;
    _pythonAnalytics = null;
    notifyListeners();
    unawaited(_refreshPythonAnalyticsOnly());
  }

  void setMonthlyBudget(int newLimitRp) {
    if (newLimitRp >= 0) {
      final prevPct = _expensePercentForMonth(
        _selectedMonth.year,
        _selectedMonth.month,
      );
      _monthlyBudgetRp = newLimitRp;
      _pythonAnalytics = null;
      _checkThresholdCrossing(
        year: _selectedMonth.year,
        month: _selectedMonth.month,
        previousPercent: prevPct,
      );
      notifyListeners();
      _enqueueAndSync(
        'POST',
        '/api/budget',
        body: {'limit_rp': newLimitRp},
        refreshAnalytics: true,
      );
    }
  }

  PinotCategory addCustomCategory({
    required String name,
    required TransactionType type,
    required Color color,
    required IconData icon,
  }) {
    final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';
    final newCat = PinotCategory(
      id: id,
      name: name.trim(),
      type: type,
      icon: icon,
      color: color,
      bgColor: color.withValues(alpha: 0.14),
      isCustom: true,
    );
    _categories.add(newCat);
    _enqueueAndSync(
      'POST',
      '/api/categories',
      body: {
        'id': id,
        'name': newCat.name,
        'type': type == TransactionType.income ? 'income' : 'expense',
        'color_hex': _colorToHex(color),
      },
    );
    notifyListeners();
    return newCat;
  }

  int transactionCountForCategory(String categoryId) =>
      _transactions.where((t) => t.categoryId == categoryId).length;

  /// Renames a custom category. Returns `null` on success, or an error message.
  String? renameCustomCategory(String id, String newName) {
    final idx = _categories.indexWhere((c) => c.id == id && c.isCustom);
    if (idx < 0) {
      return tr('Category not found.', 'Kategori tidak ditemukan.');
    }
    final name = newName.trim();
    if (name.isEmpty) {
      return tr(
        'Category name cannot be empty.',
        'Nama kategori tidak boleh kosong.',
      );
    }
    if (name.length > 40) {
      return tr(
        'Category name must be 40 characters or fewer.',
        'Nama kategori maksimal 40 karakter.',
      );
    }
    final old = _categories[idx];
    final duplicate = _categories.any(
      (c) =>
          c.id != id &&
          c.type == old.type &&
          c.name.toLowerCase() == name.toLowerCase(),
    );
    if (duplicate) {
      return tr(
        'A category with this name already exists.',
        'Kategori dengan nama ini sudah ada.',
      );
    }
    _categories[idx] = PinotCategory(
      id: old.id,
      name: name,
      type: old.type,
      icon: old.icon,
      color: old.color,
      bgColor: old.bgColor,
      isCustom: true,
    );
    _pythonAnalytics = null;
    _enqueueAndSync(
      'PUT',
      '/api/categories/${Uri.encodeComponent(id)}',
      body: {'name': name},
      refreshAnalytics: true,
    );
    notifyListeners();
    return null;
  }

  /// Deletes a custom category. If transactions use it, [moveToId] must be a
  /// different category of the same type; those transactions are moved there.
  /// Returns `null` on success, or an error message.
  String? deleteCustomCategory(String id, {String? moveToId}) {
    final idx = _categories.indexWhere((c) => c.id == id && c.isCustom);
    if (idx < 0) {
      return tr('Category not found.', 'Kategori tidak ditemukan.');
    }
    final category = _categories[idx];
    final used = transactionCountForCategory(id);
    if (used > 0) {
      final targetIdx = moveToId == null
          ? -1
          : _categories.indexWhere((c) => c.id == moveToId);
      if (targetIdx < 0 ||
          moveToId == id ||
          _categories[targetIdx].type != category.type) {
        return tr(
          'Choose another category of the same type to move your transactions to.',
          'Pilih kategori lain dengan jenis yang sama untuk memindahkan transaksimu.',
        );
      }
      for (var i = 0; i < _transactions.length; i++) {
        if (_transactions[i].categoryId == id) {
          _transactions[i] = _transactions[i].copyWith(categoryId: moveToId);
        }
      }
    }
    _categories.removeAt(idx);
    _pythonAnalytics = null;
    final query = used > 0
        ? '?reassign_to=${Uri.encodeComponent(moveToId!)}'
        : '';
    _enqueueAndSync(
      'DELETE',
      '/api/categories/${Uri.encodeComponent(id)}$query',
      refreshAnalytics: true,
    );
    notifyListeners();
    return null;
  }

  void toggleAlertThreshold(int percent) {
    if (_alertThresholds.contains(percent)) {
      _alertThresholds.remove(percent);
    } else {
      _alertThresholds.add(percent);
    }
    final sorted = _alertThresholds.toList()..sort();
    _enqueueAndSync('POST', '/api/profile', body: {'alert_thresholds': sorted});
    notifyListeners();
  }

  BudgetAlertNotification? consumePendingPopupAlert() {
    final alert = _pendingPopupAlert;
    _pendingPopupAlert = null;
    return alert;
  }

  void markAllNotificationsRead() {
    bool changed = false;
    for (int i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void clearNotifications() {
    if (_notifications.isEmpty) return;
    _notifications.clear();
    notifyListeners();
  }

  /// Highest enabled threshold (e.g. 50, 75, 90, 100) that the selected month's
  /// spending has reached, or `null` if none are active/reached.
  int? get activeReachedThreshold {
    if (!_budgetAlertsEnabled ||
        _monthlyBudgetRp <= 0 ||
        _alertThresholds.isEmpty) {
      return null;
    }
    final pct = budgetUsagePercent;
    final reached = _alertThresholds.where((t) => pct >= t).toList()..sort();
    return reached.isEmpty ? null : reached.last;
  }

  int _expensePercentForMonth(int year, int month) {
    if (_monthlyBudgetRp <= 0) return 0;
    final spent = _transactions
        .where(
          (t) =>
              t.type == TransactionType.expense &&
              t.date.year == year &&
              t.date.month == month,
        )
        .fold<int>(0, (sum, t) => sum + t.amountRp);
    return ((spent * 100) / _monthlyBudgetRp).round();
  }

  int _expenseTotalForMonth(int year, int month) {
    return _transactions
        .where(
          (t) =>
              t.type == TransactionType.expense &&
              t.date.year == year &&
              t.date.month == month,
        )
        .fold<int>(0, (sum, t) => sum + t.amountRp);
  }

  void _checkThresholdCrossing({
    required int year,
    required int month,
    required int previousPercent,
  }) {
    if (!_budgetAlertsEnabled ||
        _monthlyBudgetRp <= 0 ||
        _alertThresholds.isEmpty) {
      return;
    }
    final newPercent = _expensePercentForMonth(year, month);
    if (newPercent <= previousPercent) return;

    final crossed =
        _alertThresholds
            .where((t) => previousPercent < t && newPercent >= t)
            .toList()
          ..sort();

    int? triggeredThreshold;
    if (crossed.isNotEmpty) {
      triggeredThreshold = crossed.last;
    } else if (_alertThresholds.contains(100) && newPercent >= 100) {
      // Also notify whenever spending climbs even further past 100% over-budget
      triggeredThreshold = 100;
    }
    if (triggeredThreshold == null) return;

    final spentRp = _expenseTotalForMonth(year, month);
    final alert = BudgetAlertNotification(
      id: 'alert_${year}_${month}_${triggeredThreshold}_${DateTime.now().microsecondsSinceEpoch}',
      thresholdPercent: triggeredThreshold,
      usagePercent: newPercent,
      spentRp: spentRp,
      limitRp: _monthlyBudgetRp,
      monthLabel: AppLocale.instance.monthYear(year, month),
      createdAt: DateTime.now(),
    );
    _notifications.insert(0, alert);
    _pendingPopupAlert = alert;
  }

  void addTransaction(PinotTransaction tx) {
    final prevPct = tx.type == TransactionType.expense
        ? _expensePercentForMonth(tx.date.year, tx.date.month)
        : 0;
    _transactions.insert(0, tx);
    _sortTransactions();
    _pythonAnalytics = null;
    if (tx.type == TransactionType.expense) {
      _checkThresholdCrossing(
        year: tx.date.year,
        month: tx.date.month,
        previousPercent: prevPct,
      );
    }
    if (_pendingPopupAlert == null) {
      playSound('success');
    }
    notifyListeners();
    _enqueueAndSync(
      'POST',
      '/api/transactions',
      body: tx.toJson(),
      refreshAnalytics: true,
    );
  }

  void updateTransaction(PinotTransaction updated) {
    final index = _transactions.indexWhere((t) => t.id == updated.id);
    if (index != -1) {
      final prevPct = updated.type == TransactionType.expense
          ? _expensePercentForMonth(updated.date.year, updated.date.month)
          : 0;
      _transactions[index] = updated;
      _sortTransactions();
      _pythonAnalytics = null;
      if (updated.type == TransactionType.expense) {
        _checkThresholdCrossing(
          year: updated.date.year,
          month: updated.date.month,
          previousPercent: prevPct,
        );
      }
      notifyListeners();
      _enqueueAndSync(
        'PUT',
        '/api/transactions/${updated.id}',
        body: updated.toJson(),
        refreshAnalytics: true,
      );
    }
  }

  void deleteTransaction(String id) {
    _transactions.removeWhere((t) => t.id == id);
    _pythonAnalytics = null;
    notifyListeners();
    _enqueueAndSync('DELETE', '/api/transactions/$id', refreshAnalytics: true);
  }

  void _sortTransactions() {
    _transactions.sort((a, b) => b.date.compareTo(a.date));
  }

  bool get _hasMatchingPythonSummary {
    final summary = _pythonSummary;
    if (summary == null) return false;
    return summary['year'] == _selectedMonth.year &&
        summary['month'] == _selectedMonth.month;
  }

  Map<String, dynamic>? get _pythonSummary {
    final s = _pythonAnalytics?['summary'];
    return s is Map ? Map<String, dynamic>.from(s) : null;
  }

  Map<String, dynamic>? get _pythonForecast {
    final f = _pythonAnalytics?['forecast'] ?? _pythonSummary?['forecast'];
    return f is Map ? Map<String, dynamic>.from(f) : null;
  }

  Map<String, dynamic>? get _pythonInsight {
    final ins = _pythonAnalytics?['insight'] ?? _pythonSummary?['insight'];
    return ins is Map ? Map<String, dynamic>.from(ins) : null;
  }

  String get selectedMonthLabel =>
      AppLocale.instance.monthYear(_selectedMonth.year, _selectedMonth.month);

  List<PinotTransaction> get allTransactions =>
      List.unmodifiable(_transactions);

  List<PinotTransaction> get monthlyTransactions {
    return _transactions.where((t) {
      return t.date.year == _selectedMonth.year &&
          t.date.month == _selectedMonth.month;
    }).toList();
  }

  int get totalBalanceRp {
    if (_hasMatchingPythonSummary) {
      return (_pythonSummary!['total_balance_rp'] as num?)?.toInt() ?? 0;
    }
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
    if (_hasMatchingPythonSummary) {
      return (_pythonSummary!['monthly_income_rp'] as num?)?.toInt() ?? 0;
    }
    return monthlyTransactions
        .where((t) => t.type == TransactionType.income)
        .fold(0, (sum, t) => sum + t.amountRp);
  }

  int get monthlyExpenseRp {
    if (_hasMatchingPythonSummary) {
      return (_pythonSummary!['monthly_expense_rp'] as num?)?.toInt() ?? 0;
    }
    return monthlyTransactions
        .where((t) => t.type == TransactionType.expense)
        .fold(0, (sum, t) => sum + t.amountRp);
  }

  int get netMonthlyCashFlowRp {
    if (_hasMatchingPythonSummary) {
      return (_pythonSummary!['net_cashflow_rp'] as num?)?.toInt() ?? 0;
    }
    return monthlyIncomeRp - monthlyExpenseRp;
  }

  double get budgetUsageRatio {
    if (_monthlyBudgetRp <= 0) return 0;
    return monthlyExpenseRp / _monthlyBudgetRp;
  }

  int get budgetUsagePercent {
    if (_hasMatchingPythonSummary) {
      final b = _pythonSummary!['monthly_budget'] as Map?;
      final pct = (b?['usage_percent'] as num?)?.toInt();
      if (pct != null) return pct;
    }
    return (budgetUsageRatio * 100).round();
  }

  int get budgetRemainingRp => _monthlyBudgetRp - monthlyExpenseRp;

  bool get isBudgetWarning {
    if (_hasMatchingPythonSummary) {
      final b = _pythonSummary!['monthly_budget'] as Map?;
      if (b != null) return b['is_warning'] == true;
    }
    return _monthlyBudgetRp > 0 &&
        budgetUsagePercent >= 80 &&
        budgetUsagePercent <= 100;
  }

  bool get isOverBudget {
    if (_hasMatchingPythonSummary) {
      final b = _pythonSummary!['monthly_budget'] as Map?;
      if (b != null) return b['is_over_budget'] == true;
    }
    return _monthlyBudgetRp > 0 && budgetUsagePercent > 100;
  }

  // ------------------------------------------------------------------
  // Python Forecasting & Smart Insights (with local fallback)
  // ------------------------------------------------------------------
  int get dailyAverageBurnRp {
    if (_hasMatchingPythonSummary && _pythonForecast != null) {
      return (_pythonForecast!['daily_average_rp'] as num?)?.toInt() ?? 0;
    }
    final now = DateTime.now();
    final isCurr =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final daysInMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + 1,
      0,
    ).day;
    final elapsed = isCurr ? math.max(1, now.day) : daysInMonth;
    return (monthlyExpenseRp / elapsed).round();
  }

  int get projectedMonthlyExpenseRp {
    if (_hasMatchingPythonSummary && _pythonForecast != null) {
      return (_pythonForecast!['projected_expense_rp'] as num?)?.toInt() ?? 0;
    }
    final now = DateTime.now();
    final isCurr =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final daysInMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + 1,
      0,
    ).day;
    final remaining = isCurr ? math.max(0, daysInMonth - now.day) : 0;
    return monthlyExpenseRp + (dailyAverageBurnRp * remaining);
  }

  int get safeDailySpendRp {
    if (_hasMatchingPythonSummary && _pythonForecast != null) {
      return (_pythonForecast!['safe_daily_spend_rp'] as num?)?.toInt() ?? 0;
    }
    final now = DateTime.now();
    final isCurr =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final daysInMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + 1,
      0,
    ).day;
    final remaining = isCurr ? math.max(1, daysInMonth - now.day) : 1;
    final left = math.max(0, _monthlyBudgetRp - monthlyExpenseRp);
    return left ~/ remaining;
  }

  int get financialHealthScore {
    if (_hasMatchingPythonSummary && _pythonForecast != null) {
      return (_pythonForecast!['health_score'] as num?)?.toInt() ?? 75;
    }
    int score = 70;
    if (monthlyIncomeRp > 0) {
      final sr = (monthlyIncomeRp - monthlyExpenseRp) / monthlyIncomeRp;
      if (sr >= 0.30) {
        score += 20;
      } else if (sr >= 0.10) {
        score += 10;
      } else if (sr < 0) {
        score -= 25;
      }
    }
    if (_monthlyBudgetRp > 0) {
      final u = monthlyExpenseRp / _monthlyBudgetRp;
      if (u <= 0.75) {
        score += 10;
      } else if (u <= 1.0) {
        score -= 5;
      } else {
        score -= 25;
      }
    }
    return score.clamp(0, 100);
  }

  String get financialHealthGrade {
    if (_hasMatchingPythonSummary && _pythonForecast != null) {
      return (_pythonForecast!['health_grade'] ?? 'Healthy').toString();
    }
    final s = financialHealthScore;
    if (s >= 80) return 'Excellent';
    if (s >= 60) return 'Healthy';
    if (s >= 40) return 'Watchlist';
    return 'Critical';
  }

  String? get pythonInsightHeadline {
    if (!_hasMatchingPythonSummary) return null;
    final insight = _pythonInsight;
    return insight == null ? null : insight['headline']?.toString();
  }

  String? get pythonInsightRecommendation {
    if (!_hasMatchingPythonSummary) return null;
    final insight = _pythonInsight;
    return insight == null ? null : insight['recommendation']?.toString();
  }

  List<CategorySpendingItem> get categoryBreakdown {
    if (_hasMatchingPythonSummary) {
      final rawList = _pythonSummary!['category_breakdown'] as List<dynamic>?;
      if (rawList != null) {
        return rawList.map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          final cat = getCategoryById(
            (m['category_id'] ?? 'dining').toString(),
          );
          return CategorySpendingItem(
            category: cat,
            amountRp: (m['amount_rp'] as num?)?.toInt() ?? 0,
            percentage: (m['percentage'] as num?)?.toDouble() ?? 0.0,
          );
        }).toList();
      }
    }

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

  List<MonthlyRecapPoint> get crossMonthRecap =>
      getCrossMonthRecap(monthsCount: 6);

  /// Returns a 12-month (or [monthsCount]-month) recap ending at the current
  /// calendar month (`DateTime.now()`), so future months that have not started
  /// yet are never shown until the calendar actually reaches them.
  List<MonthlyRecapPoint> getAvailableMonthsRecap({int monthsCount = 12}) {
    final clampedCount = monthsCount.clamp(2, 12);
    final anchor = currentCalendarMonth;

    final List<MonthlyRecapPoint> result = [];
    for (int i = clampedCount - 1; i >= 0; i--) {
      final mDate = DateTime(anchor.year, anchor.month - i);
      int inc = 0;
      int exp = 0;
      int txCount = 0;
      for (final tx in _transactions) {
        if (tx.date.year == mDate.year && tx.date.month == mDate.month) {
          txCount++;
          if (tx.type == TransactionType.income) {
            inc += tx.amountRp;
          } else {
            exp += tx.amountRp;
          }
        }
      }
      final net = inc - exp;
      final sr = inc > 0 ? ((net * 100) / inc).round() : 0;
      final shortName = AppLocale.instance.monthShort(mDate.month);
      result.add(
        MonthlyRecapPoint(
          year: mDate.year,
          month: mDate.month,
          label: shortName,
          fullLabel: '$shortName ${mDate.year}',
          incomeRp: inc,
          expenseRp: exp,
          netCashFlowRp: net,
          savingsRatePercent: sr,
          transactionCount: txCount,
          isSelected:
              mDate.year == _selectedMonth.year &&
              mDate.month == _selectedMonth.month,
        ),
      );
    }
    return result;
  }

  /// Computes a flexible cross-month recap for [monthsCount] months (e.g. 3, 6, or 12)
  /// ending at the currently selected month.
  List<MonthlyRecapPoint> getCrossMonthRecap({int monthsCount = 6}) {
    final clampedCount = monthsCount.clamp(2, 12);
    if (clampedCount == 6 && _hasMatchingPythonSummary) {
      final rawRecap = _pythonAnalytics?['cross_month_recap'] as Map?;
      final rawMonths = rawRecap?['months'] as List<dynamic>?;
      if (rawMonths != null && rawMonths.length == 6) {
        return rawMonths
            .map(
              (m) => MonthlyRecapPoint.fromJson(
                Map<String, dynamic>.from(m as Map),
              ),
            )
            .toList();
      }
    }

    final List<MonthlyRecapPoint> result = [];
    for (int i = clampedCount - 1; i >= 0; i--) {
      final mDate = DateTime(_selectedMonth.year, _selectedMonth.month - i);
      int inc = 0;
      int exp = 0;
      int txCount = 0;
      for (final tx in _transactions) {
        if (tx.date.year == mDate.year && tx.date.month == mDate.month) {
          txCount++;
          if (tx.type == TransactionType.income) {
            inc += tx.amountRp;
          } else {
            exp += tx.amountRp;
          }
        }
      }
      final net = inc - exp;
      final sr = inc > 0 ? ((net * 100) / inc).round() : 0;
      final shortName = AppLocale.instance.monthShort(mDate.month);
      result.add(
        MonthlyRecapPoint(
          year: mDate.year,
          month: mDate.month,
          label: shortName,
          fullLabel: '$shortName ${mDate.year}',
          incomeRp: inc,
          expenseRp: exp,
          netCashFlowRp: net,
          savingsRatePercent: sr,
          transactionCount: txCount,
          isSelected: i == 0,
        ),
      );
    }
    return result;
  }

  /// Compares any two [MonthlyRecapPoint] months ([current] vs [baseline]).
  MonthComparisonSummary compareMonthlyRecaps(
    MonthlyRecapPoint current,
    MonthlyRecapPoint baseline,
  ) {
    double? pctDelta(int c, int p) {
      if (p <= 0) return null;
      return double.parse((((c - p) * 100.0) / p).toStringAsFixed(1));
    }

    return MonthComparisonSummary(
      currentLabel: current.fullLabel,
      previousLabel: baseline.fullLabel,
      currentIncomeRp: current.incomeRp,
      previousIncomeRp: baseline.incomeRp,
      incomeDeltaRp: current.incomeRp - baseline.incomeRp,
      incomeDeltaPercent: pctDelta(current.incomeRp, baseline.incomeRp),
      currentExpenseRp: current.expenseRp,
      previousExpenseRp: baseline.expenseRp,
      expenseDeltaRp: current.expenseRp - baseline.expenseRp,
      expenseDeltaPercent: pctDelta(current.expenseRp, baseline.expenseRp),
      currentNetRp: current.netCashFlowRp,
      previousNetRp: baseline.netCashFlowRp,
      netDeltaRp: current.netCashFlowRp - baseline.netCashFlowRp,
    );
  }

  MonthComparisonSummary get monthOverMonthComparison {
    if (_hasMatchingPythonSummary) {
      final rawRecap = _pythonAnalytics?['cross_month_recap'] as Map?;
      final rawComp = rawRecap?['comparison'] as Map?;
      if (rawComp != null) {
        return MonthComparisonSummary.fromJson(
          Map<String, dynamic>.from(rawComp),
        );
      }
    }

    final months = crossMonthRecap;
    return compareMonthlyRecaps(months.last, months[months.length - 2]);
  }

  List<TrendBarPoint> get trendBars {
    if (_hasMatchingPythonSummary &&
        _pythonAnalytics?['period'] == _periodParam) {
      final rawBars = _pythonAnalytics?['trend_bars'] as List<dynamic>?;
      if (rawBars != null && rawBars.isNotEmpty) {
        return rawBars
            .map(
              (b) =>
                  TrendBarPoint.fromJson(Map<String, dynamic>.from(b as Map)),
            )
            .toList();
      }
    }

    final now = DateTime.now();
    final isCurrentSelectedMonth =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final anchorDay = isCurrentSelectedMonth
        ? now
        : DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);

    if (_analyticsPeriod == AnalyticsPeriod.daily) {
      final weekdayNames = AppLocale.instance.isIndonesian
          ? const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']
          : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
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
      final List<TrendBarPoint> weeks = [];
      final daysInMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + 1,
        0,
      ).day;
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
        final isCurr =
            isCurrentSelectedMonth && now.day >= startDay && now.day <= endDay;
        weeks.add(
          TrendBarPoint(
            label: AppLocale.instance.isIndonesian
                ? 'M${idx + 1}'
                : 'W${idx + 1}',
            fullLabel: AppLocale.instance.isIndonesian
                ? 'Minggu ${idx + 1} ($startDay-$endDay $selectedMonthLabel)'
                : 'Week ${idx + 1} ($startDay-$endDay $selectedMonthLabel)',
            expenseRp: exp,
            incomeRp: inc,
            isCurrent: isCurr || (!isCurrentSelectedMonth && idx == 3),
          ),
        );
      }
      return weeks;
    }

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
      final mShort = AppLocale.instance.monthShort(mDate.month);
      months.add(
        TrendBarPoint(
          label: mShort,
          fullLabel: '$mShort ${mDate.year}',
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
