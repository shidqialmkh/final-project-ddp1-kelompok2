import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
          border: const Border(top: BorderSide(color: PinotColors.cardBorder)),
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
                color: selected ? PinotColors.primary : PinotColors.slateText,
              );
            }),
          ),
          child: NavigationBar(
            height: 68,
            elevation: 0,
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: PinotIcon(
                  PinotVectorIcon.home,
                  size: 20,
                  color: PinotColors.slateText,
                ),
                selectedIcon: PinotIcon(
                  PinotVectorIcon.home,
                  size: 20,
                  color: PinotColors.primary,
                ),
                label: 'Home',
              ),
              NavigationDestination(
                icon: PinotIcon(
                  PinotVectorIcon.cashFlow,
                  size: 20,
                  color: PinotColors.slateText,
                ),
                selectedIcon: PinotIcon(
                  PinotVectorIcon.cashFlow,
                  size: 20,
                  color: PinotColors.primary,
                ),
                label: 'Cash Flow',
              ),
              NavigationDestination(
                icon: PinotIcon(
                  PinotVectorIcon.settings,
                  size: 20,
                  color: PinotColors.slateText,
                ),
                selectedIcon: PinotIcon(
                  PinotVectorIcon.settings,
                  size: 20,
                  color: PinotColors.primary,
                ),
                label: 'Setting',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Temporary Setting slot reserved for Edzar's `setting` branch.
class _SettingPlaceholderView extends StatelessWidget {
  final CashFlowStore store;

  const _SettingPlaceholderView({required this.store});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const PinotLogo(size: 36),
                const SizedBox(width: 10),
                Text(
                  'Setting',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: PinotColors.darkNavy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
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
                    'Setting module slot (assigned to Edzar)',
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
                            'Back to Welcome / Sign Out',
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
