import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_icons.dart';
import 'pinot_motion.dart';
import 'pinot_toast.dart';
import 'transaction_sheets.dart';

enum _CashFlowTypeFilter { all, expense, income }

enum _CashFlowSort { newest, highest, lowest }

class CashFlowPage extends StatefulWidget {
  final CashFlowStore store;
  final String? initialCategoryId;

  const CashFlowPage({super.key, required this.store, this.initialCategoryId});

  @override
  State<CashFlowPage> createState() => _CashFlowPageState();
}

class _CashFlowPageState extends State<CashFlowPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  _CashFlowTypeFilter _typeFilter = _CashFlowTypeFilter.all;
  _CashFlowSort _sortBy = _CashFlowSort.newest;
  String? _selectedCategoryId;
  String? _expandedTxId;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
  }

  @override
  void didUpdateWidget(covariant CashFlowPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategoryId != oldWidget.initialCategoryId &&
        widget.initialCategoryId != null) {
      setState(() {
        _selectedCategoryId = widget.initialCategoryId;
        _typeFilter = _CashFlowTypeFilter.all;
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PinotTransaction> _filteredTransactions(CashFlowStore store) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final result = store.monthlyTransactions.where((tx) {
      if (_typeFilter == _CashFlowTypeFilter.expense &&
          tx.type != TransactionType.expense) {
        return false;
      }
      if (_typeFilter == _CashFlowTypeFilter.income &&
          tx.type != TransactionType.income) {
        return false;
      }
      if (_selectedCategoryId != null && tx.categoryId != _selectedCategoryId) {
        return false;
      }
      if (query.isNotEmpty) {
        final cat = store.getCategoryById(tx.categoryId).name.toLowerCase();
        final matchTitle = tx.title.toLowerCase().contains(query);
        final matchNote = tx.note.toLowerCase().contains(query);
        final matchMethod = tx.paymentMethod.toLowerCase().contains(query);
        final matchCat = cat.contains(query);
        if (!matchTitle && !matchNote && !matchMethod && !matchCat) {
          return false;
        }
      }
      return true;
    }).toList();

    if (_sortBy == _CashFlowSort.highest) {
      result.sort((a, b) => b.amountRp.compareTo(a.amountRp));
    } else if (_sortBy == _CashFlowSort.lowest) {
      result.sort((a, b) => a.amountRp.compareTo(b.amountRp));
    }
    return result;
  }

  Map<String, List<PinotTransaction>> _groupByDate(
    List<PinotTransaction> list,
  ) {
    final Map<String, List<PinotTransaction>> grouped = {};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    for (final tx in list) {
      final txDay = DateTime(tx.date.year, tx.date.month, tx.date.day);
      final mShort = AppLocale.instance.monthShort(tx.date.month);
      String key;
      if (txDay == today) {
        key = '${tr('Today', 'Hari Ini')} · ${tx.date.day} $mShort';
      } else if (txDay == yesterday) {
        key = '${tr('Yesterday', 'Kemarin')} · ${tx.date.day} $mShort';
      } else {
        key = '${tx.date.day} $mShort ${tx.date.year}';
      }
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.store, AppLocale.instance]),
      builder: (context, _) {
        final store = widget.store;
        final filtered = _filteredTransactions(store);
        final grouped = _groupByDate(filtered);

        return SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTopHeader(context, store),
                    const SizedBox(height: 14),
                    _buildCashFlowSummaryCard(store),
                    const SizedBox(height: 12),
                    _buildSearchBar(),
                    const SizedBox(height: 10),
                    _buildFilterRow(store),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: RefreshIndicator(
                  color: PinotPalette.of(context).accent,
                  onRefresh: () async {
                    HapticFeedback.lightImpact();
                    if (store.pendingSyncCount > 0) {
                      await store.retryPendingSync();
                    }
                    await store.refreshFromPythonEngine();
                  },
                  child: filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 108),
                          children: [_buildEmptyState(context, store)],
                        )
                      : ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context)
                              .copyWith(overscroll: false),
                          child: ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 108),
                            itemCount: grouped.length,
                            itemBuilder: (context, sectionIdx) {
                              final dateLabel = grouped.keys.elementAt(
                                sectionIdx,
                              );
                              final dayItems = grouped[dateLabel]!;
                              final dayNet = dayItems.fold<int>(
                                0,
                                (sum, t) =>
                                    sum +
                                    (t.type == TransactionType.income
                                        ? t.amountRp
                                        : -t.amountRp),
                              );

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 6,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            dateLabel,
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: PinotPalette.of(context)
                                                  .textSecondary,
                                            ),
                                          ),
                                          Text(
                                            formatRupiah(dayNet, signed: true),
                                            style: GoogleFonts.sourceCodePro(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: dayNet >= 0
                                                  ? PinotColors.incomeGreen
                                                  : PinotPalette.of(context)
                                                        .textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: PinotPalette.of(context).cardBg,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: PinotPalette.of(context)
                                              .border,
                                        ),
                                        boxShadow:
                                            PinotPalette.of(context).isDark
                                            ? const []
                                            : [
                                                BoxShadow(
                                                  color: PinotColors.darkNavy
                                                      .withValues(alpha: 0.025),
                                                  blurRadius: 12,
                                                  offset: const Offset(0, 3),
                                                ),
                                              ],
                                      ),
                                      child: Column(
                                        children: List.generate(dayItems.length, (
                                          idx,
                                        ) {
                                          final tx = dayItems[idx];
                                          return Column(
                                            children: [
                                              Dismissible(
                                                key: ValueKey(
                                                  'tx_swipe_${tx.id}',
                                                ),
                                                background: Container(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  padding:
                                                      const EdgeInsets.only(
                                                        left: 20,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: PinotColors.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      const Icon(
                                                        Icons.edit_rounded,
                                                        color: Colors.white,
                                                        size: 18,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        tr('Edit', 'Ubah'),
                                                        style:
                                                            GoogleFonts.plusJakartaSans(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                secondaryBackground: Container(
                                                  alignment:
                                                      Alignment.centerRight,
                                                  padding:
                                                      const EdgeInsets.only(
                                                        right: 20,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        PinotColors.expenseRed,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.end,
                                                    children: [
                                                      Text(
                                                        tr('Delete', 'Hapus'),
                                                        style:
                                                            GoogleFonts.plusJakartaSans(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      const Icon(
                                                        Icons
                                                            .delete_outline_rounded,
                                                        color: Colors.white,
                                                        size: 18,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                confirmDismiss: (direction) async {
                                                  if (direction ==
                                                      DismissDirection
                                                          .startToEnd) {
                                                    await showTransactionFormSheet(
                                                      context,
                                                      store: store,
                                                      existing: tx,
                                                    );
                                                    return false;
                                                  }
                                                  return true;
                                                },
                                                onDismissed: (_) {
                                                  HapticFeedback.mediumImpact();
                                                  store.playSound('delete');
                                                  store.deleteTransaction(
                                                    tx.id,
                                                  );
                                                  showPinotToast(
                                                    context,
                                                    message: tr(
                                                      'Deleted "${tx.title}"',
                                                      '"${tx.title}" dihapus',
                                                    ),
                                                    subtitle: formatRupiah(
                                                      tx.amountRp,
                                                      type: tx.type,
                                                    ),
                                                    tone: PinotToastTone.danger,
                                                    actionLabel: tr(
                                                      'Undo',
                                                      'Urungkan',
                                                    ),
                                                    onAction: () {
                                                      store.playSound('undo');
                                                      store.addTransaction(tx);
                                                    },
                                                  );
                                                },
                                                child: _TransactionRowTile(
                                                  tx: tx,
                                                  category: store
                                                      .getCategoryById(
                                                        tx.categoryId,
                                                      ),
                                                  isExpanded:
                                                      _expandedTxId == tx.id,
                                                  onToggleExpand: () {
                                                    HapticFeedback.selectionClick();
                                                    setState(() {
                                                      _expandedTxId =
                                                          _expandedTxId == tx.id
                                                          ? null
                                                          : tx.id;
                                                    });
                                                  },
                                                  onEdit: () =>
                                                      showTransactionFormSheet(
                                                        context,
                                                        store: store,
                                                        existing: tx,
                                                      ),
                                                  onDuplicate: () {
                                                    HapticFeedback.lightImpact();
                                                    final copy = tx.copyWith(
                                                      id: 'tx_${DateTime.now().microsecondsSinceEpoch}',
                                                      date: DateTime.now(),
                                                    );
                                                    store.addTransaction(copy);
                                                    setState(
                                                      () =>
                                                          _expandedTxId = null,
                                                    );
                                                    showPinotToast(
                                                      context,
                                                      message: tr(
                                                        'Duplicated "${tx.title}"',
                                                        '"${tx.title}" diduplikasi',
                                                      ),
                                                      subtitle: formatRupiah(
                                                        copy.amountRp,
                                                        type: copy.type,
                                                      ),
                                                      tone: PinotToastTone
                                                          .success,
                                                      actionLabel: tr(
                                                        'Undo',
                                                        'Urungkan',
                                                      ),
                                                      onAction: () => store
                                                          .deleteTransaction(
                                                            copy.id,
                                                          ),
                                                    );
                                                  },
                                                  onDelete: () =>
                                                      confirmDeleteTransaction(
                                                        context,
                                                        store: store,
                                                        tx: tx,
                                                      ),
                                                ),
                                              ),
                                              if (idx < dayItems.length - 1)
                                                Divider(
                                                  height: 1,
                                                  indent: 64,
                                                  color: PinotPalette.of(
                                                    context,
                                                  ).border,
                                                ),
                                            ],
                                          );
                                        }),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopHeader(BuildContext context, CashFlowStore store) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Cash Flow', 'Arus Kas'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: PinotPalette.of(context).textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                tr(
                  'Monthly inflow, outflow & ledger',
                  'Pemasukan, pengeluaran & catatan bulanan',
                ),
                style: GoogleFonts.instrumentSans(
                  fontSize: 11.5,
                  color: PinotPalette.of(context).textSecondary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: tr(
            'Export Excel / CSV & Report',
            'Ekspor Excel / CSV & Laporan',
          ),
          onPressed: () => showPythonReportSheet(context, store: store),
          icon: PinotIcon(
            PinotVectorIcon.trendChart,
            size: 18,
            color: PinotPalette.of(context).accent,
          ),
        ),
        Builder(
          builder: (context) {
            final p = PinotPalette.of(context);
            return Container(
              margin: const EdgeInsets.only(right: 8),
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
                    onTap: () {
                      HapticFeedback.selectionClick();
                      store.playSound('swoosh');
                      store.shiftMonth(-1);
                    },
                    borderRadius: BorderRadius.circular(14),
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
                    padding: const EdgeInsets.symmetric(horizontal: 4),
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
                    borderRadius: BorderRadius.circular(14),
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
          },
        ),
        ElevatedButton(
          onPressed: () => showTransactionFormSheet(
            context,
            store: store,
            initialType: TransactionType.expense,
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: PinotPalette.of(context).accent,
            foregroundColor: PinotPalette.of(context).isDark
                ? const Color(0xFF121212)
                : Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PinotIcon(
                PinotVectorIcon.plus,
                size: 15,
                color: PinotPalette.of(context).isDark
                    ? const Color(0xFF121212)
                    : Colors.white,
              ),
              const SizedBox(width: 5),
              Text(
                tr('Add', 'Tambah'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCashFlowSummaryCard(CashFlowStore store) {
    final p = PinotPalette.of(context);
    final inflow = store.monthlyIncomeRp;
    final outflow = store.monthlyExpenseRp;
    final net = store.netMonthlyCashFlowRp;
    final totalVolume = inflow + outflow;
    final inflowShare = totalVolume > 0 ? inflow / totalVolume : 0.5;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _FlowMetricColumn(
                  label: tr('Cash Inflow', 'Pemasukan'),
                  value: formatRupiah(inflow, type: TransactionType.income),
                  valueColor: p.income,
                  icon: PinotVectorIcon.arrowDownLeft,
                  iconBg: p.incomeSoftBg,
                ),
              ),
              Container(width: 1, height: 38, color: p.border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _FlowMetricColumn(
                    label: tr('Cash Outflow', 'Pengeluaran'),
                    value: formatRupiah(outflow, type: TransactionType.expense),
                    valueColor: p.expense,
                    icon: PinotVectorIcon.arrowUpRight,
                    iconBg: p.expenseSoftBg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 7,
              child: Row(
                children: [
                  Expanded(
                    flex: (inflowShare * 100).round().clamp(1, 99),
                    child: Container(
                      color: totalVolume > 0 ? p.income : p.nestedBg,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: ((1 - inflowShare) * 100).round().clamp(1, 99),
                    child: Container(
                      color: totalVolume > 0 ? p.accent : p.nestedBg,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 11),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${tr('Net Cash Flow', 'Arus Kas Bersih')} (${store.selectedMonthLabel})',
                style: GoogleFonts.instrumentSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: net >= 0 ? p.incomeSoftBg : p.expenseSoftBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  formatRupiah(net, signed: true),
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: net >= 0
                        ? (p.isDark ? p.income : PinotColors.incomeDark)
                        : (p.isDark ? p.expense : PinotColors.expenseDark),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    final p = PinotPalette.of(context);
    return TextField(
      controller: _searchCtrl,
      onChanged: (_) => setState(() {}),
      style: GoogleFonts.instrumentSans(fontSize: 13, color: p.textPrimary),
      decoration: InputDecoration(
        hintText: tr(
          'Search merchant, category, QRIS, or note...',
          'Cari toko, kategori, QRIS, atau catatan...',
        ),
        hintStyle: GoogleFonts.instrumentSans(
          fontSize: 12,
          color: p.textSecondary.withValues(alpha: 0.7),
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.all(13),
          child: PinotIcon(
            PinotVectorIcon.search,
            size: 16,
            color: p.textSecondary,
          ),
        ),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() {});
                },
                icon: PinotIcon(
                  PinotVectorIcon.close,
                  size: 15,
                  color: p.textSecondary,
                ),
              )
            : null,
        filled: true,
        fillColor: p.cardBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: p.accent, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildFilterRow(CashFlowStore store) {
    final sortLabel = switch (_sortBy) {
      _CashFlowSort.newest => tr('Newest', 'Terbaru'),
      _CashFlowSort.highest => tr('Highest Rp', 'Terbesar'),
      _CashFlowSort.lowest => tr('Lowest Rp', 'Terkecil'),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChipPill(
            label: sortLabel,
            selected: _sortBy != _CashFlowSort.newest,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _sortBy = switch (_sortBy) {
                  _CashFlowSort.newest => _CashFlowSort.highest,
                  _CashFlowSort.highest => _CashFlowSort.lowest,
                  _CashFlowSort.lowest => _CashFlowSort.newest,
                };
              });
            },
          ),
          const SizedBox(width: 7),
          _FilterChipPill(
            label: tr('All', 'Semua'),
            selected:
                _typeFilter == _CashFlowTypeFilter.all &&
                _selectedCategoryId == null,
            onTap: () => setState(() {
              _typeFilter = _CashFlowTypeFilter.all;
              _selectedCategoryId = null;
            }),
          ),
          const SizedBox(width: 7),
          _FilterChipPill(
            label: tr('Expenses', 'Pengeluaran'),
            vIcon: PinotVectorIcon.arrowUpRight,
            selected: _typeFilter == _CashFlowTypeFilter.expense,
            onTap: () => setState(() {
              _typeFilter = _typeFilter == _CashFlowTypeFilter.expense
                  ? _CashFlowTypeFilter.all
                  : _CashFlowTypeFilter.expense;
            }),
          ),
          const SizedBox(width: 7),
          _FilterChipPill(
            label: tr('Income', 'Pemasukan'),
            vIcon: PinotVectorIcon.arrowDownLeft,
            selected: _typeFilter == _CashFlowTypeFilter.income,
            onTap: () => setState(() {
              _typeFilter = _typeFilter == _CashFlowTypeFilter.income
                  ? _CashFlowTypeFilter.all
                  : _CashFlowTypeFilter.income;
            }),
          ),
          const SizedBox(width: 10),
          Container(
            width: 1,
            height: 18,
            color: PinotPalette.of(context).border,
          ),
          const SizedBox(width: 10),
          ...store.categories.map((cat) {
            final isSelected = _selectedCategoryId == cat.id;
            return Padding(
              padding: const EdgeInsets.only(right: 7),
              child: _FilterChipPill(
                label: AppLocale.instance.categoryLabel(cat.id, cat.name),
                vIcon: categoryVectorIcon(cat.id),
                selected: isSelected,
                onTap: () => setState(() {
                  _selectedCategoryId = isSelected ? null : cat.id;
                }),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, CashFlowStore store) {
    final p = PinotPalette.of(context);
    final hasActiveFilter =
        _searchCtrl.text.isNotEmpty ||
        _typeFilter != _CashFlowTypeFilter.all ||
        _selectedCategoryId != null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PinotIconBadge(
              icon: PinotVectorIcon.cashFlow,
              iconColor: p.accent,
              backgroundColor: p.accentSoftBg,
              boxSize: 56,
              iconSize: 26,
              radius: 16,
            ),
            const SizedBox(height: 14),
            Text(
              hasActiveFilter
                  ? tr('No matching transactions', 'Tidak ada transaksi cocok')
                  : tr(
                      'No cash flow in ${store.selectedMonthLabel}',
                      'Belum ada arus kas di ${store.selectedMonthLabel}',
                    ),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasActiveFilter
                  ? tr(
                      'Try clearing your search keyword or active category filter.',
                      'Coba hapus kata kunci pencarian atau filter kategori yang aktif.',
                    )
                  : tr(
                      'Add an income/expense or scan a QRIS receipt to start tracking.',
                      'Tambahkan pemasukan/pengeluaran atau scan struk QRIS untuk mulai mencatat.',
                    ),
              textAlign: TextAlign.center,
              style: GoogleFonts.instrumentSans(
                fontSize: 12,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                if (hasActiveFilter) {
                  setState(() {
                    _searchCtrl.clear();
                    _typeFilter = _CashFlowTypeFilter.all;
                    _selectedCategoryId = null;
                  });
                } else {
                  showTransactionFormSheet(context, store: store);
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: p.accent,
                side: BorderSide(color: p.accent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: Text(
                hasActiveFilter
                    ? tr('Reset Filters', 'Reset Filter')
                    : tr('Add First Transaction', 'Tambah Transaksi Pertama'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlowMetricColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final PinotVectorIcon icon;
  final Color iconBg;

  const _FlowMetricColumn({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.icon,
    required this.iconBg,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Center(child: PinotIcon(icon, size: 14, color: valueColor)),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.instrumentSans(
                  fontSize: 11,
                  color: PinotPalette.of(context).textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.sourceCodePro(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final PinotVectorIcon? vIcon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    this.vIcon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final selectedFg = p.isDark ? const Color(0xFF121212) : Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? p.accent : p.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? p.accent : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (vIcon != null) ...[
              PinotIcon(
                vIcon!,
                size: 13,
                color: selected ? selectedFg : p.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? selectedFg : p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionRowTile extends StatelessWidget {
  final PinotTransaction tx;
  final PinotCategory category;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  const _TransactionRowTile({
    required this.tx,
    required this.category,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final isIncome = tx.type == TransactionType.income;
    final timeStr =
        '${tx.date.hour.toString().padLeft(2, '0')}:${tx.date.minute.toString().padLeft(2, '0')}';

    return PinotHoverCard(
      liftY: -1.5,
      hoverScale: 1.004,
      child: InkWell(
        onTap: onToggleExpand,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          children: [
            Row(
              children: [
                PinotIconBadge(
                  icon: categoryVectorIcon(category.id),
                  iconColor: p.isDark
                      ? Color.lerp(
                          category.color,
                          const Color(0xFFE0E0E0),
                          0.25,
                        )!
                      : category.color,
                  backgroundColor: p.isDark
                      ? category.color.withValues(alpha: 0.16)
                      : category.bgColor,
                  boxSize: 40,
                  iconSize: 18,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              tx.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          if (tx.isAutoScanned) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.accentSoftBg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'QRIS',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: p.accent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${AppLocale.instance.categoryLabel(category.id, category.name)} · ${tx.paymentMethod} · $timeStr',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.instrumentSans(
                          fontSize: 11,
                          color: p.textSecondary,
                        ),
                      ),
                      if (tx.note.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          tx.note,
                          maxLines: isExpanded ? 3 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 10.5,
                            color: p.textSecondary.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatRupiah(tx.amountRp, type: tx.type),
                      style: GoogleFonts.sourceCodePro(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isIncome ? p.income : p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: p.textSecondary.withValues(alpha: 0.7),
                    ),
                  ],
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: isExpanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: _TxQuickActionPill(
                              icon: Icons.edit_rounded,
                              label: tr('Edit', 'Ubah'),
                              color: p.accent,
                              bg: p.accentSoftBg,
                              onTap: onEdit,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TxQuickActionPill(
                              icon: Icons.copy_rounded,
                              label: tr('Duplicate', 'Duplikat'),
                              color: p.textPrimary,
                              bg: p.nestedBg,
                              onTap: onDuplicate,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TxQuickActionPill(
                              icon: Icons.delete_outline_rounded,
                              label: tr('Delete', 'Hapus'),
                              color: p.expense,
                              bg: p.expenseSoftBg,
                              onTap: onDelete,
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _TxQuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bg;
  final VoidCallback onTap;

  const _TxQuickActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.bg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13.5, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
