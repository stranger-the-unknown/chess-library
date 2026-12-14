part of 'cinematic_board.dart';

/// The same jointed figures are used at board scale and in the cutaway.
/// Local coordinates start at ground level, facing right. Only the moving
/// figures need to rebuild their pose each frame.
class _Soldier {
  _Soldier(this.c, engine.Piece piece)
      : type = piece.type,
        white = piece.color == engine.Color.white,
        art = _Sculptor(c, piece.color == engine.Color.white);

  final Canvas c;
  final engine.PieceType type;
  final bool white;
  final _Sculptor art;
  static const ink = Color(0xFF100F22);
  static const gold = Color(0xFFFFCD65);
  static const pearl = Color(0xFFFFF8DE);
  static final _cache = <(engine.PieceType, engine.Color), ui.Picture>{};

  static void atRest(Canvas canvas, engine.Piece piece) {
    canvas.drawPicture(_cache.putIfAbsent((piece.type, piece.color), () {
      final recorder = ui.PictureRecorder();
      _Soldier(Canvas(recorder), piece).paint();
      return recorder.endRecording();
    }));
  }

  bool get king => type == engine.PieceType.king;
  bool get queen => type == engine.PieceType.queen;
  bool get pawn => type == engine.PieceType.pawn;
  bool get rider => type == engine.PieceType.knight;
  bool get mage => type == engine.PieceType.bishop;
  bool get tower => type == engine.PieceType.rook;
  Color get edge => white ? const Color(0xFF553226) : const Color(0xFF9AC9F1);
  Color get trim => white ? gold : const Color(0xFF79E8FF);
  Color get light => white ? pearl : const Color(0xFF5573AB);
  Color get dark => white ? const Color(0xFFAC805C) : const Color(0xFF090E20);
  Color get cloth => white ? const Color(0xFFAF1C39) : const Color(0xFF34288E);
  Color get silk => white ? const Color(0xFFFF5943) : const Color(0xFF7481FF);

  Paint metal(double x, double w, {bool gilded = false}) => Paint()
    ..shader = ui.Gradient.linear(
        Offset(x, 0),
        Offset(x + w, 0),
        gilded
            ? const [
                Color(0xFF7D361C),
                gold,
                pearl,
                Color(0xFFECB24E),
                Color(0xFF974614),
                gold
              ]
            : [
                dark,
                light,
                white ? Colors.white : const Color(0xFF96B5DA),
                light,
                dark,
                art.shine
              ],
        const [0, .19, .29, .43, .86, 1]);
  void line(Offset a, Offset b, double width, Color color) => c.drawLine(
      a,
      b,
      Paint()
        ..strokeWidth = width
        ..color = color
        ..strokeCap = StrokeCap.round);
  void shape(Path path, Paint fill, {Color? border, double width = 2.5}) {
    c.drawPath(path, fill);
    c.drawPath(
        path,
        Paint()
          ..color = border ?? ink
          ..strokeWidth = width
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round);
  }

