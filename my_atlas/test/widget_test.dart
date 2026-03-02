// test/widget_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:my_atlas/main.dart'; // <--- Asigură-te că numele pachetului e corect!

void main() {
  testWidgets('App starts smoke test', (WidgetTester tester) async {
    // 1. Construiește aplicația (La fel ca la pornire)
    await tester.pumpWidget(const AtlasApp());

    // 2. Așteaptă să se termine animațiile
    await tester.pumpAndSettle();

    // 3. Verifică pur și simplu dacă widget-ul principal există
    // (Asta ne confirmă că nu a crăpat la pornire)
    expect(find.byType(AtlasApp), findsOneWidget);
  });
}