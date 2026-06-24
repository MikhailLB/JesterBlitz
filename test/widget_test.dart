import 'package:flutter_test/flutter_test.dart';

import 'package:jester_blitz/main.dart';

void main() {
  testWidgets('App boots into the loading screen', (WidgetTester tester) async {
    await tester.pumpWidget(const JesterBlitzApp());
    // The loading screen shows the "Loading" label.
    expect(find.text('Loading'), findsOneWidget);
  });
}
