part of 'cinematic_board.dart';

/// A short cutaway during captures. Input, rules, notation and undo never
/// depend on the animation finishing. A new move can interrupt it.
class Encounter extends CustomPainter {
  Encounter(
      {required this.attacker, required this.defender, required this.motion})
      : super(repaint: motion);
  final engine.Piece attacker;
  final engine.Piece defender;
  final Animation<double> motion;
  static const sun = Color(0xFFFFCA69);
  static const moon = Color(0xFF78D6FF);
  static const frost = Color(0xFFEDFAFF);
  static const _stage = Rect.fromLTWH(0, 0, 400, 400);
  static ui.Picture? _backdrop;

  static void glow(Canvas c, Offset p, double r, Color color) {
    c.drawCircle(
        p,
        r,
        Paint()
          ..shader =
              ui.Gradient.radial(p, r, [color, color.withValues(alpha: 0)]));
  }

  static ui.Picture _landscape() {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder, _stage);
    final pen = Paint();
    c.drawRect(
        _stage,
        pen
          ..shader = ui.Gradient.linear(
              Offset.zero, const Offset(0, 320), const [
            Color(0xFF070F23),
            Color(0xFF283C69),
            Color(0xFFB17369),
            Color(0xFF091424)
          ], [
            0,
            .48,
            .78,
            1
          ]));
    final random = math.Random(72);
    pen.shader = null;
    for (int i = 0; i < 120; i++) {
      c.drawCircle(Offset(random.nextDouble() * 400, random.nextDouble() * 197),
          random.nextDouble() * .92, pen..color = Colors.white60);
    }
    const eclipse = Offset(200, 108);
    glow(c, eclipse, 109, const Color(0xAAFFC76D));
    glow(c, eclipse, 61, sun);
    c.drawCircle(eclipse, 41, pen..color = const Color(0xFFFFDF9D));
    c.drawCircle(
        eclipse - const Offset(0, 2), 39, pen..color = const Color(0xFF141833));
    for (final radius in [54.0, 58.0, 85.0]) {
      c.drawCircle(
          eclipse,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .7
            ..color = const Color(0x70FAD182));
    }
    for (int layer = 0; layer < 3; layer++) {
      final mountain = Path()..moveTo(0, 305);
      for (int x = 0; x <= 420; x += 15) {
        final y = 201 +
            layer * 29 -
            62 * (x - 200).abs() / 200 -
            random.nextDouble() * 49;
        mountain.lineTo(x.toDouble(), y);
      }
      mountain.lineTo(420, 305);
      c.drawPath(
          mountain,
          pen
            ..color = const [
              Color(0xFF545479),
              Color(0xFF313959),
              Color(0xFF141F36)
            ][layer]);
    }
    for (final x in [17.0, 383.0]) {
      for (final (y, w, h) in [
        (108.0, 16.0, 178.0),
        (112.0, 24.0, 5.0),
        (120.0, 21.0, 6.0),
        (254.0, 24.0, 33.0)
      ]) {
        c.drawRect(
            Rect.fromLTWH(x - w / 2, y, w, h),
            pen
              ..shader = ui.Gradient.linear(
                  Offset(x - w / 2, 0), Offset(x + w / 2, 0), const [
                Color(0xFF0B1529),
                Color(0xFF56617A),
                Color(0xFF14182A)
              ], [
                0,
                .36,
                1
              ]));
      }
      pen.shader = null;
      glow(c, Offset(x, 94), 36, const Color(0x99FFA838));
      c.drawPath(
          Path()
            ..moveTo(x, 74)
            ..quadraticBezierTo(x + 14, 106, x, 109)
            ..quadraticBezierTo(x - 13, 105, x, 74),
          pen..color = sun);
    }
    c.drawRect(
        const Rect.fromLTWH(0, 280, 400, 120),
        pen
          ..shader = ui.Gradient.linear(
              const Offset(0, 280),
              const Offset(0, 400),
              const [Color(0xFF465272), Color(0xFF080D1B)]));
    pen.shader = null;
    for (int i = -8; i <= 8; i++) {
      c.drawLine(
          Offset(200 + i * 29, 280),
          Offset(200 + i * 100, 400),
          pen
            ..color = Colors.black38
            ..strokeWidth = 1);
    }
    for (final y in [287.0, 300.0, 322.0, 361.0]) {
      c.drawLine(Offset(0, y), Offset(400, y), pen);
    }
    for (final r in [168.0, 178.0, 190.0]) {
      c.drawOval(
          Rect.fromCenter(
              center: const Offset(200, 318), width: r * 2, height: r * .42),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0x91FFD597));
    }
    return recorder.endRecording();
  }

  @override
  void paint(Canvas c, Size size) {
    final t = motion.value;
    double phase(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
    final fade = phase(.075, .19) * (1 - phase(.78, .935));
    if (fade == 0) return;
    final advance = Curves.easeOutCubic.transform(phase(.18, .40));
    final block = math.sin(math.pi * phase(.29, .52));
    final impact = phase(.53, .78);
    final rush = Curves.easeInOut.transform(phase(.42, .55));
    final strike = math.sin(math.pi * phase(.40, .72));
    final surge = math.sin(math.pi * phase(.16, .83));
    final colour = attacker.color == engine.Color.white ? sun : moon;
    c.save();
    c.scale(size.width / 400);
    c.clipRRect(RRect.fromRectAndRadius(_stage, const Radius.circular(14)));
    if (fade < 1) {
      c.saveLayer(
          _stage, Paint()..color = Colors.white.withValues(alpha: fade));
    }
    c.translate(200, 230);
    c.scale(1 + .055 * surge);
    c.translate(-200, -230);
    c.drawPicture(_backdrop ??= _landscape());
    final magic = attacker.type == engine.PieceType.queen ||
        attacker.type == engine.PieceType.bishop;
    final leap = attacker.type == engine.PieceType.knight;
    final x = 48 + advance * 66 - 14 * block + (magic ? 6 : 36) * rush;
    final y = 311 - (leap ? 53 : 9) * strike;
    final right = Offset(
        295 - 21 * block + impact * 49, 311 - 39 * math.sin(impact * math.pi));
    final left = Offset(x, y);
    final target = Offset(217 + 44 * rush, 231 - 10 * strike);
    for (final p in [left, right]) {
      c.drawOval(
          Rect.fromCenter(center: Offset(p.dx, 313), width: 105, height: 21),
          Paint()..color = Colors.black45);
    }
    if (impact < 1) {
      _champion(c, defender, right, -1, block, impact, t);
    }
    _champion(c, attacker, left, 1, strike, 0, t);
    if (block > 0) {
      // The defender raises a ward before the counterattack.
      final centre = right - const Offset(61, 78);
      glow(c, centre, 52, moon.withValues(alpha: .45 * block));
      c.drawArc(
          Rect.fromCenter(center: centre, width: 63, height: 103),
          1.78,
          2.74,
          false,
          Paint()
            ..color = frost.withValues(alpha: block)
            ..strokeWidth = 3
            ..style = PaintingStyle.stroke);
    }
    final spell = phase(.39, .55);
    if (spell > 0 && impact < .45) {
      final start = left + const Offset(45, -85);
      final p = Offset.lerp(start, target, spell)!;
      final count = switch (attacker.type) {
        engine.PieceType.queen => 5,
        engine.PieceType.bishop => 3,
        engine.PieceType.rook => 2,
        _ => 1,
      };
      for (int i = 0; i < count; i++) {
        final arc = Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(p.dx - 30,
              magic ? p.dy - 94 + i * 38 : p.dy + 66 - i * 63, p.dx, p.dy);
        for (final w in [10.0, 2.4]) {
          c.drawPath(
              arc,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = w
                ..color = w > 3 ? colour.withValues(alpha: .36) : frost
                ..strokeCap = StrokeCap.round);
        }
      }
      glow(c, p, 28, colour);
    }
    if (impact > 0 && impact < 1) {
      final strength = 1 - impact;
      glow(c, target, 110 * strength, colour);
      for (int i = 0; i < 40; i++) {
        final unit = Offset.fromDirection(2 * math.pi * i / 40);
        final pos = target +
            unit * ((i % 7 * 18 + 38) * impact) +
            Offset(0, 68 * impact * impact);
        c.drawLine(
            pos,
            pos + unit * (11 * strength),
            Paint()
              ..strokeWidth = i % 3 + 1.0
              ..color = (i.isEven ? colour : frost).withValues(alpha: strength)
              ..strokeCap = StrokeCap.round);
      }
      c.drawCircle(
          target,
          impact * 90,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4 * strength
            ..color = colour.withValues(alpha: strength));
    }
    if (fade < 1) c.restore();
    c.restore();
  }

  void _champion(Canvas c, engine.Piece piece, Offset foot, double direction,
      double action, double recoil, double t) {
    final white = piece.color == engine.Color.white;
    final bright = white ? sun : moon;
    final base = white ? const Color(0xFF842D35) : const Color(0xFF192557);
    final king = piece.type == engine.PieceType.king;
    final queen = piece.type == engine.PieceType.queen;
    final pawn = piece.type == engine.PieceType.pawn;
    final knight = piece.type == engine.PieceType.knight;
    final bishop = piece.type == engine.PieceType.bishop;
    final rook = piece.type == engine.PieceType.rook;
    final scale = (pawn
            ? .88
            : king
                ? 1.07
                : 1.0) *
        (1 - recoil * recoil);
    if (scale < .01) return;
    c.save();
    c.translate(foot.dx, foot.dy);
    c.scale(direction * scale, scale);
    c.rotate(action * .13 - recoil * .55);
    final art = _Sculptor(c, white);
    final metal = Paint()
      ..shader =
          ui.Gradient.linear(const Offset(-35, -12), const Offset(32, -16), [
        art.deep,
        art.shine,
        white ? const Color(0xFFCEAA75) : const Color(0xFF385074),
        art.deep,
        art.shine
      ], [
        0,
        .28,
        .62,
        .91,
        1
      ]);
    final wind = math.sin(t * math.pi * 5) * 7;
    final cape = Path()
      ..moveTo(5, -116)
      ..quadraticBezierTo(-39, -121, -45 - wind, -71)
      ..lineTo(-68 - wind - 19 * action, -9)
      ..quadraticBezierTo(-34, -21, 0, -5)
      ..close();
    c.drawPath(
        cape,
        Paint()
          ..shader = ui.Gradient.linear(
              const Offset(-63, 0), const Offset(0, 0), [
            base,
            Color.lerp(base, Colors.white, .18)!,
            const Color(0xFF110F25)
          ], [
            0,
            .32,
            1
          ]));
    c.drawPath(
        cape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = bright);
    void joint(Offset p, double r) {
      art.ball(p, r);
      c.drawCircle(
          p,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = bright
            ..strokeWidth = 1.2);
    }

    void limb(Offset a, Offset b, double w) {
      c.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = w + 3
            ..strokeCap = StrokeCap.round
            ..color = art.deep);
      c.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round
            ..color = Color.lerp(art.shine, art.deep, .42)!);
      c.drawLine(
          a - const Offset(3, 0),
          b - const Offset(3, 0),
          Paint()
            ..strokeWidth = w * .18
            ..color = art.shine);
    }

    for (final side in [-1.0, 1.0]) {
      final knee = Offset(side * 19 + 8, -32);
      final ankle = Offset(side * (23 + action * 13), -8);
      limb(Offset(side * 11, -58), knee, 18);
      limb(knee, ankle, 16);
      joint(knee, 10);
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(ankle.dx - 11, -14, 28, 15),
              const Radius.circular(5)),
          metal);
    }
    c.save();
    c.translate(0, -43);
    c.scale(94, 87);
    art.lathe(const [
      (0, .31),
      (.27, .22),
      (.38, .27),
      (.77, .365),
      (.88, .2),
      (.90, .0)
    ]);
    art.lathe(const [(.22, .25), (.29, .24)], brass: true);
    c.restore();
    c.drawPath(
        Path()
          ..moveTo(-24, -98)
          ..lineTo(9, -75)
          ..lineTo(29, -98)
          ..lineTo(8, -88)
          ..close(),
        Paint()..color = bright);
    joint(const Offset(3, -89), 7);
    final hand = Offset(49 + 20 * action, -74 - 17 * action);
    final elbow = Offset(32 + action * 7, -65 - 8 * action);
    limb(const Offset(24, -94), elbow, 16);
    limb(elbow, hand, 15);
    joint(elbow, 10);
    joint(hand, 12);
    joint(const Offset(25, -102), 17);
    c.save();
    c.translate(4, -136 + 3 * math.sin(t * 12));
    c.rotate(-.09 + action * .11);
    if (pawn || knight) {
      c.drawPath(
          Path()
            ..moveTo(5, -21)
            ..quadraticBezierTo(-18, -65, -54, -22 + wind)
            ..quadraticBezierTo(-20, -33, -8, -14)
            ..close(),
          Paint()..color = bright);
    }
    c.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(-25, -28, 26, 25),
            Radius.circular(rook ? 5 : 22)),
        metal);
    c.drawPath(
        Path()
          ..moveTo(-13, -9)
          ..lineTo(28, -12)
          ..lineTo(24, 6)
          ..lineTo(12, 20)
          ..lineTo(-6, 5)
          ..close(),
        Paint()..color = const Color(0xFF090C18));
    c.drawLine(
        const Offset(-3, -4),
        const Offset(10, 0),
        Paint()
          ..color = bright
          ..strokeWidth = 3.4);
    c.drawLine(
        const Offset(18, 0),
        const Offset(25, -5),
        Paint()
          ..color = bright
          ..strokeWidth = 3.4);
    c.drawPath(
        Path()
          ..moveTo(8, -14)
          ..lineTo(19, -14)
          ..lineTo(14, 12)
          ..close(),
        Paint()..color = bright);
    if (king || queen || rook) {
      for (int i = -2; i <= 2; i++) {
        final x = i * 11.0;
        final top = rook ? -33.0 : -47 + i.abs() * 6.0;
        if (rook) {
          c.drawRect(Rect.fromLTRB(x - 4, top, x + 4, -19), metal);
        } else {
          c.drawPath(
              Path()
                ..moveTo(x - 7, -19)
                ..lineTo(x * 1.24, top)
                ..lineTo(x + 7, -19)
                ..close(),
              Paint()..color = bright);
          art.ball(Offset(x * 1.24, top), 3, brass: true);
        }
      }
      if (king) {
        c.drawLine(
            const Offset(-9, -43),
            const Offset(9, -43),
            Paint()
              ..color = sun
              ..strokeWidth = 5);
        c.drawLine(
            const Offset(0, -54),
            const Offset(0, -26),
            Paint()
              ..color = sun
              ..strokeWidth = 5);
      }
    } else if (bishop) {
      c.drawPath(
          Path()
            ..moveTo(-24, -18)
            ..lineTo(0, -59)
            ..lineTo(25, -18)
            ..close(),
          metal);
      art.ball(const Offset(0, -43), 6, brass: true);
    } else if (knight) {
      c.drawPath(
          Path()
            ..moveTo(-18, -17)
            ..lineTo(-33, -44)
            ..lineTo(-1, -23)
            ..close(),
          metal);
      c.drawPath(
          Path()
            ..moveTo(18, -4)
            ..lineTo(39, 9)
            ..lineTo(32, 21)
            ..lineTo(8, 15)
            ..close(),
          metal);
    }
    c.drawLine(
        const Offset(-24, -16),
        const Offset(27, -16),
        Paint()
          ..color = bright
          ..strokeWidth = 4);
    c.restore();
    final guard = Offset(-14 + action * 33, -67 - action * 9);
    limb(const Offset(-25, -103), guard, 17);
    joint(const Offset(-27, -99), 18);
    c.save();
    c.translate(guard.dx, guard.dy);
    c.rotate(-.14 + .28 * action);
    final shield = Path()
      ..moveTo(0, -28)
      ..lineTo(24, -17)
      ..lineTo(20, 12)
      ..lineTo(0, 32)
      ..lineTo(-20, 12)
      ..lineTo(-24, -17)
      ..close();
    c.drawPath(shield, Paint()..color = base);
    c.drawPath(
        shield,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = bright);
    c.scale(32);
    c.translate(0, .34);
    Sculptures.paint(c, piece);
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(Encounter oldDelegate) =>
      oldDelegate.attacker != attacker ||
      oldDelegate.defender != defender ||
      oldDelegate.motion != motion;
}
