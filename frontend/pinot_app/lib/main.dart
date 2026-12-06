import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_logo.dart';
import 'pinot_motion.dart';
import 'login_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  runApp(const PinotApp());
}

// ==========================================
// PINOT DESIGN SYSTEM - COLOR TOKENS
// ==========================================

const Color primary = Color(0xFF2563EB);
const Color secondary = Color(0xFF0060AC);
const Color background = Color(0xFFF8FAFC);
const Color darkNavy = Color(0xFF0F172A);
const Color lightBlue = Color(0xFFE0F2FE);
const Color outline = Color(0xFFBEC6E0);
const Color secondaryBlue = Color(0xFF60A5FA);

// ==========================================
// MAIN APP
// ==========================================

class PinotScrollBehavior extends MaterialScrollBehavior {
  const PinotScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}

class PinotApp extends StatelessWidget {
  const PinotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: CashFlowStore.instance.themeModeListenable,
      builder: (context, activeThemeMode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'PINOT Expense Tracker',
          scrollBehavior: const PinotScrollBehavior(),
          themeMode: activeThemeMode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: PinotPalette.light.scaffoldBg,
            cardColor: PinotPalette.light.cardBg,
            colorScheme: ColorScheme.fromSeed(
              seedColor: primary,
              primary: primary,
              secondary: secondary,
              brightness: Brightness.light,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: PinotPalette.dark.scaffoldBg,
            cardColor: PinotPalette.dark.cardBg,
            dialogTheme: DialogThemeData(
              backgroundColor: PinotPalette.dark.modalBg,
            ),
            colorScheme: ColorScheme.dark(
              primary: PinotPalette.dark.accent,
              secondary: const Color(0xFF7DD3FC),
              surface: PinotPalette.dark.cardBg,
              onSurface: PinotPalette.dark.textPrimary,
              outline: PinotPalette.dark.border,
            ),
          ),
          home: const WelcomePage(),
        );
      },
    );
  }
}

// ==========================================
// PINOT LOGO
// ==========================================

