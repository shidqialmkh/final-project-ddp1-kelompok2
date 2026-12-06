import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinot_app/settings_information_page.dart';

void main() {
  testWidgets('Help & FAQ explains budget and transaction reminders', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HelpFaqPage()));
    await tester.pumpAndSettle();

    expect(find.text('Help & FAQ'), findsOneWidget);
    expect(find.text('How do budget alerts work?'), findsOneWidget);
    expect(find.text('What does Transaction Reminders do?'), findsOneWidget);
  });

  testWidgets('About PINOT shows its identity, tagline, and version', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutPinotPage()));
    await tester.pumpAndSettle();

    expect(find.text('About PINOT'), findsOneWidget);
    expect(find.text('PINOT'), findsOneWidget);
    expect(find.text('Spend Smart. Stay in Control.'), findsOneWidget);
    expect(find.text('Version 1.0.0'), findsOneWidget);
  });
}
