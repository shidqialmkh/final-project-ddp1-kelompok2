import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_toast.dart';

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

TextStyle _title(PinotPalette p, {double size = 16}) => GoogleFonts.plusJakartaSans(
  fontSize: size,
  fontWeight: FontWeight.w800,
  color: p.textPrimary,
);

TextStyle _body(PinotPalette p, {double size = 12}) =>
    GoogleFonts.instrumentSans(fontSize: size, color: p.textSecondary);

Widget _busyIndicator() => const SizedBox(
  width: 16,
  height: 16,
  child: CircularProgressIndicator(strokeWidth: 2),
);

/// Password field with a show/hide toggle.
class _PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final bool autofocus;
  final TextInputAction? textInputAction;

  const _PasswordField({
    required this.controller,
    required this.label,
    this.validator,
    this.autofocus = false,
    this.textInputAction,
  });

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscured,
      autofocus: widget.autofocus,
      enableSuggestions: false,
      autocorrect: false,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        suffixIcon: IconButton(
          tooltip: _obscured
              ? tr('Show password', 'Tampilkan kata sandi')
              : tr('Hide password', 'Sembunyikan kata sandi'),
          icon: Icon(
            _obscured
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 20,
          ),
          onPressed: () => setState(() => _obscured = !_obscured),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Change password
// ---------------------------------------------------------------------------

/// Returns `true` when the password was changed.
Future<bool> showChangePasswordDialog(
  BuildContext context, {
  required CashFlowStore store,
}) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (_) => _ChangePasswordDialog(store: store),
  );
  if (changed == true && context.mounted) {
    store.playSound('success');
    showPinotToast(
      context,
      message: tr('Password updated.', 'Kata sandi diperbarui.'),
      subtitle: tr(
        'Other devices were signed out.',
        'Perangkat lain telah dikeluarkan.',
      ),
      tone: PinotToastTone.success,
    );
  }
  return changed == true;
}

class _ChangePasswordDialog extends StatefulWidget {
  final CashFlowStore store;

