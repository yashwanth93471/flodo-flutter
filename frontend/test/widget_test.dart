import 'package:flutter_test/flutter_test.dart';

import 'package:flodo/main.dart';

void main() {
  testWidgets('App renders without errors', (WidgetTester tester) async {
    await tester.pumpWidget(const FlodoApp());
    // Verify the app shell renders.
    expect(find.textContaining('Flodo'), findsOneWidget);
  });
}
