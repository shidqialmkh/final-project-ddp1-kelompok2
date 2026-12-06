import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_logo.dart';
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
    return ListenableBuilder(
      listenable: CashFlowStore.instance,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'PINOT Expense Tracker',
          scrollBehavior: const PinotScrollBehavior(),
          themeMode: CashFlowStore.instance.themeMode,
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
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
                        onTap: AppLocale.instance.toggleLanguage,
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

              // QRIS PREVIEW CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF1F3554), Color(0xFF17273E)]
                        : const [primary, secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: isDark
                      ? Border.all(color: const Color(0xFF2D476E))
                      : null,
                  boxShadow: isDark
                      ? const []
                      : [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.18),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: isDark ? 0.10 : 0.18,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            color: isDark
                                ? const Color(0xFFE0E0E0)
                                : Colors.white,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Auto QRIS Scan',
                            style: TextStyle(
                              color: isDark
                                  ? const Color(0xFFE0E0E0)
                                  : Colors.white,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: p.cardBg,
                        borderRadius: BorderRadius.circular(15),
                        border: isDark ? Border.all(color: p.border) : null,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: p.accentSoftBg,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  Icons.local_cafe_rounded,
                                  color: p.accent,
                                ),
                              ),
                              const SizedBox(width: 10),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kopi Kenangan',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'QRIS · Today, 09:42',
                                      style: TextStyle(
                                        fontSize: 10,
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

                          Divider(height: 22, color: p.border),

                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: p.incomeSoftBg,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      size: 12,
                                      color: p.income,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Logged to Dining',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isDark
                                            ? p.income
                                            : const Color(0xFF166534),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const Spacer(),

                              Text(
                                'No manual entry',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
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
        );
      },
    );
  }
}
