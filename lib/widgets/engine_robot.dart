import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The engine's avatar stays inside the trailing third of the play card.
class EngineRobot extends CustomPainter {
  const EngineRobot(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width * .00158, size.height * .0035);
    final light = Color.lerp(accent, const Color(0xff7bf7ff), .82)!;
    const ink = Color(0xff0b1931);
    const white = Color(0xfff4fcff);
    const amber = Color(0xffffc865);
    final edge = Color.lerp(accent, const Color(0xff92b3d4), .65)!;
    canvas.save();
    canvas.translate(size.width * .81, size.height * .5);
    canvas.scale(unit);

    void panel(double x, double y, double w, double h, double radius, Color top,
        Color bottom) {
      final rect = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(radius)),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, bottom],
            ).createShader(rect));
    }

    void glow(Offset center, double r, Color color) {
      canvas.drawCircle(
          center,
          r,
          Paint()
            ..shader = RadialGradient(
              colors: [color, color.withValues(alpha: 0)],
            ).createShader(Rect.fromCircle(center: center, radius: r)));
    }

    glow(Offset.zero, 159, accent.withValues(alpha: .65));
    final ring = Paint()
      ..color = light.withValues(alpha: .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(Offset.zero, 102, ring);
    for (final dot in const [
      Offset(-93, -42),
      Offset(74, -70),
      Offset(97, 32)
    ]) {
      canvas.drawCircle(dot, 4, Paint()..color = light);
    }
    // Shoulder shell and illuminated collar.
    panel(0, 73, 112, 53, 27, white, edge);
    panel(0, 59, 66, 28, 14, ink, edge);
    panel(0, 56, 50, 17, 9, light, white);
    panel(0, 84, 26, 7, 4, ink, ink);
    canvas.rotate(-.085);
    panel(0, -73, 8, 37, 4, white, edge);
    glow(const Offset(0, -94), 33, amber.withValues(alpha: .6));
    canvas.drawCircle(const Offset(0, -94), 11, Paint()..color = amber);
    canvas.drawCircle(const Offset(-3, -97), 4, Paint()..color = white);
    for (final side in [-1.0, 1.0]) {
      panel(side * 75, -2, 25, 51, 12, light, edge);
      panel(side * 72, -2, 13, 55, 6, ink, ink);
    }
    panel(0, 0, 147, 124, 47, white, edge);
    panel(0, -4, 146, 119, 47, white, const Color(0xffccdeef));
    panel(-4, 0, 123, 85, 34, ink, const Color(0xff284365));
    panel(-4, -1, 116, 78, 32, const Color(0xff1b3453), ink);
    for (final x in [-30.0, 22.0]) {
      glow(Offset(x, -6), 25, light.withValues(alpha: .32));
      panel(x, -6, 14, 28, 7, white, light);
    }
    canvas.drawArc(
        const Rect.fromLTWH(-18, 4, 28, 20),
        .35,
        math.pi - .70,
        false,
        Paint()
          ..color = light
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5);
    canvas.restore();
  }

  @override
  bool shouldRepaint(EngineRobot old) => old.accent != accent;
}
