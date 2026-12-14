// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_app/screens/auth/auth_screens.dart';

void main() {
  testWidgets('Welcome screen presents sign-in and guest entry',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthWelcomeScreen()));

    expect(find.text('A table, a feast,\nyour kind of night.'), findsOneWidget);
    expect(find.text('Continue with phone or email'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);
  });
}
