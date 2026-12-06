import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_locale.dart';
import 'cashflow_store.dart';
import 'pinot_logo.dart';

class HelpFaqPage extends StatelessWidget {
  const HelpFaqPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) {
        final p = PinotPalette.of(context);
        return _InformationScaffold(
          title: tr('Help & FAQ', 'Bantuan & FAQ'),
          children: [
            _FaqItem(
              question: tr(
                'How do I record a transaction?',
                'Bagaimana cara mencatat transaksi?',
              ),
              answer: tr(
                'Open Cash Flow from the bottom navigation, tap the add button, then enter the amount, category, and date. You can also use the receipt scanner when available.',
                'Buka Arus Kas dari navigasi bawah, tekan tombol tambah, lalu isi jumlah, kategori, dan tanggal. Kamu juga dapat menggunakan pemindai struk jika tersedia.',
              ),
              palette: p,
            ),
            _FaqItem(
              question: tr(
                'How do budget alerts work?',
                'Bagaimana cara kerja peringatan budget?',
              ),
              answer: tr(
                'Enable Budget Alerts in Settings and choose the spending thresholds you want. PINOT alerts you as monthly spending crosses an enabled threshold.',
                'Aktifkan Peringatan Budget di Pengaturan dan pilih batas pengeluaran. PINOT memberi tahu saat pengeluaran bulanan melewati batas yang aktif.',
              ),
              palette: p,
            ),
            _FaqItem(
              question: tr(
                'What does Transaction Reminders do?',
                'Apa fungsi Pengingat Transaksi?',
              ),
              answer: tr(
                'When enabled, a reminder appears on Home if no transaction has been recorded today. It is an in-app reminder and does not send background notifications.',
                'Jika diaktifkan, pengingat muncul di Beranda jika belum ada transaksi yang dicatat hari ini. Pengingat hanya tampil di aplikasi dan tidak mengirim notifikasi saat aplikasi tertutup.',
              ),
              palette: p,
            ),
            _FaqItem(
              question: tr(
                'How do I change my profile, theme, or language?',
                'Bagaimana cara mengubah profil, tema, atau bahasa?',
              ),
              answer: tr(
                'Use Edit Profile in Settings to update your name or email. The Appearance and App Language controls in Settings change the theme and language across PINOT.',
                'Gunakan Edit Profil di Pengaturan untuk mengubah nama atau email. Kontrol Tampilan dan Bahasa Aplikasi di Pengaturan mengubah tema dan bahasa PINOT.',
              ),
              palette: p,
            ),
          ],
        );
      },
    );
  }
}

class AboutPinotPage extends StatelessWidget {
  const AboutPinotPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) {
        final p = PinotPalette.of(context);
        return _InformationScaffold(
          title: tr('About PINOT', 'Tentang PINOT'),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: p.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  const PinotLogo(size: 56),
                  const SizedBox(height: 12),
                  Text(
                    'PINOT',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Spend Smart. Stay in Control.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 13,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr('Version 1.0.0', 'Versi 1.0.0'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr(
                      'PINOT is a personal finance app for recording income and expenses, tracking monthly budgets, and understanding cash flow.',
                      'PINOT adalah aplikasi keuangan pribadi untuk mencatat pemasukan dan pengeluaran, memantau budget bulanan, dan memahami arus kas.',
                    ),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 13,
                      height: 1.5,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InformationScaffold extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _InformationScaffold({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    return Scaffold(
      backgroundColor: p.scaffoldBg,
      appBar: AppBar(
        backgroundColor: p.scaffoldBg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        title: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _FaqItem extends StatelessWidget {
  final String question;
  final String answer;
  final PinotPalette palette;

  const _FaqItem({
    required this.question,
    required this.answer,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            answer,
            style: GoogleFonts.instrumentSans(
              fontSize: 12,
              height: 1.45,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
