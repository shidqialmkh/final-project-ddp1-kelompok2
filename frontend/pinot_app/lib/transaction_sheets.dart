import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_icons.dart';
import 'pinot_toast.dart';

Future<void> showTransactionFormSheet(
  BuildContext context, {
  required CashFlowStore store,
  TransactionType initialType = TransactionType.expense,
  PinotTransaction? existing,
  String? draftTitle,
  int? draftAmountRp,
  String? draftCategoryId,
  String? draftMethod,
  bool isFromQrisScan = false,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _TransactionFormSheet(
      store: store,
      initialType: existing?.type ?? initialType,
      existing: existing,
      draftTitle: draftTitle,
      draftAmountRp: draftAmountRp,
      draftCategoryId: draftCategoryId,
      draftMethod: draftMethod,
      isFromQrisScan: isFromQrisScan,
    ),
  );
}

class _TransactionFormSheet extends StatefulWidget {
  final CashFlowStore store;
  final TransactionType initialType;
  final PinotTransaction? existing;
  final String? draftTitle;
  final int? draftAmountRp;
  final String? draftCategoryId;
  final String? draftMethod;
  final bool isFromQrisScan;

  const _TransactionFormSheet({
    required this.store,
    required this.initialType,
    this.existing,
    this.draftTitle,
    this.draftAmountRp,
    this.draftCategoryId,
    this.draftMethod,
    required this.isFromQrisScan,
  });

  @override
  State<_TransactionFormSheet> createState() => _TransactionFormSheetState();
}

