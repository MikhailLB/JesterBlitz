import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jester_blitz/payload/runtime_mode.dart';

void main() {
  group('RuntimeMode codec', () {
    test('round-trips known tokens', () {
      for (final mode in RuntimeMode.values) {
        expect(RuntimeModeCodec.fromToken(mode.toToken()), equals(mode));
      }
    });

    test('falls back to unsettled for unknown tokens', () {
      expect(RuntimeModeCodec.fromToken(null), RuntimeMode.unsettled);
      expect(RuntimeModeCodec.fromToken('garbage'), RuntimeMode.unsettled);
    });
  });

  // Sanity smoke — ensures the Flutter binding works in this project.
  testWidgets('MaterialApp can host an empty Scaffold', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
    );
    expect(find.byType(Scaffold), findsOneWidget);
  });
}
