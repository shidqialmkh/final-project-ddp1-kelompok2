import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';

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
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PINOT Expense Tracker',
      scrollBehavior: const PinotScrollBehavior(),
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          secondary: secondary,
        ),
      ),
      home: const WelcomePage(),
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
    return Scaffold(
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
                      color: darkNavy,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: lightBlue,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'QRIS Ready',
                      style: GoogleFonts.instrumentSans(
                        color: secondary,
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
                  gradient: const LinearGradient(
                    colors: [primary, secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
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
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            color: Colors.white,
                            size: 15,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Auto QRIS Scan',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: lightBlue,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: const Icon(
                                  Icons.local_cafe_rounded,
                                  color: primary,
                                ),
                              ),
                              const SizedBox(width: 10),

                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kopi Kenangan',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: darkNavy,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'QRIS · Today, 09:42',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFF6F778E),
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
                                  color: darkNavy,
                                ),
                              ),
                            ],
                          ),

                          const Divider(height: 22),

                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFC5FFC9),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      size: 12,
                                      color: Color(0xFF16803C),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Logged to Dining',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFF166534),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const Spacer(),

                              const Text(
                                'No manual entry',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF6F778E),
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
                'SMART PERSONAL EXPENSE TRACKER',
                style: GoogleFonts.plusJakartaSans(
                  color: primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                'Spend Smart.\nStay in Control.',
                style: GoogleFonts.plusJakartaSans(
                  color: darkNavy,
                  fontSize: 32,
                  height: 1.18,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Import your QRIS payment receipts in one tap. '
                'PINOT reads merchants, amounts, and categories '
                'automatically so your budget stays effortlessly up to date.',
                style: GoogleFonts.instrumentSans(
                  color: const Color(0xFF6F778E),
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
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Get Started  →',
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
                        color: const Color(0xFF6F778E),
                        fontSize: 12,
                      ),
                      children: const [
                        TextSpan(text: 'Already tracking with PINOT? '),
                        TextSpan(
                          text: 'Sign In',
                          style: TextStyle(
                            color: primary,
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
  }
}