class _TransactionFormSheetState extends State<_TransactionFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late TransactionType _type;
  late TextEditingController _titleCtrl;
  late TextEditingController _amountCtrl;
  late TextEditingController _noteCtrl;
  late String _selectedCategoryId;
  late String _paymentMethod;
  late DateTime _selectedDate;

  static const List<String> _methods = [
    'QRIS',
    'Bank Transfer',
    'E-Wallet',
    'Cash',
  ];

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _type = widget.initialType;
    _titleCtrl = TextEditingController(
      text: ex?.title ?? widget.draftTitle ?? '',
    );
    _amountCtrl = TextEditingController(
      text: ex != null
          ? ex.amountRp.toString()
          : (widget.draftAmountRp != null
                ? widget.draftAmountRp.toString()
                : ''),
    );
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
    _paymentMethod = ex?.paymentMethod ?? widget.draftMethod ?? 'QRIS';
    _selectedDate = ex?.date ?? DateTime.now();

    final availableCats = widget.store.categoriesByType(_type);
    final preferredCat = ex?.categoryId ?? widget.draftCategoryId;
    if (preferredCat != null &&
        availableCats.any((c) => c.id == preferredCat)) {
      _selectedCategoryId = preferredCat;
    } else {
      _selectedCategoryId = availableCats.first.id;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _switchType(TransactionType nextType) {
    if (_type == nextType) return;
    setState(() {
      _type = nextType;
      final cats = widget.store.categoriesByType(_type);
      if (!cats.any((c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = cats.first.id;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        );
      });
    }
  }

  Future<void> _openNewCategoryDialog() async {
    final nameCtrl = TextEditingController();
    final palette = [
      const Color(0xFF2563EB),
      const Color(0xFF0EA5E9),
      const Color(0xFF8B5CF6),
      const Color(0xFFEC4899),
      const Color(0xFFF59E0B),
      const Color(0xFF16A34A),
    ];
    Color chosenColor = palette.first;

    final created = await showDialog<PinotCategory>(
      context: context,
      builder: (ctx) {
        final dp = PinotPalette.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              backgroundColor: dp.modalBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                _type == TransactionType.expense
                    ? tr('New Expense Category', 'Kategori Pengeluaran Baru')
                    : tr('New Income Category', 'Kategori Pemasukan Baru'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: dp.textPrimary,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 13,
                      color: dp.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: tr(
                        'e.g. Books, Laundry, Gift',
                        'cth. Buku, Laundry, Hadiah',
                      ),
                      hintStyle: GoogleFonts.instrumentSans(
                        fontSize: 13,
                        color: dp.textSecondary,
                      ),
                      filled: true,
                      fillColor: dp.nestedBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: dp.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: dp.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr('Badge Color', 'Warna Lencana'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: dp.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    children: palette.map((c) {
                      final active = chosenColor == c;
                      return GestureDetector(
                        onTap: () => setModalState(() => chosenColor = c),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: active
                                ? Border.all(
                                    color: dp.textPrimary,
                                    width: 2.5,
                                  )
                                : null,
                          ),
                          child: active
                              ? const Center(
                                  child: PinotIcon(
                                    PinotVectorIcon.check,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                )
                              : null,
                        ),
                      );
                    }).toList(),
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
                    if (nameCtrl.text.trim().isEmpty) return;
                    final cat = widget.store.addCustomCategory(
                      name: nameCtrl.text.trim(),
                      type: _type,
                      color: chosenColor,
                      icon: Icons.label_rounded,
                    );
                    Navigator.pop(ctx, cat);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PinotColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(tr('Add', 'Tambah')),
                ),
              ],
            );
          },
        );
      },
    );

    if (created != null && mounted) {
      setState(() {
        _selectedCategoryId = created.id;
      });
    }
  }

  int _evaluateAmountExpression(String raw) {
    final cleaned = raw
        .replaceAll(' ', '')
        .replaceAll('.', '')
        .replaceAll(',', '')
        .replaceAll('×', '*')
        .replaceAll('x', '*')
        .replaceAll('X', '*');
    if (cleaned.isEmpty) return 0;
    final direct = int.tryParse(cleaned);
    if (direct != null) return direct > 0 ? direct : 0;

    // Parse simple + and - terms, each supporting * multiplication
    try {
      final addParts = cleaned.split('+');
      int total = 0;
      for (final part in addParts) {
        if (part.isEmpty) continue;
        final subParts = part.split('-');
        for (int i = 0; i < subParts.length; i++) {
          final term = subParts[i];
          if (term.isEmpty) continue;
          int termVal = 1;
          for (final factor in term.split('*')) {
            if (factor.isEmpty) continue;
            final v = int.tryParse(factor);
            if (v == null) return 0;
            termVal *= v;
          }
          total += (i == 0 ? termVal : -termVal);
        }
      }
      return total > 0 ? total : 0;
    } catch (_) {
      return 0;
    }
  }

  bool get _hasMathOperator =>
      RegExp(r'[+\-*×xX]').hasMatch(_amountCtrl.text.trim());

  void _addQuickNominal(int deltaRp) {
    HapticFeedback.selectionClick();
    final current = _evaluateAmountExpression(_amountCtrl.text);
    final next = current + deltaRp;
    setState(() {
      _amountCtrl.text = next.toString();
      _amountCtrl.selection = TextSelection.collapsed(
        offset: _amountCtrl.text.length,
      );
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final parsedAmount = _evaluateAmountExpression(_amountCtrl.text);
    if (parsedAmount <= 0) return;

    final tx = PinotTransaction(
      id:
          widget.existing?.id ??
          'tx_${DateTime.now().microsecondsSinceEpoch}',
      title: _titleCtrl.text.trim(),
      amountRp: parsedAmount,
      type: _type,
      categoryId: _selectedCategoryId,
      date: _selectedDate,
      paymentMethod: _paymentMethod,
      note: _noteCtrl.text.trim(),
      isAutoScanned: widget.existing?.isAutoScanned ?? widget.isFromQrisScan,
    );

    if (widget.existing != null) {
      widget.store.updateTransaction(tx);
    } else {
      widget.store.addTransaction(tx);
    }

    Navigator.pop(context);
    final cat = widget.store.getCategoryById(_selectedCategoryId);
    final catLabel = AppLocale.instance.categoryLabel(cat.id, cat.name);
    showPinotToast(
      context,
      message: widget.existing != null
          ? tr('Transaction updated!', 'Transaksi berhasil diperbarui!')
          : tr('Transaction saved!', 'Transaksi tersimpan!'),
      subtitle: '${formatRupiah(parsedAmount, type: _type)} · $catLabel',
      tone: PinotToastTone.success,
      duration: const Duration(milliseconds: 2800),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final categories = widget.store.categoriesByType(_type);
    final p = PinotPalette.of(context);
    final dateLabel = AppLocale.instance.formatDate(_selectedDate);

    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 22),
      decoration: BoxDecoration(
        color: p.modalBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    widget.existing != null
                        ? tr('Edit Transaction', 'Ubah Transaksi')
                        : tr('Add Transaction', 'Tambah Transaksi'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: PinotIcon(
                      PinotVectorIcon.close,
                      size: 18,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
              if (widget.isFromQrisScan) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: p.accentSoftBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: p.accent.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      PinotIcon(
                        PinotVectorIcon.qrisScan,
                        size: 18,
                        color: p.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr(
                            'QRIS receipt draft detected. Review details before saving.',
                            'Draft struk QRIS terdeteksi. Periksa detail sebelum menyimpan.',
                          ),
                          style: GoogleFonts.instrumentSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.nestedBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    _buildTypeOption(
                      label: tr('Expense', 'Pengeluaran'),
                      vIcon: PinotVectorIcon.arrowUpRight,
                      selected: _type == TransactionType.expense,
                      activeColor: PinotColors.primary,
                      onTap: () => _switchType(TransactionType.expense),
                    ),
                    _buildTypeOption(
                      label: tr('Income', 'Pemasukan'),
                      vIcon: PinotVectorIcon.arrowDownLeft,
                      selected: _type == TransactionType.income,
                      activeColor: PinotColors.incomeGreen,
                      onTap: () => _switchType(TransactionType.income),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _fieldLabel(
                _type == TransactionType.expense
                    ? tr('Merchant / Expense Title', 'Merchant / Nama Pengeluaran')
                    : tr('Income Source', 'Sumber Pemasukan'),
              ),
              TextFormField(
                controller: _titleCtrl,
                style: GoogleFonts.instrumentSans(
                  fontSize: 13,
                  color: p.textPrimary,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return tr('Title cannot be empty', 'Judul tidak boleh kosong');
                  }
                  return null;
                },
                decoration: _inputDecoration(
                  hint: _type == TransactionType.expense
                      ? tr(
                          'e.g. Kopi Kenangan, MRT Jakarta',
                          'cth. Kopi Kenangan, MRT Jakarta',
                        )
                      : tr(
                          'e.g. Monthly Allowance, Freelance',
                          'cth. Uang Saku Bulanan, Freelance',
                        ),
                  vIcon: PinotVectorIcon.shoppingBag,
                ),
              ),
              const SizedBox(height: 14),

              _fieldLabel(
                tr('Amount (IDR · supports + - *)', 'Nominal (Rp · bisa + - *)'),
              ),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: false,
                  decimal: false,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-*×xX ]')),
                ],
                onChanged: (_) => setState(() {}),
                style: GoogleFonts.sourceCodePro(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
                validator: (val) {
                  final parsed = _evaluateAmountExpression(val ?? '');
                  if (parsed <= 0) {
                    return tr(
                      'Enter a valid Rupiah amount greater than 0',
                      'Masukkan nominal Rupiah yang valid (> 0)',
                    );
                  }
                  return null;
                },
                decoration: _inputDecoration(
                  hint: '38000 atau 25000+13000',
                  prefixText: 'Rp ',
                  vIcon: PinotVectorIcon.walletIncome,
                ),
              ),
              if (_hasMathOperator) ...[
                const SizedBox(height: 6),
                Builder(
                  builder: (_) {
                    final calcVal = _evaluateAmountExpression(_amountCtrl.text);
                    return Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: p.accentSoftBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '= ${formatRupiah(calcVal)}',
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: p.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (calcVal > 0)
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _amountCtrl.text = calcVal.toString();
                                _amountCtrl.selection = TextSelection.collapsed(
                                  offset: _amountCtrl.text.length,
                                );
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              child: Text(
                                tr('Apply =', 'Terapkan ='),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ...[10000, 25000, 50000, 100000].map((delta) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _addQuickNominal(delta),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: p.nestedBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.border),
                        ),
                        child: Text(
                          '+${formatCompactRupiah(delta)}',
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }),
                  if (_amountCtrl.text.trim().isNotEmpty)
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _amountCtrl.clear());
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: p.expenseSoftBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: p.expense.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          'C',
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: p.expense,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              _buildLiveBudgetImpactPreview(p),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _fieldLabel(tr('Category', 'Kategori')),
                  GestureDetector(
                    onTap: _openNewCategoryDialog,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const PinotIcon(
                            PinotVectorIcon.plus,
                            size: 12,
                            color: PinotColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            tr('Custom Category', 'Kategori Kustom'),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) {
                  final isSelected = cat.id == _selectedCategoryId;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedCategoryId = cat.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (p.isDark
                                  ? cat.color.withValues(alpha: 0.22)
                                  : cat.bgColor)
                            : p.nestedBg,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isSelected ? cat.color : p.border,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PinotIcon(
                            categoryVectorIcon(cat.id),
                            size: 14,
                            color: cat.color,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppLocale.instance.categoryLabel(cat.id, cat.name),
                            style: GoogleFonts.instrumentSans(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(tr('Date', 'Tanggal')),
                        InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(11),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: p.nestedBg,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              children: [
                                PinotIcon(
                                  PinotVectorIcon.calendar,
                                  size: 15,
                                  color: p.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  dateLabel,
                                  style: GoogleFonts.instrumentSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(tr('Method', 'Metode')),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: p.nestedBg,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: p.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _paymentMethod,
                              isExpanded: true,
                              dropdownColor: p.modalBg,
                              iconEnabledColor: p.textSecondary,
                              style: GoogleFonts.instrumentSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                              items: _methods
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(
                                        AppLocale.instance
                                            .paymentMethodLabel(m),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _paymentMethod = val);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              _fieldLabel(tr('Note (Optional)', 'Catatan (Opsional)')),
              TextFormField(
                controller: _noteCtrl,
                maxLines: 2,
                style: GoogleFonts.instrumentSans(
                  fontSize: 12,
                  color: p.textPrimary,
                ),
                decoration: _inputDecoration(
                  hint: tr(
                    'Add a short note or receipt detail...',
                    'Tambahkan catatan singkat atau detail struk...',
                  ),
                  vIcon: PinotVectorIcon.editPen,
                ),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _type == TransactionType.income
                        ? PinotColors.incomeGreen
                        : PinotColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    widget.existing != null
                        ? tr('Save Changes', 'Simpan Perubahan')
                        : (_type == TransactionType.income
                              ? tr('Save Income', 'Simpan Pemasukan')
                              : tr('Save Expense', 'Simpan Pengeluaran')),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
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
  }

  Widget _buildLiveBudgetImpactPreview(PinotPalette p) {
    if (_type != TransactionType.expense) return const SizedBox.shrink();
    final budget = widget.store.monthlyBudgetRp;
    if (budget <= 0) return const SizedBox.shrink();

    final parsed = _evaluateAmountExpression(_amountCtrl.text);
    if (parsed <= 0) return const SizedBox.shrink();

    final isSameSelectedMonth =
        _selectedDate.year == widget.store.selectedMonth.year &&
        _selectedDate.month == widget.store.selectedMonth.month;
    if (!isSameSelectedMonth) return const SizedBox.shrink();

    int baseExpense = widget.store.monthlyExpenseRp;
    final ex = widget.existing;
    if (ex != null &&
        ex.type == TransactionType.expense &&
        ex.date.year == widget.store.selectedMonth.year &&
        ex.date.month == widget.store.selectedMonth.month) {
      baseExpense = (baseExpense - ex.amountRp).clamp(0, 1 << 60);
    }

    final projectedExpense = baseExpense + parsed;
    final currentPct = ((baseExpense * 100) / budget).round();
    final projectedPct = ((projectedExpense * 100) / budget).round();
    final remainingAfter = budget - projectedExpense;
    final barColor = projectedPct >= 100
        ? p.expense
        : (projectedPct >= 75 ? p.warning : p.accent);
    final softBg = projectedPct >= 100
        ? p.expenseSoftBg
        : (projectedPct >= 75 ? p.warningSoftBg : p.accentSoftBg);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: softBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: barColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 14, color: barColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  tr(
                    'Budget impact: $currentPct% → $projectedPct%',
                    'Dampak budget: $currentPct% → $projectedPct%',
                  ),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Text(
                remainingAfter >= 0
                    ? tr(
                        '${formatCompactRupiah(remainingAfter)} left',
                        'Sisa ${formatCompactRupiah(remainingAfter)}',
                      )
                    : tr(
                        'Over ${formatCompactRupiah(-remainingAfter)}',
                        'Lebih ${formatCompactRupiah(-remainingAfter)}',
                      ),
                style: GoogleFonts.sourceCodePro(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: (baseExpense / budget).clamp(0.0, 1.0),
                end: (projectedExpense / budget).clamp(0.0, 1.0),
              ),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                backgroundColor: p.cardBg.withValues(alpha: 0.75),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeOption({
    required String label,
    required PinotVectorIcon vIcon,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    final p = PinotPalette.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected && !p.isDark
                ? [
                    BoxShadow(
                      color: PinotColors.darkNavy.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PinotIcon(
                vIcon,
                size: 14,
                color: selected ? activeColor : p.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? p.textPrimary : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    final p = PinotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required PinotVectorIcon vIcon,
    String? prefixText,
  }) {
    final p = PinotPalette.of(context);
    return InputDecoration(
      hintText: hint,
      prefixText: prefixText,
      prefixStyle: GoogleFonts.sourceCodePro(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: p.textPrimary,
      ),
      hintStyle: GoogleFonts.instrumentSans(
        fontSize: 12,
        color: p.textSecondary.withValues(alpha: 0.7),
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.all(13),
        child: PinotIcon(vIcon, size: 16, color: p.textSecondary),
      ),
      filled: true,
      fillColor: p.nestedBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(color: p.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(color: p.expense),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(
          color: p.expense,
          width: 1.5,
        ),
      ),
    );
  }
}

Future<void> showQrisScannerSheet(
  BuildContext context, {
  required CashFlowStore store,
}) async {
  final samples = [
    (
      title: 'Fore Coffee Campus',
      amount: 34000,
      category: 'dining',
      desc: 'QRIS · Butterscotch Sea Salt Latte',
    ),
    (
      title: 'TransJakarta / MRT',
      amount: 14000,
      category: 'transport',
      desc: 'QRIS · Tap-in Transit Ticket',
    ),
    (
      title: 'Indomaret Point',
      amount: 49500,
      category: 'shopping',
      desc: 'QRIS · Mineral Water & Snacks',
    ),
  ];

  final rawCtrl = TextEditingController();
  final draftTitleCtrl = TextEditingController();
  final draftAmountCtrl = TextEditingController();
  bool autoSaveToExpense = false;
  bool isScanningFile = false;
  bool openManualAfterClose = false;
  String? scanError;
  String? uploadedFileName;
  Uint8List? previewImageBytes;
  Map<String, dynamic>? scannedDraft;
  String selectedDraftCategoryId = 'transfer';

  final chosen =
      await showModalBottomSheet<
        ({String title, int amount, String category, String method})
      >(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (ctx, setSheetState) {
              Future<void> processPickedReceipt(
                Map<String, String>? picked,
              ) async {
                if (picked == null) return;
                final fileName = picked['filename'] ?? 'receipt.png';
                final b64 = picked['base64'] ?? '';
                if (b64.isEmpty) {
                  setSheetState(() {
                    scanError = tr(
                      'Selected file is empty. Try another image/PDF or enter the transaction manually.',
                      'File yang dipilih kosong. Coba gambar/PDF lain atau masukkan transaksi secara manual.',
                    );
                  });
                  return;
                }

                Uint8List? decodedImg;
                if (!fileName.toLowerCase().endsWith('.pdf')) {
                  try {
                    decodedImg = base64Decode(b64);
                  } catch (_) {}
                }

                setSheetState(() {
                  isScanningFile = true;
                  scanError = null;
                  uploadedFileName = fileName;
                  previewImageBytes = decodedImg;
                });

                try {
                  final res = await store.scanReceiptFile(
                    filename: fileName,
                    fileBase64: b64,
                    autoSave: autoSaveToExpense,
                    autoSaveMinConfidence: 0.58,
                  );
                  final draft =
                      (res['draft'] as Map?)?.cast<String, dynamic>() ??
                      <String, dynamic>{};
                  final detectedCatId =
                      (draft['category_id'] ?? 'transfer').toString();

                  if (!ctx.mounted) return;

                  if (res['saved_transaction'] != null) {
                    final savedTitle =
                        (draft['title'] ?? tr('Receipt', 'Bukti Transaksi'))
                            .toString();
                    final savedAmount =
                        (draft['amount_rp'] as num?)?.toInt() ?? 0;
                    final cat = store.getCategoryById(detectedCatId);
                    final catName = AppLocale.instance.categoryLabel(
                      cat.id,
                      cat.name,
                    );
                    Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: PinotColors.incomeDark,
                          content: Text(
                            tr(
                              'Auto-logged to $catName: $savedTitle · -${formatRupiah(savedAmount)}',
                              'Otomatis masuk $catName: $savedTitle · -${formatRupiah(savedAmount)}',
                            ),
                          ),
                        ),
                      );
                    }
                    return;
                  }

                  draftTitleCtrl.text =
                      (draft['title'] ?? '').toString().trim();
                  final detectedAmt =
                      (draft['amount_rp'] as num?)?.toInt() ?? 0;
                  draftAmountCtrl.text =
                      detectedAmt > 0 ? detectedAmt.toString() : '';

                  setSheetState(() {
                    isScanningFile = false;
                    scannedDraft = draft;
                    selectedDraftCategoryId = detectedCatId;
                  });
                } on PythonApiException catch (e) {
                  if (!ctx.mounted) return;
                  setSheetState(() {
                    isScanningFile = false;
                    scannedDraft = null;
                    scanError = e.message;
                  });
                } catch (_) {
                  if (!ctx.mounted) return;
                  setSheetState(() {
                    isScanningFile = false;
                    scannedDraft = null;
                    scanError = tr(
                      'Could not read receipt text. Ensure the image is clear or enter the transaction manually.',
                      'Gagal membaca teks struk/bukti transaksi. Pastikan gambar terlihat jelas atau masukkan transaksi secara manual.',
                    );
                  });
                }
              }

              final expenseCategories = store.categoriesByType(
                TransactionType.expense,
              );
              final p = PinotPalette.of(ctx);
              final inset = MediaQuery.of(ctx).viewInsets.bottom;
              return Container(
                padding: EdgeInsets.fromLTRB(20, 14, 20, inset + 22),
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
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: p.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          PinotIconBadge(
                            icon: PinotVectorIcon.qrisScan,
                            iconColor: p.accent,
                            backgroundColor: p.accentSoftBg,
                            boxSize: 38,
                            iconSize: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(
                                    'Scan Receipt, QRIS & Transfer Proof',
                                    'Scan Struk, QRIS & Bukti Transfer',
                                  ),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  tr(
                                    'Snap a printed receipt or upload a QRIS / transfer screenshot',
                                    'Foto struk belanja kasir atau upload screenshot transfer & QRIS',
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
                      const SizedBox(height: 16),

                      // SCAN CAMERA + UPLOAD CARD
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.accentSoftBg,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: p.accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr(
                                          'Auto-log to Expenses',
                                          'Langsung catat ke Pengeluaran',
                                        ),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: PinotPalette.of(ctx).textPrimary,
                                        ),
                                      ),
                                      Text(
                                        autoSaveToExpense
                                            ? tr(
                                                'Saves automatically when merchant/category is recognized',
                                                'Otomatis simpan jika toko/kategori dikenali',
                                              )
                                            : tr(
                                                'Preview and confirm category before saving',
                                                'Tampilkan pratinjau & pilih kategori dulu',
                                              ),
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 10.5,
                                          color: PinotColors.slateText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: autoSaveToExpense,
                                  activeThumbColor: PinotColors.primary,
                                  onChanged: isScanningFile
                                      ? null
                                      : (val) {
                                          setSheetState(() {
                                            autoSaveToExpense = val;
                                          });
                                        },
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (isScanningFile)
                              Container(
                                width: double.infinity,
                                height: 46,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: PinotColors.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: PinotColors.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      tr(
                                        'Reading Receipt / Payment Proof...',
                                        'Membaca Struk / Bukti Transaksi...',
                                      ),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: PinotColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 46,
                                      child: ElevatedButton.icon(
                                        onPressed: () async {
                                          final captured =
                                              await store
                                                  .captureReceiptCamera();
                                          await processPickedReceipt(captured);
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: PinotColors.primary,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.camera_alt_rounded,
                                          size: 17,
                                        ),
                                        label: Text(
                                          tr('Scan Receipt', 'Scan Struk'),
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: SizedBox(
                                      height: 46,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          final picked =
                                              await store.pickReceiptFile();
                                          await processPickedReceipt(picked);
                                        },
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor:
                                              PinotPalette.of(ctx).nestedBg,
                                          foregroundColor:
                                              PinotPalette.of(ctx).accent,
                                          side: BorderSide(
                                            color: PinotPalette.of(ctx).accent,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.upload_file_rounded,
                                          size: 17,
                                        ),
                                        label: Text(
                                          tr('Upload Proof', 'Upload Bukti'),
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            if (scanError != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: p.expenseSoftBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: p.expense.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      scanError!,
                                      style: GoogleFonts.instrumentSans(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.isDark
                                            ? p.expense
                                            : PinotColors.expenseDark,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: () {
                                          openManualAfterClose = true;
                                          Navigator.pop(ctx);
                                        },
                                        style: TextButton.styleFrom(
                                          foregroundColor: p.accent,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          minimumSize: const Size(0, 30),
                                        ),
                                        icon: const Icon(
                                          Icons.edit_note_rounded,
                                          size: 16,
                                        ),
                                        label: Text(
                                          tr(
                                            'Enter Manually',
                                            'Input Manual',
                                          ),
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (scannedDraft != null && !isScanningFile) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: p.cardBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: p.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (previewImageBytes != null) ...[
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: Image.memory(
                                              previewImageBytes!,
                                              width: 44,
                                              height: 44,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                tr(
                                                  'Review & Correct OCR Result',
                                                  'Tinjau & Koreksi Hasil OCR',
                                                ),
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: p.textPrimary,
                                                    ),
                                              ),
                                              Text(
                                                '${AppLocale.instance.paymentMethodLabel((scannedDraft!['payment_method'] ?? 'QRIS').toString())} · ${uploadedFileName ?? ''}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style:
                                                    GoogleFonts.instrumentSans(
                                                      fontSize: 10.5,
                                                      color: p.textSecondary,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      tr('Merchant / Title', 'Merchant / Judul'),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    TextField(
                                      controller: draftTitleCtrl,
                                      style: GoogleFonts.instrumentSans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        filled: true,
                                        fillColor: p.nestedBg,
                                        hintText: tr(
                                          'Enter merchant name',
                                          'Masukkan nama merchant',
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 9,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(9),
                                          borderSide:
                                              BorderSide(color: p.border),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      tr('Amount (IDR)', 'Nominal (Rp)'),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    TextField(
                                      controller: draftAmountCtrl,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      style: GoogleFonts.sourceCodePro(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        prefixText: 'Rp ',
                                        filled: true,
                                        fillColor: p.nestedBg,
                                        hintText: '25000',
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 9,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(9),
                                          borderSide:
                                              BorderSide(color: p.border),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      tr(
                                        'Category (tap to change):',
                                        'Kategori (ketuk untuk ubah):',
                                      ),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: expenseCategories.map((cat) {
                                        final selected =
                                            cat.id == selectedDraftCategoryId;
                                        return InkWell(
                                          onTap: () {
                                            setSheetState(() {
                                              selectedDraftCategoryId = cat.id;
                                            });
                                          },
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? cat.color.withValues(
                                                      alpha: 0.14,
                                                    )
                                                  : p.nestedBg,
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color: selected
                                                    ? cat.color
                                                    : p.border,
                                                width: selected ? 1.4 : 1,
                                              ),
                                            ),
                                            child: Text(
                                              AppLocale.instance.categoryLabel(
                                                cat.id,
                                                cat.name,
                                              ),
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                    fontSize: 10.5,
                                                    fontWeight: selected
                                                        ? FontWeight.w800
                                                        : FontWeight.w600,
                                                    color: selected
                                                        ? cat.color
                                                        : p.textPrimary,
                                                  ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () {
                                              final editedTitle =
                                                  draftTitleCtrl.text.trim();
                                              final editedAmount =
                                                  int.tryParse(
                                                    draftAmountCtrl.text
                                                        .replaceAll(
                                                          RegExp(r'[^0-9]'),
                                                          '',
                                                        ),
                                                  ) ??
                                                  0;
                                              Navigator.pop(ctx, (
                                                title: editedTitle.isNotEmpty
                                                    ? editedTitle
                                                    : (scannedDraft!['title'] ??
                                                              tr(
                                                                'Receipt',
                                                                'Bukti Transaksi',
                                                              ))
                                                          .toString(),
                                                amount: editedAmount > 0
                                                    ? editedAmount
                                                    : ((scannedDraft!['amount_rp']
                                                                  as num?)
                                                              ?.toInt() ??
                                                          25000),
                                                category:
                                                    selectedDraftCategoryId,
                                                method:
                                                    (scannedDraft!['payment_method'] ??
                                                            'QRIS')
                                                        .toString(),
                                              ));
                                            },
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: p.textPrimary,
                                              side: BorderSide(color: p.border),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                              ),
                                            ),
                                            child: Text(
                                              tr(
                                                'Full Form',
                                                'Edit Detail',
                                              ),
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: ElevatedButton(
                                            onPressed: () {
                                              final title =
                                                  draftTitleCtrl.text.trim();
                                              final amount =
                                                  int.tryParse(
                                                    draftAmountCtrl.text
                                                        .replaceAll(
                                                          RegExp(r'[^0-9]'),
                                                          '',
                                                        ),
                                                  ) ??
                                                  0;
                                              if (title.isEmpty ||
                                                  amount <= 0) {
                                                setSheetState(() {
                                                  scanError = tr(
                                                    'Please fill in a valid merchant name and Rupiah amount (> 0) before saving.',
                                                    'Lengkapi nama merchant dan nominal Rupiah (> 0) sebelum menyimpan.',
                                                  );
                                                });
                                                return;
                                              }
                                              final method =
                                                  (scannedDraft!['payment_method'] ??
                                                          'QRIS')
                                                      .toString();
                                              final noteVal =
                                                  (scannedDraft!['note'] ?? '')
                                                      .toString()
                                                      .trim();
                                              store.addTransaction(
                                                PinotTransaction(
                                                  id: 'tx_${DateTime.now().microsecondsSinceEpoch}',
                                                  title: title,
                                                  amountRp: amount,
                                                  type: TransactionType.expense,
                                                  categoryId:
                                                      selectedDraftCategoryId,
                                                  date: DateTime.now(),
                                                  paymentMethod: method,
                                                  note: noteVal.isNotEmpty
                                                      ? noteVal
                                                      : 'Auto-imported from ${uploadedFileName ?? 'receipt'}',
                                                  isAutoScanned: true,
                                                ),
                                              );
                                              final cat = store.getCategoryById(
                                                selectedDraftCategoryId,
                                              );
                                              final catName = AppLocale.instance
                                                  .categoryLabel(
                                                    cat.id,
                                                    cat.name,
                                                  );
                                              Navigator.pop(ctx);
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    backgroundColor:
                                                        PinotColors.incomeDark,
                                                    content: Text(
                                                      tr(
                                                        'Saved to $catName: $title · -${formatRupiah(amount)}',
                                                        'Tercatat ke $catName: $title · -${formatRupiah(amount)}',
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  PinotColors.incomeGreen,
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                              ),
                                            ),
                                            child: Text(
                                              tr(
                                                'Save Expense',
                                                'Simpan Pengeluaran',
                                              ),
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                    fontSize: 11.5,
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
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      Text(
                        tr(
                          'Synthetic Sample QRIS Receipts (Demo)',
                          'Contoh Struk QRIS Sintetis (Demo)',
                        ),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...samples.map((s) {
                        final cat = store.getCategoryById(s.category);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: p.nestedBg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                              side: BorderSide(color: p.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              dense: true,
                              onTap: () {
                                Navigator.pop(ctx, (
                                  title: s.title,
                                  amount: s.amount,
                                  category: s.category,
                                  method: 'QRIS',
                                ));
                              },
                              leading: PinotIconBadge(
                                icon: categoryVectorIcon(s.category),
                                iconColor: cat.color,
                                backgroundColor: cat.bgColor,
                                boxSize: 36,
                                iconSize: 16,
                                radius: 10,
                              ),
                              title: Text(
                                s.title,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                s.desc,
                                style: GoogleFonts.instrumentSans(
                                  fontSize: 11,
                                  color: p.textSecondary,
                                ),
                              ),
                              trailing: Text(
                                formatRupiah(s.amount),
                                style: GoogleFonts.sourceCodePro(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 10),
                      Text(
                        tr(
                          'Or Paste Receipt / Notification Text',
                          'Atau Tempel Teks Struk / Notifikasi',
                        ),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PinotPalette.of(ctx).textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: rawCtrl,
                        maxLines: 2,
                        style: GoogleFonts.instrumentSans(
                          fontSize: 12,
                          color: PinotPalette.of(ctx).textPrimary,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: PinotPalette.of(ctx).nestedBg,
                          hintText: tr(
                            'e.g. QRIS Kopi Tuku Rp 31.000 successful',
                            'cth. QRIS Kopi Tuku Rp 31.000 berhasil',
                          ),
                          hintStyle: GoogleFonts.instrumentSans(
                            fontSize: 12,
                            color: PinotPalette.of(ctx).textSecondary,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                            borderSide: BorderSide(
                              color: PinotPalette.of(ctx).border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                            borderSide: BorderSide(
                              color: PinotPalette.of(ctx).border,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () async {
                            final raw = rawCtrl.text.trim();
                            if (raw.isEmpty) {
                              setSheetState(() {
                                scanError = tr(
                                  'Receipt text is empty. Paste receipt text first or enter the transaction manually.',
                                  'Teks struk masih kosong. Tempel teks struk terlebih dahulu atau masukkan transaksi secara manual.',
                                );
                              });
                              return;
                            }
                            final parsed = await store.parseQrisReceipt(raw);
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx, (
                              title:
                                  (parsed['title'] ?? 'Scanned QRIS Merchant')
                                      .toString(),
                              amount:
                                  (parsed['amount_rp'] as num?)?.toInt() ??
                                  25000,
                              category: (parsed['category_id'] ?? 'dining')
                                  .toString(),
                              method: (parsed['payment_method'] ?? 'QRIS')
                                  .toString(),
                            ));
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PinotColors.primary,
                            side: const BorderSide(color: PinotColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const PinotIcon(
                                PinotVectorIcon.sparkInsight,
                                size: 16,
                                color: PinotColors.primary,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                tr(
                                  'Extract Text to Draft Form',
                                  'Ekstrak Teks ke Form Draft',
                                ),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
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

  rawCtrl.dispose();
  draftTitleCtrl.dispose();
  draftAmountCtrl.dispose();

  if (openManualAfterClose && context.mounted) {
    await showTransactionFormSheet(
      context,
      store: store,
      initialType: TransactionType.expense,
    );
    return;
  }

  if (chosen != null && context.mounted) {
    await showTransactionFormSheet(
      context,
      store: store,
      initialType: TransactionType.expense,
      draftTitle: chosen.title,
      draftAmountRp: chosen.amount,
      draftCategoryId: chosen.category,
      draftMethod: chosen.method,
      isFromQrisScan: true,
    );
  }
}

Future<void> showBudgetLimitDialog(
  BuildContext context, {
  required CashFlowStore store,
}) async {
  final ctrl = TextEditingController(
    text: store.monthlyBudgetRp > 0 ? store.monthlyBudgetRp.toString() : '',
  );
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      final p = PinotPalette.of(ctx);
      return AlertDialog(
        backgroundColor: p.modalBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          tr('Monthly Budget Limit', 'Batas Budget Bulanan'),
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                'PINOT will alert you whenever monthly spending crosses your active alert thresholds.',
                'PINOT akan memberi peringatan setiap pengeluaran bulanan melewati batas persentase aktifmu.',
              ),
              style: GoogleFonts.instrumentSans(
                fontSize: 12,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: GoogleFonts.sourceCodePro(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                hintText: '2500000',
                filled: true,
                fillColor: p.nestedBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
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
              final val = int.tryParse(ctrl.text.trim()) ?? 0;
              store.setMonthlyBudget(val);
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.isDark
                  ? const Color(0xFF121212)
                  : Colors.white,
            ),
            child: Text(tr('Save Limit', 'Simpan Batas')),
          ),
        ],
      );
    },
  );
}

Future<void> confirmDeleteTransaction(
  BuildContext context, {
  required CashFlowStore store,
  required PinotTransaction tx,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final p = PinotPalette.of(ctx);
      return AlertDialog(
        backgroundColor: p.modalBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          tr('Delete Transaction?', 'Hapus Transaksi?'),
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        content: Text(
          tr(
            'Remove "${tx.title}" (${formatRupiah(tx.amountRp, type: tx.type)}) from your cash flow?',
            'Hapus "${tx.title}" (${formatRupiah(tx.amountRp, type: tx.type)}) dari arus kas kamu?',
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
    store.deleteTransaction(tx.id);
    showPinotToast(
      context,
      message: tr('Deleted "${tx.title}"', '"${tx.title}" dihapus'),
      subtitle: formatRupiah(tx.amountRp, type: tx.type),
      tone: PinotToastTone.danger,
      actionLabel: tr('Undo', 'Urungkan'),
      onAction: () => store.addTransaction(tx),
    );
  }
}

Future<void> showPythonReportSheet(
  BuildContext context, {
  required CashFlowStore store,
}) async {
  final reportText = await store.fetchPythonReportText();
  if (!context.mounted) return;

  bool selectedMonthOnly = false;
  bool isExporting = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final connected = reportText != null;
          final displayReport =
              reportText ??
              'Python Core Engine is currently offline.\n'
                  'Offline Excel (.xls) & CSV (.csv) export are still available!\n\n'
                  'Start Python Engine for styled .xlsx workbooks:\n'
                  '  python3 backend/cashflow_api.py';

          final p = PinotPalette.of(ctx);
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(
                              'Export Excel / CSV & Report',
                              'Ekspor Excel / CSV & Laporan',
                            ),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            connected
                                ? tr(
                                    'Live Python SQLite Engine · Multi-sheet .xlsx & .csv ready',
                                    'Server Python SQLite Aktif · File .xlsx & .csv siap unduh',
                                  )
                                : tr(
                                    'Offline mode · Local Excel & CSV export ready',
                                    'Mode offline · Ekspor Excel & CSV lokal siap digunakan',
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
                      icon: PinotIcon(
                        PinotVectorIcon.close,
                        size: 18,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Export Scope Toggle (All vs Selected Month)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: p.nestedBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              setSheetState(() => selectedMonthOnly = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: !selectedMonthOnly
                                  ? p.cardBg
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                tr('All Transactions', 'Semua Transaksi'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: !selectedMonthOnly
                                      ? p.accent
                                      : p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              setSheetState(() => selectedMonthOnly = true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: selectedMonthOnly
                                  ? p.cardBg
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                tr(
                                  '${store.selectedMonthLabel} Only',
                                  'Hanya ${store.selectedMonthLabel}',
                                ),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: selectedMonthOnly
                                      ? p.accent
                                      : p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Primary Export Buttons: Excel (.xlsx) & CSV (.csv)
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isExporting
                            ? null
                            : () async {
                                setSheetState(() => isExporting = true);
                                final saved = await store.exportExcelFile(
                                  selectedMonthOnly: selectedMonthOnly,
                                );
                                if (!ctx.mounted) return;
                                setSheetState(() => isExporting = false);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      saved != null
                                          ? tr(
                                              'Excel exported: $saved',
                                              'Excel diekspor: $saved',
                                            )
                                          : tr(
                                              'Could not save Excel file on this platform.',
                                              'Tidak dapat menyimpan file Excel di platform ini.',
                                            ),
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(
                          Icons.table_view_rounded,
                          size: 16,
                        ),
                        label: Text(
                          tr('Export Excel', 'Ekspor Excel'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: PinotColors.incomeGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isExporting
                            ? null
                            : () async {
                                setSheetState(() => isExporting = true);
                                final saved = await store.exportCsvFile(
                                  selectedMonthOnly: selectedMonthOnly,
                                );
                                if (!ctx.mounted) return;
                                setSheetState(() => isExporting = false);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      saved != null
                                          ? tr(
                                              'CSV exported: $saved',
                                              'CSV diekspor: $saved',
                                            )
                                          : tr(
                                              'Could not save CSV file on this platform.',
                                              'Tidak dapat menyimpan file CSV di platform ini.',
                                            ),
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(
                          Icons.download_rounded,
                          size: 16,
                        ),
                        label: Text(
                          tr('Export CSV', 'Ekspor CSV'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: PinotColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 220),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: PinotColors.darkNavy,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      displayReport,
                      style: GoogleFonts.sourceCodePro(
                        fontSize: 10.5,
                        height: 1.45,
                        color: const Color(0xFFE2E8F0),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await store.refreshFromPythonEngine();
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PinotColors.primary,
                          side: const BorderSide(color: PinotColors.outline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: Text(
                          tr('Sync Engine', 'Sinkronkan'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final csvText =
                              await store.fetchPythonCsvExport(
                                selectedMonthOnly: selectedMonthOnly,
                              ) ??
                              store.buildLocalCsvExport(
                                selectedMonthOnly: selectedMonthOnly,
                              );
                          await Clipboard.setData(ClipboardData(text: csvText));
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                tr(
                                  'Copied sanitized CSV to clipboard!',
                                  'CSV tersanitasi disalin ke papan klip!',
                                ),
                              ),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PinotPalette.of(ctx).textPrimary,
                          side: BorderSide(color: PinotPalette.of(ctx).border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: Text(
                          tr('Copy CSV', 'Salin CSV'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