  void panel(double x, double y, double w, double h, double radius, Paint p,
      {Color? border}) {
    shape(
        Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, w, h), Radius.circular(radius))),
        p,
        border: border);
  }

  void orb(Offset p, double radius, {bool brass = false}) {
    c.drawCircle(p, radius + 1.4, Paint()..color = ink);
    art.ball(p, radius, brass: brass);
  }

  void gem(Offset p, double r) {
    c.save();
    c.translate(p.dx, p.dy);
    shape(
        Path()
          ..moveTo(0, -r)
          ..lineTo(r * .72, 0)
          ..lineTo(0, r)
          ..lineTo(-r * .72, 0)
          ..close(),
        Paint()..color = white ? cloth : const Color(0xFF00A7EC),
        border: gold,
        width: 2);
    c.drawPath(
        Path()
          ..moveTo(0, -r * .84)
          ..lineTo(0, 0)
          ..lineTo(-r * .55, 0)
          ..close(),
        Paint()..color = pearl);
    c.restore();
  }

  void limb(Offset a, Offset b, double width) {
    line(a, b, width + 4, ink);
    line(a, b, width, dark);
    line(a - Offset(width * .14, 0), b - Offset(width * .14, 0), width * .57,
        light);
    line(a - Offset(width * .25, 0), b - Offset(width * .25, 0), width * .13,
        art.shine);
  }

  // The miniature staff pivots twice, at the feet and again at the hand.
  static Offset staffTip(double action, double guard, bool king) {
    final lean = -.15 * guard + (king ? .29 : .19) * action;
    final hand = Offset(48 + 23 * action, -72 - 29 * action - 16 * guard);
    return Offset(0, 11.6 * guard) +
        Offset.fromDirection(hand.direction + lean, hand.distance) +
        Offset.fromDirection(lean + .12 + .8 * action - math.pi / 2, 67);
  }

  void paint(
      {double step = 0,
      double passing = 0,
      double lean = 0,
      double action = 0,
      double wind = 0,
      double guard = 0,
      double duck = 0,
      double shock = 0,
      double cheer = 0,
      double crownLift = 0}) {
    c.save();
    if (pawn) c.scale(.85);
    if (tower) c.scale(1.14, 1.02);
    if (rider) {
      c.scale(.88);
      _mount(step, action, wind, shock);
      c.translate(-15, -61);
      c.scale(.77);
    }
    // During a passing pose the supporting boot stays planted while
    // the opposite knee rises and the pelvis clears the straight leg.
    final stride = math.min(1.0, math.sqrt(step * step + passing * passing));
    final bob = 20 * duck - 8 * passing.abs() - 7 * cheer;
    final hip = Offset(0, -57 + bob);
    final flutter = wind + step * 6 + action * 17;
    c.save();
    c.translate(0, bob);
    c.rotate(lean);
    final cape = Path()
      ..moveTo(16, -109)
      ..cubicTo(-58, -125, -32, -41, -72 - flutter, -15 - flutter * .55)
      ..quadraticBezierTo(-49, -23, -32, -10)
      ..lineTo(22, -21)
      ..close();
    shape(
        cape,
        Paint()
          ..shader = ui.Gradient.linear(
              const Offset(-68, 0),
              const Offset(6, 0),
              [cloth, silk, cloth, ink],
              const [0, .27, .47, 1]),
        border: ink);
    c.drawPath(
        Path()
          ..moveTo(-65 - flutter, -19 - flutter * .55)
          ..quadraticBezierTo(-45, -26, -31, -15)
          ..lineTo(-6, -20),
        Paint()
          ..color = gold
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke);
    c.restore();
    for (final side in [1.0, -1.0]) {
      // In profile the saddle and mount hide the far stirrup.
      if (rider && side > 0) continue;
      final swing = side * step;
      final rise = math.max(0.0, side * passing);
      final foot = rider
          ? const Offset(3, 4)
          : Offset(side * (21 - 16 * stride + action * 10) + swing * 33,
              -9 - rise * 24);
      final knee = Offset(
          (hip.dx + foot.dx) * .5 + 10 + duck * 16 + side * 7 + rise * 16,
          (hip.dy + foot.dy) * .5 - rise * 9);
      limb(hip + Offset(side * 11, 0), knee, 19);
      limb(knee, foot, 17);
      orb(knee, 10);
      panel(foot.dx - 13, foot.dy - 8, 32, 17, 7, metal(foot.dx - 13, 32));
      line(foot + const Offset(-10, 7), foot + const Offset(16, 7), 4, ink);
    }
    c.translate(0, bob);
    c.rotate(lean);
    final hand = Offset(48 + 23 * action - 15 * step,
        -72 - 29 * action - 45 * cheer - 16 * guard);
    final elbow = Offset(37 - 9 * step, -72 - 19 * cheer);
    limb(const Offset(26, -99), elbow, 18);
    limb(elbow, hand, 17);
    if (mage || queen || king) {
      c.save();
      c.translate(hand.dx, hand.dy);
      c.rotate(.12 + .8 * action - .29 * cheer);
      line(const Offset(0, 60), const Offset(0, -63), 9, ink);
      line(const Offset(0, 60), const Offset(0, -63), 5, gold);
      orb(const Offset(0, -67), 13, brass: true);
      gem(const Offset(0, -67), 11);
      if (mage) {
        c.drawArc(
            const Rect.fromLTWH(-20, -101, 40, 40),
            -.65,
            4.44,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = trim
              ..strokeWidth = 6);
      }
      c.restore();
    } else {
      c.save();
      c.translate(hand.dx, hand.dy);
      c.rotate(.26 + action * 1.1 - .21 * cheer);
      line(const Offset(0, 18), const Offset(0, -20), 7, gold);
      line(const Offset(-13, -17), const Offset(13, -17), 5, gold);
      shape(
          Path()
            ..moveTo(-7, -20)
            ..lineTo(-5, -73)
            ..lineTo(0, rider ? -114 : -89)
            ..lineTo(6, -73)
            ..lineTo(7, -20)
            ..close(),
          metal(-7, 14),
          border: edge);
      c.restore();
    }
    orb(hand, 13);
    c.save();
    c.translate(0, -52);
    c.scale(110, 78);
    art.lathe(const [
      (0, .34),
      (.23, .23),
      (.4, .28),
      (.79, .37),
      (.9, .16),
      (.91, 0)
    ]);
    art.lathe(const [(.18, .28), (.26, .27)], brass: true);
    c.restore();
    if (!queen && !mage) {
      panel(-29, -67, 59, 10, 4, Paint()..color = cloth, border: ink);
      panel(-2, -69, 17, 14, 3, metal(-2, 17, gilded: true));
    }
    if (queen || mage) {
      shape(
          Path()
            ..moveTo(-20, -59)
            ..lineTo(24, -59)
            ..lineTo(36, -17)
            ..lineTo(7, -7)
            ..lineTo(-28, -15)
            ..close(),
          metal(-28, 64),
          border: gold);
      gem(const Offset(5, -37), 14);
    }
    orb(const Offset(30, -99), 16);
    panel(-31, -111, 68, 20, 9, Paint()..color = cloth, border: ink);
    gem(const Offset(10, -95), 10);
    c.save();
    c.translate(4 + 6 * action, -138 + step * 2 + duck * 8);
    c.rotate(-.06 + duck * .22 - shock * .32 + step * .045 - cheer * .14);
    _helmet(flutter, shock, cheer, crownLift);
    c.restore();
    final grip = Offset(
        -23 + step * 20 + guard * 39 + action * (pawn ? 72 : 19),
        -65 - guard * 26 - action * 12 - cheer * 11);
    limb(const Offset(-31, -98), grip, 20);
    orb(const Offset(-33, -97), tower ? 24 : 18);
    if (mage || queen || rider) {
      orb(grip, 15);
      orb(grip + const Offset(7, -2), 6, brass: true);
    } else {
      _shield(grip, guard, action);
    }
    c.restore();
  }

  void _shield(Offset grip, double guard, double action) {
    c.save();
    c.translate(grip.dx, grip.dy);
    c.rotate(-.14 + .22 * guard + .23 * action);
    if (tower) c.scale(1.16, 1.27);
    final panel = Path()
      ..moveTo(0, -33)
      ..lineTo(29, -22)
      ..lineTo(25, 10)
      ..quadraticBezierTo(20, 24, 0, 36)
      ..quadraticBezierTo(-22, 22, -25, 10)
      ..lineTo(-29, -22)
      ..close();
    shape(panel, metal(-29, 58, gilded: true));
    c.scale(.8);
    shape(
        panel,
        Paint()
          ..shader = ui.Gradient.linear(
              const Offset(-24, 0),
              const Offset(24, 0),
              [cloth, silk, cloth, ink],
              const [0, .27, .52, 1]),
        width: 1.5);
    c.scale(37);
    c.translate(0, .39);
    Sculptures.paint(
        c, engine.Piece(type, white ? engine.Color.white : engine.Color.black));
    c.restore();
  }

  void _helmet(double wind, double shock, double cheer, double lift) {
    if (pawn || rider) {
      c.save();
      c.rotate(-wind * .007);
      shape(
          Path()
            ..moveTo(10, -31)
            ..cubicTo(1, -78, -54, -72, -65, -29)
            ..quadraticBezierTo(-48, -42, -44, -40)
            ..lineTo(-51, -30)
            ..quadraticBezierTo(-24, -44, -9, -22)
            ..close(),
          Paint()
            ..shader = ui.Gradient.linear(const Offset(0, -67),
                const Offset(0, -24), [silk, cloth, ink], const [0, .46, 1]));
      c.drawPath(
          Path()
            ..moveTo(-54, -45)
            ..quadraticBezierTo(-28, -68, -9, -45),
          Paint()
            ..color = silk
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4);
      c.restore();
      orb(const Offset(-3, -36), 11, brass: true);
    }
    if (queen || mage) {
      for (final side in [-1.0, 1.0]) {
        shape(
            Path()
              ..moveTo(0, -35)
              ..quadraticBezierTo(side * 51, -41, side * 45, 8)
              ..quadraticBezierTo(side * 45, 30, side * 56, 39)
              ..quadraticBezierTo(side * 24, 54, side * 12, 19)
              ..close(),
            metal(-47, 94, gilded: queen && white));
      }
    }
    panel(-41, -39, 84, 80, tower ? 10 : 36, metal(-41, 84), border: edge);
    if (tower) {
      for (final x in [-44.0, -9.0, 26.0]) {
        panel(x, -56, 20, 30, 3, metal(x, 20), border: edge);
      }
      panel(-46, -34, 94, 17, 3, metal(-46, 94), border: edge);
      line(const Offset(-43, -20), const Offset(46, -20), 4, trim);
    }
    final mask = Path()
      ..moveTo(-28, -9)
      ..quadraticBezierTo(12, -18, 42, -11)
      ..lineTo(39, 15)
      ..quadraticBezierTo(24, 32, 12, 34)
      ..quadraticBezierTo(-23, 29, -28, -9)
      ..close();
    shape(mask, Paint()..color = ink, border: dark, width: 3);
    for (final s in [-1.0, 1.0]) {
      final x = 11 + 15 * s;
      final y = 3 - shock * 4;
      final eye = Offset(x, y);
      Encounter.glow(c, eye, 17, trim.withValues(alpha: .43));
      if (shock > .35) {
        c.drawOval(Rect.fromCenter(center: eye, width: 12, height: 19),
            Paint()..color = pearl);
        c.drawCircle(eye, 3, Paint()..color = ink);
      } else if (cheer > .45) {
        line(eye + const Offset(-6, 3), eye - const Offset(0, 3), 4, trim);
        line(eye + const Offset(6, 3), eye - const Offset(0, 3), 4, trim);
      } else if (pawn || queen) {
        c.drawOval(Rect.fromCenter(center: eye, width: 9, height: 17),
            Paint()..color = trim);
        c.drawCircle(eye - const Offset(1, 4), 2.6, Paint()..color = pearl);
      } else {
        line(eye - Offset(6 * s, -3), eye + Offset(6 * s, -3), 7, trim);
      }
    }
    if (king || mage) {
      shape(
          Path()
            ..moveTo(-14, 16)
            ..lineTo(39, 17)
            ..lineTo(32, 38)
            ..lineTo(26, 34)
            ..lineTo(12, mage ? 61 : 48)
            ..lineTo(0, 35)
            ..lineTo(-6, 40)
            ..close(),
          metal(-14, 55));
      for (final s in [-1.0, 1.0]) {
        c.save();
        c.translate(11, 17);
        c.scale(s, 1);
        c.rotate(-shock * .6 - cheer * .2);
        shape(
            Path()
              ..moveTo(-2, 1)
              ..cubicTo(8, -14, 20, 11, 34, -6)
              ..quadraticBezierTo(31, 19, 3, 9)
              ..close(),
            Paint()..color = king ? const Color(0xFFF5DEC4) : art.shine,
            width: 1.6);
        c.restore();
      }
    } else if (!queen) {
      shape(
          Path()
            ..moveTo(-26, 11)
            ..lineTo(10, 20)
            ..lineTo(39, 10)
            ..lineTo(33, 31)
            ..lineTo(11, 43)
            ..lineTo(-17, 33)
            ..close(),
          metal(-26, 64),
          border: edge);
      for (final x in [-4.0, 4.0, 12.0, 20.0, 28.0]) {
        line(Offset(x, 22), Offset(x, 32 - (x - 12).abs() * .3), 3, ink);
      }
    }
    orb(const Offset(-35, 1), 11, brass: true);
    if (king || queen) {
      c.save();
      c.translate(0, -lift * 51);
      c.rotate(lift * .44);
      final crown = Path()
        ..moveTo(-38, -17)
        ..lineTo(-48, -55)
        ..lineTo(-23, -38)
        ..lineTo(-17, -60)
        ..lineTo(-3, -43)
        ..lineTo(6, queen ? -76 : -57)
        ..lineTo(16, -43)
        ..lineTo(29, -60)
        ..lineTo(30, -39)
        ..lineTo(47, -53)
        ..lineTo(39, -17)
        ..close();
      shape(crown, metal(-48, 95, gilded: true));
      if (queen) {
        for (final p in const [
          Offset(-47, -54),
          Offset(6, -75),
          Offset(46, -52)
        ]) {
          orb(p, 6, brass: true);
        }
      } else {
        for (final (a, b) in const [
          (Offset(5, -79), Offset(5, -41)),
          (Offset(-9, -65), Offset(19, -65))
        ]) {
          line(a, b, 14, ink);
          line(a, b, 9, gold);
        }
      }
      panel(-40, -31, 82, 16, 6, metal(-40, 82, gilded: true));
      gem(const Offset(7, -27), 15);
      c.restore();
    } else if (mage) {
      shape(
          Path()
            ..moveTo(-39, -23)
            ..quadraticBezierTo(-34, -60, 5, -84)
            ..lineTo(15, -72)
            ..lineTo(-2, -42)
            ..lineTo(23, -64)
            ..quadraticBezierTo(38, -44, 41, -23)
            ..close(),
          metal(-39, 80),
          border: edge);
      panel(-46, -29, 93, 16, 7, metal(-46, 93, gilded: true));
      gem(const Offset(9, -26), 12);
    } else if (!tower) {
      panel(-41, -23, 86, 12, 6, metal(-41, 86, gilded: true));
      gem(const Offset(8, -20), 9);
    }
  }

  void _mount(double step, double action, double wind, double shock) {
    final hide = white ? const Color(0xFFFEDEAC) : const Color(0xFF263151);
    c.save();
    c.translate(0, -6 * step.abs());
    shape(
        Path()
          ..moveTo(-39, -73)
          ..quadraticBezierTo(-80, -96, -87 - wind * .45, -36)
          ..quadraticBezierTo(-59, -53, -46, -41)
          ..close(),
        Paint()..color = cloth);
    for (final side in [-1.0, 1.0]) {
      for (final depth in [-1.0, 1.0]) {
        final phase = step * depth * side;
        final root = Offset(40 * side + depth * 7, -59);
        final knee = root + Offset(17 * phase + side * 6, 24 - 13 * phase);
        final hoof = Offset(
            root.dx + 29 * phase,
            -8 -
                23 * math.max(phase, 0) -
                math.max(0, side) * action * 26 +
                6 * step.abs());
        limb(root, knee, 16);
        limb(knee, hoof, 12);
        panel(hoof.dx - 9, hoof.dy - 7, 22, 14, 4, Paint()..color = ink,
            border: edge);
      }
    }
    panel(-68, -98, 136, 54, 26, metal(-68, 136));
    panel(-45, -94, 64, 57, 13, Paint()..color = cloth, border: gold);
    c.translate(44, -100 - step * 6);
    c.rotate(-.18 * action - .22 * shock);
    shape(
        Path()
          ..moveTo(-23, 34)
          ..quadraticBezierTo(-25, -47, 18, -59)
          ..lineTo(49, -42)
          ..lineTo(71, 3)
          ..quadraticBezierTo(66, 30, 40, 16)
          ..lineTo(22, 9)
          ..lineTo(13, 38)
          ..close(),
        Paint()..color = hide);
    shape(
        Path()
          ..moveTo(-28, 17)
          ..quadraticBezierTo(-38, -52, 16, -58)
          ..lineTo(-4, -78)
          ..lineTo(22, -67)
          ..lineTo(39, -80)
          ..lineTo(36, -56)
          ..lineTo(57, -42)
          ..lineTo(51, -23)
          ..lineTo(21, -36)
          ..lineTo(-3, -7)
          ..lineTo(-5, -20)
          ..close(),
        metal(-28, 82),
        border: edge);
    gem(const Offset(38, -47), 10);
    line(const Offset(5, -35), const Offset(44, 16), 6, cloth);
    line(const Offset(34, 6), const Offset(61, -12), 6, gold);
    c.drawCircle(const Offset(59, 4), 4, Paint()..color = ink);
    c.drawCircle(const Offset(34, -22), 9, Paint()..color = ink);
    c.drawCircle(const Offset(36, -25), 4, Paint()..color = pearl);
    c.restore();
  }
}
