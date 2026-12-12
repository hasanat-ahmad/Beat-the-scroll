import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A wind-up kitchen timer face: twelve ticks and an orange wedge for the
/// time left, starting at twelve o'clock and running clockwise.
///
/// The face reads 60 minutes for sessions up to an hour and 120 minutes for
/// longer ones, so the wedge always fits on one turn.
class TimerDial extends StatelessWidget {
  const TimerDial({super.key, required this.left, required this.length});

  /// Time left (or, before a session starts, the length chosen).
  final Duration left;

  /// The session's planned length, which sets the face's scale.
  final Duration length;

  static Duration scaleFor(Duration length) =>
      length <= const Duration(hours: 1)
          ? const Duration(hours: 1)
          : const Duration(hours: 2);

  @override
  Widget build(BuildContext context) {
    final scale = scaleFor(length);
    final fraction =
        (left.inMilliseconds / scale.inMilliseconds).clamp(0.0, 1.0);
    final minutes = (left.inSeconds / 60).ceil();
    return Semantics(
      label: '$minutes ${minutes == 1 ? 'minute' : 'minutes'} left on the dial',
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: _DialPainter(
            fraction: fraction,
            face: AppColors.sheet,
            rim: AppColors.rule,
            tick: AppColors.ink,
            wedge: Theme.of(context).colorScheme.tertiary,
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.fraction,
    required this.face,
    required this.rim,
    required this.tick,
    required this.wedge,
  });

  final double fraction;
  final Color face;
  final Color rim;
  final Color tick;
  final Color wedge;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);

    canvas.drawCircle(c, r, Paint()..color = face);
    canvas.drawCircle(
      c,
      r - 0.5,
      Paint()
        ..color = rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    if (fraction > 0) {
      final wedgeR = r * 100 / 120;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: wedgeR),
        -math.pi / 2,
        fraction * 2 * math.pi,
        true,
        Paint()..color = wedge,
      );
    }

    final tickPaint = Paint()
      ..color = tick
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final dir = Offset(math.sin(a), -math.cos(a));
      // Ticks sit in the ring between the wedge and the rim.
      canvas.drawLine(
        c + dir * (r * 108 / 120),
        c + dir * (r * 116 / 120),
        tickPaint,
      );
    }

    canvas.drawCircle(c, r * 6 / 120, Paint()..color = tick);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.fraction != fraction ||
      old.face != face ||
      old.rim != rim ||
      old.tick != tick ||
      old.wedge != wedge;
}
