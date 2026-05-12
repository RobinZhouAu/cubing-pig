import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cubing_pig/main.dart';

void main() {
  testWidgets('app renders Cubing Pig shell', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(initialRound: 1));
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
