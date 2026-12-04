import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pinot_app/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('PINOT welcome screen renders branding and CTA', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PinotApp());

    expect(find.text('PINOT'), findsOneWidget);
    expect(find.text('QRIS Ready'), findsOneWidget);
    expect(find.text('Get Started  →'), findsOneWidget);
  });
}
