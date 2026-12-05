import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cash_flow_page.dart';
import 'cashflow_store.dart';
import 'home_page.dart';
import 'pinot_icons.dart';
import 'pinot_logo.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;

  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex;
  String? _cashFlowCategoryFilter;
  final CashFlowStore _store = CashFlowStore.instance;
  OverlayEntry? _alertOverlayEntry;
  Timer? _alertOverlayTimer;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _store.addListener(_onStoreChanged);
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
    _store.playSound(isOver || alert.thresholdPercent >= 90 ? 'critical' : 'warning');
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
            builder: (context, dy, child) => Transform.translate(
              offset: Offset(0, dy),
              child: child,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: PinotColors.darkNavy,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withValues(alpha: 0.7), width: 1.2),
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppLocale.instance, _store]),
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
          body: IndexedStack(index: _currentIndex, children: pages),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: p.cardBg,
              border: Border(top: BorderSide(color: p.border)),
              boxShadow: p.isDark
                  ? const []
                  : [
                      BoxShadow(
                        color: PinotColors.darkNavy.withValues(alpha: 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, -4),
                      ),
                    ],
            ),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                backgroundColor: p.cardBg,
                indicatorColor: p.accentSoftBg,
                labelTextStyle: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? p.accent : p.textSecondary,
                  );
                }),
              ),
              child: NavigationBar(
                height: 68,
                elevation: 0,
                selectedIndex: _currentIndex,
                onDestinationSelected: (idx) =>
                    setState(() => _currentIndex = idx),
                destinations: [
                  NavigationDestination(
                    icon: const PinotIcon(
                      PinotVectorIcon.home,
                      size: 20,
                      color: PinotColors.slateText,
                    ),
                    selectedIcon: const PinotIcon(
                      PinotVectorIcon.home,
                      size: 20,
                      color: PinotColors.primary,
                    ),
                    label: tr('Home', 'Beranda'),
                  ),
                  NavigationDestination(
                    icon: const PinotIcon(
                      PinotVectorIcon.cashFlow,
                      size: 20,
                      color: PinotColors.slateText,
                    ),
                    selectedIcon: const PinotIcon(
                      PinotVectorIcon.cashFlow,
                      size: 20,
                      color: PinotColors.primary,
                    ),
                    label: tr('Cash Flow', 'Arus Kas'),
                  ),
                  NavigationDestination(
                    icon: const PinotIcon(
                      PinotVectorIcon.settings,
                      size: 20,
                      color: PinotColors.slateText,
                    ),
                    selectedIcon: const PinotIcon(
                      PinotVectorIcon.settings,
                      size: 20,
                      color: PinotColors.primary,
                    ),
                    label: tr('Settings', 'Pengaturan'),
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
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(24),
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
                const SizedBox(height: 20),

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
                            onChanged: store.setSoundEnabled,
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
                            onTap: () => locale.setLanguage(PinotLanguage.id),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 10),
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
                            onTap: () => locale.setLanguage(PinotLanguage.en),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 10),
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
                    store.userName,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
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
                    child: OutlinedButton(
                      onPressed: () async {
                        await store.logoutFromPython();
                        if (!context.mounted) return;
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PinotColors.expenseRed,
                        side: const BorderSide(color: PinotColors.expenseRed),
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
              ],
            ),
          ),
        );
      },
    );
  }
}
