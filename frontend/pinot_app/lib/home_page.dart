import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_icons.dart';
import 'pinot_logo.dart';
import 'transaction_sheets.dart';

enum _RecapMetric { expense, income, net }

class HomePage extends StatefulWidget {
  final CashFlowStore store;
  final VoidCallback onOpenCashFlow;

  const HomePage({
    super.key,
    required this.store,
    required this.onOpenCashFlow,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _analyticsSectionKey = GlobalKey();
  int? _selectedBarIndex;
  int _recapMonthsCount = 3;
  _RecapMetric _recapMetric = _RecapMetric.expense;
  DateTime? _compareMonthA;
  DateTime? _compareMonthB;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToAnalytics() {
    final ctx = _analyticsSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.store, AppLocale.instance]),
      builder: (context, _) {
        final store = widget.store;
        final recentTx = store.monthlyTransactions.take(3).toList();
        final breakdown = store.categoryBreakdown;
        final bars = store.trendBars;

        return SafeArea(
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(overscroll: false),
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(store),
                  const SizedBox(height: 16),

                  if (store.activeReachedThreshold != null) ...[
                    _buildBudgetAlertBanner(store),
                    const SizedBox(height: 14),
                  ],

                  _buildBalanceHeroCard(store),
                  const SizedBox(height: 14),

                  _buildQuickActions(context, store),
                  const SizedBox(height: 14),

                  _buildMonthlyBudgetCard(context, store),
                  const SizedBox(height: 14),

                  _buildCrossMonthRecapCard(context, store),
                  const SizedBox(height: 16),

                // Refined Scroll Transition Pill to Analytics
                Material(
                  color: PinotColors.lightBlue.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: _scrollToAnalytics,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: PinotColors.secondaryBlue.withValues(
                            alpha: 0.38,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Center(
                              child: PinotIcon(
                                PinotVectorIcon.analyticsPie,
                                size: 15,
                                color: PinotColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              tr(
                                'Spending Analytics Overview',
                                'Ringkasan Analisis Pengeluaran',
                              ),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: PinotColors.secondary,
                              ),
                            ),
                          ),
                          Text(
                            tr('Jump', 'Lihat'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: PinotColors.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const PinotIcon(
                            PinotVectorIcon.chevronDown,
                            size: 16,
                            color: PinotColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ========================================================
                // ANALISIS SECTION (Scroll bawah dikit langsung Analisis)
                // ========================================================
                Container(
                  key: _analyticsSectionKey,
                  child: _buildAnalyticsHeader(store),
                ),
                const SizedBox(height: 14),

                _buildSpendingTrendCard(store, bars),
                const SizedBox(height: 14),

                _buildCategoryBreakdownCard(store, breakdown),
                const SizedBox(height: 14),

                _buildIncomeVsExpenseCard(store),
                const SizedBox(height: 14),

                _buildPythonForecastCard(context, store),
                const SizedBox(height: 14),

                _buildSmartInsightCard(store, breakdown),
                const SizedBox(height: 24),

                // Recent Transactions Preview linking to Cash Flow
                _buildRecentActivitySection(context, store, recentTx),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(CashFlowStore store) {
    final parts = store.userName.trim().split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : 'User';

    return Row(
      children: [
        const PinotLogo(size: 40),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Welcome back, $firstName', 'Halo lagi, $firstName'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                tr(
                  'Personal Financial Overview',
                  'Ringkasan Keuangan Pribadi',
                ),
                style: GoogleFonts.instrumentSans(
                  fontSize: 11.5,
                  color: PinotColors.slateText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: () => _showNotificationsSheet(context, store),
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: PinotColors.cardBorder),
                ),
                child: Icon(
                  store.unreadNotificationCount > 0 ||
                          store.activeReachedThreshold != null
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  size: 16,
                  color: store.unreadNotificationCount > 0
                      ? PinotColors.primary
                      : PinotColors.darkNavy,
                ),
              ),
              if (store.unreadNotificationCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: PinotColors.expenseRed,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${store.unreadNotificationCount}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: AppLocale.instance.toggleLanguage,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PinotColors.cardBorder),
            ),
            child: Text(
              AppLocale.instance.code,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: PinotColors.primary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _MonthSwitcherPill(store: store),
      ],
    );
  }

  Future<void> _showNotificationsSheet(
    BuildContext context,
    CashFlowStore store,
  ) async {
    store.markAllNotificationsRead();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ListenableBuilder(
          listenable: Listenable.merge([store, AppLocale.instance]),
          builder: (ctx, _) {
            final items = store.notifications;
            final activeThresholds = store.alertThresholds;
            return Container(
              constraints: const BoxConstraints(maxHeight: 500),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: PinotColors.outline.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Budget Notifications', 'Notifikasi Budget'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: PinotColors.darkNavy,
                          ),
                        ),
                      ),
                      if (items.isNotEmpty)
                        TextButton(
                          onPressed: store.clearNotifications,
                          child: Text(
                            tr('Clear all', 'Hapus semua'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: PinotColors.slateText,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      'Alert thresholds active:',
                      'Batas peringatan aktif:',
                    ),
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11.5,
                      color: PinotColors.slateText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: CashFlowStore.availableAlertThresholds.map((pct) {
                      final enabled = activeThresholds.contains(pct);
                      return InkWell(
                        onTap: () => store.toggleAlertThreshold(pct),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: enabled
                                ? PinotColors.lightBlue
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                enabled
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 14,
                                color: enabled
                                    ? PinotColors.primary
                                    : PinotColors.slateText,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '$pct%',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: enabled
                                      ? PinotColors.secondary
                                      : PinotColors.slateText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: PinotColors.cardBorder),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      child: Center(
                        child: Text(
                          tr(
                            'No budget alerts triggered yet. Alerts appear automatically when your spending crosses a selected threshold.',
                            'Belum ada notifikasi budget. Peringatan muncul otomatis saat pengeluaranmu melewati batas persentase yang dipilih.',
                          ),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 12,
                            color: PinotColors.slateText,
                          ),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final n = items[idx];
                          final isCrit = n.thresholdPercent >= 90;
                          final accent = isCrit
                              ? PinotColors.expenseRed
                              : (n.thresholdPercent >= 75
                                    ? PinotColors.warningAmber
                                    : PinotColors.primary);
                          final hh = n.createdAt.hour.toString().padLeft(
                            2,
                            '0',
                          );
                          final mm = n.createdAt.minute.toString().padLeft(
                            2,
                            '0',
                          );
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    Icons.notifications_active_rounded,
                                    size: 16,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr(
                                          '${n.thresholdPercent}% Threshold Reached · ${n.monthLabel}',
                                          'Batas ${n.thresholdPercent}% Tercapai · ${n.monthLabel}',
                                        ),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: PinotColors.darkNavy,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${formatRupiah(n.spentRp)} / ${formatRupiah(n.limitRp)} (${n.usagePercent}%) · $hh:$mm',
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 10.5,
                                          color: PinotColors.slateText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBudgetAlertBanner(CashFlowStore store) {
    final reached = store.activeReachedThreshold ?? 80;
    final over = store.isOverBudget || reached >= 100;
    final isHigh = reached >= 75;
    final bg = over
        ? PinotColors.expenseBg
        : (isHigh ? PinotColors.warningBg : PinotColors.lightBlue);
    final fg = over
        ? PinotColors.expenseDark
        : (isHigh ? PinotColors.warningDark : PinotColors.secondary);
    final iconColor = over
        ? PinotColors.expenseRed
        : (isHigh ? PinotColors.warningAmber : PinotColors.primary);
    final diffText = formatRupiah(store.budgetRemainingRp.abs());

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: iconColor.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: PinotIcon(
                PinotVectorIcon.alertTriangle,
                size: 18,
                color: iconColor,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  over
                      ? tr(
                          'Budget Limit Reached (${store.budgetUsagePercent}%)',
                          'Batas Budget Tercapai (${store.budgetUsagePercent}%)',
                        )
                      : tr(
                          'Budget Alert · $reached%+ (${store.budgetUsagePercent}% Used)',
                          'Peringatan Budget · $reached%+ (${store.budgetUsagePercent}% Terpakai)',
                        ),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  store.budgetRemainingRp < 0
                      ? tr(
                          'Exceeded limit by $diffText this month.',
                          'Melebihi batas sebesar $diffText bulan ini.',
                        )
                      : tr(
                          '$diffText remaining before reaching limit.',
                          'Tersisa $diffText sebelum mencapai batas.',
                        ),
                  style: GoogleFonts.instrumentSans(fontSize: 11, color: fg),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => showBudgetLimitDialog(context, store: store),
            style: TextButton.styleFrom(
              foregroundColor: fg,
              minimumSize: const Size(44, 32),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(
              tr('Adjust', 'Ubah'),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceHeroCard(CashFlowStore store) {
    final net = store.netMonthlyCashFlowRp;
    final netPositive = net >= 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [PinotColors.primary, PinotColors.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: PinotColors.primary.withValues(alpha: 0.24),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                tr('Total Balance', 'Total Saldo'),
                style: GoogleFonts.instrumentSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PinotIcon(
                      netPositive
                          ? PinotVectorIcon.arrowDownLeft
                          : PinotVectorIcon.arrowUpRight,
                      size: 11,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${netPositive ? '+' : '-'}${formatCompactRupiah(net.abs())} ${tr('net', 'bersih')}',
                      style: GoogleFonts.sourceCodePro(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatRupiah(store.totalBalanceRp),
            style: GoogleFonts.sourceCodePro(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _BalanceSubTile(
                  label: tr('Income', 'Pemasukan'),
                  amount: formatRupiah(store.monthlyIncomeRp),
                  icon: PinotVectorIcon.arrowDownLeft,
                  iconBg: const Color(0xFFC5FFC9),
                  iconColor: PinotColors.incomeDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BalanceSubTile(
                  label: tr('Expenses', 'Pengeluaran'),
                  amount: formatRupiah(store.monthlyExpenseRp),
                  icon: PinotVectorIcon.arrowUpRight,
                  iconBg: const Color(0xFFFFEDEB),
                  iconColor: PinotColors.expenseRed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context, CashFlowStore store) {
    return Row(
      children: [
        Expanded(
          child: _QuickActionButton(
            label: tr('Scan QRIS', 'Scan Struk'),
            icon: PinotVectorIcon.qrisScan,
            isPrimary: true,
            onTap: () => showQrisScannerSheet(context, store: store),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionButton(
            label: tr('Add Income', 'Pemasukan'),
            icon: PinotVectorIcon.plus,
            accentColor: PinotColors.incomeGreen,
            badgeBg: PinotColors.incomeBg.withValues(alpha: 0.65),
            onTap: () => showTransactionFormSheet(
              context,
              store: store,
              initialType: TransactionType.income,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionButton(
            label: tr('Add Expense', 'Pengeluaran'),
            icon: PinotVectorIcon.minus,
            accentColor: PinotColors.expenseRed,
            badgeBg: PinotColors.expenseBg,
            onTap: () => showTransactionFormSheet(
              context,
              store: store,
              initialType: TransactionType.expense,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyBudgetCard(BuildContext context, CashFlowStore store) {
    final hasBudget = store.monthlyBudgetRp > 0;
    final pct = store.budgetUsagePercent;
    final clampedRatio = store.budgetUsageRatio.clamp(0.0, 1.0);
    final barColor = store.isOverBudget
        ? PinotColors.expenseRed
        : (store.isBudgetWarning
              ? PinotColors.warningAmber
              : PinotColors.primary);

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                tr('Monthly Budget', 'Budget Bulanan'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                ),
              ),
              const SizedBox(width: 8),
              if (hasBudget)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: barColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$pct%',
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: barColor,
                    ),
                  ),
                ),
              const Spacer(),
              InkWell(
                onTap: () => showBudgetLimitDialog(context, store: store),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PinotIcon(
                        PinotVectorIcon.editPen,
                        size: 12,
                        color: PinotColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        hasBudget
                            ? tr('Edit Limit', 'Ubah Batas')
                            : tr('Set Limit', 'Atur Batas'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: PinotColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (hasBudget) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: clampedRatio,
                minHeight: 8.5,
                backgroundColor: const Color(0xFFEFF3F9),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${tr('Spent', 'Terpakai')} ${formatRupiah(store.monthlyExpenseRp)}',
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: PinotColors.slateText,
                  ),
                ),
                Text(
                  '${tr('Limit', 'Batas')} ${formatRupiah(store.monthlyBudgetRp)}',
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: PinotColors.darkNavy,
                  ),
                ),
              ],
            ),
          ] else
            Text(
              tr(
                'No monthly budget configured yet. Tap "Set Limit" to activate threshold alerts.',
                'Budget bulanan belum diatur. Ketuk "Atur Batas" untuk mengaktifkan peringatan.',
              ),
              style: GoogleFonts.instrumentSans(
                fontSize: 12,
                color: PinotColors.slateText,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showRecapMonthPicker(
    BuildContext context, {
    required String title,
    required List<MonthlyRecapPoint> monthsNewestFirst,
    required DateTime selectedDate,
    required ValueChanged<DateTime> onSelected,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          constraints: const BoxConstraints(maxHeight: 460),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PinotColors.outline.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: monthsNewestFirst.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, idx) {
                    final m = monthsNewestFirst[idx];
                    final isPicked =
                        m.year == selectedDate.year &&
                        m.month == selectedDate.month;
                    return InkWell(
                      onTap: () {
                        onSelected(DateTime(m.year, m.month));
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isPicked
                              ? PinotColors.lightBlue.withValues(alpha: 0.65)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isPicked
                                ? PinotColors.primary
                                : PinotColors.cardBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              m.fullLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: isPicked
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                                color: isPicked
                                    ? PinotColors.primary
                                    : PinotColors.darkNavy,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              m.transactionCount > 0
                                  ? '${tr('In', 'Masuk')} ${formatCompactRupiah(m.incomeRp)} · ${tr('Out', 'Keluar')} ${formatCompactRupiah(m.expenseRp)}'
                                  : tr('No transactions', 'Belum ada transaksi'),
                              style: GoogleFonts.sourceCodePro(
                                fontSize: 10.5,
                                color: m.transactionCount > 0
                                    ? PinotColors.slateText
                                    : PinotColors.outline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCrossMonthRecapCard(BuildContext context, CashFlowStore store) {
    final fullYearRecap = store.getAvailableMonthsRecap(monthsCount: 12);
    final monthsNewestFirst = fullYearRecap.reversed.toList();

    MonthlyRecapPoint findOrFallback(DateTime? target, MonthlyRecapPoint fb) {
      if (target == null) return fb;
      for (final m in fullYearRecap) {
        if (m.year == target.year && m.month == target.month) return m;
      }
      return fb;
    }

    final defaultA = fullYearRecap.last;
    final defaultB = fullYearRecap[fullYearRecap.length - 2];
    final currentMonth = findOrFallback(_compareMonthA, defaultA);
    final baselineMonth = findOrFallback(_compareMonthB, defaultB);
    final comp = store.compareMonthlyRecaps(currentMonth, baselineMonth);

    final visibleMonths = fullYearRecap
        .sublist(math.max(0, fullYearRecap.length - _recapMonthsCount))
        .reversed
        .toList();

    int metricValue(MonthlyRecapPoint m) => switch (_recapMetric) {
      _RecapMetric.expense => m.expenseRp,
      _RecapMetric.income => m.incomeRp,
      _RecapMetric.net => m.netCashFlowRp,
    };

    final metricLabel = switch (_recapMetric) {
      _RecapMetric.expense => tr('Expense', 'Pengeluaran'),
      _RecapMetric.income => tr('Income', 'Pemasukan'),
      _RecapMetric.net => tr('Net Flow', 'Arus Bersih'),
    };

    final metricColor = switch (_recapMetric) {
      _RecapMetric.expense => PinotColors.expenseRed,
      _RecapMetric.income => PinotColors.incomeGreen,
      _RecapMetric.net => PinotColors.primary,
    };

    final currVal = metricValue(currentMonth);
    final baseVal = metricValue(baselineMonth);
    final deltaRp = currVal - baseVal;
    final double? deltaPct = switch (_recapMetric) {
      _RecapMetric.expense => comp.expenseDeltaPercent,
      _RecapMetric.income => comp.incomeDeltaPercent,
      _RecapMetric.net =>
        baseVal != 0
            ? double.parse(
                (((currVal - baseVal) * 100.0) / baseVal.abs())
                    .toStringAsFixed(1),
              )
            : null,
    };

    final isFavorable = switch (_recapMetric) {
      _RecapMetric.expense => deltaRp <= 0,
      _RecapMetric.income => deltaRp >= 0,
      _RecapMetric.net => deltaRp >= 0,
    };

    final String summaryLine;
    if (baseVal == 0 && currVal == 0) {
      summaryLine = tr(
        'No $metricLabel recorded in ${currentMonth.label} or ${baselineMonth.label} yet.',
        'Belum ada data $metricLabel di ${currentMonth.label} maupun ${baselineMonth.label}.',
      );
    } else if (deltaRp == 0) {
      summaryLine = tr(
        'Same $metricLabel as ${baselineMonth.fullLabel}.',
        '$metricLabel sama dengan ${baselineMonth.fullLabel}.',
      );
    } else {
      final arrow = deltaRp > 0 ? '↑' : '↓';
      final directionWord = deltaRp > 0
          ? tr('higher', 'lebih tinggi')
          : tr('lower', 'lebih rendah');
      final pctText = deltaPct != null
          ? ' (${deltaPct > 0 ? '+' : ''}${deltaPct.toStringAsFixed(1)}%)'
          : '';
      summaryLine = tr(
        '$arrow ${formatRupiah(deltaRp.abs())}$pctText $directionWord than ${baselineMonth.fullLabel}',
        '$arrow ${formatRupiah(deltaRp.abs())}$pctText $directionWord dari ${baselineMonth.fullLabel}',
      );
    }

    final maxAbsMetric = visibleMonths.fold<int>(
      1,
      (prev, m) => math.max(prev, metricValue(m).abs()),
    );

    final badgeBg = (baseVal == 0 && currVal == 0)
        ? const Color(0xFFF1F5F9)
        : (isFavorable ? PinotColors.incomeBg : PinotColors.expenseBg);
    final badgeFg = (baseVal == 0 && currVal == 0)
        ? PinotColors.slateText
        : (isFavorable ? PinotColors.incomeDark : PinotColors.expenseDark);

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header + Export button
          Row(
            children: [
              const PinotIconBadge(
                icon: PinotVectorIcon.trendChart,
                iconColor: PinotColors.primary,
                backgroundColor: PinotColors.lightBlue,
                boxSize: 34,
                iconSize: 16,
                radius: 10,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Cross-Month Recap', 'Rekap Lintas Bulan'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PinotColors.darkNavy,
                      ),
                    ),
                    Text(
                      tr(
                        'Compare months & adjust view freely',
                        'Bandingkan bulan & atur tampilan bebas',
                      ),
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        color: PinotColors.slateText,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => showPythonReportSheet(context, store: store),
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: PinotColors.lightBlue,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.download_rounded,
                        size: 13,
                        color: PinotColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        tr('Export', 'Ekspor'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: PinotColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 2. Flexible controls: Metric tabs + Range selector (3M / 6M / 12M)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _RecapRangeChip(
                          label: tr('Expense', 'Keluar'),
                          selected: _recapMetric == _RecapMetric.expense,
                          onTap: () => setState(
                            () => _recapMetric = _RecapMetric.expense,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _RecapRangeChip(
                          label: tr('Income', 'Masuk'),
                          selected: _recapMetric == _RecapMetric.income,
                          onTap: () => setState(
                            () => _recapMetric = _RecapMetric.income,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _RecapRangeChip(
                          label: tr('Net', 'Bersih'),
                          selected: _recapMetric == _RecapMetric.net,
                          onTap: () =>
                              setState(() => _recapMetric = _RecapMetric.net),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final count in const [3, 6, 12])
                      _RecapRangeChip(
                        label: tr('${count}M', '${count}B'),
                        selected: _recapMonthsCount == count,
                        onTap: () => setState(() => _recapMonthsCount = count),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 3. Custom Month-vs-Month Comparison Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PinotColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Month A vs Month B — both freely selectable from all 12 months
                Row(
                  children: [
                    InkWell(
                      onTap: () => _showRecapMonthPicker(
                        context,
                        title: tr(
                          'Select First Month to Compare',
                          'Pilih Bulan Pertama',
                        ),
                        monthsNewestFirst: monthsNewestFirst,
                        selectedDate: DateTime(
                          currentMonth.year,
                          currentMonth.month,
                        ),
                        onSelected: (picked) =>
                            setState(() => _compareMonthA = picked),
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: PinotColors.primary.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              currentMonth.fullLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: PinotColors.primary,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: PinotColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'vs',
                        style: GoogleFonts.instrumentSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: PinotColors.slateText,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _showRecapMonthPicker(
                        context,
                        title: tr(
                          'Select Comparison Month',
                          'Pilih Bulan Pembanding',
                        ),
                        monthsNewestFirst: monthsNewestFirst,
                        selectedDate: DateTime(
                          baselineMonth.year,
                          baselineMonth.month,
                        ),
                        onSelected: (picked) =>
                            setState(() => _compareMonthB = picked),
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: PinotColors.outline),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              baselineMonth.fullLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PinotColors.darkNavy,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: PinotColors.darkNavy,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Side-by-side amounts
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${currentMonth.fullLabel} · $metricLabel',
                            style: GoogleFonts.instrumentSans(
                              fontSize: 10.5,
                              color: PinotColors.slateText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatRupiah(
                              currVal,
                              signed: _recapMetric == _RecapMetric.net,
                            ),
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: PinotColors.darkNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: PinotColors.cardBorder,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${baselineMonth.fullLabel} · $metricLabel',
                            style: GoogleFonts.instrumentSans(
                              fontSize: 10.5,
                              color: PinotColors.slateText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatRupiah(
                              baseVal,
                              signed: _recapMetric == _RecapMetric.net,
                            ),
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: PinotColors.slateText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Plain-language comparison takeaway pill
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    summaryLine,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4. Clean single-metric monthly list
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tr(
                  'Last $_recapMonthsCount Months · $metricLabel',
                  '$_recapMonthsCount Bulan Terakhir · $metricLabel',
                ),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: PinotColors.darkNavy,
                ),
              ),
              Text(
                tr('Tap month to open', 'Ketuk bulan untuk buka'),
                style: GoogleFonts.instrumentSans(
                  fontSize: 10.5,
                  color: PinotColors.slateText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          ...visibleMonths.map((item) {
            final val = metricValue(item);
            final ratio = (val.abs() / maxAbsMetric).clamp(0.0, 1.0);
            final isBaseline =
                item.year == baselineMonth.year &&
                item.month == baselineMonth.month;
            final barColor = _recapMetric == _RecapMetric.net
                ? (val >= 0 ? PinotColors.incomeGreen : PinotColors.expenseRed)
                : metricColor;

            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: InkWell(
                onTap: () => store.selectMonth(item.year, item.month),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: item.isSelected
                        ? PinotColors.lightBlue.withValues(alpha: 0.5)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: item.isSelected
                          ? PinotColors.primary.withValues(alpha: 0.4)
                          : (isBaseline
                                ? PinotColors.secondaryBlue.withValues(
                                    alpha: 0.5,
                                  )
                                : PinotColors.cardBorder),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            item.fullLabel,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: item.isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              color: item.isSelected
                                  ? PinotColors.primary
                                  : PinotColors.darkNavy,
                            ),
                          ),
                          if (item.isSelected || isBaseline) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: item.isSelected
                                    ? PinotColors.primary.withValues(
                                        alpha: 0.12,
                                      )
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.isSelected
                                    ? tr('Active', 'Aktif')
                                    : tr('Compared', 'Pembanding'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: item.isSelected
                                      ? PinotColors.primary
                                      : PinotColors.slateText,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            formatRupiah(
                              val,
                              signed: _recapMetric == _RecapMetric.net,
                            ),
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _recapMetric == _RecapMetric.net
                                  ? (val >= 0
                                        ? PinotColors.incomeGreen
                                        : PinotColors.expenseRed)
                                  : PinotColors.darkNavy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: val != 0 ? math.max(0.04, ratio) : 0.0,
                          minHeight: 5.5,
                          backgroundColor: const Color(0xFFEFF3F9),
                          valueColor: AlwaysStoppedAnimation<Color>(barColor),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${tr('In', 'Masuk')} ${formatCompactRupiah(item.incomeRp)}  ·  ${tr('Out', 'Keluar')} ${formatCompactRupiah(item.expenseRp)}  ·  ${item.transactionCount} tx',
                        style: GoogleFonts.instrumentSans(
                          fontSize: 10,
                          color: PinotColors.slateText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAnalyticsHeader(CashFlowStore store) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const PinotIconBadge(
              icon: PinotVectorIcon.analyticsPie,
              iconColor: PinotColors.primary,
              backgroundColor: PinotColors.lightBlue,
              boxSize: 38,
              iconSize: 18,
              radius: 11,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Spending Analytics', 'Analisis Pengeluaran'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PinotColors.darkNavy,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Text(
                    tr(
                      'Real-time breakdown for ${store.selectedMonthLabel}',
                      'Rincian real-time untuk ${store.selectedMonthLabel}',
                    ),
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11.5,
                      color: PinotColors.slateText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: PinotColors.cardBorder),
          ),
          child: Row(
            children: AnalyticsPeriod.values.map((period) {
              final selected = store.analyticsPeriod == period;
              final label = switch (period) {
                AnalyticsPeriod.daily => tr('Daily', 'Harian'),
                AnalyticsPeriod.weekly => tr('Weekly', 'Mingguan'),
                AnalyticsPeriod.monthly => tr('Monthly', 'Bulanan'),
              };
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() => _selectedBarIndex = null);
                    store.setAnalyticsPeriod(period);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: selected
                          ? PinotColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Center(
                      child: Text(
                        label,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : PinotColors.slateText,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildSpendingTrendCard(
    CashFlowStore store,
    List<TrendBarPoint> bars,
  ) {
    final maxExpense = bars.fold<int>(
      1,
      (prev, b) => math.max(prev, b.expenseRp),
    );
    final activeIdx =
        (_selectedBarIndex != null && _selectedBarIndex! < bars.length)
        ? _selectedBarIndex!
        : bars.indexWhere((b) => b.isCurrent);
    final highlighted = activeIdx >= 0 && activeIdx < bars.length
        ? bars[activeIdx]
        : (bars.isNotEmpty ? bars.last : null);

    final title = switch (store.analyticsPeriod) {
      AnalyticsPeriod.daily => '7-Day Spending Activity',
      AnalyticsPeriod.weekly => 'Weekly Trend · ${store.selectedMonthLabel}',
      AnalyticsPeriod.monthly => '6-Month Expense Trend',
    };

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PinotIcon(
                PinotVectorIcon.trendChart,
                size: 16,
                color: PinotColors.primary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: PinotColors.darkNavy,
                  ),
                ),
              ),
              if (highlighted != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: PinotColors.lightBlue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    formatRupiah(highlighted.expenseRp),
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: PinotColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          if (highlighted != null) ...[
            const SizedBox(height: 4),
            Text(
              '${highlighted.fullLabel} · Tap any bar to inspect',
              style: GoogleFonts.instrumentSans(
                fontSize: 11,
                color: PinotColors.slateText,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 132,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(bars.length, (index) {
                final item = bars[index];
                final isSelected = index == activeIdx;
                final ratio = item.expenseRp / maxExpense;
                final barHeight = item.expenseRp > 0
                    ? math.max(14.0, ratio * 90.0)
                    : 8.0;

                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _selectedBarIndex = index),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          item.expenseRp > 0
                              ? formatCompactRupiah(
                                  item.expenseRp,
                                ).replaceFirst('Rp ', '')
                              : '-',
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 9.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? PinotColors.primary
                                : PinotColors.slateText,
                          ),
                        ),
                        const SizedBox(height: 5),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          height: barHeight,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                                    colors: [
                                      PinotColors.primary,
                                      PinotColors.secondary,
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  )
                                : null,
                            color: isSelected
                                ? null
                                : (item.expenseRp > 0
                                      ? PinotColors.secondaryBlue.withValues(
                                          alpha: 0.34,
                                        )
                                      : const Color(0xFFEFF3F9)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.label,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isSelected
                                ? PinotColors.darkNavy
                                : PinotColors.slateText,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdownCard(
    CashFlowStore store,
    List<CategorySpendingItem> breakdown,
  ) {
    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Category Breakdown',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                ),
              ),
              const Spacer(),
              Text(
                formatRupiah(store.monthlyExpenseRp),
                style: GoogleFonts.sourceCodePro(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: PinotColors.darkNavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (breakdown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'No expenses recorded for ${store.selectedMonthLabel}.',
                  style: GoogleFonts.instrumentSans(
                    fontSize: 12,
                    color: PinotColors.slateText,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 124,
                  height: 124,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(124, 124),
                        painter: _DonutChartPainter(items: breakdown),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SPENT',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: PinotColors.slateText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatCompactRupiah(store.monthlyExpenseRp),
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: PinotColors.darkNavy,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    children: breakdown.map((item) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: item.category.bgColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                    child: PinotIcon(
                                      categoryVectorIcon(item.category.id),
                                      size: 12,
                                      color: item.category.color,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item.category.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.instrumentSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: PinotColors.darkNavy,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${item.percentage.round()}%',
                                  style: GoogleFonts.sourceCodePro(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PinotColors.darkNavy,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: (item.percentage / 100.0).clamp(
                                  0.0,
                                  1.0,
                                ),
                                minHeight: 4,
                                backgroundColor: const Color(0xFFEFF3F9),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  item.category.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildIncomeVsExpenseCard(CashFlowStore store) {
    final inc = store.monthlyIncomeRp;
    final exp = store.monthlyExpenseRp;
    final maxVal = math.max(1, math.max(inc, exp));
    final savingsRate = inc > 0 ? (((inc - exp) / inc) * 100).round() : 0;

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Income vs. Expenses',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: savingsRate >= 0
                      ? PinotColors.incomeBg
                      : PinotColors.expenseBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  inc > 0
                      ? (savingsRate >= 0
                            ? 'Saved $savingsRate%'
                            : 'Deficit ${savingsRate.abs()}%')
                      : 'No income yet',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: savingsRate >= 0
                        ? PinotColors.incomeDark
                        : PinotColors.expenseDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ComparisonBarRow(
            label: 'Total Inflow',
            amount: formatRupiah(inc),
            ratio: inc / maxVal,
            color: PinotColors.incomeGreen,
          ),
          const SizedBox(height: 12),
          _ComparisonBarRow(
            label: 'Total Outflow',
            amount: formatRupiah(exp),
            ratio: exp / maxVal,
            color: PinotColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildPythonForecastCard(BuildContext context, CashFlowStore store) {
    final hasData = store.monthlyTransactions.isNotEmpty;
    final now = DateTime.now();
    final isCurrentMonth =
        store.selectedMonth.year == now.year &&
        store.selectedMonth.month == now.month;
    final isPastMonth =
        store.selectedMonth.year < now.year ||
        (store.selectedMonth.year == now.year &&
            store.selectedMonth.month < now.month);
    final daysInMonth = DateTime(
      store.selectedMonth.year,
      store.selectedMonth.month + 1,
      0,
    ).day;
    final remainingDays = isCurrentMonth
        ? math.max(1, daysInMonth - now.day)
        : 0;

    final score = store.financialHealthScore;
    final grade = store.financialHealthGrade;
    final scoreColor = !hasData
        ? PinotColors.slateText
        : (score >= 80
              ? PinotColors.incomeGreen
              : (score >= 60 ? PinotColors.primary : PinotColors.warningAmber));

    final leftTitle = isPastMonth
        ? tr('Total Spent', 'Total Pengeluaran')
        : tr('Projected Month-End', 'Estimasi Akhir Bulan');
    final leftValue = isPastMonth
        ? formatRupiah(store.monthlyExpenseRp)
        : formatRupiah(store.projectedMonthlyExpenseRp);
    final leftSubtitle = isPastMonth
        ? tr(
            'Actual total in ${store.selectedMonthLabel}',
            'Total aktual di ${store.selectedMonthLabel}',
          )
        : tr(
            'Est. at ${formatCompactRupiah(store.dailyAverageBurnRp)}/day avg',
            'Rata-rata ${formatCompactRupiah(store.dailyAverageBurnRp)}/hari',
          );

    final overBudget = store.budgetRemainingRp < 0;
    final rightTitle = isPastMonth
        ? (overBudget
              ? tr('Over Budget', 'Melebihi Budget')
              : tr('Budget Remaining', 'Sisa Budget'))
        : tr('Safe Daily Limit', 'Batas Aman Harian');
    final rightValue = store.monthlyBudgetRp <= 0
        ? tr('Not set', 'Belum diatur')
        : (isPastMonth
              ? formatRupiah(store.budgetRemainingRp.abs())
              : '${formatRupiah(store.safeDailySpendRp)}/${tr('day', 'hari')}');
    final rightSubtitle = store.monthlyBudgetRp <= 0
        ? tr('Set monthly budget to enable', 'Atur budget bulanan dulu')
        : (isPastMonth
              ? tr(
                  'From ${formatCompactRupiah(store.monthlyBudgetRp)} limit',
                  'Dari batas ${formatCompactRupiah(store.monthlyBudgetRp)}',
                )
              : tr(
                  'Remaining budget ÷ $remainingDays days left',
                  'Sisa budget ÷ $remainingDays hari tersisa',
                ));
    final rightValueColor = overBudget
        ? PinotColors.expenseRed
        : PinotColors.primary;

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isPastMonth
                          ? tr(
                              'Monthly Budget Summary',
                              'Ringkasan Budget Bulanan',
                            )
                          : tr(
                              'Month-End Forecast & Health',
                              'Prediksi Akhir Bulan & Skor',
                            ),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PinotColors.darkNavy,
                      ),
                    ),
                    Text(
                      store.selectedMonthLabel,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        color: PinotColors.slateText,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  hasData
                      ? '${tr('Score', 'Skor')} $score/100 · $grade'
                      : tr('No Data Yet', 'Belum Ada Data'),
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: scoreColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!hasData)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PinotColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PinotColors.cardBorder),
              ),
              child: Text(
                tr(
                  'No transactions recorded in ${store.selectedMonthLabel} yet. Add income or expenses to see spending forecast, safe daily budget, and health score.',
                  'Belum ada transaksi di ${store.selectedMonthLabel}. Tambahkan pemasukan atau pengeluaran untuk melihat prediksi akhir bulan, batas harian aman, dan skor kesehatan keuangan.',
                ),
                style: GoogleFonts.instrumentSans(
                  fontSize: 11.5,
                  color: PinotColors.slateText,
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: PinotColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PinotColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          leftTitle,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: PinotColors.slateText,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          leftValue,
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: PinotColors.darkNavy,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          leftSubtitle,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 10,
                            color: PinotColors.slateText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: PinotColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PinotColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rightTitle,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: PinotColors.slateText,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          rightValue,
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: rightValueColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          rightSubtitle,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 10,
                            color: PinotColors.slateText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSmartInsightCard(
    CashFlowStore store,
    List<CategorySpendingItem> breakdown,
  ) {
    final net = store.netMonthlyCashFlowRp;
    final topCat = breakdown.isNotEmpty ? breakdown.first : null;
    final pyHeadline = store.pythonInsightHeadline;
    final pyAdvice = store.pythonInsightRecommendation;

    String insightText;
    if (pyHeadline != null && pyHeadline.isNotEmpty) {
      insightText = pyAdvice != null && pyAdvice.isNotEmpty
          ? '$pyHeadline\n$pyAdvice'
          : pyHeadline;
    } else if (topCat == null && store.monthlyIncomeRp == 0) {
      insightText =
          'Add income or scan QRIS receipts to generate automated monthly insights.';
    } else if (net >= 0 && topCat != null) {
      insightText =
          'Positive surplus of ${formatRupiah(net)}! Largest category is ${topCat.category.name} (${topCat.percentage.round()}% · ${formatRupiah(topCat.amountRp)}).';
    } else if (net < 0 && topCat != null) {
      insightText =
          'Expenses exceed income by ${formatRupiah(net.abs())}, driven primarily by ${topCat.category.name} (${topCat.percentage.round()}%).';
    } else {
      insightText =
          'Healthy balance with ${formatRupiah(net)} net surplus recorded for ${store.selectedMonthLabel}.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: PinotColors.lightBlue,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: PinotColors.secondaryBlue.withValues(alpha: 0.42),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: PinotIcon(
                PinotVectorIcon.sparkInsight,
                size: 17,
                color: PinotColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Cash Flow Insight',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: PinotColors.secondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  insightText,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 12,
                    height: 1.45,
                    color: PinotColors.darkNavy,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivitySection(
    BuildContext context,
    CashFlowStore store,
    List<PinotTransaction> recentTx,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Recent Activity',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: PinotColors.darkNavy,
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: widget.onOpenCashFlow,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View Cash Flow',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PinotColors.primary,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const PinotIcon(
                      PinotVectorIcon.chevronRight,
                      size: 14,
                      color: PinotColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: recentTx.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text(
                      'No transactions in ${store.selectedMonthLabel} yet.',
                      style: GoogleFonts.instrumentSans(
                        fontSize: 12,
                        color: PinotColors.slateText,
                      ),
                    ),
                  ),
                )
              : Column(
                  children: List.generate(recentTx.length, (i) {
                    final tx = recentTx[i];
                    final cat = store.getCategoryById(tx.categoryId);
                    final isIncome = tx.type == TransactionType.income;
                    return Column(
                      children: [
                        InkWell(
                          onTap: () => showTransactionFormSheet(
                            context,
                            store: store,
                            existing: tx,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                PinotIconBadge(
                                  icon: categoryVectorIcon(cat.id),
                                  iconColor: cat.color,
                                  backgroundColor: cat.bgColor,
                                  boxSize: 38,
                                  iconSize: 17,
                                  radius: 11,
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tx.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: PinotColors.darkNavy,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${cat.name} · ${tx.paymentMethod}',
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 11,
                                          color: PinotColors.slateText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  formatRupiah(tx.amountRp, type: tx.type),
                                  style: GoogleFonts.sourceCodePro(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isIncome
                                        ? PinotColors.incomeGreen
                                        : PinotColors.darkNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (i < recentTx.length - 1)
                          const Divider(
                            height: 1,
                            indent: 49,
                            color: PinotColors.cardBorder,
                          ),
                      ],
                    );
                  }),
                ),
        ),
      ],
    );
  }
}

class _MonthSwitcherPill extends StatelessWidget {
  final CashFlowStore store;

  const _MonthSwitcherPill({required this.store});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PinotColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => store.shiftMonth(-1),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: PinotIcon(
                PinotVectorIcon.chevronLeft,
                size: 14,
                color: PinotColors.darkNavy,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Text(
              store.selectedMonthLabel,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: PinotColors.darkNavy,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: store.canGoToNextMonth ? () => store.shiftMonth(1) : null,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: PinotIcon(
                PinotVectorIcon.chevronRight,
                size: 14,
                color: store.canGoToNextMonth
                    ? PinotColors.darkNavy
                    : PinotColors.outline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceSubTile extends StatelessWidget {
  final String label;
  final String amount;
  final PinotVectorIcon icon;
  final Color iconBg;
  final Color iconColor;

  const _BalanceSubTile({
    required this.label,
    required this.amount,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(child: PinotIcon(icon, size: 14, color: iconColor)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                Text(
                  amount,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final String label;
  final PinotVectorIcon icon;
  final bool isPrimary;
  final Color? accentColor;
  final Color? badgeBg;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.label,
    required this.icon,
    this.isPrimary = false,
    this.accentColor,
    this.badgeBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isPrimary
        ? Colors.white
        : (accentColor ?? PinotColors.primary);

    return Material(
      color: isPrimary ? PinotColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: isPrimary
                ? null
                : Border.all(color: PinotColors.cardBorder),
          ),
          child: Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isPrimary
                      ? Colors.white.withValues(alpha: 0.18)
                      : (badgeBg ?? PinotColors.lightBlue),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(child: PinotIcon(icon, size: 17, color: fg)),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isPrimary ? Colors.white : PinotColors.darkNavy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComparisonBarRow extends StatelessWidget {
  final String label;
  final String amount;
  final double ratio;
  final Color color;

  const _ComparisonBarRow({
    required this.label,
    required this.amount,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: GoogleFonts.instrumentSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: PinotColors.slateText,
              ),
            ),
            Text(
              amount,
              style: GoogleFonts.sourceCodePro(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: PinotColors.darkNavy,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: const Color(0xFFEFF3F9),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _SurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PinotColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: PinotColors.darkNavy.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final List<CategorySpendingItem> items;

  _DonutChartPainter({required this.items});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 15.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..color = const Color(0xFFEFF3F9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, bgPaint);

    if (items.isEmpty) return;

    double startAngle = -math.pi / 2;
    const gapRadians = 0.045;

    for (final item in items) {
      final sweep = (item.percentage / 100.0) * (2 * math.pi);
      final adjustedSweep = items.length > 1
          ? math.max(0.02, sweep - gapRadians)
          : sweep;

      final segPaint = Paint()
        ..color = item.category.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, adjustedSweep, false, segPaint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.items != items;
  }
}

class _RecapRangeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RecapRangeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? PinotColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : PinotColors.slateText,
            ),
          ),
        ),
      ),
    );
  }
}
