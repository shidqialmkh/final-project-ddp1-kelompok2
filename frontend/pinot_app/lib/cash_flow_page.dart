import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'cashflow_store.dart';
import 'transaction_sheets.dart';

enum _CashFlowTypeFilter { all, expense, income }

class CashFlowPage extends StatefulWidget {
  final CashFlowStore store;

  const CashFlowPage({super.key, required this.store});

  @override
  State<CashFlowPage> createState() => _CashFlowPageState();
}

class _CashFlowPageState extends State<CashFlowPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  _CashFlowTypeFilter _typeFilter = _CashFlowTypeFilter.all;
  String? _selectedCategoryId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PinotTransaction> _filteredTransactions(CashFlowStore store) {
    final query = _searchCtrl.text.trim().toLowerCase();
    return store.monthlyTransactions.where((tx) {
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
  }

  Map<String, List<PinotTransaction>> _groupByDate(
    List<PinotTransaction> list,
  ) {
    final Map<String, List<PinotTransaction>> grouped = {};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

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

    for (final tx in list) {
      final txDay = DateTime(tx.date.year, tx.date.month, tx.date.day);
      String key;
      if (txDay == today) {
        key = 'Today · ${tx.date.day} ${months[tx.date.month - 1]}';
      } else if (txDay == yesterday) {
        key = 'Yesterday · ${tx.date.day} ${months[tx.date.month - 1]}';
      } else {
        key = '${tx.date.day} ${months[tx.date.month - 1]} ${tx.date.year}';
      }
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final filtered = _filteredTransactions(store);
        final grouped = _groupByDate(filtered);

        return SafeArea(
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
                    const SizedBox(height: 14),
                    _buildSearchBar(),
                    const SizedBox(height: 10),
                    _buildFilterRow(store),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? _buildEmptyState(context, store)
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        itemCount: grouped.length,
                        itemBuilder: (context, sectionIdx) {
                          final dateLabel = grouped.keys.elementAt(sectionIdx);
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
                                          color: PinotColors.slateText,
                                        ),
                                      ),
                                      Text(
                                        formatRupiah(dayNet, signed: true),
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: dayNet >= 0
                                              ? PinotColors.incomeGreen
                                              : PinotColors.slateText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: PinotColors.cardBorder,
                                    ),
                                  ),
                                  child: Column(
                                    children: List.generate(dayItems.length, (
                                      idx,
                                    ) {
                                      final tx = dayItems[idx];
                                      return Column(
                                        children: [
                                          _TransactionRowTile(
                                            tx: tx,
                                            category: store.getCategoryById(
                                              tx.categoryId,
                                            ),
                                            onEdit: () =>
                                                showTransactionFormSheet(
                                                  context,
                                                  store: store,
                                                  existing: tx,
                                                ),
                                            onDelete: () =>
                                                confirmDeleteTransaction(
                                                  context,
                                                  store: store,
                                                  tx: tx,
                                                ),
                                          ),
                                          if (idx < dayItems.length - 1)
                                            const Divider(
                                              height: 1,
                                              indent: 62,
                                              color: PinotColors.cardBorder,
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
                'Cash Flow',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: PinotColors.darkNavy,
                ),
              ),
              Text(
                'Inflow, outflow & full history',
                style: GoogleFonts.instrumentSans(
                  fontSize: 12,
                  color: PinotColors.slateText,
                ),
              ),
            ],
          ),
        ),
        // Month switcher
        Container(
          margin: const EdgeInsets.only(right: 8),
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
                onTap: () => store.shiftMonth(-1),
                borderRadius: BorderRadius.circular(14),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.chevron_left_rounded, size: 18),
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
                onTap: () => store.shiftMonth(1),
                borderRadius: BorderRadius.circular(14),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.chevron_right_rounded, size: 18),
                ),
              ),
            ],
          ),
        ),
        ElevatedButton.icon(
          onPressed: () => showTransactionFormSheet(
            context,
            store: store,
            initialType: TransactionType.expense,
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: PinotColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.add_rounded, size: 17),
          label: Text(
            'Add',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCashFlowSummaryCard(CashFlowStore store) {
    final inflow = store.monthlyIncomeRp;
    final outflow = store.monthlyExpenseRp;
    final net = store.netMonthlyCashFlowRp;
    final totalVolume = inflow + outflow;
    final inflowShare = totalVolume > 0 ? inflow / totalVolume : 0.5;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _FlowMetricColumn(
                  label: 'Cash Inflow',
                  value: formatRupiah(inflow, type: TransactionType.income),
                  valueColor: PinotColors.incomeGreen,
                ),
              ),
              Container(width: 1, height: 34, color: PinotColors.cardBorder),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _FlowMetricColumn(
                    label: 'Cash Outflow',
                    value: formatRupiah(outflow, type: TransactionType.expense),
                    valueColor: PinotColors.expenseRed,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Split flow bar
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 7,
              child: Row(
                children: [
                  Expanded(
                    flex: (inflowShare * 100).round().clamp(1, 99),
                    child: Container(
                      color: totalVolume > 0
                          ? PinotColors.incomeGreen
                          : const Color(0xFFEFF3F9),
                    ),
                  ),
                  Expanded(
                    flex: ((1 - inflowShare) * 100).round().clamp(1, 99),
                    child: Container(
                      color: totalVolume > 0
                          ? PinotColors.primary
                          : const Color(0xFFEFF3F9),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Net Cash Flow (${store.selectedMonthLabel})',
                style: GoogleFonts.instrumentSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: PinotColors.slateText,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: net >= 0
                      ? PinotColors.incomeBg
                      : PinotColors.expenseBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  formatRupiah(net, signed: true),
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: net >= 0
                        ? PinotColors.incomeDark
                        : PinotColors.expenseDark,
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
    return TextField(
      controller: _searchCtrl,
      onChanged: (_) => setState(() {}),
      style: GoogleFonts.instrumentSans(
        fontSize: 13,
        color: PinotColors.darkNavy,
      ),
      decoration: InputDecoration(
        hintText: 'Search merchant, category, QRIS, or note...',
        hintStyle: GoogleFonts.instrumentSans(
          fontSize: 12,
          color: const Color(0xFF9CA8BF),
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 19,
          color: PinotColors.slateText,
        ),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close_rounded, size: 17),
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: PinotColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: PinotColors.primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildFilterRow(CashFlowStore store) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChipPill(
            label: 'All',
            selected: _typeFilter == _CashFlowTypeFilter.all &&
                _selectedCategoryId == null,
            onTap: () => setState(() {
              _typeFilter = _CashFlowTypeFilter.all;
              _selectedCategoryId = null;
            }),
          ),
          const SizedBox(width: 7),
          _FilterChipPill(
            label: 'Expenses',
            selected: _typeFilter == _CashFlowTypeFilter.expense,
            onTap: () => setState(() {
              _typeFilter = _typeFilter == _CashFlowTypeFilter.expense
                  ? _CashFlowTypeFilter.all
                  : _CashFlowTypeFilter.expense;
            }),
          ),
          const SizedBox(width: 7),
          _FilterChipPill(
            label: 'Income',
            selected: _typeFilter == _CashFlowTypeFilter.income,
            onTap: () => setState(() {
              _typeFilter = _typeFilter == _CashFlowTypeFilter.income
                  ? _CashFlowTypeFilter.all
                  : _CashFlowTypeFilter.income;
            }),
          ),
          const SizedBox(width: 10),
          Container(width: 1, height: 20, color: PinotColors.outline),
          const SizedBox(width: 10),
          ...store.categories.map((cat) {
            final isSelected = _selectedCategoryId == cat.id;
            return Padding(
              padding: const EdgeInsets.only(right: 7),
              child: _FilterChipPill(
                label: cat.name,
                icon: cat.icon,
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
    final hasActiveFilter = _searchCtrl.text.isNotEmpty ||
        _typeFilter != _CashFlowTypeFilter.all ||
        _selectedCategoryId != null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: PinotColors.lightBlue,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: PinotColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              hasActiveFilter
                  ? 'No matching transactions'
                  : 'No cash flow in ${store.selectedMonthLabel}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: PinotColors.darkNavy,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasActiveFilter
                  ? 'Try clearing your search keyword or category filter.'
                  : 'Add an income/expense or scan a QRIS receipt to start tracking.',
              textAlign: TextAlign.center,
              style: GoogleFonts.instrumentSans(
                fontSize: 12,
                color: PinotColors.slateText,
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
                foregroundColor: PinotColors.primary,
                side: const BorderSide(color: PinotColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: Text(
                hasActiveFilter ? 'Reset Filters' : '+ Add First Transaction',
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

  const _FlowMetricColumn({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.instrumentSans(
            fontSize: 11,
            color: PinotColors.slateText,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.sourceCodePro(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? PinotColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? PinotColors.primary : PinotColors.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: selected ? Colors.white : PinotColors.slateText,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : PinotColors.darkNavy,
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
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TransactionRowTile({
    required this.tx,
    required this.category,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = tx.type == TransactionType.income;
    final timeStr =
        '${tx.date.hour.toString().padLeft(2, '0')}:${tx.date.minute.toString().padLeft(2, '0')}';

    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: category.bgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(category.icon, color: category.color, size: 20),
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
                            color: PinotColors.darkNavy,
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
                            color: PinotColors.lightBlue,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'QRIS',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: PinotColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${category.name} · ${tx.paymentMethod} · $timeStr',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11,
                      color: PinotColors.slateText,
                    ),
                  ),
                  if (tx.note.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      tx.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 10,
                        fontStyle: FontStyle.italic,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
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
            IconButton(
              onPressed: onDelete,
              tooltip: 'Delete transaction',
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
