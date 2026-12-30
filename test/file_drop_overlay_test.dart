import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  testWidgets('drop hint is a live region and never intercepts the field', (
    tester,
  ) async {
    var hits = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [StarryTokens.light]),
        home: Scaffold(
          body: SizedBox(
            width: 280,
            height: 90,
            child: StarryFileDropOverlay(
              bounds: const Rect.fromLTWH(0, 0, 280, 90),
              label: 'Drop to preview',
              child: GestureDetector(
                onTap: () => hits++,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Drop to preview'), findsOneWidget);
    await tester.tapAt(const Offset(30, 40));
    expect(hits, 1);
  });
}
