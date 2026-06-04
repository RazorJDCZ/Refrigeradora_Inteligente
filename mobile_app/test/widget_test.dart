import 'package:flutter_test/flutter_test.dart';
import 'package:refrigeradora_mobile/main.dart';

void main() {
  testWidgets('shows institutional auth shell', (WidgetTester tester) async {
    await tester.pumpWidget(const RefrigeradoraApp());
    await tester.pump();

    expect(find.text('Iniciar sesion'), findsOneWidget);
    expect(find.text('Refrigeradora inteligente USFQ'), findsOneWidget);
  });
}