  const _ChangePasswordDialog({required this.store});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _serverError;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) {
      widget.store.playSound('error');
      return;
    }
    setState(() {
      _saving = true;
      _serverError = null;
    });
    final error = await widget.store.changePasswordWithPython(
      currentPassword: _current.text,
      newPassword: _new.text,
    );
    if (!mounted) return;
    if (error != null) {
      widget.store.playSound('error');
      setState(() {
        _saving = false;
        _serverError = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    return PopScope<bool>(
      canPop: !_saving,
      child: AlertDialog(
        backgroundColor: p.modalBg,
        title: Text(tr('Change Password', 'Ubah Kata Sandi'), style: _title(p)),
        content: Form(
          key: _formKey,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PasswordField(
                    controller: _current,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    label: tr('Current password', 'Kata sandi saat ini'),
                    validator: (v) => (v == null || v.isEmpty)
                        ? tr(
                            'Enter your current password.',
                            'Masukkan kata sandi saat ini.',
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  _PasswordField(
                    controller: _new,
                    textInputAction: TextInputAction.next,
                    label: tr('New password', 'Kata sandi baru'),
                    validator: (v) {
                      final value = v ?? '';
                      if (value.length < 8) {
                        return tr(
                          'Use at least 8 characters.',
                          'Gunakan minimal 8 karakter.',
                        );
                      }
                      if (value == _current.text) {
                        return tr(
                          'Choose a different password.',
                          'Pilih kata sandi yang berbeda.',
                        );
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  _PasswordField(
                    controller: _confirm,
                    textInputAction: TextInputAction.done,
                    label: tr('Confirm new password', 'Konfirmasi kata sandi baru'),
                    validator: (v) => v == _new.text
                        ? null
                        : tr(
                            'Passwords do not match.',
                            'Kata sandi tidak cocok.',
                          ),
                  ),
                  if (_serverError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _serverError!,
                      style: _body(p).copyWith(color: p.expense),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: Text(tr('Cancel', 'Batal')),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? _busyIndicator()
                : Text(tr('Update password', 'Perbarui kata sandi')),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Delete account
// ---------------------------------------------------------------------------

/// Returns `true` when the account was deleted (the caller should leave the
/// signed-in area, e.g. `Navigator.popUntil((r) => r.isFirst)`).
Future<bool> showDeleteAccountDialog(
  BuildContext context, {
  required CashFlowStore store,
}) async {
  final deleted = await showDialog<bool>(
    context: context,
    builder: (_) => _DeleteAccountDialog(store: store),
  );
  return deleted == true;
}

class _DeleteAccountDialog extends StatefulWidget {
  final CashFlowStore store;

  const _DeleteAccountDialog({required this.store});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  static const String _confirmWord = 'DELETE';

  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _typed = TextEditingController();
  bool _deleting = false;
  String? _serverError;

  @override
  void dispose() {
    _password.dispose();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_deleting) return;
    if (!_formKey.currentState!.validate()) {
      widget.store.playSound('error');
      return;
    }
    setState(() {
      _deleting = true;
      _serverError = null;
    });
    final error = await widget.store.deleteAccountWithPython(
      password: _password.text,
    );
    if (!mounted) return;
    if (error != null) {
      widget.store.playSound('error');
      setState(() {
        _deleting = false;
        _serverError = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final email = widget.store.userEmail;
    return PopScope<bool>(
      canPop: !_deleting,
      child: AlertDialog(
        backgroundColor: p.modalBg,
        title: Text(
          tr('Delete Account', 'Hapus Akun'),
          style: _title(p).copyWith(color: p.expense),
        ),
        content: Form(
          key: _formKey,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    email.isEmpty
                        ? tr(
                            'This permanently deletes your account, transactions, categories, goals and settings. This cannot be undone.',
                            'Ini akan menghapus permanen akun, transaksi, kategori, target, dan pengaturanmu. Tindakan ini tidak dapat dibatalkan.',
                          )
                        : tr(
                            'This permanently deletes $email with all its transactions, categories, goals and settings. This cannot be undone.',
                            'Ini akan menghapus permanen $email beserta semua transaksi, kategori, target, dan pengaturannya. Tindakan ini tidak dapat dibatalkan.',
                          ),
                    style: _body(p, size: 12.5),
                  ),
                  const SizedBox(height: 14),
                  _PasswordField(
                    controller: _password,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    label: tr('Your password', 'Kata sandimu'),
                    validator: (v) => (v == null || v.isEmpty)
                        ? tr(
                            'Enter your password to continue.',
                            'Masukkan kata sandi untuk melanjutkan.',
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _typed,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: tr(
                        'Type $_confirmWord to confirm',
                        'Ketik $_confirmWord untuk konfirmasi',
                      ),
                    ),
                    validator: (v) => (v ?? '').trim() == _confirmWord
                        ? null
                        : tr(
                            'Type $_confirmWord exactly.',
                            'Ketik $_confirmWord persis.',
                          ),
                  ),
                  if (_serverError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _serverError!,
                      style: _body(p).copyWith(color: p.expense),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _deleting ? null : () => Navigator.of(context).pop(false),
            child: Text(tr('Cancel', 'Batal')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PinotColors.expenseRed,
            ),
            onPressed: _deleting ? null : _submit,
            child: _deleting
                ? _busyIndicator()
                : Text(tr('Delete my account', 'Hapus akunku')),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Manage categories
// ---------------------------------------------------------------------------

Future<void> showManageCategoriesSheet(
  BuildContext context, {
  required CashFlowStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ManageCategoriesSheet(store: store),
  );
}

class _ManageCategoriesSheet extends StatelessWidget {
  final CashFlowStore store;

  const _ManageCategoriesSheet({required this.store});

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: p.modalBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final custom = store.categories.where((c) => c.isCustom).toList();
              final builtIn = store.categories
                  .where((c) => !c.isCustom)
                  .toList();
              return ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Manage Categories', 'Kelola Kategori'),
                          style: _title(p, size: 18),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _addCategory(context),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(tr('Add', 'Tambah')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr(
                      'Rename or delete your own categories. Built-in categories are fixed.',
                      'Ubah nama atau hapus kategori buatanmu. Kategori bawaan tidak dapat diubah.',
                    ),
                    style: _body(p),
                  ),
                  const SizedBox(height: 16),
                  Text(tr('Your categories', 'Kategori kamu'), style: _title(p, size: 13)),
                  const SizedBox(height: 8),
                  if (custom.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: p.cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border),
                      ),
                      child: Text(
                        tr(
                          'No custom categories yet. Tap Add to create one.',
                          'Belum ada kategori buatan. Ketuk Tambah untuk membuat.',
                        ),
                        style: _body(p),
                      ),
                    )
                  else
                    for (final c in custom) _categoryTile(context, p, c, editable: true),
                  const SizedBox(height: 18),
                  Text(tr('Built-in', 'Bawaan'), style: _title(p, size: 13)),
                  const SizedBox(height: 8),
                  for (final c in builtIn) _categoryTile(context, p, c, editable: false),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _categoryTile(
    BuildContext context,
    PinotPalette p,
    PinotCategory c, {
    required bool editable,
  }) {
    final count = store.transactionCountForCategory(c.id);
    final typeLabel = c.type == TransactionType.income
        ? tr('Income', 'Pemasukan')
        : tr('Expense', 'Pengeluaran');
    final usage = count == 0
        ? tr('No transactions', 'Belum ada transaksi')
        : tr('$count transactions', '$count transaksi');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: c.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(c.icon, size: 18, color: c.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name, style: _title(p, size: 13.5)),
                Text('$typeLabel  ·  $usage', style: _body(p, size: 11)),
              ],
            ),
          ),
          if (editable) ...[
            IconButton(
              tooltip: tr('Rename', 'Ubah nama'),
              icon: Icon(Icons.edit_outlined, size: 19, color: p.accent),
              onPressed: () => _renameCategory(context, c),
            ),
            IconButton(
              tooltip: tr('Delete', 'Hapus'),
              icon: Icon(Icons.delete_outline_rounded, size: 20, color: p.expense),
              onPressed: () => _deleteCategory(context, c),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(Icons.lock_outline_rounded, size: 16, color: p.textSecondary),
            ),
        ],
      ),
    );
  }

  Future<void> _renameCategory(BuildContext context, PinotCategory c) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _CategoryNameDialog(
        title: tr('Rename Category', 'Ubah Nama Kategori'),
        actionLabel: tr('Save', 'Simpan'),
        initialName: c.name,
      ),
    );
    if (newName == null || !context.mounted) return;
    final error = store.renameCustomCategory(c.id, newName);
    if (error == null) store.playSound('success');
    showPinotToast(
      context,
      message: error ?? tr('Category renamed.', 'Nama kategori diubah.'),
      tone: error == null ? PinotToastTone.success : PinotToastTone.danger,
    );
  }

  Future<void> _addCategory(BuildContext context) async {
    final result = await showDialog<_NewCategory>(
      context: context,
      builder: (_) => const _AddCategoryDialog(),
    );
    if (result == null || !context.mounted) return;
    final name = result.name.trim();
    final duplicate = store.categories.any(
      (c) => c.type == result.type && c.name.toLowerCase() == name.toLowerCase(),
    );
    if (duplicate) {
      showPinotToast(
        context,
        message: tr(
          'A category with this name already exists.',
          'Kategori dengan nama ini sudah ada.',
        ),
        tone: PinotToastTone.danger,
      );
      return;
    }
    store.addCustomCategory(
      name: name,
      type: result.type,
      color: result.color,
      icon: Icons.label_rounded,
    );
    store.playSound('success');
    showPinotToast(
      context,
      message: tr('Category added.', 'Kategori ditambahkan.'),
      tone: PinotToastTone.success,
    );
  }

  Future<void> _deleteCategory(BuildContext context, PinotCategory c) async {
    final count = store.transactionCountForCategory(c.id);
    final targets = store.categories
        .where((t) => t.id != c.id && t.type == c.type)
        .toList();
    final outcome = await showDialog<_DeleteChoice>(
      context: context,
      builder: (_) => _DeleteCategoryDialog(
        category: c,
        transactionCount: count,
        targets: targets,
      ),
    );
    if (outcome == null || !context.mounted) return;
    final error = store.deleteCustomCategory(c.id, moveToId: outcome.moveToId);
    if (error == null) store.playSound('delete');
    showPinotToast(
      context,
      message: error ?? tr('Category deleted.', 'Kategori dihapus.'),
      tone: error == null ? PinotToastTone.success : PinotToastTone.danger,
    );
  }
}

class _CategoryNameDialog extends StatefulWidget {
  final String title;
  final String actionLabel;
  final String initialName;

  const _CategoryNameDialog({
    required this.title,
    required this.actionLabel,
    this.initialName = '',
  });

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    return AlertDialog(
      backgroundColor: p.modalBg,
      title: Text(widget.title, style: _title(p)),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: tr('Category name', 'Nama kategori'),
          ),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? tr('Name cannot be empty.', 'Nama tidak boleh kosong.')
              : null,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Cancel', 'Batal')),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.actionLabel)),
      ],
    );
  }
}

class _NewCategory {
  final String name;
  final TransactionType type;
  final Color color;

  const _NewCategory(this.name, this.type, this.color);
}

class _AddCategoryDialog extends StatefulWidget {
  const _AddCategoryDialog();

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  static const List<Color> _palette = [
    Color(0xFF2563EB),
    Color(0xFF0EA5E9),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFF59E0B),
    Color(0xFF16A34A),
    Color(0xFF0D9488),
    Color(0xFFEF4444),
  ];

  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  TransactionType _type = TransactionType.expense;
  Color _color = _palette.first;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_NewCategory(_controller.text, _type, _color));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    return AlertDialog(
      backgroundColor: p.modalBg,
      title: Text(tr('New Category', 'Kategori Baru'), style: _title(p)),
      content: Form(
        key: _formKey,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _controller,
                  autofocus: true,
                  maxLength: 40,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: tr('Category name', 'Nama kategori'),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? tr('Name cannot be empty.', 'Nama tidak boleh kosong.')
                      : null,
                ),
                const SizedBox(height: 8),
                SegmentedButton<TransactionType>(
                  segments: [
                    ButtonSegment(
                      value: TransactionType.expense,
                      label: Text(tr('Expense', 'Pengeluaran')),
                    ),
                    ButtonSegment(
                      value: TransactionType.income,
                      label: Text(tr('Income', 'Pemasukan')),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 14),
                Text(tr('Color', 'Warna'), style: _body(p)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final c in _palette)
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == c ? p.textPrimary : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: _color == c
                              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                              : null,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Cancel', 'Batal')),
        ),
        FilledButton(onPressed: _submit, child: Text(tr('Add category', 'Tambah kategori'))),
      ],
    );
  }
}

class _DeleteChoice {
  final String? moveToId;

  const _DeleteChoice(this.moveToId);
}

class _DeleteCategoryDialog extends StatefulWidget {
  final PinotCategory category;
  final int transactionCount;
  final List<PinotCategory> targets;

  const _DeleteCategoryDialog({
    required this.category,
    required this.transactionCount,
    required this.targets,
  });

  @override
  State<_DeleteCategoryDialog> createState() => _DeleteCategoryDialogState();
}

class _DeleteCategoryDialogState extends State<_DeleteCategoryDialog> {
  String? _moveToId;

  @override
  void initState() {
    super.initState();
    if (widget.targets.isNotEmpty) _moveToId = widget.targets.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final used = widget.transactionCount;
    final name = widget.category.name;
    return AlertDialog(
      backgroundColor: p.modalBg,
      title: Text(tr('Delete "$name"?', 'Hapus "$name"?'), style: _title(p)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              used == 0
                  ? tr(
                      'No transactions use this category.',
                      'Tidak ada transaksi yang memakai kategori ini.',
                    )
                  : tr(
                      '$used transactions use this category. Choose where to move them:',
                      '$used transaksi memakai kategori ini. Pilih tujuan pemindahan:',
                    ),
              style: _body(p, size: 12.5),
            ),
            if (used > 0) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _moveToId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: tr('Move transactions to', 'Pindahkan transaksi ke'),
                ),
                items: [
                  for (final t in widget.targets)
                    DropdownMenuItem(value: t.id, child: Text(t.name)),
                ],
                onChanged: (v) => setState(() => _moveToId = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Cancel', 'Batal')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: PinotColors.expenseRed),
          onPressed: (used > 0 && _moveToId == null)
              ? null
              : () => Navigator.of(context).pop(_DeleteChoice(_moveToId)),
          child: Text(tr('Delete category', 'Hapus kategori')),
        ),
      ],
    );
  }
}