// ==========================================
// WELCOME / LANDING PAGE
// ==========================================

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) {
        final p = PinotPalette.of(context);
        final isDark = p.isDark;

        return Scaffold(
          backgroundColor: p.scaffoldBg,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, viewport) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: viewport.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                  // HEADER
                  Row(
                    children: [
                      const PinotLogo(size: 38),
                      const SizedBox(width: 10),
                      Text(
                        'PINOT',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          final store = CashFlowStore.instance;
                          store.playSound('tap');
                          store.setThemeMode(
                            isDark ? ThemeMode.light : ThemeMode.dark,
                          );
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: p.cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: p.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                transitionBuilder: (child, anim) =>
                                    RotationTransition(
                                      turns: Tween(
                                        begin: 0.75,
                                        end: 1.0,
                                      ).animate(anim),
                                      child: FadeTransition(
                                        opacity: anim,
                                        child: child,
                                      ),
                                    ),
                                child: Icon(
                                  isDark
                                      ? Icons.dark_mode_rounded
                                      : Icons.light_mode_rounded,
                                  key: ValueKey<bool>(isDark),
                                  size: 14,
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : const Color(0xFFF59E0B),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isDark
                                    ? tr('Dark', 'Gelap')
                                    : tr('Light', 'Terang'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          CashFlowStore.instance.playSound('tap');
                          AppLocale.instance.toggleLanguage();
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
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
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: p.accentSoftBg,
                          borderRadius: BorderRadius.circular(20),
                          border: isDark ? Border.all(color: p.border) : null,
                        ),
                        child: Text(
                          tr('QRIS Ready', 'Siap QRIS'),
                          style: GoogleFonts.instrumentSans(
                            color: p.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

              const Spacer(),

              // FINOTE-STYLE FLOATING SHOWCASE CARD
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Main minimalist elevated showcase card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      decoration: BoxDecoration(
                        color: p.cardBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: p.border),
                        boxShadow: [
                          BoxShadow(
                            color: (isDark ? Colors.black : darkNavy)
                                .withValues(alpha: isDark ? 0.35 : 0.08),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Subtle top window chrome
                          Row(
                            children: [
                              for (int i = 0; i < 3; i++) ...[
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: p.border,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                              ],
                              const Spacer(),
                              Icon(
                                Icons.verified_user_outlined,
                                size: 11,
                                color: p.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'PINOT · SMART LEDGER',
                                style: GoogleFonts.sourceCodePro(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.9,
                                  color: p.textSecondary,
                                ),
                              ),
                              const Spacer(),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr('TOTAL BALANCE', 'TOTAL SALDO'),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.1,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Rp 15.450.000',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.5,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: p.nestedBg,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: p.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.trending_up_rounded,
                                      size: 12,
                                      color: p.income,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '+12.5%',
                                      style: GoogleFonts.sourceCodePro(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Mini Cash In / Cash Out Bento Row
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: p.nestedBg,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(color: p.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('CASH IN', 'MASUK'),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.9,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Rp 8.500.000',
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 12,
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
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: p.nestedBg,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(color: p.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('CASH OUT', 'KELUAR'),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.9,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Rp 3.200.000',
                                        style: GoogleFonts.sourceCodePro(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Clean transaction preview row
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: p.nestedBg,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: p.cardBg,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(color: p.border),
                                  ),
                                  child: Icon(
                                    Icons.local_cafe_rounded,
                                    size: 15,
                                    color: p.accent,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Kopi Kenangan',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'QRIS · Auto-logged',
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 9.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '-Rp 38.000',
                                  style: GoogleFonts.sourceCodePro(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                    // Floating Pill 1 (Top-Left, gentle bobbing)
                    Positioned(
                      top: -16,
                      left: -6,
                      child: PinotFloatingLevitation(
                        amplitude: 4.0,
                        duration: const Duration(milliseconds: 3800),
                        phaseOffset: 0.0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: p.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.border),
                            boxShadow: [
                              BoxShadow(
                                color: (isDark ? Colors.black : darkNavy)
                                    .withValues(alpha: isDark ? 0.42 : 0.10),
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
                                  color: p.nestedBg,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.south_west_rounded,
                                  size: 12,
                                  color: p.income,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    tr('INCOME RECEIVED', 'PEMASUKAN'),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 7.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    '+Rp 8.500.000',
                                    style: GoogleFonts.sourceCodePro(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Floating Pill 2 (Bottom-Right, out-of-phase bobbing)
                    Positioned(
                      bottom: -14,
                      right: -4,
                      child: PinotFloatingLevitation(
                        amplitude: 4.5,
                        duration: const Duration(milliseconds: 4200),
                        phaseOffset: 2.3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: p.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.border),
                            boxShadow: [
                              BoxShadow(
                                color: (isDark ? Colors.black : darkNavy)
                                    .withValues(alpha: isDark ? 0.42 : 0.10),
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
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    tr(
                                      'Budget on track 84%',
                                      'Budget aman 84%',
                                    ),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 27),

              // HERO CONTENT
              Text(
                tr(
                  'SMART PERSONAL EXPENSE TRACKER',
                  'PENCATAT KEUANGAN PRIBADI',
                ),
                style: GoogleFonts.plusJakartaSans(
                  color: p.accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                tr(
                  'Spend Smart.\nStay in Control.',
                  'Belanja Cerdas.\nTetap Terkendali.',
                ),
                style: GoogleFonts.plusJakartaSans(
                  color: p.textPrimary,
                  fontSize: 32,
                  height: 1.18,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                tr(
                  'Import your QRIS payment receipts in one tap. '
                      'PINOT reads merchants, amounts, and categories '
                      'so you can review and keep your budget up to date.',
                  'Unggah struk QRIS atau bukti transfer dalam satu ketukan. '
                      'PINOT membaca merchant, nominal, dan kategori agar '
                      'kamu bisa meninjau dan menjaga budget tetap terkendali.',
                ),
                style: GoogleFonts.instrumentSans(
                  color: p.textSecondary,
                  fontSize: 14,
                  height: 1.55,
                  fontWeight: FontWeight.w400,
                ),
              ),

              const Spacer(),

              // GET STARTED BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const RegisterPage(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: isDark
                        ? const Color(0xFF121212)
                        : Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    tr('Get Started  →', 'Mulai Sekarang  →'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // SIGN IN
              Center(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const LoginPage(),
                      ),
                    );
                  },
                  child: RichText(
                    text: TextSpan(
                      style: GoogleFonts.instrumentSans(
                        color: p.textSecondary,
                        fontSize: 12,
                      ),
                      children: [
                        TextSpan(
                          text: tr(
                            'Already tracking with PINOT? ',
                            'Sudah punya akun PINOT? ',
                          ),
                        ),
                        TextSpan(
                          text: tr('Sign In', 'Masuk'),
                          style: TextStyle(
                            color: p.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
                    ),
                  ),
                );
              },
            ),
      ),
        );
      },
    );
  }
}
