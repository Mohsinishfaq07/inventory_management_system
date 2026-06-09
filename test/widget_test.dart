import 'package:flutter_test/flutter_test.dart';

import 'package:ims/main.dart';

void main() {
  testWidgets('Inventory app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const InventoryApp());

    expect(find.text('IT Asset Inventory'), findsOneWidget);
    expect(find.text('Professional inventory management for your team'), findsOneWidget);
  });
}
