import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:learning_app/main.dart';

void main() {
  testWidgets('App launches and shows BottomNavigationBar',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: ImmersionApp()));
    await tester.pump();
    expect(find.byType(BottomNavigationBar), findsOneWidget);
  });
}
