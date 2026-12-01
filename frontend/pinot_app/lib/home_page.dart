import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'cashflow_store.dart';
import 'pinot_logo.dart';
import 'transaction_sheets.dart';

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
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final recentTx = store.monthlyTransactions.take(3).toList();
        final breakdown = store.categoryBreakdown;
        final bars = store.trendBars;

        return SafeArea(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(store),
                const SizedBox(height: 16),

                if (store.isBudgetWarning || store.isOverBudget) ...[
                  _buildBudgetAlertBanner(store),
                  const SizedBox(height: 14),
                ],

                _buildBalanceHeroCard(store),
                const SizedBox(height: 14),

                _buildQuickActions(context, store),
                const SizedBox(height: 14),

                _buildMonthlyBudgetCard(context, store),
                const SizedBox(height: 18),

                //Cue to scroll down for Analytics
                GestureDetector(
                  onTap: _scrollToAnalytics,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: PinotColors.lightBlue.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PinotColors.secondaryBlue.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.insights_rounded,
                          size: 17,
                          color: PinotColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Spending Analytics right below',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: PinotColors.secondary,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: PinotColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 22),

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

                _buildSmartInsightCard(store, breakdown),
                const SizedBox(height: 22),

                // Recent Transactions Preview linking to Cash Flow
                _buildRecentActivitySection(context, store, recentTx),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(CashFlowStore store) {
    final firstName = store.userName.split(' ').first;
    return Row(
      children: [
        const PinotLogo(size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hi, $firstName 👋',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                ),
              ),
              Text(
                'Spend Smart. Stay in Control.',
                style: GoogleFonts.instrumentSans(
                  fontSize: 11,
                  color: PinotColors.slateText,
                ),
              ),
            ],
          ),
        ),
        _MonthSwitcherPill(store: store),
      ],
    );
  }

  Widget _buildBudgetAlertBanner(CashFlowStore store) {
    final over = store.isOverBudget;
    final bg = over ? PinotColors.expenseBg : PinotColors.warningBg;
    final fg = over ? PinotColors.expenseDark : PinotColors.warningDark;
    final iconColor = over ? PinotColors.expenseRed : PinotColors.warningAmber;
    final diffText = formatRupiah(store.budgetRemainingRp.abs());

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: iconColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: iconColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  over
                      ? 'Over Monthly Budget (${store.budgetUsagePercent}%)'
                      : 'Budget Alert: ${store.budgetUsagePercent}% Used',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  over
                      ? 'Exceeded limit by $diffText this month.'
                      : '$diffText remaining before reaching your limit.',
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
              'Adjust',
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
            blurRadius: 20,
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
                'Total Balance',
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
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${netPositive ? '+' : ''}${formatCompactRupiah(net)} this mo',
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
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
                  label: 'Income',
                  amount: formatRupiah(store.monthlyIncomeRp),
                  icon: Icons.south_west_rounded,
                  iconBg: const Color(0xFFC5FFC9),
                  iconColor: PinotColors.incomeDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BalanceSubTile(
                  label: 'Expenses',
                  amount: formatRupiah(store.monthlyExpenseRp),
                  icon: Icons.north_east_rounded,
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
            label: 'Scan QRIS',
            icon: Icons.qr_code_scanner_rounded,
            isPrimary: true,
            onTap: () => showQrisScannerSheet(context, store: store),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionButton(
            label: 'Add Income',
            icon: Icons.add_circle_outline_rounded,
            accentColor: PinotColors.incomeGreen,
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
            label: 'Add Expense',
            icon: Icons.remove_circle_outline_rounded,
            accentColor: PinotColors.expenseRed,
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
                'Monthly Budget',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => showBudgetLimitDialog(context, store: store),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Text(
                    hasBudget ? 'Edit Limit ($pct%)' : 'Set Limit',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: PinotColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasBudget) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: clampedRatio,
                minHeight: 9,
                backgroundColor: const Color(0xFFEFF3F9),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Spent: ${formatRupiah(store.monthlyExpenseRp)}',
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: PinotColors.slateText,
                  ),
                ),
                Text(
                  'Limit: ${formatRupiah(store.monthlyBudgetRp)}',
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
              'No monthly budget set yet. Tap "Set Limit" to track spending alerts.',
              style: GoogleFonts.instrumentSans(
                fontSize: 12,
                color: PinotColors.slateText,
              ),
            ),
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
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: PinotColors.lightBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.donut_large_rounded,
                size: 18,
                color: PinotColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Spending Analytics',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PinotColors.darkNavy,
                    ),
                  ),
                  Text(
                    'Visual breakdown for ${store.selectedMonthLabel}',
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11,
                      color: PinotColors.slateText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Daily / Weekly / Monthly Period Selector
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PinotColors.cardBorder),
          ),
          child: Row(
            children: AnalyticsPeriod.values.map((period) {
              final selected = store.analyticsPeriod == period;
              final label = switch (period) {
                AnalyticsPeriod.daily => 'Daily',
                AnalyticsPeriod.weekly => 'Weekly',
                AnalyticsPeriod.monthly => 'Monthly',
              };
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() => _selectedBarIndex = null);
                    store.setAnalyticsPeriod(period);
                  },
                  child: Container(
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
    final activeIdx = (_selectedBarIndex != null &&
            _selectedBarIndex! < bars.length)
        ? _selectedBarIndex!
        : bars.indexWhere((b) => b.isCurrent);
    final highlighted = activeIdx >= 0 && activeIdx < bars.length
        ? bars[activeIdx]
        : (bars.isNotEmpty ? bars.last : null);

    final title = switch (store.analyticsPeriod) {
      AnalyticsPeriod.daily => 'Last 7 Days Spending',
      AnalyticsPeriod.weekly => 'Weekly Spending (${store.selectedMonthLabel})',
      AnalyticsPeriod.monthly => '6-Month Spending Trend',
    };

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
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
                Text(
                  formatRupiah(highlighted.expenseRp),
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PinotColors.primary,
                  ),
                ),
            ],
          ),
          if (highlighted != null) ...[
            const SizedBox(height: 2),
            Text(
              'Selected: ${highlighted.fullLabel} (Tap bar to inspect)',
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
                    ? math.max(14.0, ratio * 92.0)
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
                              ? formatCompactRupiah(item.expenseRp)
                                    .replaceFirst('Rp ', '')
                              : '-',
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 9,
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
                          duration: const Duration(milliseconds: 240),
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
                                          alpha: 0.35,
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
                  width: 122,
                  height: 122,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(122, 122),
                        painter: _DonutChartPainter(items: breakdown),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Total',
                            style: GoogleFonts.instrumentSans(
                              fontSize: 10,
                              color: PinotColors.slateText,
                            ),
                          ),
                          Text(
                            formatCompactRupiah(store.monthlyExpenseRp),
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 12,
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
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: item.category.color,
                                shape: BoxShape.circle,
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
                                color: PinotColors.slateText,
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
            label: 'Income',
            amount: formatRupiah(inc),
            ratio: inc / maxVal,
            color: PinotColors.incomeGreen,
          ),
          const SizedBox(height: 12),
          _ComparisonBarRow(
            label: 'Expenses',
            amount: formatRupiah(exp),
            ratio: exp / maxVal,
            color: PinotColors.primary,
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

    String insightText;
    if (topCat == null && store.monthlyIncomeRp == 0) {
      insightText =
          'Start adding income or scanning QRIS receipts to unlock personalized monthly insights.';
    } else if (net >= 0 && topCat != null) {
      insightText =
          'Positive cash flow of ${formatRupiah(net)}! Your largest expense category is ${topCat.category.name} (${topCat.percentage.round()}% · ${formatRupiah(topCat.amountRp)}).';
    } else if (net < 0 && topCat != null) {
      insightText =
          'Expenses exceed income by ${formatRupiah(net.abs())} this month, driven mostly by ${topCat.category.name} (${topCat.percentage.round()}%).';
    } else {
      insightText =
          'Great start! You have ${formatRupiah(net)} net surplus recorded for ${store.selectedMonthLabel}.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: PinotColors.lightBlue,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: PinotColors.secondaryBlue.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            color: PinotColors.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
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
                const SizedBox(height: 4),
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
            GestureDetector(
              onTap: widget.onOpenCashFlow,
              child: Text(
                'Open Cash Flow →',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: PinotColors.primary,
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
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: cat.bgColor,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    cat.icon,
                                    color: cat.color,
                                    size: 19,
                                  ),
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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PinotColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => store.shiftMonth(-1),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.chevron_left_rounded,
                size: 18,
                color: PinotColors.darkNavy,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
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
            borderRadius: BorderRadius.circular(16),
            onTap: () => store.shiftMonth(1),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: PinotColors.darkNavy,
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
  final IconData icon;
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
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: iconColor),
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
  final IconData icon;
  final bool isPrimary;
  final Color? accentColor;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.label,
    required this.icon,
    this.isPrimary = false,
    this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isPrimary ? PinotColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: isPrimary
                ? null
                : Border.all(color: PinotColors.cardBorder),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: isPrimary
                    ? Colors.white
                    : (accentColor ?? PinotColors.primary),
              ),
              const SizedBox(height: 5),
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
    const gapRadians = 0.04;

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
