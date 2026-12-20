import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/core/theme/relay_scroll.dart';

/// Horizontal rows with a mouse (Windows, 2026-12-08: Live TV's category
/// chips could not be scrolled past the window's edge). Proves the gesture
/// rules in the test binding; whether a real mouse and wheel feel right is a
/// check on the device (MANUAL_TESTING.md 6e).
void main() {
  Future<ScrollController> pump(WidgetTester tester, {bool wheel = true}) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final row = ListView(
      controller: controller,
      scrollDirection: Axis.horizontal,
      children: [
        for (var i = 0; i < 30; i++)
          SizedBox(width: 100, child: Text('Chip $i')),
      ],
    );
    await tester.pumpWidget(MaterialApp(
      scrollBehavior: const RelayScrollBehavior(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,
            height: 46,
            child: wheel
                ? RelayHorizontalWheel(controller: controller, child: row)
                : row,
          ),
        ),
      ),
    ));
    return controller;
  }

  testWidgets('a mouse can drag a horizontal row', (tester) async {
    final controller = await pump(tester, wheel: false);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-300, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(200));
  });

  testWidgets('a vertical wheel moves the row, and stops at its ends',
      (tester) async {
    final controller = await pump(tester);
    final at = tester.getCenter(find.byType(ListView));
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(at));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
    await tester.pump();
    expect(controller.offset, 120);
    // Up past the start stays at the start.
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -500)));
    await tester.pump();
    expect(controller.offset, 0);
  });
}
