import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_ghost_x/main.dart';

void main() {
  testWidgets('shows the FREE GHOST X analyzer home screen', (tester) async {
    await tester.pumpWidget(const GhostApp());

    expect(find.text('FREE GHOST X  //  v2.0'), findsOneWidget);
    expect(find.text('DEX DEEP SCANNER'), findsOneWidget);
    expect(find.text('اختيار ملف APK'), findsOneWidget);
  });
}
