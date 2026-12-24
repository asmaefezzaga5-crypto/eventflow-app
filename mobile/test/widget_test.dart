import 'package:eventflow_mobile/features/auth/presentation/chargement_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ChargementScreen affiche le titre EventFlow', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: ChargementScreen()));

    expect(find.text('EventFlow'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
