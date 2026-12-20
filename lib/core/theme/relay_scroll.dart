import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// How lists scroll, app-wide: any pointer may drag them, a mouse included.
///
/// Flutter's default leaves the mouse out of drag scrolling, and a mouse
/// wheel only moves a list along its own axis. So on Windows, with a mouse
/// and no touchpad, a horizontal row (Live TV's category chips, the
/// library's shelves) could not be scrolled at all: the wheel went to the
/// page and dragging did nothing. Reported on Windows, 2026-12-08, for the
/// Live TV chips. Dragging with the mouse fixes every horizontal row at once;
/// [RelayHorizontalWheel] adds the wheel where a row is small enough to want
/// it.
///
/// A drag that starts on a control still taps it: a press only becomes a
/// drag past the usual slop, as on a touch screen.
class RelayScrollBehavior extends MaterialScrollBehavior {
  const RelayScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.unknown,
  };
}

/// Lets a vertical mouse wheel scroll a horizontal row while the pointer is
/// over it, using [controller], the row's own.
///
/// **Only until the row's end**: past it the wheel goes on to the page, so a
/// strip in the middle of a page never traps the wheel. Meant for short rows
/// such as a chip bar. On a tall shelf it would take the page's wheel for as
/// long as the pointer is over it, which is why the shelves are left to
/// dragging ([RelayScrollBehavior]) and Shift + wheel, which Flutter already
/// turns sideways.
class RelayHorizontalWheel extends StatelessWidget {
  const RelayHorizontalWheel({
    super.key,
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: (event) {
        if (event is! PointerScrollEvent || !controller.hasClients) return;
        final dy = event.scrollDelta.dy;
        // A sideways gesture (touchpad, tilt wheel, Shift) is already handled
        // by the row's own Scrollable.
        if (dy == 0 || event.scrollDelta.dx != 0) return;
        final position = controller.position;
        final target = (position.pixels + dy).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
        if (target == position.pixels) return;
        GestureBinding.instance.pointerSignalResolver.register(
          event,
          (_) => controller.jumpTo(target),
        );
      },
      child: child,
    );
  }
}
