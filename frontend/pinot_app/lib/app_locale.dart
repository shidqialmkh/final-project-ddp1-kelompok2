import 'package:flutter/foundation.dart';

enum PinotLanguage { en, id }

/// Global reactive language controller supporting English (`en`) and
/// Bahasa Indonesia (`id`) across all PINOT screens and bottom sheets.
class AppLocale extends ChangeNotifier {
  AppLocale._internal();

  static final AppLocale instance = AppLocale._internal();

  PinotLanguage _language = PinotLanguage.en;

  PinotLanguage get language => _language;
  bool get isIndonesian => _language == PinotLanguage.id;
  bool get isEnglish => _language == PinotLanguage.en;
  String get code => isIndonesian ? 'ID' : 'EN';

  void setLanguage(PinotLanguage lang) {
    if (_language == lang) return;
    _language = lang;
    notifyListeners();
  }

  void toggleLanguage() {
    setLanguage(isIndonesian ? PinotLanguage.en : PinotLanguage.id);
  }

  String t(String en, String id) => isIndonesian ? id : en;

  String monthShort(int month) {
    const enMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const idMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final idx = (month - 1).clamp(0, 11);
    return isIndonesian ? idMonths[idx] : enMonths[idx];
  }

  String monthYear(int year, int month) => '${monthShort(month)} $year';

  String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    return '$day ${monthShort(date.month)} ${date.year}';
  }

  String healthGradeLabel(String grade) {
    if (!isIndonesian) return grade;
    return switch (grade.toLowerCase()) {
      'excellent' => 'Sangat Baik',
      'healthy' => 'Sehat',
      'watchlist' => 'Perlu Perhatian',
      'critical' => 'Kritis',
      _ => grade,
    };
  }

  String paymentMethodLabel(String method) {
    if (!isIndonesian) return method;
    return switch (method) {
      'Bank Transfer' => 'Transfer Bank',
      'Cash' => 'Tunai',
      _ => method,
    };
  }

  String categoryLabel(String categoryId, String fallbackName) {
    if (!isIndonesian) return fallbackName;
    return switch (categoryId) {
      'dining' => 'Makan & Minum',
      'transport' => 'Transportasi',
      'shopping' => 'Belanja',
      'bills' => 'Tagihan & Utilitas',
      'entertainment' => 'Gaya Hidup',
      'transfer' => 'Transfer & Lainnya',
      'allowance' => 'Uang Saku / Gaji',
      'freelance' => 'Freelance & Bonus',
      _ => fallbackName,
    };
  }
}

/// Shorthand localization helper used throughout PINOT UI widgets.
String tr(String en, String id) => AppLocale.instance.t(en, id);
