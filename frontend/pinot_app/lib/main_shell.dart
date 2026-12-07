import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cash_flow_page.dart';
import 'cashflow_store.dart';
import 'home_page.dart';
import 'pinot_icons.dart';
import 'pinot_logo.dart';
import 'pinot_motion.dart';
import 'pinot_toast.dart';
import 'settings_account_tools.dart';
import 'settings_information_page.dart';
import 'transaction_sheets.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;
  final CashFlowStore? store;

  const MainShell({super.key, this.initialIndex = 0, this.store});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex;
  late final CashFlowStore _store;
  String? _cashFlowCategoryFilter;
  OverlayEntry? _alertOverlayEntry;
  Timer? _alertOverlayTimer;

  bool _onboardingPrompted = false;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? CashFlowStore.instance;
    _currentIndex = widget.initialIndex;
    _store.addListener(_onStoreChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_onboardingPrompted) {
        _onboardingPrompted = true;
        if (!_store.onboardingCompleted) {
          showPinotOnboardingSheet(context, store: _store);
        } else if (_store.needsNewMonthBudgetPrompt) {
          showNewMonthBudgetSheet(context, store: _store);
        }
      }
    });
  }

  @override
  void dispose() {
    _dismissTopAlert();
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _dismissTopAlert() {
    _alertOverlayTimer?.cancel();
    _alertOverlayTimer = null;
    _alertOverlayEntry?.remove();
    _alertOverlayEntry = null;
  }

  void _onStoreChanged() {
    if (!mounted || !_store.hasPendingPopupAlert) return;
    final alert = _store.consumePendingPopupAlert();
    if (alert == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showTopNotificationBanner(alert);
    });
  }

  void _showTopNotificationBanner(BudgetAlertNotification alert) {
    _dismissTopAlert();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final isOver = alert.thresholdPercent >= 100 || alert.usagePercent >= 100;
    final isHigh = alert.thresholdPercent >= 75;
    _store.playSound(
      isOver || alert.thresholdPercent >= 90 ? 'critical' : 'warning',
    );
    final accent = isOver
        ? PinotColors.expenseRed
        : (isHigh ? PinotColors.warningAmber : PinotColors.primary);

    final title = isOver
        ? tr(
            'Budget Limit Reached (${alert.usagePercent}%)',
            'Batas Budget Tercapai (${alert.usagePercent}%)',
          )
        : tr(
            'Budget Alert · ${alert.thresholdPercent}% Reached',
            'Peringatan Budget · Mencapai ${alert.thresholdPercent}%',
          );
    final subtitle =
        '${formatRupiah(alert.spentRp)} / ${formatRupiah(alert.limitRp)} · ${alert.monthLabel}';

    _alertOverlayEntry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 12,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: -24, end: 0),
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            builder: (context, dy, child) =>
                Transform.translate(offset: Offset(0, dy), child: child),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: PinotColors.darkNavy,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: accent.withValues(alpha: 0.7),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: PinotColors.darkNavy.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.notifications_active_rounded,
                      color: accent,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: GoogleFonts.sourceCodePro(
                            fontSize: 11,
                            color: const Color(0xFFCBD5E1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _dismissTopAlert,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF94A3B8),
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    overlay.insert(_alertOverlayEntry!);
    _alertOverlayTimer = Timer(const Duration(seconds: 5), _dismissTopAlert);
  }

  Widget _buildSyncStatusBanner(BuildContext context, PinotPalette p) {
    final pending = _store.pendingSyncCount;
    final failed = _store.failedSyncCount;
    final status = _store.syncStatus;
    final isFailed = status == SyncStatus.failed;
    final bgColor = isFailed ? p.expenseSoftBg : p.warningSoftBg;
    final accentColor = isFailed ? p.expense : p.warning;
    final statusBadge = _store.syncStatusLabel;

    final detail =
        _store.lastSyncError ??
        (isFailed
            ? tr(
                '$failed change(s) failed to send. Tap Retry to try again.',
                '$failed perubahan gagal dikirim. Ketuk Coba Lagi untuk mencoba ulang.',
              )
            : tr(
                '$pending change(s) waiting to sync with Python server.',
                '$pending perubahan menunggu dikirim ke server Python.',
              ));

    return SafeArea(
      bottom: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(
            bottom: BorderSide(color: accentColor.withValues(alpha: 0.45)),
          ),
        ),
        child: Row(
          children: [
            Icon(
              isFailed ? Icons.error_outline_rounded : Icons.cloud_off_rounded,
              size: 17,
              color: accentColor,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    pending > 0 ? '$statusBadge ($pending)' : statusBadge,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isFailed
                          ? (p.isDark ? p.expense : PinotColors.expenseDark)
                          : (p.isDark ? p.warning : PinotColors.warningDark),
                    ),
                  ),
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _store.isSyncing
                  ? null
                  : () => unawaited(_store.retryPendingSync()),
              style: TextButton.styleFrom(
                foregroundColor: p.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: const Size(0, 28),
              ),
              child: _store.isSyncing
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: p.accent,
                      ),
                    )
                  : Text(
                      tr('Retry', 'Coba Lagi'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
            if (failed > 0)
              IconButton(
                tooltip: tr('Discard failed change', 'Buang perubahan gagal'),
                onPressed: _store.isSyncing
                    ? null
                    : () => unawaited(_store.discardFailedSyncOp()),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 16,
                  color: p.textSecondary,
                ),
              )
            else if (pending == 0)
              IconButton(
                onPressed: _store.clearSyncError,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: p.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) {
        final p = PinotPalette.of(context);
        final pages = <Widget>[
          HomePage(
            store: _store,
            onOpenCashFlow: () => setState(() => _currentIndex = 1),
            onOpenCashFlowCategory: (categoryId) => setState(() {
              _cashFlowCategoryFilter = categoryId;
              _currentIndex = 1;
            }),
          ),
          CashFlowPage(
            store: _store,
            initialCategoryId: _cashFlowCategoryFilter,
          ),
          _SettingPlaceholderView(store: _store),
        ];

        return Scaffold(
          backgroundColor: p.scaffoldBg,
          extendBody: true,
          body: Column(
            children: [
              ListenableBuilder(
                listenable: _store,
                builder: (context, _) => AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _store.hasSyncIssue
                      ? _buildSyncStatusBanner(context, p)
                      : const SizedBox.shrink(),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutQuart,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.02),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey<int>(_currentIndex),
                    child: pages[_currentIndex],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: Center(
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(31),
                      boxShadow: [
                        BoxShadow(
                          color: (p.isDark ? Colors.black : PinotColors.darkNavy)
                              .withValues(alpha: p.isDark ? 0.45 : 0.12),
                          blurRadius: 26,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: RepaintBoundary(
                      child: Container(
                        height: 62,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: p.cardBg.withValues(
                            alpha: p.isDark ? 0.92 : 0.94,
                          ),
                          borderRadius: BorderRadius.circular(31),
                          border: Border.all(
                            color: p.isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : p.border.withValues(alpha: 0.85),
                          ),
                        ),
                        child: Stack(
                          children: [
                            // Smooth sliding spring pill behind the active tab
                            AnimatedAlign(
                              duration: pinotReducedMotion(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment(
                                -1.0 + (_currentIndex * 1.0),
                                0.0,
                              ),
                              child: FractionallySizedBox(
                                  widthFactor: 1 / 3,
                                  heightFactor: 1.0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: p.accentSoftBg,
                                      borderRadius: BorderRadius.circular(26),
                                      border: Border.all(
                                        color: p.accent.withValues(
                                          alpha: p.isDark ? 0.28 : 0.14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: _FloatingDockItem(
                                      icon: PinotVectorIcon.home,
                                      label: tr('Home', 'Beranda'),
                                      selected: _currentIndex == 0,
                                      onTap: () {
                                        if (_currentIndex != 0) {
                                          HapticFeedback.selectionClick();
                                          _store.playSound('tap');
                                          setState(() => _currentIndex = 0);
                                        }
                                      },
                                    ),
                                  ),
                                  Expanded(
                                    child: _FloatingDockItem(
                                      icon: PinotVectorIcon.cashFlow,
                                      label: tr('Cash Flow', 'Arus Kas'),
                                      selected: _currentIndex == 1,
                                      onTap: () {
                                        if (_currentIndex != 1) {
                                          HapticFeedback.selectionClick();
                                          _store.playSound('tap');
                                          setState(() => _currentIndex = 1);
                                        }
                                      },
                                    ),
                                  ),
                                  Expanded(
                                    child: _FloatingDockItem(
                                      icon: PinotVectorIcon.settings,
                                      label: tr('Settings', 'Pengaturan'),
                                      selected: _currentIndex == 2,
                                      onTap: () {
                                        if (_currentIndex != 2) {
                                          HapticFeedback.selectionClick();
                                          _store.playSound('tap');
                                          setState(() => _currentIndex = 2);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FloatingDockItem extends StatelessWidget {
  final PinotVectorIcon icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FloatingDockItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    final reduced = pinotReducedMotion(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: (!reduced && selected) ? 1.10 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: PinotIcon(
                  icon,
                  size: 19,
                  color: selected ? p.accent : p.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? p.accent : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showEditProfileDialog(
  BuildContext context,
  CashFlowStore store,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _EditProfileDialog(store: store),
  );
  if (saved != true || !context.mounted) return;

  showPinotToast(
    context,
    message: tr('Profile updated.', 'Profil berhasil diperbarui.'),
    tone: PinotToastTone.success,
  );
}

class _EditProfileDialog extends StatefulWidget {
  final CashFlowStore store;

  const _EditProfileDialog({required this.store});

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController nameController;
  late final TextEditingController emailController;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.store.userName);
    emailController = TextEditingController(text: widget.store.userEmail);
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (isSaving || !formKey.currentState!.validate()) return;
    setState(() => isSaving = true);

    final error = await widget.store.updateProfileWithPython(
      fullName: nameController.text,
      email: emailController.text,
    );
    if (!mounted) return;

    if (error != null) {
      setState(() => isSaving = false);
      showPinotToast(
        context,
        message: error,
        tone: PinotToastTone.danger,
      );
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    return PopScope<bool>(
      canPop: !isSaving,
      child: AlertDialog(
        backgroundColor: p.modalBg,
        title: Text(
          tr('Edit Profile', 'Edit Profil'),
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        content: Form(
          key: formKey,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: tr('Full name', 'Nama lengkap'),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? tr('Name cannot be empty.', 'Nama tidak boleh kosong.')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(labelText: tr('Email', 'Email')),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(email)) {
                      return tr(
                        'Enter a valid email address.',
                        'Masukkan alamat email yang valid.',
                      );
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: isSaving ? null : () => Navigator.of(context).pop(false),
            child: Text(tr('Cancel', 'Batal')),
          ),
          FilledButton(
            onPressed: isSaving ? null : _save,
            child: isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(tr('Save', 'Simpan')),
          ),
        ],
      ),
    );
  }
}

String _profileInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty);
  if (parts.isEmpty) return '?';
  final names = parts.toList();
  if (names.length == 1) return names.first.substring(0, 1).toUpperCase();
  return '${names.first.substring(0, 1)}${names.last.substring(0, 1)}'
      .toUpperCase();
}

Future<void> _confirmSignOut(BuildContext context, CashFlowStore store) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final p = PinotPalette.of(ctx);
      return AlertDialog(
        backgroundColor: p.modalBg,
        title: Text(
          tr('Sign out?', 'Keluar dari akun?'),
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        content: Text(
          tr(
            'You can sign back in anytime with your email and password.',
            'Kamu dapat masuk kembali kapan saja dengan email dan kata sandimu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Cancel', 'Batal')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PinotColors.expenseRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Sign Out', 'Keluar Akun')),
          ),
        ],
      );
    },
  );
  if (confirmed != true) return;
  await store.logoutFromPython();
  if (!context.mounted) return;
  store.playSound('swoosh');
  Navigator.of(context).popUntil((r) => r.isFirst);
}

Future<void> _startDeleteAccount(
  BuildContext context,
  CashFlowStore store,
) async {
  final deleted = await showDeleteAccountDialog(context, store: store);
  if (!deleted || !context.mounted) return;
  store.playSound('delete');
  Navigator.of(context).popUntil((r) => r.isFirst);
}

Widget _settingsToggleRow({
  required PinotPalette palette,
  required IconData icon,
  required String title,
  required String description,
  required bool value,
  required ValueChanged<bool> onChanged,
}) {
  return Row(
    children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: palette.accentSoftBg,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 16, color: palette.accent),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            Text(
              description,
              style: GoogleFonts.instrumentSans(
                fontSize: 11,
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
      Switch(
        value: value,
        activeThumbColor: palette.accent,
        onChanged: onChanged,
      ),
    ],
  );
}

/// Setting view with Account, Language (ID / EN), and Sign Out controls.
class _SettingPlaceholderView extends StatelessWidget {
  final CashFlowStore store;

  const _SettingPlaceholderView({required this.store});

  @override
  Widget build(BuildContext context) {
    final locale = AppLocale.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([store, locale]),
      builder: (context, _) {
        final p = PinotPalette.of(context);
        final activeThresholds = store.alertThresholds;

        return SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 108),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const PinotLogo(size: 36),
                    const SizedBox(width: 10),
                    Text(
                      tr('Settings', 'Pengaturan'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Modern Profile Overview Card
                Builder(
                  builder: (_) {
                    final rawName = store.userName.trim();
                    final parts = rawName.isEmpty
                        ? <String>['P']
                        : rawName.split(RegExp(r'\s+'));
                    final initials = parts.length >= 2
                        ? '${parts.first[0]}${parts[1][0]}'.toUpperCase()
                        : parts.first[0].toUpperCase();
                    final online = store.isPythonEngineConnected;
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: p.cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                padding: const EdgeInsets.all(2.5),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      PinotColors.primary,
                                      Color(0xFF38BDF8),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: p.cardBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      initials,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: p.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rawName.isEmpty ? 'PINOT User' : rawName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      store.userEmail.isEmpty
                                          ? tr('Local profile', 'Profil lokal')
                                          : store.userEmail,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.instrumentSans(
                                        fontSize: 11.5,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: online
                                      ? p.incomeSoftBg
                                      : p.warningSoftBg,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: online ? p.income : p.warning,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      online
                                          ? tr('Synced', 'Terhubung')
                                          : tr('Offline', 'Lokal'),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: online ? p.income : p.warning,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.nestedBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('Transactions', 'Transaksi'),
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 10.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${store.allTransactions.length}',
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.nestedBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('Goals', 'Target'),
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 10.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${store.savingsGoals.length}',
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.nestedBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('Health', 'Skor'),
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 10.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${store.financialHealthScore}/100',
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: p.accent,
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
                  },
                ),
                const SizedBox(height: 20),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Profile Information', 'Informasi Profil'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 25,
                            backgroundColor: p.accentSoftBg,
                            child: Text(
                              _profileInitials(store.userName),
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w800,
                                color: p.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  store.userName,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  store.userEmail.isEmpty
                                      ? tr(
                                          'Email unavailable',
                                          'Email tidak tersedia',
                                        )
                                      : store.userEmail,
                                  style: GoogleFonts.instrumentSans(
                                    fontSize: 12,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _showEditProfileDialog(context, store),
                          icon: const Icon(Icons.edit_rounded, size: 15),
                          label: Text(
                            tr('Edit Profile', 'Edit Profil'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.accent,
                            side: BorderSide(color: p.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  tr('Budget & Categories', 'Budget & Kategori'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: Icon(
                            Icons.account_balance_wallet_outlined,
                            color: p.accent,
                          ),
                          title: Text(
                            tr('Monthly Budget', 'Budget Bulanan'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            store.monthlyBudgetRp > 0
                                ? formatRupiah(store.monthlyBudgetRp)
                                : tr('Not set yet', 'Belum diatur'),
                            style: GoogleFonts.instrumentSans(
                              fontSize: 12,
                              color: p.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: p.textSecondary,
                          ),
                          onTap: () =>
                              showBudgetLimitDialog(context, store: store),
                        ),
                      ),
                      Divider(height: 1, color: p.border),
                      Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: Icon(Icons.category_outlined, color: p.accent),
                          title: Text(
                            tr('Manage Categories', 'Kelola Kategori'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            tr(
                              '${store.categories.where((c) => c.isCustom).length} custom categories',
                              '${store.categories.where((c) => c.isCustom).length} kategori buatan',
                            ),
                            style: GoogleFonts.instrumentSans(
                              fontSize: 12,
                              color: p.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: p.textSecondary,
                          ),
                          onTap: () =>
                              showManageCategoriesSheet(context, store: store),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  tr('Notifications', 'Notifikasi'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      _settingsToggleRow(
                        palette: p,
                        icon: Icons.account_balance_wallet_outlined,
                        title: tr('Budget Alerts', 'Peringatan Budget'),
                        description: tr(
                          'Notify when spending reaches an enabled threshold',
                          'Beri tahu saat pengeluaran mencapai batas aktif',
                        ),
                        value: store.budgetAlertsEnabled,
                        onChanged: store.setBudgetAlertsEnabled,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: p.border),
                      ),
                      _settingsToggleRow(
                        palette: p,
                        icon: Icons.edit_calendar_outlined,
                        title: tr(
                          'Transaction Reminders',
                          'Pengingat Transaksi',
                        ),
                        description: tr(
                          'Show a Home reminder when no transaction is logged today',
                          'Tampilkan pengingat di Beranda jika belum ada transaksi hari ini',
                        ),
                        value: store.transactionRemindersEnabled,
                        onChanged: store.setTransactionRemindersEnabled,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Alert Thresholds Card (matches 50% / 75% / 90% / 100% chip UI)
                Text(
                  tr('Alert Thresholds', 'Batas Peringatan Budget'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          'Notify me when monthly spending reaches:',
                          'Beri tahu saya saat pengeluaran bulanan mencapai:',
                        ),
                        style: GoogleFonts.instrumentSans(
                          fontSize: 13,
                          height: 1.4,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: CashFlowStore.availableAlertThresholds.map((
                          pct,
                        ) {
                          final enabled = activeThresholds.contains(pct);
                          return InkWell(
                            onTap: () => store.toggleAlertThreshold(pct),
                            borderRadius: BorderRadius.circular(24),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: enabled ? p.accentSoftBg : p.nestedBg,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: enabled
                                      ? p.accent.withValues(alpha: 0.4)
                                      : p.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    enabled
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 16,
                                    color: enabled ? p.accent : p.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$pct%',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: enabled
                                          ? p.accent
                                          : p.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Divider(height: 1, color: p.border),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: p.accentSoftBg,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              store.soundEnabled
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_rounded,
                              size: 16,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('Sound Effects', 'Efek Suara'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  tr(
                                    'Subtle chimes for alerts, saved transactions & exports',
                                    'Suara halus saat alert budget, simpan transaksi & ekspor',
                                  ),
                                  style: GoogleFonts.instrumentSans(
                                    fontSize: 11,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: store.soundEnabled,
                            activeThumbColor: p.accent,
                            onChanged: (val) {
                              store.setSoundEnabled(val);
                              if (val) store.playSound('income');
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(height: 1, color: p.border),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: p.accentSoftBg,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              p.isDark
                                  ? Icons.dark_mode_rounded
                                  : Icons.light_mode_rounded,
                              size: 16,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('Appearance', 'Tema Tampilan'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  tr(
                                    'Follows system by default, or pick Light / Dark',
                                    'Mengikuti sistem secara default, atau pilih Terang / Gelap',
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
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: p.nestedBg,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          children: [
                            for (final entry in [
                              (ThemeMode.system, tr('Auto', 'Otomatis')),
                              (ThemeMode.light, tr('Light', 'Terang')),
                              (ThemeMode.dark, tr('Dark', 'Gelap')),
                            ])
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => store.setThemeMode(entry.$1),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: store.themeMode == entry.$1
                                          ? p.accent
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Text(
                                        entry.$2,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: store.themeMode == entry.$1
                                              ? (p.isDark
                                                    ? const Color(0xFF121212)
                                                    : Colors.white)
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
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Language Preference Card (ID / EN)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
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
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: p.accentSoftBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.translate_rounded,
                              size: 18,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('App Language', 'Bahasa Aplikasi'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  tr(
                                    'Switch all screens between English and Indonesian',
                                    'Ubah seluruh tampilan antara Bahasa Indonesia dan Inggris',
                                  ),
                                  style: GoogleFonts.instrumentSans(
                                    fontSize: 11.5,
                                    color: p.textSecondary,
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
                          color: p.nestedBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () =>
                                    store.setLanguage(PinotLanguage.id),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: locale.isIndonesian
                                        ? p.accent
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Bahasa Indonesia (ID)',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: locale.isIndonesian
                                            ? (p.isDark
                                                  ? const Color(0xFF121212)
                                                  : Colors.white)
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
                                    store.setLanguage(PinotLanguage.en),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: locale.isEnglish
                                        ? p.accent
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'English (EN)',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: locale.isEnglish
                                            ? (p.isDark
                                                  ? const Color(0xFF121212)
                                                  : Colors.white)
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
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  tr('Support & Information', 'Bantuan & Informasi'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: Icon(
                            Icons.help_outline_rounded,
                            color: p.accent,
                          ),
                          title: Text(
                            tr('Help & FAQ', 'Bantuan & FAQ'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            tr(
                              'Learn how to use PINOT',
                              'Pelajari cara menggunakan PINOT',
                            ),
                            style: GoogleFonts.instrumentSans(
                              fontSize: 11,
                              color: p.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: p.textSecondary,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const HelpFaqPage(),
                            ),
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: p.border,
                        indent: 16,
                        endIndent: 16,
                      ),
                      Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: Icon(
                            Icons.info_outline_rounded,
                            color: p.accent,
                          ),
                          title: Text(
                            tr('About PINOT', 'Tentang PINOT'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            tr(
                              'App details and version',
                              'Informasi dan versi aplikasi',
                            ),
                            style: GoogleFonts.instrumentSans(
                              fontSize: 11,
                              color: p.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: p.textSecondary,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const AboutPinotPage(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Account Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Account', 'Akun'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        tr(
                          'Signed in to PINOT Personal Finance',
                          'Masuk ke akun PINOT Personal Finance',
                        ),
                        style: GoogleFonts.instrumentSans(
                          fontSize: 12,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              showPinotOnboardingSheet(context, store: store),
                          icon: Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                            color: p.accent,
                          ),
                          label: Text(
                            tr('Quick Setup Guide', 'Panduan Pengaturan Awal'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.accent,
                            side: BorderSide(color: p.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              showChangePasswordDialog(context, store: store),
                          icon: Icon(
                            Icons.lock_reset_rounded,
                            size: 16,
                            color: p.accent,
                          ),
                          label: Text(
                            tr('Change Password', 'Ubah Kata Sandi'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.accent,
                            side: BorderSide(color: p.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton(
                          onPressed: () => _confirmSignOut(context, store),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PinotColors.expenseRed,
                            side: const BorderSide(
                              color: PinotColors.expenseRed,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const PinotIcon(
                                PinotVectorIcon.logout,
                                size: 16,
                                color: PinotColors.expenseRed,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                tr('Sign Out', 'Keluar Akun'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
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
                const SizedBox(height: 16),

                // Danger Zone Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: PinotColors.expenseRed.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Danger Zone', 'Zona Berbahaya'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.expense,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr(
                          'Deleting your account permanently removes your transactions, categories, goals and settings. This cannot be undone.',
                          'Menghapus akun akan menghapus permanen transaksi, kategori, target, dan pengaturanmu. Tindakan ini tidak dapat dibatalkan.',
                        ),
                        style: GoogleFonts.instrumentSans(
                          fontSize: 12,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: () => _startDeleteAccount(context, store),
                          icon: const Icon(Icons.delete_forever_rounded, size: 18),
                          label: Text(
                            tr('Delete Account', 'Hapus Akun'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: PinotColors.expenseRed,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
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
  }
}

/// Interactive 3-step onboarding sheet for first-time users:
/// Step 1: Language (ID/EN) & Theme (Auto/Light/Dark)
/// Step 2: Monthly Budget & Alert Thresholds
/// Step 3: Try Scan QRIS or Start Tracking
Future<void> showPinotOnboardingSheet(
  BuildContext context, {
  required CashFlowStore store,
}) async {
  int step = 0;
  final budgetCtrl = TextEditingController();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return ListenableBuilder(
            listenable: Listenable.merge([store, AppLocale.instance]),
            builder: (ctx, _) {
              final p = PinotPalette.of(ctx);
              final locale = AppLocale.instance;
              final inset = MediaQuery.of(ctx).viewInsets.bottom;

              return Container(
                padding: EdgeInsets.fromLTRB(20, 14, 20, inset + 24),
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
                    const SizedBox(height: 14),

                    // Progress indicator + Skip
                    Row(
                      children: [
                        for (int i = 0; i < 3; i++)
                          Expanded(
                            child: Container(
                              height: 4,
                              margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                              decoration: BoxDecoration(
                                color: i <= step ? p.accent : p.border,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: () {
                            store.markOnboardingCompleted();
                            Navigator.pop(ctx);
                          },
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: const Size(0, 28),
                          ),
                          child: Text(
                            tr('Skip', 'Lewati'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    if (step == 0) ...[
                      Text(
                        tr('Welcome to PINOT!', 'Selamat Datang di PINOT!'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          'Step 1 of 3 · Pick your preferred language and theme.',
                          'Langkah 1 dari 3 · Pilih bahasa dan tema tampilan favoritmu.',
                        ),
                        style: GoogleFonts.instrumentSans(
                          fontSize: 12,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        tr('Language', 'Bahasa'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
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
                                    store.setLanguage(PinotLanguage.id),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: locale.isIndonesian
                                        ? p.accent
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Bahasa Indonesia',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: locale.isIndonesian
                                            ? (p.isDark
                                                  ? const Color(0xFF121212)
                                                  : Colors.white)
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
                                    store.setLanguage(PinotLanguage.en),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: locale.isEnglish
                                        ? p.accent
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'English',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: locale.isEnglish
                                            ? (p.isDark
                                                  ? const Color(0xFF121212)
                                                  : Colors.white)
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
                      const SizedBox(height: 14),
                      Text(
                        tr('Appearance', 'Tema Tampilan'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: p.nestedBg,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          children: [
                            for (final entry in [
                              (ThemeMode.system, tr('Auto', 'Otomatis')),
                              (ThemeMode.light, tr('Light', 'Terang')),
                              (ThemeMode.dark, tr('Dark', 'Gelap')),
                            ])
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => store.setThemeMode(entry.$1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: store.themeMode == entry.$1
                                          ? p.accent
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Text(
                                        entry.$2,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: store.themeMode == entry.$1
                                              ? (p.isDark
                                                    ? const Color(0xFF121212)
                                                    : Colors.white)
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
                    ] else if (step == 1) ...[
                      Text(
                        tr('Set Monthly Budget', 'Atur Budget Bulanan'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          'Step 2 of 3 · Set your spending limit and alert percentages.',
                          'Langkah 2 dari 3 · Tentukan batas pengeluaran & persentase peringatan.',
                        ),
                        style: GoogleFonts.instrumentSans(
                          fontSize: 12,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: budgetCtrl,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.sourceCodePro(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          hintText: tr(
                            'Enter your monthly budget',
                            'Masukkan nominal budget bulananmu',
                          ),
                          filled: true,
                          fillColor: p.nestedBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: CashFlowStore.availableAlertThresholds.map((
                          pct,
                        ) {
                          final enabled = store.alertThresholds.contains(pct);
                          return InkWell(
                            onTap: () => store.toggleAlertThreshold(pct),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: enabled ? p.accentSoftBg : p.nestedBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: enabled ? p.accent : p.border,
                                ),
                              ),
                              child: Text(
                                '${enabled ? '✓ ' : ''}$pct%',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: enabled ? p.accent : p.textSecondary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ] else ...[
                      Center(
                        child: PinotIconBadge(
                          icon: PinotVectorIcon.qrisScan,
                          iconColor: p.accent,
                          backgroundColor: p.accentSoftBg,
                          boxSize: 56,
                          iconSize: 26,
                          radius: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          tr("You're All Set!", 'Semua Siap Digunakan!'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: Text(
                          tr(
                            'Try scanning your first QRIS receipt or start tracking manually right away.',
                            'Coba scan struk QRIS pertamamu atau langsung mulai mencatat transaksi.',
                          ),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),
                    Row(
                      children: [
                        if (step > 0) ...[
                          OutlinedButton(
                            onPressed: () => setSheetState(() => step--),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.textPrimary,
                              side: BorderSide(color: p.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: Text(tr('Back', 'Kembali')),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (step == 1) {
                                final parsed =
                                    int.tryParse(
                                      budgetCtrl.text.replaceAll(
                                        RegExp(r'[^0-9]'),
                                        '',
                                      ),
                                    ) ??
                                    0;
                                if (parsed > 0) {
                                  store.setMonthlyBudget(parsed);
                                }
                              }
                              if (step < 2) {
                                setSheetState(() => step++);
                              } else {
                                store.markOnboardingCompleted();
                                Navigator.pop(ctx);
                                showQrisScannerSheet(context, store: store);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p.accent,
                              foregroundColor: p.isDark
                                  ? const Color(0xFF121212)
                                  : Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: Text(
                              step < 2
                                  ? tr('Next →', 'Lanjut →')
                                  : tr('Try Scan QRIS', 'Coba Scan Struk'),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (step == 2) ...[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () {
                              store.markOnboardingCompleted();
                              Navigator.pop(ctx);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.textPrimary,
                              side: BorderSide(color: p.border),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: Text(
                              tr('Start', 'Mulai'),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

/// Shown automatically to returning members once a new calendar month begins,
/// letting them choose either the same budget as last month or a custom amount.
Future<void> showNewMonthBudgetSheet(
  BuildContext context, {
  required CashFlowStore store,
}) async {
  bool useCustom = false;
  final customCtrl = TextEditingController();
  final now = DateTime.now();
  final monthName = AppLocale.instance.monthYear(now.year, now.month);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final p = PinotPalette.of(ctx);
          final inset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 14, 20, inset + 24),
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
                Text(
                  tr(
                    'New Month · $monthName Budget',
                    'Bulan Baru · Budget $monthName',
                  ),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    'Would you like to keep last month\'s budget or set a custom amount for $monthName?',
                    'Mau pakai budget yang sama seperti bulan lalu atau atur nominal baru untuk $monthName?',
                  ),
                  style: GoogleFonts.instrumentSans(
                    fontSize: 12,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),

                // Option 1: Keep same as last month
                InkWell(
                  onTap: () => setSheetState(() => useCustom = false),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: !useCustom ? p.accentSoftBg : p.nestedBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: !useCustom ? p.accent : p.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          !useCustom
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: !useCustom ? p.accent : p.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(
                                  'Same as last month',
                                  'Sama seperti bulan lalu',
                                ),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                              Text(
                                formatRupiah(store.monthlyBudgetRp),
                                style: GoogleFonts.sourceCodePro(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Option 2: Custom amount
                InkWell(
                  onTap: () => setSheetState(() => useCustom = true),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: useCustom ? p.accentSoftBg : p.nestedBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: useCustom ? p.accent : p.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              useCustom
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 18,
                              color: useCustom ? p.accent : p.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              tr(
                                'Set custom budget',
                                'Atur nominal sendiri (Custom)',
                              ),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (useCustom) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: customCtrl,
                            keyboardType: TextInputType.number,
                            autofocus: true,
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                            decoration: InputDecoration(
                              prefixText: 'Rp ',
                              hintText: tr(
                                'Enter budget for $monthName',
                                'Masukkan budget $monthName',
                              ),
                              filled: true,
                              fillColor: p.cardBg,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      if (useCustom) {
                        final parsed = int.tryParse(
                          customCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                        );
                        if (parsed == null || parsed <= 0) return;
                        store.confirmMonthlyBudgetForCurrentMonth(
                          customLimitRp: parsed,
                        );
                      } else {
                        store.confirmMonthlyBudgetForCurrentMonth();
                      }
                      Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.isDark
                          ? const Color(0xFF121212)
                          : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      tr('Confirm Budget', 'Konfirmasi Budget'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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
