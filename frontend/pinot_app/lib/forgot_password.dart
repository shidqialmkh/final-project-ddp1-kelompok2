import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_logo.dart';

class ForgotPasswordPage extends StatelessWidget {
  const ForgotPasswordPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) {
        final p = PinotPalette.of(context);
        return Scaffold(
          backgroundColor: p.scaffoldBg,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 15),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Center(
                      child: Column(
                        children: [
                          const PinotLogo(size: 52),
                          const SizedBox(height: 12),
                          Text(
                            'PINOT',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                    Text(
                      tr('Password Recovery', 'Pemulihan Kata Sandi'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: p.warningSoftBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: p.warning.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 20,
                            color: p.isDark
                                ? p.warning
                                : PinotColors.warningDark,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(
                                    'Self-service password recovery is not available yet.',
                                    'Pemulihan kata sandi mandiri belum tersedia.',
                                  ),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  tr(
                                    'This local build of PINOT stores accounts in SQLite without an email delivery service, so reset emails and recovery codes are disabled during normal use.',
                                    'Versi lokal PINOT menyimpan akun di SQLite tanpa layanan pengiriman email, sehingga email reset maupun kode pemulihan tidak aktif pada penggunaan normal.',
                                  ),
                                  style: GoogleFonts.instrumentSans(
                                    fontSize: 12.5,
                                    height: 1.5,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: p.cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('What you can do:', 'Yang dapat dilakukan:'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _BulletRow(
                            text: tr(
                              'Return to Sign In if you remember your registered email and password.',
                              'Kembali ke halaman Masuk jika kamu mengingat email dan kata sandi yang terdaftar.',
                            ),
                            color: p.textSecondary,
                          ),
                          const SizedBox(height: 8),
                          _BulletRow(
                            text: tr(
                              'Create a new local account from the registration page if you are running a demo or test.',
                              'Buat akun lokal baru dari halaman pendaftaran jika sedang melakukan demo atau pengujian.',
                            ),
                            color: p.textSecondary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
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
                          tr('Back to Sign In', 'Kembali ke Halaman Masuk'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BulletRow extends StatelessWidget {
  final String text;
  final Color color;

  const _BulletRow({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.instrumentSans(
              fontSize: 12.5,
              height: 1.45,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
