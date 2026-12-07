import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_icons.dart';
import 'pinot_logo.dart';
import 'pinot_motion.dart';
import 'pinot_toast.dart';
import 'transaction_sheets.dart';

enum _RecapMetric { expense, income, net }

class HomePage extends StatefulWidget {
  final CashFlowStore store;
  final VoidCallback onOpenCashFlow;
  final ValueChanged<String>? onOpenCashFlowCategory;

  const HomePage({
    super.key,
    required this.store,
    required this.onOpenCashFlow,
    this.onOpenCashFlowCategory,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _segmentToggleKey = GlobalKey();
  final GlobalKey _analyticsHeaderKey = GlobalKey();
  final GlobalKey _smartInsightKey = GlobalKey();
  Timer? _guideHighlightTimer;
  bool _highlightAnalyticsGuide = false;
  late final AnimationController _heroGradientCtrl;
  int? _selectedBarIndex;
  String? _selectedCategoryId;
  int _recapMonthsCount = 3;
  _RecapMetric _recapMetric = _RecapMetric.expense;
  DateTime? _compareMonthA;
  DateTime? _compareMonthB;
  double _whatIfDailyCutRp = 0;
  int? _selectedStreakDayIndex;
  int _heroSlideDirection = 1;
  int _heroBlockedShakeCount = 0;
  int _homeSegmentIndex = 0;
  final ValueNotifier<double> _scrollOffsetNotifier = ValueNotifier<double>(0);
  final ValueNotifier<Offset> _heroHoverNotifier = ValueNotifier<Offset>(
    Offset.zero,
  );
  final ValueNotifier<double> _heroDragDxNotifier = ValueNotifier<double>(0);
  final ValueNotifier<bool> _heroDraggingNotifier = ValueNotifier<bool>(false);

  void _onHomeScroll() {
    if (!_scrollController.hasClients) return;
    final next = _scrollController.offset.clamp(0.0, 220.0);
    if (next != _scrollOffsetNotifier.value) {
      _scrollOffsetNotifier.value = next;
    }
  }

  @override
  void initState() {
    super.initState();
    _heroGradientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _scrollController.addListener(_onHomeScroll);
  }

  @override
  void dispose() {
    _guideHighlightTimer?.cancel();
    _scrollController.removeListener(_onHomeScroll);
    _scrollOffsetNotifier.dispose();
    _heroHoverNotifier.dispose();
    _heroDragDxNotifier.dispose();
    _heroDraggingNotifier.dispose();
    _heroGradientCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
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
          bottom: false,
          child: RefreshIndicator(
            color: PinotPalette.of(context).accent,
            onRefresh: () async {
              HapticFeedback.lightImpact();
              if (store.pendingSyncCount > 0) {
                await store.retryPendingSync();
              }
              await store.refreshFromPythonEngine();
            },
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(overscroll: false),
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 108),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(store),
                    const SizedBox(height: 16),

                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: store.shouldShowTransactionReminder
                          ? Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _buildTransactionReminderBanner(store),
                            )
                          : const SizedBox.shrink(),
                    ),

                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: store.activeReachedThreshold != null
                          ? Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _buildBudgetAlertBanner(store),
                            )
                          : const SizedBox.shrink(),
                    ),

                    _buildBalanceHeroCard(store),
                    const SizedBox(height: 12),

                    _buildCashInOutBentoRow(store),
                    const SizedBox(height: 14),

                    _buildQuickActions(context, store),
                    const SizedBox(height: 10),

                    _buildQuickAddPresetsRow(context, store),
                    const SizedBox(height: 14),

                    KeyedSubtree(
                      key: _segmentToggleKey,
                      child: _buildHomeSegmentToggle(),
                    ),
                    const SizedBox(height: 14),

                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.025),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _homeSegmentIndex == 0
                          ? Column(
                              key: const ValueKey('home_seg_overview'),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PinotStaggeredEntrance(
                                  index: 0,
                                  child: _buildMonthlyBudgetCard(context, store),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 1,
                                  child: _buildWeeklyStreakCard(store),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 2,
                                  child: _buildSavingsGoalsCard(context, store),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 3,
                                  child: _buildRecentActivitySection(
                                    context,
                                    store,
                                    recentTx,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              key: const ValueKey('home_seg_analytics'),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PinotStaggeredEntrance(
                                  index: 0,
                                  child: KeyedSubtree(
                                    key: _analyticsHeaderKey,
                                    child: _buildAnalyticsHeader(store),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 1,
                                  child: _buildSpendingTrendCard(store, bars),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 2,
                                  child: _buildCategoryBreakdownCard(
                                    store,
                                    breakdown,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 3,
                                  child: _buildIncomeVsExpenseCard(store),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 4,
                                  child: _buildPythonForecastCard(
                                    context,
                                    store,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 5,
                                  child: _buildCrossMonthRecapCard(
                                    context,
                                    store,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                PinotStaggeredEntrance(
                                  index: 6,
                                  child: KeyedSubtree(
                                    key: _smartInsightKey,
                                    child: _buildSmartInsightCard(
                                      store,
                                      breakdown,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHomeSegmentToggle() {
    final p = PinotPalette.of(context);
    final items = <({String label, IconData icon})>[
      (label: tr('Overview', 'Ringkasan'), icon: Icons.dashboard_rounded),
      (label: tr('Analytics', 'Analitik'), icon: Icons.insights_rounded),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: List.generate(items.length, (i) {
          final active = _homeSegmentIndex == i;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_homeSegmentIndex != i) {
                  HapticFeedback.selectionClick();
                  widget.store.playSound('tap');
                  setState(() => _homeSegmentIndex = i);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: active ? p.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      items[i].icon,
                      size: 15,
                      color: active
                          ? (p.isDark ? const Color(0xFF121212) : Colors.white)
                          : p.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      items[i].label,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: active
                            ? (p.isDark
                                  ? const Color(0xFF121212)
                                  : Colors.white)
                            : p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildHeader(CashFlowStore store) {
    final p = PinotPalette.of(context);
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
                  color: p.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                tr('Personal Financial Overview', 'Ringkasan Keuangan Pribadi'),
                style: GoogleFonts.instrumentSans(
                  fontSize: 11.5,
                  color: p.textSecondary,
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
                  color: p.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.border),
                ),
                child: Icon(
                  store.unreadNotificationCount > 0 ||
                          store.activeReachedThreshold != null
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  size: 16,
                  color: store.unreadNotificationCount > 0
                      ? p.accent
                      : p.textPrimary,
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
                      color: p.expense,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${store.unreadNotificationCount}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: p.isDark
                            ? const Color(0xFF121212)
                            : Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: store.toggleLanguage,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: p.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Text(
              AppLocale.instance.code,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: p.accent,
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
            final p = PinotPalette.of(ctx);
            final items = store.notifications;
            final activeThresholds = store.alertThresholds;
            return Container(
              constraints: const BoxConstraints(maxHeight: 500),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              decoration: BoxDecoration(
                color: p.modalBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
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
                            color: PinotPalette.of(ctx).textPrimary,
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
                              color: PinotPalette.of(context).textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('Alert thresholds active:', 'Batas peringatan aktif:'),
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11.5,
                      color: PinotPalette.of(context).textSecondary,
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
                                ? PinotPalette.of(ctx).accentSoftBg
                                : PinotPalette.of(ctx).nestedBg,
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
                                    ? PinotPalette.of(ctx).accent
                                    : PinotPalette.of(ctx).textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '$pct%',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: enabled
                                      ? PinotPalette.of(ctx).accent
                                      : PinotPalette.of(ctx).textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: PinotPalette.of(ctx).border),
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
                            color: PinotPalette.of(context).textSecondary,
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
                              color: PinotPalette.of(ctx).nestedBg,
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
                                          color: PinotPalette.of(ctx)
                                              .textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${formatRupiah(n.spentRp)} / ${formatRupiah(n.limitRp)} (${n.usagePercent}%) · $hh:$mm',
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 10.5,
                                          color: PinotPalette.of(context)
                                              .textSecondary,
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

  Widget _buildTransactionReminderBanner(CashFlowStore store) {
    final p = PinotPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.accentSoftBg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: p.accent.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.cardBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.edit_calendar_outlined,
              size: 18,
              color: p.accent,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr("Log today's transactions", 'Catat transaksi hari ini'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(
                    'Keep your cash flow up to date.',
                    'Pastikan arus kasmu tetap terbaru.',
                  ),
                  style: GoogleFonts.instrumentSans(
                    fontSize: 11,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => showTransactionFormSheet(context, store: store),
            style: TextButton.styleFrom(
              foregroundColor: p.accent,
              minimumSize: const Size(44, 32),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(
              tr('Add', 'Tambah'),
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
    final p = PinotPalette.of(context);
    final net = store.netMonthlyCashFlowRp;
    final netPositive = net >= 0;
    final hidden = store.hideBalance;
    final heroTextColor = p.isDark ? const Color(0xFFE0E0E0) : Colors.white;

    void switchHeroMonth(int delta) {
      if (delta > 0 && !store.canGoToNextMonth) {
        HapticFeedback.lightImpact();
        store.playSound('blocked');
        setState(() => _heroBlockedShakeCount++);
        showPinotToast(
          context,
          message: tr('Already on the latest month', 'Sudah di bulan terbaru'),
          subtitle: store.selectedMonthLabel,
          tone: PinotToastTone.info,
          icon: Icons.calendar_today_rounded,
          duration: const Duration(milliseconds: 2200),
        );
        return;
      }
      HapticFeedback.selectionClick();
      store.playSound('swoosh');
      setState(() {
        _heroSlideDirection = delta >= 0 ? 1 : -1;
        _selectedBarIndex = null;
        _selectedCategoryId = null;
      });
      store.shiftMonth(delta);
    }

    final monthKey = '${store.selectedMonth.year}-${store.selectedMonth.month}';

    final reducedMotion = pinotReducedMotion(context);

    return PinotShakeBox(
      trigger: _heroBlockedShakeCount,
      child: ValueListenableBuilder<double>(
        valueListenable: _scrollOffsetNotifier,
        builder: (context, scrollOffset, heroStack) {
          final parallaxProgress = reducedMotion
              ? 0.0
              : (scrollOffset / 200.0).clamp(0.0, 1.0);
          final parallaxY = parallaxProgress * 14.0;
          final parallaxScale = 1.0 - (parallaxProgress * 0.028);
          return Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..translateByDouble(0.0, parallaxY, 0.0, 1.0)
              ..scaleByDouble(parallaxScale, parallaxScale, 1.0, 1.0),
            child: heroStack,
          );
        },
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Back stacked card peeking beneath (rises & scales up smoothly as you drag)
              Positioned.fill(
                child: IgnorePointer(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _heroDragDxNotifier,
                    builder: (context, dragDx, backCard) {
                      final dragRatio = (dragDx.abs() / 90.0).clamp(0.0, 1.0);
                      final backScale = 0.94 + (dragRatio * 0.05);
                      final backOffsetY = 12.0 - (dragRatio * 8.0);
                      return Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.identity()
                          ..translateByDouble(0.0, backOffsetY, 0.0, 1.0)
                          ..scaleByDouble(backScale, backScale, 1.0, 1.0),
                        child: backCard,
                      );
                    },
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          colors: p.isDark
                              ? [
                                  const Color(0xFF1A2D4A)
                                      .withValues(alpha: 0.72),
                                  const Color(0xFF101D32)
                                      .withValues(alpha: 0.72),
                                ]
                              : [
                                  const Color(0xFF3B82F6)
                                      .withValues(alpha: 0.42),
                                  const Color(0xFF0EA5E9)
                                      .withValues(alpha: 0.34),
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: p.isDark
                              ? const Color(0xFF2D476E).withValues(alpha: 0.5)
                              : Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Active draggable & liftable hero card with butter-smooth 3D tilt & swap
              LayoutBuilder(
                builder: (context, constraints) => MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  onHover: (event) {
                    if (reducedMotion || _heroDraggingNotifier.value) return;
                    final w =
                        constraints.maxWidth > 0 ? constraints.maxWidth : 340.0;
                    const h = 230.0;
                    final nx = ((event.localPosition.dx / w) * 2.0 - 1.0).clamp(
                      -1.0,
                      1.0,
                    );
                    final ny = ((event.localPosition.dy / h) * 2.0 - 1.0).clamp(
                      -1.0,
                      1.0,
                    );
                    _heroHoverNotifier.value = Offset(nx, ny);
                  },
                  onExit: (_) {
                    if (_heroHoverNotifier.value != Offset.zero) {
                      _heroHoverNotifier.value = Offset.zero;
                    }
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: (_) {
                      HapticFeedback.selectionClick();
                      _heroDraggingNotifier.value = true;
                      _heroDragDxNotifier.value = 0;
                    },
                    onHorizontalDragUpdate: (details) {
                      _heroDragDxNotifier.value =
                          (_heroDragDxNotifier.value + details.delta.dx * 0.88)
                              .clamp(-96.0, 96.0);
                    },
                    onHorizontalDragCancel: () {
                      _heroDraggingNotifier.value = false;
                      _heroDragDxNotifier.value = 0;
                    },
                    onHorizontalDragEnd: (details) {
                      final vx = details.primaryVelocity ?? 0;
                      final dx = _heroDragDxNotifier.value;
                      _heroDraggingNotifier.value = false;
                      _heroDragDxNotifier.value = 0;
                      if (dx <= -28 || vx <= -160) {
                        switchHeroMonth(1);
                      } else if (dx >= 28 || vx >= 160) {
                        switchHeroMonth(-1);
                      }
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 340),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        final isIncoming =
                            child.key == ValueKey<String>(monthKey);
                        final dir = _heroSlideDirection.toDouble();
                        if (isIncoming) {
                          final scaleAnim = Tween<double>(
                            begin: 0.93,
                            end: 1.0,
                          ).animate(animation);
                          final offsetAnim = Tween<Offset>(
                            begin: Offset(dir * 0.08, 0.05),
                            end: Offset.zero,
                          ).animate(animation);
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: offsetAnim,
                              child: ScaleTransition(
                                scale: scaleAnim,
                                child: child,
                              ),
                            ),
                          );
                        } else {
                          final outOffset = Tween<Offset>(
                            begin: Offset(-dir * 0.34, -0.04),
                            end: Offset.zero,
                          ).animate(animation);
                          final outRotate = Tween<double>(
                            begin: -dir * 0.045,
                            end: 0.0,
                          ).animate(animation);
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: outOffset,
                              child: AnimatedBuilder(
                                animation: outRotate,
                                builder: (context, c) => Transform.rotate(
                                  angle: outRotate.value,
                                  child: c,
                                ),
                                child: child,
                              ),
                            ),
                          );
                        }
                      },
                      child: KeyedSubtree(
                        key: ValueKey<String>(monthKey),
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _heroDragDxNotifier,
                            _heroDraggingNotifier,
                            _heroHoverNotifier,
                          ]),
                          builder: (context, child) {
                            final isDragging = _heroDraggingNotifier.value;
                            final dragDx = _heroDragDxNotifier.value;
                            final hover = (reducedMotion || isDragging)
                                ? Offset.zero
                                : _heroHoverNotifier.value;
                            final dragRatio =
                                (dragDx.abs() / 90.0).clamp(0.0, 1.0);
                            final cardTilt =
                                (dragDx / 420.0).clamp(-0.075, 0.075);
                            final liftScale = isDragging
                                ? (1.014 + dragRatio * 0.010)
                                : 1.0;
                            final liftY = isDragging
                                ? (-4.0 - dragRatio * 2.5)
                                : 0.0;
                            final isHovered = hover.distance > 0.01;
                            final cardMatrix = Matrix4.identity()
                              ..setEntry(3, 2, 0.0010)
                              ..translateByDouble(dragDx, liftY, 0.0, 1.0)
                              ..rotateX(-hover.dy * 0.022)
                              ..rotateY(hover.dx * 0.026)
                              ..rotateZ(cardTilt)
                              ..scaleByDouble(liftScale, liftScale, 1.0, 1.0);
                            return RepaintBoundary(
                              child: Transform(
                                alignment: Alignment.center,
                                transform: cardMatrix,
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(22),
                                    border: p.isDark
                                        ? Border.all(
                                            color: const Color(0xFF2D476E),
                                          )
                                        : null,
                                    boxShadow: [
                                      BoxShadow(
                                        color: (p.isDark
                                                ? Colors.black
                                                : PinotColors.primary)
                                            .withValues(
                                              alpha: isDragging
                                                  ? (p.isDark ? 0.46 : 0.34)
                                                  : 0.22,
                                            ),
                                        blurRadius: isDragging ? 28 : 20,
                                        offset: Offset(
                                          0,
                                          isDragging ? 13 : 9,
                                        ),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(22),
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: RepaintBoundary(
                                            child: AnimatedBuilder(
                                              animation: _heroGradientCtrl,
                                              builder: (context, _) =>
                                                  CustomPaint(
                                                    painter:
                                                        _FlowyHeroBackgroundPainter(
                                                          progress:
                                                              reducedMotion
                                                                  ? 0.0
                                                                  : _heroGradientCtrl
                                                                      .value,
                                                          isDark: p.isDark,
                                                        ),
                                                  ),
                                            ),
                                          ),
                                        ),
                                        if (isHovered)
                                          Positioned.fill(
                                            child: IgnorePointer(
                                              child: RepaintBoundary(
                                                child: CustomPaint(
                                                  painter:
                                                      _HeroCursorPixelGlowPainter(
                                                        hover: hover,
                                                        isDark: p.isDark,
                                                        progress:
                                                            _heroGradientCtrl
                                                                .value,
                                                      ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        Padding(
                                          padding: const EdgeInsets.all(20),
                                          child: child!,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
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
                                color: heroTextColor.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: store.toggleHideBalance,
                              borderRadius: BorderRadius.circular(14),
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: Icon(
                                  hidden
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  size: 15,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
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
                                    hidden
                                        ? '•••• ${tr('net', 'bersih')}'
                                        : '${netPositive ? '+' : '-'}${formatCompactRupiah(net.abs())} ${tr('net', 'bersih')}',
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
                        SizedBox(
                          height: 36,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: hidden
                                  ? Text(
                                      'Rp ••••••••',
                                      key: const ValueKey('bal_hidden'),
                                      style: GoogleFonts.sourceCodePro(
                                        fontSize: 28,
                                        height: 1.15,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: 1.5,
                                      ),
                                    )
                                  : TweenAnimationBuilder<double>(
                                      key: const ValueKey('bal_visible'),
                                      tween: Tween<double>(
                                        end: store.totalBalanceRp.toDouble(),
                                      ),
                                      duration: const Duration(
                                        milliseconds: 360,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, val, _) => Text(
                                        formatRupiah(val.round()),
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 28,
                                          height: 1.15,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  end: store.monthlyIncomeRp.toDouble(),
                                ),
                                duration: const Duration(milliseconds: 380),
                                curve: Curves.easeOutCubic,
                                builder: (context, val, _) => _BalanceSubTile(
                                  label: tr('Income', 'Pemasukan'),
                                  amount: hidden
                                      ? 'Rp ••••••'
                                      : formatRupiah(val.round()),
                                  icon: PinotVectorIcon.arrowDownLeft,
                                  iconBg: const Color(0xFFC5FFC9),
                                  iconColor: PinotColors.incomeDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  end: store.monthlyExpenseRp.toDouble(),
                                ),
                                duration: const Duration(milliseconds: 380),
                                curve: Curves.easeOutCubic,
                                builder: (context, val, _) => _BalanceSubTile(
                                  label: tr('Expenses', 'Pengeluaran'),
                                  amount: hidden
                                      ? 'Rp ••••••'
                                      : formatRupiah(val.round()),
                                  icon: PinotVectorIcon.arrowUpRight,
                                  iconBg: const Color(0xFFFFEDEB),
                                  iconColor: PinotColors.expenseRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            InkWell(
                              onTap: () => switchHeroMonth(-1),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                child: Icon(
                                  Icons.chevron_left_rounded,
                                  size: 16,
                                  color: heroTextColor.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                            Icon(
                              Icons.swipe_rounded,
                              size: 12,
                              color: heroTextColor.withValues(alpha: 0.72),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              tr(
                                'Swipe or tap arrows · ${store.selectedMonthLabel}',
                                'Geser atau ketuk panah · ${store.selectedMonthLabel}',
                              ),
                              style: GoogleFonts.instrumentSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: heroTextColor.withValues(alpha: 0.78),
                              ),
                            ),
                            InkWell(
                              onTap: () => switchHeroMonth(1),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: heroTextColor.withValues(
                                    alpha: store.canGoToNextMonth ? 0.85 : 0.30,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          ),
          // Floating live Smart Advice pill (Finote-style gentle bobbing)
          Positioned(
            bottom: -14,
            right: 12,
            child: PinotFloatingLevitation(
              amplitude: 3.5,
              duration: const Duration(milliseconds: 4000),
              phaseOffset: 1.4,
              child: PinotBounceTap(
                onTap: () => _openSmartAdviceSection(store),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                    boxShadow: [
                      BoxShadow(
                        color: (p.isDark ? Colors.black : PinotColors.darkNavy)
                            .withValues(alpha: p.isDark ? 0.42 : 0.12),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: p.accentSoftBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          size: 12,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SMART ADVICE',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 7.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: p.textSecondary,
                            ),
                          ),
                          Text(
                            store.monthlyBudgetRp > 0
                                ? tr(
                                    'Budget ${store.budgetUsagePercent}% used',
                                    'Budget terpakai ${store.budgetUsagePercent}%',
                                  )
                                : tr(
                                    'Health ${store.financialHealthScore}/100',
                                    'Skor sehat ${store.financialHealthScore}/100',
                                  ),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 14,
                        color: p.accent,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
      ),
    );
  }

  Widget _buildCashInOutBentoRow(CashFlowStore store) {
    final p = PinotPalette.of(context);
    final hidden = store.hideBalance;

    Widget buildBento({
      required String tag,
      required int amountRp,
      required Color accent,
      required IconData icon,
    }) {
      return Expanded(
        child: PinotBounceTap(
          onTap: () {
            HapticFeedback.selectionClick();
            store.playSound('tap');
            widget.onOpenCashFlow();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: p.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
              boxShadow: p.isDark
                  ? const []
                  : [
                      BoxShadow(
                        color: PinotColors.darkNavy.withValues(alpha: 0.035),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 13, color: accent),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: amountRp.toDouble()),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  builder: (context, val, _) => Text(
                    hidden ? 'Rp ••••••' : formatRupiah(val.round()),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          buildBento(
            tag: tr('CASH IN', 'PEMASUKAN'),
            amountRp: store.monthlyIncomeRp,
            accent: p.income,
            icon: Icons.south_west_rounded,
          ),
          const SizedBox(width: 10),
          buildBento(
            tag: tr('CASH OUT', 'PENGELUARAN'),
            amountRp: store.monthlyExpenseRp,
            accent: p.expense,
            icon: Icons.north_east_rounded,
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

  void _openSmartAdviceSection(CashFlowStore store) {
    HapticFeedback.selectionClick();
    store.playSound('tap');
    final alreadyInAnalytics = _homeSegmentIndex == 1;
    setState(() {
      _homeSegmentIndex = 1;
      _highlightAnalyticsGuide = true;
    });
    _guideHighlightTimer?.cancel();
    _guideHighlightTimer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) {
        setState(() => _highlightAnalyticsGuide = false);
      }
    });

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(
        Duration(milliseconds: alreadyInAnalytics ? 20 : 120),
        () {
          if (!mounted || !_scrollController.hasClients) return;
          double targetOffset = _scrollController.offset + 240.0;
          final targetCtx =
              _segmentToggleKey.currentContext ??
              _analyticsHeaderKey.currentContext;
          if (targetCtx != null && targetCtx.mounted) {
            final box = targetCtx.findRenderObject() as RenderBox?;
            final scrollBox = context.findRenderObject() as RenderBox?;
            if (box != null && scrollBox != null) {
              final dy = box
                  .localToGlobal(Offset.zero, ancestor: scrollBox)
                  .dy;
              targetOffset = _scrollController.offset + dy - 18.0;
            }
          }
          final clamped = targetOffset.clamp(
            0.0,
            _scrollController.position.maxScrollExtent,
          );
          if ((clamped - _scrollController.offset).abs() < 4.0) return;
          if (reduceMotion) {
            _scrollController.jumpTo(clamped);
          } else {
            _scrollController.animateTo(
              clamped,
              duration: const Duration(milliseconds: 440),
              curve: Curves.easeOutCubic,
            );
          }
        },
      );
    });
  }

  void _scrollToSmartInsightCard() {
    HapticFeedback.selectionClick();
    final targetCtx = _smartInsightKey.currentContext;
    if (targetCtx == null || !mounted) return;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Scrollable.ensureVisible(
      targetCtx,
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      alignment: 0.25,
    );
  }

  Widget _buildQuickAddPresetsRow(BuildContext context, CashFlowStore store) {
    final p = PinotPalette.of(context);
    final presets = store.quickPresets;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: Row(
            children: [
              Icon(Icons.flash_on_rounded, size: 13.5, color: p.accent),
              const SizedBox(width: 4),
              Text(
                tr('1-Tap Quick Log', 'Catat Cepat 1-Ketuk'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _showQuickPresetsManagerSheet(context, store);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune_rounded, size: 12.5, color: p.accent),
                      const SizedBox(width: 4),
                      Text(
                        tr('Customize', 'Atur'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 38,
          child: presets.isEmpty
              ? Row(
                  children: [
                    Material(
                      color: p.accentSoftBg,
                      borderRadius: BorderRadius.circular(19),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(19),
                        onTap: () =>
                            _showQuickPresetEditorSheet(context, store),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(19),
                            border: Border.all(
                              color: p.accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 14,
                                color: p.accent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                tr(
                                  'Add 1-tap preset',
                                  'Tambah tombol 1-ketuk',
                                ),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        store.resetQuickPresetsToDefault();
                        showPinotToast(
                          context,
                          message: tr(
                            'Default presets restored',
                            'Preset bawaan dikembalikan',
                          ),
                          tone: PinotToastTone.info,
                        );
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 36),
                      ),
                      child: Text(
                        tr('Reset', 'Reset'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: presets.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (index == presets.length) {
                      return Material(
                        color: p.accentSoftBg,
                        borderRadius: BorderRadius.circular(19),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(19),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _showQuickPresetEditorSheet(context, store);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(19),
                              border: Border.all(
                                color: p.accent.withValues(alpha: 0.32),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  size: 14,
                                  color: p.accent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  tr('Add', 'Tambah'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: p.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    final item = presets[index];
                    final isIncome = item.type == TransactionType.income;
                    final chipAccent = isIncome ? p.income : p.accent;
                    final amountText = formatCompactRupiah(
                      item.amountRp,
                    ).replaceFirst('Rp ', '');

                    return Material(
                      color: p.cardBg,
                      borderRadius: BorderRadius.circular(19),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(19),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          final tx = PinotTransaction(
                            id: 'tx_${DateTime.now().microsecondsSinceEpoch}',
                            title: item.title,
                            amountRp: item.amountRp,
                            type: item.type,
                            categoryId: item.categoryId,
                            date: DateTime.now(),
                            paymentMethod: item.paymentMethod,
                            note: item.note.isNotEmpty
                                ? item.note
                                : tr('Quick log preset', 'Catat cepat'),
                          );
                          store.addTransaction(tx);
                          store.playSound(isIncome ? 'income' : 'expense');
                          showPinotFloatingPop(
                            context,
                            label:
                                '${isIncome ? '+' : '-'}${formatCompactRupiah(item.amountRp)}',
                            accent: isIncome
                                ? PinotColors.incomeGreen
                                : PinotColors.expenseRed,
                            icon: item.icon,
                          );
                          showPinotToast(
                            context,
                            message: tr(
                              'Logged ${item.title}',
                              'Tercatat ${item.title}',
                            ),
                            subtitle: formatRupiah(
                              item.amountRp,
                              type: item.type,
                            ),
                            tone: PinotToastTone.success,
                            icon: item.icon,
                            actionLabel: tr('Undo', 'Urungkan'),
                            onAction: () {
                              store.playSound('undo');
                              store.deleteTransaction(tx.id);
                            },
                          );
                        },
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          _showQuickPresetEditorSheet(
                            context,
                            store,
                            existing: item,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(19),
                            border: Border.all(
                              color: isIncome
                                  ? p.income.withValues(alpha: 0.32)
                                  : p.border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(item.icon, size: 13.5, color: chipAccent),
                              const SizedBox(width: 5),
                              Text(
                                item.title,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isIncome ? '+$amountText' : amountText,
                                style: GoogleFonts.sourceCodePro(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isIncome ? p.income : p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _showQuickPresetsManagerSheet(
    BuildContext context,
    CashFlowStore store,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return ListenableBuilder(
          listenable: store,
          builder: (ctx, _) {
            final p = PinotPalette.of(ctx);
            final presets = store.quickPresets;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
              ),
              decoration: BoxDecoration(
                color: p.cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(
                                    'Customize 1-Tap Quick Log',
                                    'Atur Catat Cepat 1-Ketuk',
                                  ),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tr(
                                    'Tap any preset to edit name, category, price, or payment method. Saved automatically.',
                                    'Ketuk tombol untuk ubah nama, kategori, harga, atau metode. Otomatis tersimpan.',
                                  ),
                                  style: GoogleFonts.instrumentSans(
                                    fontSize: 11.5,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            tooltip: tr('Close', 'Tutup'),
                            icon: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: p.border),
                    Flexible(
                      child: presets.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 32,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.flash_off_rounded,
                                    size: 28,
                                    color: p.textSecondary,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    tr(
                                      'No quick presets yet',
                                      'Belum ada tombol cepat',
                                    ),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    tr(
                                      'Create your own 1-tap shortcut for frequent expenses or income.',
                                      'Buat pintasan 1-ketuk sendiri untuk pengeluaran atau pemasukan rutin.',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.instrumentSans(
                                      fontSize: 12,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                12,
                              ),
                              itemCount: presets.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (ctx, i) {
                                final item = presets[i];
                                final cat = store.getCategoryById(item.categoryId);
                                final catLabel = AppLocale.instance
                                    .categoryLabel(cat.id, cat.name);
                                final isIncome =
                                    item.type == TransactionType.income;
                                final accent = isIncome ? p.income : p.accent;
                                return Material(
                                  color: p.nestedBg,
                                  borderRadius: BorderRadius.circular(14),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => _showQuickPresetEditorSheet(
                                      ctx,
                                      store,
                                      existing: item,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: p.border),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color: accent.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              item.icon,
                                              size: 17,
                                              color: accent,
                                            ),
                                          ),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: p.textPrimary,
                                                      ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '$catLabel · ${item.paymentMethod}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      GoogleFonts.instrumentSans(
                                                        fontSize: 11,
                                                        color: p.textSecondary,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            formatRupiah(
                                              item.amountRp,
                                              type: item.type,
                                            ),
                                            style: GoogleFonts.sourceCodePro(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: isIncome
                                                  ? p.income
                                                  : p.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: tr('Delete', 'Hapus'),
                                            onPressed: () {
                                              HapticFeedback.lightImpact();
                                              store.deleteQuickPreset(item.id);
                                              showPinotToast(
                                                context,
                                                message: tr(
                                                  'Removed ${item.title}',
                                                  '${item.title} dihapus',
                                                ),
                                                tone: PinotToastTone.info,
                                              );
                                            },
                                            icon: Icon(
                                              Icons.delete_outline_rounded,
                                              size: 18,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    Divider(height: 1, color: p.border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Row(
                        children: [
                          if (store.hasCustomQuickPresets) ...[
                            OutlinedButton(
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                store.resetQuickPresetsToDefault();
                                showPinotToast(
                                  context,
                                  message: tr(
                                    'Default presets restored',
                                    'Preset bawaan dikembalikan',
                                  ),
                                  tone: PinotToastTone.info,
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: p.textSecondary,
                                side: BorderSide(color: p.border),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                tr('Reset Default', 'Reset Bawaan'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _showQuickPresetEditorSheet(ctx, store),
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: Text(
                                tr('Add Preset', 'Tambah Tombol'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: p.accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showQuickPresetEditorSheet(
    BuildContext context,
    CashFlowStore store, {
    PinotQuickPreset? existing,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _QuickPresetEditorSheet(
        store: store,
        existing: existing,
        toastContext: context,
      ),
    );
  }

  Widget _buildWeeklyStreakCard(CashFlowStore store) {
    final p = PinotPalette.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final safeLimit = store.safeDailySpendRp > 0
        ? store.safeDailySpendRp
        : (store.monthlyBudgetRp > 0
              ? (store.monthlyBudgetRp / 30).round()
              : 100000);

    final days = List.generate(7, (i) {
      final day = today.subtract(Duration(days: 6 - i));
      int spent = 0;
      int txCount = 0;
      for (final tx in store.allTransactions) {
        if (tx.type == TransactionType.expense &&
            tx.date.year == day.year &&
            tx.date.month == day.month &&
            tx.date.day == day.day) {
          spent += tx.amountRp;
          txCount++;
        }
      }
      final isNoSpend = spent == 0;
      final isUnderLimit = spent <= safeLimit;
      return (
        date: day,
        spentRp: spent,
        txCount: txCount,
        isNoSpend: isNoSpend,
        isUnderLimit: isUnderLimit,
      );
    });

    int streak = 0;
    for (int i = days.length - 1; i >= 0; i--) {
      if (days[i].isUnderLimit) {
        streak++;
      } else {
        break;
      }
    }

    final noSpendCount = days.where((d) => d.isNoSpend).length;
    final selectedIdx = _selectedStreakDayIndex?.clamp(0, 6);
    final selectedDay = selectedIdx != null ? days[selectedIdx] : null;
    const dayNamesEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const dayNamesId = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: p.incomeSoftBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  size: 17,
                  color: streak > 0 ? p.income : p.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(
                        '$streak-Day Smart Spend Streak',
                        'Streak Hemat $streak Hari',
                      ),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      tr(
                        '$noSpendCount no-spend days · Daily safe limit ${formatCompactRupiah(safeLimit)}',
                        '$noSpendCount hari tanpa jajan · Batas aman ${formatCompactRupiah(safeLimit)}/hari',
                      ),
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(days.length, (i) {
              final d = days[i];
              final isSelected = selectedIdx == i;
              final weekdayIdx = (d.date.weekday - 1).clamp(0, 6);
              final dayLabel = AppLocale.instance.isIndonesian
                  ? dayNamesId[weekdayIdx]
                  : dayNamesEn[weekdayIdx];
              final dotColor = d.isNoSpend
                  ? p.income
                  : (d.isUnderLimit ? p.accent : p.expense);
              final dotBg = d.isNoSpend
                  ? p.incomeSoftBg
                  : (d.isUnderLimit ? p.accentSoftBg : p.expenseSoftBg);

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedStreakDayIndex = isSelected ? null : i;
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: isSelected ? dotBg : p.nestedBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: isSelected
                            ? dotColor
                            : dotColor.withValues(alpha: 0.25),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          dayLabel,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? dotColor : p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: dotBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            d.isNoSpend
                                ? Icons.star_rounded
                                : (d.isUnderLimit
                                      ? Icons.check_rounded
                                      : Icons.priority_high_rounded),
                            size: 13,
                            color: dotColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
          if (selectedDay != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: p.nestedBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${AppLocale.instance.formatDate(selectedDay.date)} · '
                      '${selectedDay.isNoSpend ? tr('No-Spend Day!', 'Hari Tanpa Jajan!') : tr('${selectedDay.txCount} expenses', '${selectedDay.txCount} transaksi')}',
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    formatRupiah(selectedDay.spentRp),
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selectedDay.isUnderLimit ? p.income : p.expense,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMonthlyBudgetCard(BuildContext context, CashFlowStore store) {
    final p = PinotPalette.of(context);
    final hasBudget = store.monthlyBudgetRp > 0;
    final pct = store.budgetUsagePercent;
    final clampedRatio = store.budgetUsageRatio.clamp(0.0, 1.0);
    final barColor = store.isOverBudget
        ? p.expense
        : (store.isBudgetWarning ? p.warning : p.accent);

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
                  color: p.textPrimary,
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
                backgroundColor: p.nestedBg,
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
                    color: p.textSecondary,
                  ),
                ),
                Text(
                  '${tr('Limit', 'Batas')} ${formatRupiah(store.monthlyBudgetRp)}',
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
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
                color: PinotPalette.of(context).textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteSavingsGoal(
    BuildContext context,
    CashFlowStore store,
    PinotSavingsGoal goal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final p = PinotPalette.of(ctx);
        return AlertDialog(
          backgroundColor: p.modalBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            tr('Delete Savings Goal?', 'Hapus Target Tabungan?'),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          content: Text(
            tr(
              'Remove "${goal.title}" (${formatRupiah(goal.savedRp)} / ${formatRupiah(goal.targetRp)})?',
              'Hapus target "${goal.title}" (${formatRupiah(goal.savedRp)} / ${formatRupiah(goal.targetRp)})?',
            ),
            style: GoogleFonts.instrumentSans(
              fontSize: 13,
              color: p.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel', 'Batal')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: p.expense,
                foregroundColor: p.isDark
                    ? const Color(0xFF121212)
                    : Colors.white,
              ),
              child: Text(tr('Delete', 'Hapus')),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      HapticFeedback.mediumImpact();
      store.playSound('delete');
      store.deleteSavingsGoal(goal.id);
      showPinotToast(
        context,
        message: tr(
          'Goal "${goal.title}" deleted',
          'Target "${goal.title}" dihapus',
        ),
        subtitle: tr(
          'Tap Undo to restore',
          'Ketuk Urungkan untuk mengembalikan',
        ),
        tone: PinotToastTone.danger,
        actionLabel: tr('Undo', 'Urungkan'),
        onAction: () {
          store.playSound('undo');
          store.restoreSavingsGoal(goal);
        },
      );
    }
  }

  Future<void> _showCustomGoalAdjustDialog(
    BuildContext context,
    CashFlowStore store,
    PinotSavingsGoal goal,
  ) async {
    final amountCtrl = TextEditingController();
    bool isWithdraw = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final p = PinotPalette.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              backgroundColor: p.modalBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                tr('Adjust "${goal.title}"', 'Sesuaikan "${goal.title}"'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Center(
                            child: Text(tr('+ Top Up', '+ Tambah')),
                          ),
                          selected: !isWithdraw,
                          onSelected: (_) =>
                              setModalState(() => isWithdraw = false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: Center(
                            child: Text(tr('- Withdraw', '- Tarik')),
                          ),
                          selected: isWithdraw,
                          onSelected: (_) =>
                              setModalState(() => isWithdraw = true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      prefixText: 'Rp ',
                      labelText: tr('Custom Amount', 'Nominal Kustom'),
                      hintText: '25000',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(tr('Cancel', 'Batal')),
                ),
                ElevatedButton(
                  onPressed: () {
                    final amt =
                        int.tryParse(
                          amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                        ) ??
                        0;
                    if (amt <= 0) return;
                    final prevPct = goal.percent;
                    if (isWithdraw) {
                      final nextSaved = math.max(0, goal.savedRp - amt);
                      store.updateSavingsGoal(
                        goalId: goal.id,
                        title: goal.title,
                        targetRp: goal.targetRp,
                        savedRp: nextSaved,
                        color: goal.color,
                        icon: goal.icon,
                      );
                    } else {
                      store.contributeToSavingsGoal(goal.id, amt);
                      final nextPct = goal.targetRp <= 0
                          ? 0
                          : (((goal.savedRp + amt) * 100) / goal.targetRp)
                                .round();
                      if (prevPct < 100 && nextPct >= 100) {
                        _showMilestoneCelebration(
                          goalTitle: goal.title,
                          milestonePercent: 100,
                          accent: PinotColors.incomeGreen,
                        );
                      } else if (prevPct < 50 && nextPct >= 50) {
                        _showMilestoneCelebration(
                          goalTitle: goal.title,
                          milestonePercent: 50,
                          accent: goal.color,
                        );
                      }
                    }
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isWithdraw
                        ? p.expense
                        : PinotColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(tr('Apply', 'Terapkan')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showSavingsGoalFormSheet(
    BuildContext context,
    CashFlowStore store, {
    PinotSavingsGoal? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final targetCtrl = TextEditingController(
      text: existing != null ? existing.targetRp.toString() : '',
    );
    final savedCtrl = TextEditingController(
      text: existing != null ? existing.savedRp.toString() : '0',
    );
    const colorPalette = <Color>[
      Color(0xFF2563EB),
      Color(0xFF8B5CF6),
      Color(0xFF16A34A),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
      Color(0xFF0EA5E9),
    ];
    Color selectedColor = existing?.color ?? colorPalette.first;
    final isEditing = existing != null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = PinotPalette.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                decoration: BoxDecoration(
                  color: p.modalBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                child: SingleChildScrollView(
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
                              isEditing
                                  ? tr(
                                      'Edit Savings Goal',
                                      'Ubah Target Tabungan',
                                    )
                                  : tr(
                                      'New Savings Goal',
                                      'Target Tabungan Baru',
                                    ),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          if (isEditing)
                            TextButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _confirmDeleteSavingsGoal(
                                  context,
                                  store,
                                  existing,
                                );
                              },
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: p.expense,
                              ),
                              label: Text(
                                tr('Delete', 'Hapus'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.expense,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleCtrl,
                        decoration: InputDecoration(
                          labelText: tr('Goal Name', 'Nama Target'),
                          hintText: tr(
                            'e.g. Vacation, New Laptop',
                            'cth. Liburan, Beli Laptop',
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: targetCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          labelText: tr(
                            'Target Amount (Rp)',
                            'Target Nominal (Rp)',
                          ),
                          hintText: '2000000',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: savedCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          labelText: tr(
                            'Already Saved (Rp)',
                            'Sudah Terkumpul (Rp)',
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        tr('Accent Color', 'Warna Target'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: colorPalette.map((c) {
                          final active =
                              selectedColor.toARGB32() == c.toARGB32();
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setModalState(() => selectedColor = c);
                            },
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: active
                                    ? Border.all(
                                        color: p.textPrimary,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: active
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton(
                          onPressed: () {
                            final target =
                                int.tryParse(
                                  targetCtrl.text.replaceAll(
                                    RegExp(r'[^0-9]'),
                                    '',
                                  ),
                                ) ??
                                0;
                            final saved =
                                int.tryParse(
                                  savedCtrl.text.replaceAll(
                                    RegExp(r'[^0-9]'),
                                    '',
                                  ),
                                ) ??
                                0;
                            if (titleCtrl.text.trim().isEmpty || target <= 0) {
                              return;
                            }
                            HapticFeedback.lightImpact();
                            if (isEditing) {
                              store.updateSavingsGoal(
                                goalId: existing.id,
                                title: titleCtrl.text.trim(),
                                targetRp: target,
                                savedRp: saved,
                                color: selectedColor,
                                icon: existing.icon,
                              );
                            } else {
                              store.addSavingsGoal(
                                title: titleCtrl.text.trim(),
                                targetRp: target,
                                initialSavedRp: saved,
                                color: selectedColor,
                              );
                            }
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: selectedColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            isEditing
                                ? tr('Save Changes', 'Simpan Perubahan')
                                : tr('Save Goal', 'Simpan Target'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSavingsGoalsCard(BuildContext context, CashFlowStore store) {
    final goals = store.savingsGoals;
    final p = PinotPalette.of(context);
    final isDark = p.isDark;
    final titleColor = p.textPrimary;

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PinotIconBadge(
                icon: PinotVectorIcon.sparkInsight,
                iconColor: Color(0xFF8B5CF6),
                backgroundColor: Color(0xFFEDE9FE),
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
                      tr('Savings Goals', 'Target Tabungan'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                      ),
                    ),
                    Text(
                      tr(
                        'Top up your goals in one tap',
                        'Isi celengan targetmu dengan 1 ketukan',
                      ),
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        color: PinotPalette.of(context).textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => _showSavingsGoalFormSheet(context, store),
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: PinotColors.lightBlue,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    tr('+ Goal', '+ Target'),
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
          const SizedBox(height: 12),
          if (goals.isEmpty)
            InkWell(
              onTap: () => _showSavingsGoalFormSheet(context, store),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: PinotPalette.of(context).nestedBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PinotPalette.of(context).border),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.savings_outlined,
                      size: 24,
                      color: PinotPalette.of(context).accent,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr('No savings goals yet', 'Belum ada target tabungan'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PinotPalette.of(context).textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr(
                        'Tap here to create your own custom savings goal',
                        'Ketuk di sini untuk buat target tabunganmu sendiri',
                      ),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        color: PinotPalette.of(context).textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...goals.map((g) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? p.nestedBg : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark ? p.border : PinotColors.cardBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: g.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(g.icon, size: 16, color: g.color),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            g.title,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: titleColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: g.isCompleted
                                ? PinotColors.incomeBg
                                : g.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            g.isCompleted
                                ? tr('Reached!', 'Tercapai!')
                                : '${g.percent}%',
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: g.isCompleted
                                  ? PinotColors.incomeDark
                                  : g.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _showSavingsGoalFormSheet(
                              context,
                              store,
                              existing: g,
                            );
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.edit_rounded,
                              size: 15,
                              color: PinotPalette.of(context).textSecondary,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () =>
                              _confirmDeleteSavingsGoal(context, store, g),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 15,
                              color: PinotPalette.of(context).expense,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: g.progress),
                        duration: const Duration(milliseconds: 360),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 7,
                          backgroundColor: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFE2E8F0),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            g.isCompleted ? PinotColors.incomeGreen : g.color,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${formatCompactRupiah(g.savedRp)} / ${formatCompactRupiah(g.targetRp)}',
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: PinotPalette.of(context).textSecondary,
                            ),
                          ),
                        ),
                        for (final addAmt in const [50000, 100000]) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () {
                              final prevPct = g.percent;
                              HapticFeedback.lightImpact();
                              store.contributeToSavingsGoal(g.id, addAmt);
                              store.playSound('coin');
                              showPinotFloatingPop(
                                context,
                                label: '+${formatCompactRupiah(addAmt)}',
                                accent: g.color,
                                icon: Icons.savings_rounded,
                              );
                              final nextPct = g.targetRp <= 0
                                  ? 0
                                  : (((g.savedRp + addAmt) * 100) / g.targetRp)
                                        .round();
                              if (prevPct < 100 && nextPct >= 100) {
                                _showMilestoneCelebration(
                                  goalTitle: g.title,
                                  milestonePercent: 100,
                                  accent: PinotColors.incomeGreen,
                                );
                              } else if (prevPct < 50 && nextPct >= 50) {
                                _showMilestoneCelebration(
                                  goalTitle: g.title,
                                  milestonePercent: 50,
                                  accent: g.color,
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: g.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '+${formatCompactRupiah(addAmt).replaceFirst('Rp ', '')}',
                                style: GoogleFonts.sourceCodePro(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: g.color,
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _showCustomGoalAdjustDialog(context, store, g);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PinotPalette.of(context).cardBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: PinotPalette.of(context).border,
                              ),
                            ),
                            child: Text(
                              '±',
                              style: GoogleFonts.sourceCodePro(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: PinotPalette.of(context).textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  void _showMilestoneCelebration({
    required String goalTitle,
    required int milestonePercent,
    required Color accent,
  }) {
    HapticFeedback.heavyImpact();
    widget.store.playSound('celebration');
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _MilestoneCelebrationOverlay(
        goalTitle: goalTitle,
        milestonePercent: milestonePercent,
        accent: accent,
        onComplete: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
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
        final p = PinotPalette.of(ctx);
        return Container(
          constraints: const BoxConstraints(maxHeight: 460),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          decoration: BoxDecoration(
            color: p.modalBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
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
                  color: PinotPalette.of(ctx).textPrimary,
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
                    final mp = PinotPalette.of(ctx);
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
                          color: isPicked ? mp.accentSoftBg : mp.nestedBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isPicked ? mp.accent : mp.border,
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
                                color: isPicked ? mp.accent : mp.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              m.transactionCount > 0
                                  ? '${tr('In', 'Masuk')} ${formatCompactRupiah(m.incomeRp)} · ${tr('Out', 'Keluar')} ${formatCompactRupiah(m.expenseRp)}'
                                  : tr(
                                      'No transactions',
                                      'Belum ada transaksi',
                                    ),
                              style: GoogleFonts.sourceCodePro(
                                fontSize: 10.5,
                                color: m.transactionCount > 0
                                    ? p.textSecondary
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
    final p = PinotPalette.of(context);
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
      _RecapMetric.expense => p.expense,
      _RecapMetric.income => p.income,
      _RecapMetric.net => p.accent,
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
                (((currVal - baseVal) * 100.0) / baseVal.abs()).toStringAsFixed(
                  1,
                ),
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
        ? p.nestedBg
        : (isFavorable ? p.incomeSoftBg : p.expenseSoftBg);
    final badgeFg = (baseVal == 0 && currVal == 0)
        ? p.textSecondary
        : (isFavorable
              ? (p.isDark ? p.income : PinotColors.incomeDark)
              : (p.isDark ? p.expense : PinotColors.expenseDark));

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header + Export button
          Row(
            children: [
              PinotIconBadge(
                icon: PinotVectorIcon.trendChart,
                iconColor: p.accent,
                backgroundColor: p.accentSoftBg,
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
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      tr(
                        'Compare months & adjust view freely',
                        'Bandingkan bulan & atur tampilan bebas',
                      ),
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        color: p.textSecondary,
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
                    color: p.accentSoftBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.download_rounded, size: 13, color: p.accent),
                      const SizedBox(width: 4),
                      Text(
                        tr('Export', 'Ekspor'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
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
                    color: p.nestedBg,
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
                  color: p.nestedBg,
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
              color: p.nestedBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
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
                          color: p.cardBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: p.accent.withValues(alpha: 0.5),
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
                                color: p.accent,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: p.accent,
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
                          color: p.textSecondary,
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
                          color: p.cardBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              baselineMonth.fullLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: p.textPrimary,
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
                              color: p.textSecondary,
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
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: p.border,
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
                              color: p.textSecondary,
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
                              color: p.textSecondary,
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
                  color: p.textPrimary,
                ),
              ),
              Text(
                tr('Tap month to open', 'Ketuk bulan untuk buka'),
                style: GoogleFonts.instrumentSans(
                  fontSize: 10.5,
                  color: p.textSecondary,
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
                ? (val >= 0 ? p.income : p.expense)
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
                    color: item.isSelected ? p.accentSoftBg : p.nestedBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: item.isSelected
                          ? p.accent.withValues(alpha: 0.45)
                          : (isBaseline
                                ? p.accent.withValues(alpha: 0.25)
                                : p.border),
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
                              color: item.isSelected ? p.accent : p.textPrimary,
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
                                    ? p.accent.withValues(alpha: 0.16)
                                    : p.cardBg,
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
                                      ? p.accent
                                      : p.textSecondary,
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
                                  ? (val >= 0 ? p.income : p.expense)
                                  : p.textPrimary,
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
                          backgroundColor: p.isDark
                              ? const Color(0xFF333333)
                              : const Color(0xFFEFF3F9),
                          valueColor: AlwaysStoppedAnimation<Color>(barColor),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${tr('In', 'Masuk')} ${formatCompactRupiah(item.incomeRp)}  ·  ${tr('Out', 'Keluar')} ${formatCompactRupiah(item.expenseRp)}  ·  ${item.transactionCount} tx',
                        style: GoogleFonts.instrumentSans(
                          fontSize: 10,
                          color: p.textSecondary,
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
    final p = PinotPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          padding: _highlightAnalyticsGuide
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
              : EdgeInsets.zero,
          decoration: BoxDecoration(
            color: _highlightAnalyticsGuide
                ? p.accentSoftBg
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _highlightAnalyticsGuide
                  ? p.accent.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              PinotIconBadge(
                icon: PinotVectorIcon.analyticsPie,
                iconColor: p.accent,
                backgroundColor: p.accentSoftBg,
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
                        color: p.textPrimary,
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
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _scrollToSmartInsightCard,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: p.accentSoftBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: p.accent.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 12.5,
                        color: p.accent,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        tr('Advice', 'Saran'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: p.cardBg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: p.border),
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
                      color: selected ? p.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Center(
                      child: Text(
                        label,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? (p.isDark
                                    ? const Color(0xFF121212)
                                    : Colors.white)
                              : p.textSecondary,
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
                    color: PinotPalette.of(context).textPrimary,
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
                    color: PinotPalette.of(context).accentSoftBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    formatRupiah(highlighted.expenseRp),
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: PinotPalette.of(context).accent,
                    ),
                  ),
                ),
            ],
          ),
          if (highlighted != null) ...[
            const SizedBox(height: 4),
            Text(
              '${highlighted.fullLabel} · ${tr('Tap or drag across bars to inspect', 'Ketuk atau geser di atas grafik untuk inspeksi')}',
              style: GoogleFonts.instrumentSans(
                fontSize: 11,
                color: PinotPalette.of(context).textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 132,
            child: LayoutBuilder(
              builder: (context, constraints) {
                void scrubAt(double localX) {
                  if (bars.isEmpty || constraints.maxWidth <= 0) return;
                  final idx = ((localX / constraints.maxWidth) * bars.length)
                      .floor()
                      .clamp(0, bars.length - 1);
                  if (_selectedBarIndex != idx) {
                    HapticFeedback.selectionClick();
                    store.playSound('tick');
                    setState(() => _selectedBarIndex = idx);
                  }
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) => scrubAt(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => scrubAt(d.localPosition.dx),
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
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedBarIndex = index);
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                item.expenseRp > 0
                                    ? formatCompactRupiah(item.expenseRp)
                                          .replaceFirst('Rp ', '')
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
                                duration: const Duration(milliseconds: 180),
                                height: barHeight,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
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
                                            ? PinotColors.secondaryBlue
                                                  .withValues(alpha: 0.34)
                                            : PinotPalette.of(context)
                                                  .nestedBg),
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
                                      ? PinotPalette.of(context).textPrimary
                                      : PinotPalette.of(context).textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _handleDonutTap(
    Offset localPosition,
    double size,
    List<CategorySpendingItem> breakdown,
  ) {
    if (breakdown.isEmpty) return;
    final center = Offset(size / 2, size / 2);
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);

    // Tapping the inner center hole clears selection back to total
    if (dist < size * 0.24) {
      setState(() => _selectedCategoryId = null);
      return;
    }

    // Angle starting from top (-pi/2), normalized to [0, 2*pi)
    double angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;

    double cumulative = 0.0;
    for (final item in breakdown) {
      final sweep = (item.percentage / 100.0) * (2 * math.pi);
      if (angle >= cumulative && angle <= cumulative + sweep) {
        setState(() {
          _selectedCategoryId = _selectedCategoryId == item.category.id
              ? null
              : item.category.id;
        });
        return;
      }
      cumulative += sweep;
    }
  }

  Widget _buildCategoryBreakdownCard(
    CashFlowStore store,
    List<CategorySpendingItem> breakdown,
  ) {
    final p = PinotPalette.of(context);
    final titleColor = p.textPrimary;
    final selectedItem = breakdown
        .where((i) => i.category.id == _selectedCategoryId)
        .firstOrNull;

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Category Breakdown', 'Rincian Kategori'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: titleColor,
                    ),
                  ),
                  Text(
                    tr(
                      'Tap any slice or category to inspect',
                      'Ketuk irisan donut atau kategori untuk detail',
                    ),
                    style: GoogleFonts.instrumentSans(
                      fontSize: 10.5,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                formatRupiah(store.monthlyExpenseRp),
                style: GoogleFonts.sourceCodePro(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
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
                  tr(
                    'No expenses recorded for ${store.selectedMonthLabel}.',
                    'Belum ada pengeluaran di ${store.selectedMonthLabel}.',
                  ),
                  style: GoogleFonts.instrumentSans(
                    fontSize: 12,
                    color: p.textSecondary,
                  ),
                ),
              ),
            )
          else ...[
            Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) =>
                      _handleDonutTap(details.localPosition, 134, breakdown),
                  child: SizedBox(
                    width: 134,
                    height: 134,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(134, 134),
                          painter: _DonutChartPainter(
                            items: breakdown,
                            selectedCategoryId: selectedItem?.category.id,
                            isDark: p.isDark,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selectedItem != null
                                  ? AppLocale.instance
                                        .categoryLabel(
                                          selectedItem.category.id,
                                          selectedItem.category.name,
                                        )
                                        .toUpperCase()
                                  : tr('SPENT', 'TOTAL'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: selectedItem != null
                                    ? selectedItem.category.color
                                    : PinotPalette.of(context).textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatCompactRupiah(
                                selectedItem?.amountRp ??
                                    store.monthlyExpenseRp,
                              ),
                              style: GoogleFonts.sourceCodePro(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: titleColor,
                              ),
                            ),
                            if (selectedItem != null)
                              Text(
                                '${selectedItem.percentage.round()}%',
                                style: GoogleFonts.sourceCodePro(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: PinotPalette.of(context).textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    children: breakdown.map((item) {
                      final isPicked =
                          selectedItem?.category.id == item.category.id;
                      return InkWell(
                        onTap: () => setState(() {
                          _selectedCategoryId = isPicked
                              ? null
                              : item.category.id;
                        }),
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 5,
                          ),
                          margin: const EdgeInsets.only(bottom: 5),
                          decoration: BoxDecoration(
                            color: isPicked
                                ? item.category.color.withValues(alpha: 0.10)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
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
                                      AppLocale.instance.categoryLabel(
                                        item.category.id,
                                        item.category.name,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.instrumentSans(
                                        fontSize: 12,
                                        fontWeight: isPicked
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: titleColor,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${item.percentage.round()}%',
                                    style: GoogleFonts.sourceCodePro(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isPicked
                                          ? item.category.color
                                          : titleColor,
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
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            if (selectedItem != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  onTap: () {
                    if (widget.onOpenCashFlowCategory != null) {
                      widget.onOpenCashFlowCategory!(selectedItem.category.id);
                    } else {
                      widget.onOpenCashFlow();
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selectedItem.category.color.withValues(
                        alpha: 0.12,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      tr(
                        'View ${selectedItem.category.name} in Cash Flow →',
                        'Lihat ${AppLocale.instance.categoryLabel(selectedItem.category.id, selectedItem.category.name)} di Arus Kas →',
                      ),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selectedItem.category.color,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildIncomeVsExpenseCard(CashFlowStore store) {
    final p = PinotPalette.of(context);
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
                tr('Income vs. Expenses', 'Pemasukan vs Pengeluaran'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: savingsRate >= 0 ? p.incomeSoftBg : p.expenseSoftBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  inc > 0
                      ? (savingsRate >= 0
                            ? tr(
                                'Saved $savingsRate%',
                                'Tersimpan $savingsRate%',
                              )
                            : tr(
                                'Deficit ${savingsRate.abs()}%',
                                'Defisit ${savingsRate.abs()}%',
                              ))
                      : tr('No income yet', 'Belum ada pemasukan'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: savingsRate >= 0
                        ? (p.isDark ? p.income : PinotColors.incomeDark)
                        : (p.isDark ? p.expense : PinotColors.expenseDark),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ComparisonBarRow(
            label: tr('Total Inflow', 'Total Pemasukan'),
            amount: formatRupiah(inc),
            ratio: inc / maxVal,
            color: p.income,
          ),
          const SizedBox(height: 12),
          _ComparisonBarRow(
            label: tr('Total Outflow', 'Total Pengeluaran'),
            amount: formatRupiah(exp),
            ratio: exp / maxVal,
            color: p.accent,
          ),
        ],
      ),
    );
  }

  Widget _buildPythonForecastCard(BuildContext context, CashFlowStore store) {
    final p = PinotPalette.of(context);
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
    final grade = AppLocale.instance.healthGradeLabel(
      store.financialHealthGrade,
    );
    final scoreColor = !hasData
        ? p.textSecondary
        : (score >= 80 ? p.income : (score >= 60 ? p.accent : p.warning));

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
    final rightValueColor = overBudget ? p.expense : p.accent;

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
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      store.selectedMonthLabel,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 11,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasData)
                _HealthScoreGauge(score: score, grade: grade, color: scoreColor)
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scoreColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tr('No Data Yet', 'Belum Ada Data'),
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
                color: p.nestedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
              ),
              child: Text(
                tr(
                  'No transactions recorded in ${store.selectedMonthLabel} yet. Add income or expenses to see spending forecast, safe daily budget, and health score.',
                  'Belum ada transaksi di ${store.selectedMonthLabel}. Tambahkan pemasukan atau pengeluaran untuk melihat prediksi akhir bulan, batas harian aman, dan skor kesehatan keuangan.',
                ),
                style: GoogleFonts.instrumentSans(
                  fontSize: 11.5,
                  color: p.textSecondary,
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
                      color: p.nestedBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          leftTitle,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          leftValue,
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          leftSubtitle,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 10,
                            color: p.textSecondary,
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
                      color: p.nestedBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rightTitle,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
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
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          if (hasData) _buildWhatIfSimulator(store, p),
        ],
      ),
    );
  }

  Widget _buildWhatIfSimulator(CashFlowStore store, PinotPalette p) {
    final cutPerDay = _whatIfDailyCutRp.round();
    final now = DateTime.now();
    final daysInMonth = DateTime(
      store.selectedMonth.year,
      store.selectedMonth.month + 1,
      0,
    ).day;
    final remainingDays =
        (store.selectedMonth.year == now.year &&
            store.selectedMonth.month == now.month)
        ? math.max(1, daysInMonth - now.day + 1)
        : 30;
    final extraMonthlySaved = cutPerDay * remainingDays;
    final baseProjected = store.projectedMonthlyExpenseRp;
    final simulatedProjected = math.max(0, baseProjected - extraMonthlySaved);
    final baseScore = store.financialHealthScore;
    final budgetRef = store.monthlyBudgetRp > 0
        ? store.monthlyBudgetRp
        : math.max(1, baseProjected);
    final scoreBoost = cutPerDay <= 0
        ? 0
        : ((extraMonthlySaved / budgetRef) * 28).round().clamp(1, 20);
    final simulatedScore = (baseScore + scoreBoost).clamp(0, 100);

    final activeGoals = store.savingsGoals
        .where((g) => !g.isCompleted)
        .toList();
    final topGoal = activeGoals.isNotEmpty ? activeGoals.first : null;
    String? goalHint;
    if (topGoal != null && cutPerDay > 0) {
      final remainingGoal = math.max(0, topGoal.targetRp - topGoal.savedRp);
      final daysToGoal = (remainingGoal / cutPerDay).ceil();
      goalHint = tr(
        '"${topGoal.title}" funded in ~$daysToGoal days at this pace',
        'Target "${topGoal.title}" bisa tercapai dalam ~$daysToGoal hari',
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.nestedBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: cutPerDay > 0 ? p.accent.withValues(alpha: 0.4) : p.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 15, color: p.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tr('What-If Savings Simulator', 'Simulasi Hemat (What-If)'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cutPerDay > 0 ? p.incomeSoftBg : p.cardBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  cutPerDay > 0
                      ? '-${formatCompactRupiah(cutPerDay)}/${tr('day', 'hari')}'
                      : tr('Slide to simulate', 'Geser slider'),
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: cutPerDay > 0 ? p.income : p.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _PinotWhatIfSlider(
            value: _whatIfDailyCutRp,
            min: 0,
            max: 100000,
            step: 5000,
            activeColor: p.accent,
            trackColor: p.border,
            thumbBorderColor: p.cardBg,
            onChanged: (val) {
              if (val != _whatIfDailyCutRp) {
                HapticFeedback.selectionClick();
                store.playSound('tick');
                setState(() => _whatIfDailyCutRp = val);
              }
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    'Projected: ${formatCompactRupiah(simulatedProjected)}',
                    'Proyeksi: ${formatCompactRupiah(simulatedProjected)}',
                  ),
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Text(
                cutPerDay > 0
                    ? '+${formatCompactRupiah(extraMonthlySaved)} · ${tr('Score', 'Skor')} $baseScore→$simulatedScore'
                    : '${tr('Score', 'Skor')} $baseScore/100',
                style: GoogleFonts.sourceCodePro(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: cutPerDay > 0 ? p.income : p.textSecondary,
                ),
              ),
            ],
          ),
          if (goalHint != null) ...[
            const SizedBox(height: 5),
            Text(
              goalHint,
              style: GoogleFonts.instrumentSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: p.accent,
              ),
            ),
          ],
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
    if (!AppLocale.instance.isIndonesian &&
        pyHeadline != null &&
        pyHeadline.isNotEmpty) {
      insightText = pyAdvice != null && pyAdvice.isNotEmpty
          ? '$pyHeadline\n$pyAdvice'
          : pyHeadline;
    } else if (topCat == null && store.monthlyIncomeRp == 0) {
      insightText = tr(
        'Add income or scan QRIS receipts to generate automated monthly insights.',
        'Tambahkan pemasukan atau scan struk QRIS untuk membuat insight bulanan otomatis.',
      );
    } else if (net >= 0 && topCat != null) {
      final catName = AppLocale.instance.categoryLabel(
        topCat.category.id,
        topCat.category.name,
      );
      insightText = tr(
        'Positive surplus of ${formatRupiah(net)}! Largest category is $catName (${topCat.percentage.round()}% · ${formatRupiah(topCat.amountRp)}).',
        'Surplus positif sebesar ${formatRupiah(net)}! Kategori terbesar adalah $catName (${topCat.percentage.round()}% · ${formatRupiah(topCat.amountRp)}).',
      );
    } else if (net < 0 && topCat != null) {
      final catName = AppLocale.instance.categoryLabel(
        topCat.category.id,
        topCat.category.name,
      );
      insightText = tr(
        'Expenses exceed income by ${formatRupiah(net.abs())}, driven primarily by $catName (${topCat.percentage.round()}%).',
        'Pengeluaran melebihi pemasukan sebesar ${formatRupiah(net.abs())}, didominasi oleh $catName (${topCat.percentage.round()}%).',
      );
    } else {
      insightText = tr(
        'Healthy balance with ${formatRupiah(net)} net surplus recorded for ${store.selectedMonthLabel}.',
        'Saldo sehat dengan surplus bersih ${formatRupiah(net)} di ${store.selectedMonthLabel}.',
      );
    }

    final p = PinotPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: p.accentSoftBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.accent.withValues(alpha: 0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.cardBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: PinotIcon(
                PinotVectorIcon.sparkInsight,
                size: 17,
                color: p.accent,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Smart Cash Flow Insight', 'Insight Arus Kas Pintar'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  insightText,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 12,
                    height: 1.45,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (topCat != null)
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          if (widget.onOpenCashFlowCategory != null) {
                            widget.onOpenCashFlowCategory!(topCat.category.id);
                          } else {
                            widget.onOpenCashFlow();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: p.cardBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: p.accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.filter_list_rounded,
                                size: 13,
                                color: p.accent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                tr(
                                  'Inspect ${AppLocale.instance.categoryLabel(topCat.category.id, topCat.category.name)}',
                                  'Lihat ${AppLocale.instance.categoryLabel(topCat.category.id, topCat.category.name)}',
                                ),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (topCat == null && store.monthlyIncomeRp == 0) {
                          showTransactionFormSheet(
                            context,
                            store: store,
                            initialType: TransactionType.income,
                          );
                        } else {
                          showBudgetLimitDialog(context, store: store);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: p.accent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              topCat == null && store.monthlyIncomeRp == 0
                                  ? Icons.add_rounded
                                  : Icons.tune_rounded,
                              size: 13,
                              color: p.isDark
                                  ? const Color(0xFF121212)
                                  : Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              topCat == null && store.monthlyIncomeRp == 0
                                  ? tr('Add Income', 'Tambah Pemasukan')
                                  : tr('Adjust Budget', 'Atur Budget'),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: p.isDark
                                    ? const Color(0xFF121212)
                                    : Colors.white,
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
    final p = PinotPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              tr('Recent Activity', 'Aktivitas Terbaru'),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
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
                      tr('View Cash Flow', 'Lihat Arus Kas'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.accent,
                      ),
                    ),
                    const SizedBox(width: 3),
                    PinotIcon(
                      PinotVectorIcon.chevronRight,
                      size: 14,
                      color: p.accent,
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
                      tr(
                        'No transactions in ${store.selectedMonthLabel} yet.',
                        'Belum ada transaksi di ${store.selectedMonthLabel}.',
                      ),
                      style: GoogleFonts.instrumentSans(
                        fontSize: 12,
                        color: p.textSecondary,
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
                                  iconColor: p.isDark
                                      ? Color.lerp(
                                          cat.color,
                                          const Color(0xFFE0E0E0),
                                          0.25,
                                        )!
                                      : cat.color,
                                  backgroundColor: p.isDark
                                      ? cat.color.withValues(alpha: 0.16)
                                      : cat.bgColor,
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
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${AppLocale.instance.categoryLabel(cat.id, cat.name)} · ${tx.paymentMethod}',
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 11,
                                          color: p.textSecondary,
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
                                    color: isIncome ? p.income : p.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (i < recentTx.length - 1)
                          Divider(height: 1, indent: 49, color: p.border),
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
    final p = PinotPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              HapticFeedback.selectionClick();
              store.playSound('swoosh');
              store.shiftMonth(-1);
            },
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: PinotIcon(
                PinotVectorIcon.chevronLeft,
                size: 14,
                color: p.textPrimary,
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
                color: p.textPrimary,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              if (!store.canGoToNextMonth) {
                HapticFeedback.lightImpact();
                store.playSound('blocked');
                showPinotToast(
                  context,
                  message: tr(
                    'Already on the latest month',
                    'Sudah di bulan terbaru',
                  ),
                  subtitle: store.selectedMonthLabel,
                  tone: PinotToastTone.info,
                  icon: Icons.calendar_today_rounded,
                  duration: const Duration(milliseconds: 2200),
                );
                return;
              }
              HapticFeedback.selectionClick();
              store.playSound('swoosh');
              store.shiftMonth(1);
            },
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: PinotIcon(
                PinotVectorIcon.chevronRight,
                size: 14,
                color: store.canGoToNextMonth
                    ? p.textPrimary
                    : p.textSecondary.withValues(alpha: 0.45),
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

class _QuickActionButton extends StatefulWidget {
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
  State<_QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<_QuickActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final fg = widget.isPrimary
        ? (p.isDark ? const Color(0xFF121212) : Colors.white)
        : (p.isDark
              ? (widget.accentColor == PinotColors.incomeGreen
                    ? p.income
                    : (widget.accentColor == PinotColors.expenseRed
                          ? p.expense
                          : p.accent))
              : (widget.accentColor ?? PinotColors.primary));

    return AnimatedScale(
      scale: _pressed ? 0.95 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: widget.isPrimary ? p.accent : p.cardBg,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          borderRadius: BorderRadius.circular(15),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: widget.isPrimary ? null : Border.all(color: p.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: widget.isPrimary
                        ? (p.isDark
                              ? const Color(0xFF121212).withValues(alpha: 0.14)
                              : Colors.white.withValues(alpha: 0.18))
                        : (p.isDark
                              ? p.nestedBg
                              : (widget.badgeBg ?? PinotColors.lightBlue)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: PinotIcon(widget.icon, size: 17, color: fg),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: widget.isPrimary
                        ? (p.isDark ? const Color(0xFF121212) : Colors.white)
                        : p.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MilestoneCelebrationOverlay extends StatefulWidget {
  final String goalTitle;
  final int milestonePercent;
  final Color accent;
  final VoidCallback onComplete;

  const _MilestoneCelebrationOverlay({
    required this.goalTitle,
    required this.milestonePercent,
    required this.accent,
    required this.onComplete,
  });

  @override
  State<_MilestoneCelebrationOverlay> createState() =>
      _MilestoneCelebrationOverlayState();
}

class _MilestoneCelebrationOverlayState
    extends State<_MilestoneCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..forward();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onComplete();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFull = widget.milestonePercent >= 100;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final fade = t < 0.15
              ? (t / 0.15)
              : (t > 0.8 ? (1.0 - (t - 0.8) / 0.2) : 1.0);
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _ConfettiBurstPainter(progress: t)),
              ),
              Positioned(
                top: MediaQuery.of(context).padding.top + 28,
                left: 24,
                right: 24,
                child: Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale:
                        0.92 +
                        (0.08 * math.sin(math.min(1.0, t * 4) * math.pi / 2)),
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: PinotColors.darkNavy,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: widget.accent.withValues(alpha: 0.8),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: PinotColors.darkNavy.withValues(
                                alpha: 0.28,
                              ),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: widget.accent.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isFull
                                    ? Icons.emoji_events_rounded
                                    : Icons.celebration_rounded,
                                color: widget.accent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isFull
                                        ? tr(
                                            'Goal Achieved! 100%',
                                            'Target Tercapai! 100%',
                                          )
                                        : tr(
                                            'Halfway There! 50% Reached',
                                            'Setengah Jalan! Tercapai 50%',
                                          ),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.goalTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.instrumentSans(
                                      fontSize: 11.5,
                                      color: const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PinotWhatIfSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final double step;
  final Color activeColor;
  final Color trackColor;
  final Color thumbBorderColor;
  final ValueChanged<double> onChanged;

  const _PinotWhatIfSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.activeColor,
    required this.trackColor,
    required this.thumbBorderColor,
    required this.onChanged,
  });

  void _updateFromLocalX(double localX, double width) {
    if (width <= 0 || max <= min) return;
    final ratio = (localX / width).clamp(0.0, 1.0);
    final raw = min + ratio * (max - min);
    final snapped = ((raw / step).round() * step).clamp(min, max);
    onChanged(snapped.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final ratio = max <= min ? 0.0 : ((value - min) / (max - min)).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;
        const thumbSize = 18.0;
        final thumbLeft = (ratio * (trackWidth - thumbSize))
            .clamp(0.0, math.max(0.0, trackWidth - thumbSize))
            .toDouble();

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _updateFromLocalX(d.localPosition.dx, trackWidth),
            onHorizontalDragStart: (d) =>
                _updateFromLocalX(d.localPosition.dx, trackWidth),
            onHorizontalDragUpdate: (d) =>
                _updateFromLocalX(d.localPosition.dx, trackWidth),
            child: SizedBox(
              height: 28,
              width: double.infinity,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: 5,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: trackColor,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: ratio,
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Positioned(
                    left: thumbLeft,
                    child: Container(
                      width: thumbSize,
                      height: thumbSize,
                      decoration: BoxDecoration(
                        color: activeColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: thumbBorderColor, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HealthScoreGauge extends StatelessWidget {
  final int score;
  final String grade;
  final Color color;

  const _HealthScoreGauge({
    required this.score,
    required this.grade,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final normalized = (score.clamp(0, 100)) / 100.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              grade,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              tr('Health', 'Kesehatan'),
              style: GoogleFonts.instrumentSans(
                fontSize: 9.5,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          height: 44,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: normalized),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            builder: (context, val, _) {
              return CustomPaint(
                painter: _HealthArcPainter(
                  progress: val,
                  color: color,
                  trackColor: p.border,
                ),
                child: Center(
                  child: Text(
                    '${(val * 100).round()}',
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HealthArcPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  _HealthArcPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 6) / 2;
    const startAngle = -math.pi / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HealthArcPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class _HeroCursorPixelGlowPainter extends CustomPainter {
  final Offset hover;
  final bool isDark;
  final double progress;

  const _HeroCursorPixelGlowPainter({
    required this.hover,
    required this.isDark,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strength = hover.distance.clamp(0.0, 1.0);
    if (strength <= 0.01) return;

    final cx = ((hover.dx + 1.0) * 0.5) * size.width;
    final cy = ((hover.dy + 1.0) * 0.5) * size.height;
    final center = Offset(cx, cy);

    // 1. Ultra-smooth multi-stop iridescent cursor aurora glow
    final glowRadius = math.max(size.width, size.height) * 0.72;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: isDark
            ? [
                const Color(0xFF7DD3FC).withValues(alpha: 0.16 * strength),
                const Color(0xFF60A5FA).withValues(alpha: 0.09 * strength),
                const Color(0xFF818CF8).withValues(alpha: 0.04 * strength),
                Colors.transparent,
              ]
            : [
                Colors.white.withValues(alpha: 0.24 * strength),
                const Color(0xFFBAE6FD).withValues(alpha: 0.12 * strength),
                const Color(0xFFC7D2FE).withValues(alpha: 0.05 * strength),
                Colors.transparent,
              ],
        stops: const [0.0, 0.32, 0.66, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: glowRadius));
    canvas.drawRect(Offset.zero & size, glowPaint);

    // 2. Subtle interactive pixel-matrix shimmer around the cursor
    const step = 11.0;
    const pixelSize = 3.2;
    const fieldRadius = 118.0;
    final minCol = math.max(0, ((cx - fieldRadius) / step).floor());
    final maxCol = math.min(
      (size.width / step).ceil(),
      ((cx + fieldRadius) / step).ceil(),
    );
    final minRow = math.max(0, ((cy - fieldRadius) / step).floor());
    final maxRow = math.min(
      (size.height / step).ceil(),
      ((cy + fieldRadius) / step).ceil(),
    );

    final pixelPaint = Paint()..style = PaintingStyle.fill;
    for (int col = minCol; col <= maxCol; col++) {
      final px = col * step + 4.0;
      final dx = px - cx;
      for (int row = minRow; row <= maxRow; row++) {
        final py = row * step + 4.0;
        final dy = py - cy;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist >= fieldRadius) continue;

        final norm = 1.0 - (dist / fieldRadius);
        final smoothFalloff = norm * norm * (3.0 - 2.0 * norm); // smoothstep
        // Deterministic subtle twinkle per pixel cell
        final seed = ((col * 73 + row * 137) % 100) / 100.0;
        final twinkle =
            0.55 +
            0.45 * math.sin((progress * math.pi * 4.0) + seed * math.pi * 2.0);
        final alpha =
            smoothFalloff *
            twinkle *
            strength *
            (isDark ? 0.30 : 0.34);
        if (alpha < 0.02) continue;

        pixelPaint.color = (seed > 0.65
                ? const Color(0xFFBAE6FD)
                : Colors.white)
            .withValues(alpha: alpha);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(px, py, pixelSize, pixelSize),
            const Radius.circular(0.9),
          ),
          pixelPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeroCursorPixelGlowPainter oldDelegate) {
    return oldDelegate.hover != hover ||
        oldDelegate.isDark != isDark ||
        (oldDelegate.progress - progress).abs() > 0.01;
  }
}

class _FlowyHeroBackgroundPainter extends CustomPainter {
  final double progress;
  final bool isDark;

  _FlowyHeroBackgroundPainter({required this.progress, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Strictly integer harmonics so progress=0 and progress=1 match seamlessly.
    final theta = progress * math.pi * 2;
    final sin1 = math.sin(theta);
    final cos1 = math.cos(theta);
    final sin2 = math.sin(theta + (math.pi * 2 / 3));
    final cos2 = math.cos(theta + (math.pi * 2 / 3));
    final sin3 = math.sin(theta + (math.pi * 4 / 3));
    final cos3 = math.cos(theta + (math.pi * 4 / 3));

    final blendA = 0.5 + 0.5 * sin1;
    final blendB = 0.5 + 0.5 * cos1;

    // 1. Smoothly breathing base linear gradient
    final baseStart = isDark
        ? Color.lerp(const Color(0xFF162844), const Color(0xFF1E3258), blendA)!
        : Color.lerp(const Color(0xFF1D4ED8), const Color(0xFF2563EB), blendA)!;
    final baseMid = isDark
        ? Color.lerp(const Color(0xFF132238), const Color(0xFF1A365D), blendB)!
        : Color.lerp(const Color(0xFF1E40AF), const Color(0xFF0284C7), blendB)!;
    final baseEnd = isDark
        ? Color.lerp(
            const Color(0xFF0F1E36),
            const Color(0xFF18304F),
            1 - blendA,
          )!
        : Color.lerp(
            const Color(0xFF0060AC),
            const Color(0xFF3B82F6),
            1 - blendA,
          )!;

    final basePaint = Paint()
      ..shader = LinearGradient(
        colors: [baseStart, baseMid, baseEnd],
        begin: Alignment(-0.85 + (cos1 * 0.25), -0.85 + (sin1 * 0.25)),
        end: Alignment(0.85 - (cos1 * 0.25), 0.85 - (sin1 * 0.25)),
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    // 2. Three wide, silky overlapping aurora mesh blobs
    void drawAuroraBlob({
      required Offset center,
      required double radius,
      required Color color,
      required double opacity,
    }) {
      final blobRect = Rect.fromCircle(center: center, radius: radius);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * 0.42),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(blobRect);
      canvas.drawCircle(center, radius, paint);
    }

    final maxDim = math.max(size.width, size.height);

    // Blob 1: Luminous sky-cyan wave drifting across top-right
    drawAuroraBlob(
      center: Offset(
        size.width * (0.76 + cos1 * 0.16),
        size.height * (0.22 + sin1 * 0.18),
      ),
      radius: maxDim * 0.62,
      color: Color.lerp(
        const Color(0xFF38BDF8),
        const Color(0xFF60A5FA),
        blendA,
      )!,
      opacity: isDark ? 0.24 : 0.40,
    );

    // Blob 2: Deep electric indigo-violet wave drifting across bottom-left
    drawAuroraBlob(
      center: Offset(
        size.width * (0.24 + cos2 * 0.18),
        size.height * (0.82 + sin2 * 0.16),
      ),
      radius: maxDim * 0.66,
      color: Color.lerp(
        const Color(0xFF6366F1),
        const Color(0xFF3B82F6),
        blendB,
      )!,
      opacity: isDark ? 0.26 : 0.42,
    );

    // Blob 3: Soft aqua shimmer gliding across center
    drawAuroraBlob(
      center: Offset(
        size.width * (0.50 + cos3 * 0.22),
        size.height * (0.48 + sin3 * 0.20),
      ),
      radius: maxDim * 0.54,
      color: Color.lerp(
        const Color(0xFF22D3EE),
        const Color(0xFF818CF8),
        blendA,
      )!,
      opacity: isDark ? 0.16 : 0.26,
    );
  }

  @override
  bool shouldRepaint(covariant _FlowyHeroBackgroundPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDark != isDark;
}

class _ConfettiBurstPainter extends CustomPainter {
  final double progress;

  _ConfettiBurstPainter({required this.progress});

  static const _colors = [
    PinotColors.primary,
    PinotColors.incomeGreen,
    PinotColors.warningAmber,
    Color(0xFFEC4899),
    Color(0xFF0EA5E9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.22);
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    for (int i = 0; i < 24; i++) {
      final angle = (i / 24) * math.pi * 2;
      final speed = 110 + (i % 4) * 45;
      final dx = math.cos(angle) * speed * progress;
      final dy =
          math.sin(angle) * speed * progress + (220 * progress * progress);
      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(alpha: opacity);
      canvas.save();
      canvas.translate(origin.dx + dx, origin.dy + dy);
      canvas.rotate(progress * 6 + i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -2.5, 8, 5),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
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
    final p = PinotPalette.of(context);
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
                color: p.textSecondary,
              ),
            ),
            Text(
              amount,
              style: GoogleFonts.sourceCodePro(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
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
            backgroundColor: p.nestedBg,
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
    final p = PinotPalette.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? const []
            : [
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
  final String? selectedCategoryId;
  final bool isDark;

  _DonutChartPainter({
    required this.items,
    this.selectedCategoryId,
    this.isDark = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const baseStroke = 16.0;
    const selectedStroke = 22.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - selectedStroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEFF3F9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = baseStroke;
    canvas.drawCircle(center, radius, bgPaint);

    if (items.isEmpty) return;

    double startAngle = -math.pi / 2;
    const gapRadians = 0.045;

    for (final item in items) {
      final sweep = (item.percentage / 100.0) * (2 * math.pi);
      final adjustedSweep = items.length > 1
          ? math.max(0.02, sweep - gapRadians)
          : sweep;
      final isSelected =
          selectedCategoryId != null && item.category.id == selectedCategoryId;
      final isDimmed = selectedCategoryId != null && !isSelected;

      final baseColor = isDark
          ? Color.lerp(item.category.color, const Color(0xFFE0E0E0), 0.24)!
          : item.category.color;

      final segPaint = Paint()
        ..color = isDimmed ? baseColor.withValues(alpha: 0.25) : baseColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? selectedStroke : baseStroke
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, adjustedSweep, false, segPaint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.items != items ||
        oldDelegate.selectedCategoryId != selectedCategoryId ||
        oldDelegate.isDark != isDark;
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
    final p = PinotPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? p.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: selected
                  ? (p.isDark ? const Color(0xFF121212) : Colors.white)
                  : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}


class _QuickPresetEditorSheet extends StatefulWidget {
  final CashFlowStore store;
  final PinotQuickPreset? existing;
  final BuildContext toastContext;

  const _QuickPresetEditorSheet({
    required this.store,
    required this.toastContext,
    this.existing,
  });

  @override
  State<_QuickPresetEditorSheet> createState() =>
      _QuickPresetEditorSheetState();
}

class _QuickPresetEditorSheetState extends State<_QuickPresetEditorSheet> {
  static const List<String> _paymentMethods = [
    'QRIS',
    'Cash',
    'Transfer',
    'E-Wallet',
    'Debit',
  ];
  static const List<int> _quickAmounts = [10000, 25000, 50000, 100000];

  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  late TransactionType _selectedType;
  late String _selectedCategoryId;
  late String _selectedMethod;
  late String _selectedIconKey;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleCtrl = TextEditingController(text: existing?.title ?? '');
    _amountCtrl = TextEditingController(
      text: existing != null ? existing.amountRp.toString() : '',
    );
    _noteCtrl = TextEditingController(text: existing?.note ?? '');
    _selectedType = existing?.type ?? TransactionType.expense;
    final availableCats = widget.store.categoriesByType(_selectedType);
    _selectedCategoryId =
        existing != null &&
            availableCats.any((c) => c.id == existing.categoryId)
        ? existing.categoryId
        : (availableCats.isNotEmpty ? availableCats.first.id : 'dining');
    _selectedMethod = existing?.paymentMethod ?? 'QRIS';
    _selectedIconKey = existing?.iconKey ?? 'coffee';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final cats = widget.store.categoriesByType(_selectedType);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final existing = widget.existing;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: p.cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        existing != null
                            ? tr('Edit 1-Tap Preset', 'Ubah Tombol 1-Ketuk')
                            : tr('New 1-Tap Preset', 'Tombol 1-Ketuk Baru'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: tr('Close', 'Tutup'),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: p.nestedBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      for (final t in [
                        TransactionType.expense,
                        TransactionType.income,
                      ])
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedType = t;
                                final nextCats = widget.store.categoriesByType(
                                  t,
                                );
                                if (nextCats.isNotEmpty &&
                                    !nextCats.any(
                                      (c) => c.id == _selectedCategoryId,
                                    )) {
                                  _selectedCategoryId = nextCats.first.id;
                                }
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedType == t
                                    ? (t == TransactionType.income
                                          ? p.income
                                          : p.accent)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                t == TransactionType.expense
                                    ? tr('Expense', 'Pengeluaran')
                                    : tr('Income', 'Pemasukan'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _selectedType == t
                                      ? Colors.white
                                      : p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  tr('Label Name', 'Nama Tombol'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleCtrl,
                  textCapitalization: TextCapitalization.words,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: tr(
                      'e.g. Iced Latte, Gas, Lunch',
                      'mis. Kopi Susu, Bensin, Makan Siang',
                    ),
                    hintStyle: GoogleFonts.instrumentSans(
                      fontSize: 13,
                      color: p.textSecondary.withValues(alpha: 0.7),
                    ),
                    filled: true,
                    fillColor: p.nestedBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.accent, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  tr('Price / Amount (Rp)', 'Harga / Nominal (Rp)'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    prefixStyle: GoogleFonts.sourceCodePro(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                    hintText: '25000',
                    filled: true,
                    fillColor: p.nestedBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.accent, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _quickAmounts.map((amt) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        setState(() {
                          _amountCtrl.text = amt.toString();
                          _errorText = null;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: p.nestedBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.border),
                        ),
                        child: Text(
                          formatCompactRupiah(amt),
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  tr('Category', 'Bagian / Kategori'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: cats.map((cat) {
                    final isSelected = cat.id == _selectedCategoryId;
                    final label = AppLocale.instance.categoryLabel(
                      cat.id,
                      cat.name,
                    );
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedCategoryId = cat.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? p.accentSoftBg : p.nestedBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? p.accent : p.border,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              cat.icon,
                              size: 13.5,
                              color: isSelected ? p.accent : p.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              label,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected ? p.accent : p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  tr('Payment Method', 'Metode Pembayaran'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: _paymentMethods.map((method) {
                    final isSelected = method == _selectedMethod;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedMethod = method),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? p.accentSoftBg : p.nestedBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? p.accent : p.border,
                          ),
                        ),
                        child: Text(
                          method,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? p.accent : p.textPrimary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  tr('Icon', 'Ikon'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: PinotQuickPreset.iconOptions.entries.map((entry) {
                    final isSelected = entry.key == _selectedIconKey;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedIconKey = entry.key),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isSelected ? p.accentSoftBg : p.nestedBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? p.accent : p.border,
                          ),
                        ),
                        child: Icon(
                          entry.value,
                          size: 18,
                          color: isSelected ? p.accent : p.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  tr('Note (Optional)', 'Catatan (Opsional)'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _noteCtrl,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 13,
                    color: p.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: tr('e.g. Morning routine', 'mis. Rutinitas pagi'),
                    hintStyle: GoogleFonts.instrumentSans(
                      fontSize: 12.5,
                      color: p.textSecondary.withValues(alpha: 0.7),
                    ),
                    filled: true,
                    fillColor: p.nestedBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.accent, width: 1.4),
                    ),
                  ),
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorText!,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: p.expense,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (existing != null) ...[
                      OutlinedButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          widget.store.deleteQuickPreset(existing.id);
                          Navigator.pop(context);
                          if (widget.toastContext.mounted) {
                            showPinotToast(
                              widget.toastContext,
                              message: tr(
                                'Removed ${existing.title}',
                                '${existing.title} dihapus',
                              ),
                              tone: PinotToastTone.info,
                            );
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.expense,
                          side: BorderSide(
                            color: p.expense.withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          tr('Delete', 'Hapus'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          final cleanTitle = _titleCtrl.text.trim();
                          final parsedAmount =
                              int.tryParse(_amountCtrl.text.trim()) ?? 0;
                          if (cleanTitle.isEmpty) {
                            setState(() {
                              _errorText = tr(
                                'Please enter a preset name.',
                                'Masukkan nama tombol terlebih dahulu.',
                              );
                            });
                            return;
                          }
                          if (parsedAmount <= 0) {
                            setState(() {
                              _errorText = tr(
                                'Please enter a valid price greater than 0.',
                                'Masukkan nominal harga lebih dari 0.',
                              );
                            });
                            return;
                          }

                          final preset = PinotQuickPreset(
                            id:
                                existing?.id ??
                                'qp_${DateTime.now().microsecondsSinceEpoch}',
                            title: cleanTitle,
                            amountRp: parsedAmount,
                            categoryId: _selectedCategoryId,
                            type: _selectedType,
                            paymentMethod: _selectedMethod,
                            iconKey: _selectedIconKey,
                            note: _noteCtrl.text.trim(),
                          );

                          HapticFeedback.lightImpact();
                          if (existing != null) {
                            widget.store.updateQuickPreset(preset);
                          } else {
                            widget.store.addQuickPreset(preset);
                          }
                          Navigator.pop(context);
                          if (widget.toastContext.mounted) {
                            showPinotToast(
                              widget.toastContext,
                              message: existing != null
                                  ? tr(
                                      'Updated ${preset.title}',
                                      '${preset.title} diperbarui',
                                    )
                                  : tr(
                                      'Saved ${preset.title}',
                                      '${preset.title} tersimpan',
                                    ),
                              subtitle: formatRupiah(
                                preset.amountRp,
                                type: preset.type,
                              ),
                              tone: PinotToastTone.success,
                              icon: preset.icon,
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.accent,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          tr('Save Preset', 'Simpan Tombol'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
