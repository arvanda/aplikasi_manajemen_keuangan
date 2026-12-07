import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Smoke test renders MaterialApp', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Pencatat Keuangan Pribadi')),
        ),
      ),
    );

    expect(find.text('Pencatat Keuangan Pribadi'), findsOneWidget);
  });
}