import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:telekompass_mobile/screens/auth/login_screen.dart';

void main() {
  testWidgets('login screen renders form fields and actions', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );

    expect(find.text('Telekompass\'a Hoş Geldiniz'), findsOneWidget);
    expect(find.text('E-posta'), findsOneWidget);
    expect(find.text('Giriş Yap'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
  });
}
