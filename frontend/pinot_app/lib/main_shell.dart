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
  final CashFlowStore _store = CashFlowStore.instance;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) {
        final pages = <Widget>[
          HomePage(
            store: _store,
            onOpenCashFlow: () => setState(() => _currentIndex = 1),
          ),
          CashFlowPage(store: _store),
          _SettingPlaceholderView(store: _store),
        ];

        return Scaffold(
          backgroundColor: PinotColors.background,
          body: IndexedStack(index: _currentIndex, children: pages),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(
                top: BorderSide(color: PinotColors.cardBorder),
              ),
              boxShadow: [
                BoxShadow(
                  color: PinotColors.darkNavy.withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                backgroundColor: Colors.white,
                indicatorColor: PinotColors.lightBlue,
                labelTextStyle: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? PinotColors.primary
                        : PinotColors.slateText,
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
                    color: PinotColors.darkNavy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Language Preference Card (ID / EN)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: PinotColors.cardBorder),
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
                          color: PinotColors.lightBlue,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.translate_rounded,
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
                              tr('App Language', 'Bahasa Aplikasi'),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: PinotColors.darkNavy,
                              ),
                            ),
                            Text(
                              tr(
                                'Switch all screens between English and Indonesian',
                                'Ubah seluruh tampilan antara Bahasa Indonesia dan Inggris',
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
                      color: const Color(0xFFF1F5F9),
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
                                    ? PinotColors.primary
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
                                        ? Colors.white
                                        : PinotColors.slateText,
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
                                    ? PinotColors.primary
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
                                        ? Colors.white
                                        : PinotColors.slateText,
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
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: PinotColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store.userName,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: PinotColors.darkNavy,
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
                      color: PinotColors.slateText,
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
  }
}
