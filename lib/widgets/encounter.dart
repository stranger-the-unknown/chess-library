part of 'cinematic_board.dart';

/// A short cutaway during captures. Input, rules, notation and undo never
/// depend on the animation finishing. A new move can interrupt it.
class Encounter extends CustomPainter {
  Encounter(
      {this.frames,
      required this.attacker,
      required this.defender,
      required this.motion})
      : super(repaint: motion);
  final ArmyFrames? frames;
  final engine.Piece attacker;
  final engine.Piece defender;
  final Animation<double> motion;
  static const contact = .55;
  // Fractions of the 1920 ms animation, shared with make_cinematic_sounds.py.
  static const volley = [.335, .380, .425, .470, .515];
  static const tankFlash = .442;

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
    double pulse(double a, double b) => math.sin(math.pi * phase(a, b));
    final fade = phase(.045, .14) * (1 - phase(.84, .96));
    if (fade == 0) return;
    final type = attacker.type;
    final modern = frames?.army == ArmySet.modern;
    final mount = type == engine.PieceType.knight;
    final tower = type == engine.PieceType.rook;
    final elephant =
        type == engine.PieceType.bishop && frames?.army == ArmySet.ivory;
    final mage = type == engine.PieceType.bishop && !elephant;
    final drone = modern && mage;
    final queen = type == engine.PieceType.queen;
    final king = type == engine.PieceType.king;
    final tank = modern && tower;
    final infantry = modern && type == engine.PieceType.pawn;
    final dragon = frames?.army == ArmySet.fantasy && queen;
    final ranged = mage || queen || king || infantry || tank;
    final kick = infantry
        ? volley.fold<double>(0, (v, start) => v + pulse(start, start + .039))
        : tank
            ? pulse(tankFlash, tankFlash + .084)
            : 0.0;
    final colour = attacker.color == engine.Color.white ? sun : moon;
    final march = phase(.08, .33);
    final marchWeight = math.min(1.0, math.sin(march * math.pi) * 3);
    final step = marchWeight * math.sin(march * 4 * math.pi);
    final passing = marchWeight * math.cos(march * 4 * math.pi);
    final brace = pulse(.25, .465);
    final swing = pulse(.39, .665);
    final charge = Curves.easeInOut.transform(phase(.37, contact));
    final hit = phase(contact, .87);
    final recoil = Curves.easeOut.transform(phase(.56, .76));
    final win = pulse(.68, .94);
    final stamp = pulse(.55, .65);
    final shake = math.sin(phase(.55, .67) * math.pi * 4) * pulse(.55, .67);
    c.save();
    c.scale(size.width / 400);
    c.clipRRect(RRect.fromRectAndRadius(_stage, const Radius.circular(14)));
    if (fade < 1) {
      c.saveLayer(
          _stage, Paint()..color = Colors.white.withValues(alpha: fade));
    }
    // Push into the clash, then pan back to the victor.
    final focus = pulse(.13, .94);
    c.translate(200 + shake * 3, 215 + shake * (tower ? 9 : 3));
    c.scale(1 + .105 * focus);
    c.translate(-200 - 11 * charge + 29 * recoil, -215);
    c.drawPicture(_backdrop ??= _landscape());

    final advance = Curves.easeOut.transform(march);
    final x = infantry || tank
        ? 45 + (tank ? 76 : 55) * advance - kick * (tank ? 8 : 4) + 14 * recoil
        : 44 +
            advance *
                (dragon
                    ? 50
                    : ranged
                        ? 61
                        : 75) -
            brace * 16 +
            charge *
                (ranged
                    ? 13
                    : mount
                        ? 54
                        : tower
                            ? 104
                            : 68) +
            recoil *
                (mount
                    ? 63
                    : tower
                        ? -32
                        : ranged
                            ? 17
                            : -44);
    final jump = modern
        ? (queen || drone ? (drone ? 44 : 26) * pulse(.23, .85) : 0.0)
        : tower
            ? pulse(.36, .55) * 95
            : mount
                ? pulse(.385, .66) * 52
                : queen
                    ? 36 * pulse(.3, .87)
                    : 0.0;
    final left = Offset(x, 315 - jump);
    final counter = pulse(.18, .435);
    final approach = 302 -
        18 * advance -
        counter *
            (tank
                ? 14
                : ranged
                    ? 54
                    : 43);
    final right = Offset(approach, 315);
    final shock = phase(.455, .56);
    final spell = phase(.419, .55);
    final target = Offset(
        approach,
        tower && !tank
            ? 301
            : modern &&
                    (defender.type == engine.PieceType.rook ||
                        defender.type == engine.PieceType.knight)
                ? 251
                : 224);
    void shadow(double x, double factor) {
      if (factor <= 0) return;
      c.drawOval(
          Rect.fromCenter(
              center: Offset(x, 317), width: 128 * factor, height: 22 * factor),
          Paint()..color = Colors.black45);
    }

    shadow(x, 1 - jump * .006);
    shadow(approach, 1 - hit);

    if (hit == 0) {
      c.save();
      c.translate(right.dx, right.dy);
      c.scale(-.89, .89);
      if (frames != null) {
        _actor(c, defender, step, counter, counter * .18 - shock * .23);
      } else {
        _Soldier(c, defender).paint(
            step: step,
            passing: passing,
            action: counter,
            lean: counter * .21 - shock * .12,
            guard: phase(.31, .46),
            shock: shock,
            wind: 12 * counter);
      }
      c.restore();
      if (shock > .1) _surprise(c, right + const Offset(-21, -205), shock);
    } else {
      _reaction(c, right, hit, colour);
    }

    if ((mount || elephant) && t > .36 && t < .75) {
      for (int i = 0; i < 8; i++) {
        final u = (phase(.36, .75) * 2 + i / 8) % 1;
        c.drawCircle(Offset(x - 46 - 91 * u, 314 - 29 * u * u), 5 + 11 * u,
            Paint()..color = sun.withValues(alpha: .38 * (1 - u)));
      }
    }
    if (tower && !tank && hit > 0 && hit < .65) {
      c.drawOval(
          Rect.fromCenter(
              center: Offset(x, 313), width: 600 * hit, height: 132 * hit),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..color = sun.withValues(alpha: .65 - hit));
    }
    final sprint = mount ? math.sin(phase(.36, .79) * 6 * math.pi) : 0.0;
    // Hold the exact attack frame for the lifetime of its effect. Both
    // actor and attachment use the same scale, tilt, stride and foot origin.
    final firing = ranged && t >= (infantry ? .315 : .405) && t < .65;
    final tilt = tank
        ? 0.0
        : infantry
            ? -.045 * kick
            : modern && mount
                ? .035 * swing
                : -.15 * brace + swing * .16;
    final stride = step + sprint;
    final actorScale = tank ? .82 : .9;
    Offset anchor(double dx, double dy) {
      final v = Offset(dx, dy);
      return left +
          (Offset.fromDirection(v.direction + tilt, v.distance) -
                  Offset(0, stride.abs() * 6)) *
              actorScale;
    }

    c.save();
    c.translate(left.dx, left.dy);
    c.scale(actorScale);
    if (frames != null) {
      _actor(c, attacker, stride, firing ? 1 : swing, tilt);
    } else {
      _Soldier(c, attacker).paint(
          step: step + sprint,
          passing: passing,
          lean: -.15 * brace +
              (tower
                      ? .08
                      : king
                          ? .29
                          : .19) *
                  swing,
          action: swing,
          guard: brace,
          wind: 10 * march + 12 * swing,
          duck: (tower ? 1 : .58) * brace + stamp * (tower ? 1 : .3),
          crownLift: king ? pulse(.48, .74) : 0,
          cheer: win);
    }
    c.restore();
    if (infantry || tank) {
      final origin = tank ? anchor(92, -81) : anchor(88, -96);
      if (tank) {
        _shot(c, origin, target, phase(tankFlash, contact), heavy: true);
      } else {
        for (int i = 0; i < volley.length; i++) {
          final at = volley[i];
          final aim = target + Offset(-8, (i % 3 - 1) * 10.0);
          _shot(c, origin, aim, phase(at, at + .035), heavy: false);
        }
      }
    } else if (ranged && spell > 0 && hit < .29) {
      final opacity = 1 - hit / .29;
      if (dragon) {
        // Between the two open jaws in profile pose 9, not the forehead.
        final mouth = anchor(106, -87);
        final end = Offset.lerp(mouth, target, spell)!;
        final axis = end - mouth;
        final normal = Offset.fromDirection(axis.direction + math.pi / 2);
        // Continuous bright core, with a taper that never covers the jaw.
        c.drawLine(
            mouth,
            end,
            Paint()
              ..strokeWidth = 2.6 * opacity
              ..color = sun.withValues(alpha: opacity));
        for (int i = 20; i >= 0; i--) {
          final u = i / 20;
          final width = (2.5 + 22 * u * spell) * opacity;
          final flame = mouth +
              axis * u +
              normal * (8 * u * spell * math.sin(u * 11 - t * 68));
          glow(c, flame, width * 1.55, const Color(0xdfff4111));
          glow(c, flame, width, const Color(0xffffa020));
          c.drawCircle(flame, width * (.32 + .09 * math.sin(t * 82 + i)),
              Paint()..color = const Color(0xfffff6b5));
        }
      } else if (drone) {
        final lens = anchor(54, -87);
        final scan = target + Offset(0, 92 * (spell - .5));
        final beam = Path()
          ..moveTo(lens.dx, lens.dy)
          ..lineTo(scan.dx - 40, scan.dy)
          ..lineTo(scan.dx + 40, scan.dy)
          ..close();
        c.drawPath(beam, Paint()..color = moon.withValues(alpha: .3 * opacity));
        glow(c, lens, 18, moon);
        c.drawOval(
            Rect.fromCenter(center: scan, width: 80, height: 12),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = frost.withValues(alpha: opacity));
      } else if (modern || (mage && frames?.army == ArmySet.fantasy)) {
        final start = !modern
            ? anchor(57, -116)
            : queen
                ? anchor(79, -89)
                : anchor(56, -171);
        final point = Offset.lerp(start, target, spell)!;
        glow(c, point, 30, colour);
        c.drawLine(
            Offset.lerp(start, point, .45)!,
            point,
            Paint()
              ..strokeWidth = 3
              ..color = frost);
      } else {
        final origin = frames == null
            ? left + _Soldier.staffTip(swing, brace, king) * .9
            : (king ? anchor(112, -110) : anchor(114, -112));
        _spell(c, origin, target, spell, colour, opacity);
      }
    }
    if (hit > 0 && hit < .64) {
      _burst(c, target, hit / .64, tank || dragon ? sun : colour);
    }
    if (win > 0) {
      for (int i = 0; i < 3; i++) {
        _star(
            c,
            left + Offset(-56 + 55.0 * i, -196 - 22 * win - (i == 1 ? 20 : 0)),
            win * (i == 1 ? 12 : 8),
            sun);
      }
    }
    if (fade < 1) c.restore();
    c.restore();
  }

  void _shot(Canvas c, Offset start, Offset end, double u,
      {required bool heavy}) {
    if (u <= 0 || u >= 1) return;
    final flash = (1 - 1.6 * u).clamp(0.0, 1.0);
    final point = Offset.lerp(start, end, u)!;
    final tail = Offset.lerp(start, end, math.max(0, u - .29))!;
    final pen = Paint()..strokeCap = StrokeCap.round;
    if (flash > 0) {
      glow(c, start, (heavy ? 51 : 24) * flash, const Color(0xffff9221));
      _star(c, start, (heavy ? 24 : 10) * flash, sun);
    }
    if (heavy) {
      for (int i = 0; i < 6; i++) {
        final p = start + Offset((12 + i * 4) * u, (i - 3) * 9 * u - 9 * u);
        c.drawCircle(
            p, 4 + u * 13, pen..color = frost.withValues(alpha: .16 * (1 - u)));
      }
    }
    c.drawLine(
        tail,
        point,
        pen
          ..color = sun
          ..strokeWidth = heavy ? 7 : 3);
    c.drawLine(
        tail,
        point,
        pen
          ..color = frost
          ..strokeWidth = heavy ? 3 : 1.4);
    glow(c, point, heavy ? 21 : 9, sun);
    if (!heavy && u > .7) _star(c, end, 8 * (u - .7) / .3, sun);
  }

  void _actor(
      Canvas c, engine.Piece piece, double step, double attack, double tilt) {
    final pose = switch ((attack, step)) {
      (> .68, _) => 9,
      (_, > .35) => 7,
      (_, < -.35) => 8,
      _ => 6,
    };
    c.save();
    c.translate(0, -step.abs() * 6);
    c.rotate(tilt);
    frames!.draw(c, piece, pose, 228);
    c.restore();
  }

  void _reaction(Canvas c, Offset base, double u, Color colour) {
    final role = attacker.type;
    final launch = Curves.easeOut.transform(u);
    final arc = 4 * u * (1 - u);
    final gone = Curves.easeIn.transform(((u - .7) / .3).clamp(0.0, 1.0));
    if (gone >= 1) return;
    if (role == engine.PieceType.bishop &&
        (frames == null || frames?.army == ArmySet.citadel)) {
      _frog(c, base, u);
      return;
    }
    final (dx, dy, rotation, sx, sy) = switch (role) {
      engine.PieceType.rook when frames?.army == ArmySet.modern => (
          76 * launch,
          -66 * arc,
          1.15 * launch,
          1.0,
          1.0
        ),
      engine.PieceType.rook => (
          30 * launch,
          0.0,
          0.0,
          1 + .25 * launch,
          1 - .89 * Curves.easeOut.transform(math.min(1, u * 5))
        ),
      engine.PieceType.knight => (120 * u, -111 * arc, 4.6 * u, 1.0, 1.0),
      engine.PieceType.queen
          when frames?.army == ArmySet.fantasy ||
              frames?.army == ArmySet.modern =>
        (90 * u, -55 * arc, .8 * u, 1.0, 1.0),
      engine.PieceType.queen => (
          13 * math.sin(u * 7),
          -166 * launch,
          -.16 * math.sin(u * 11),
          1 - .53 * launch,
          1 - .53 * launch
        ),
      engine.PieceType.king => (
          150 * u,
          -18 * math.sin(u * 11).abs(),
          .48 * launch,
          1.0,
          1.0
        ),
      _ => (54 * launch, -56 * arc, 1.42 * launch, 1.0, 1.0),
    };
    final foot = base + Offset(dx, dy);
    final scale = .89 * (1 - gone);
    final centre = foot - Offset(0, sy * scale * 97);
    c.save();
    c.translate(centre.dx, centre.dy);
    c.rotate(rotation);
    c.scale(-scale * sx, scale * sy);
    c.translate(0, 97);
    if (frames != null) {
      _actor(c, defender, math.sin(u * math.pi * 6), 0, -.2);
    } else {
      _Soldier(c, defender).paint(
          shock: 1,
          step: math.sin(u * math.pi * 6),
          wind: 19,
          guard: 1,
          crownLift: arc);
    }
    c.restore();
    if (role == engine.PieceType.queen &&
        frames?.army != ArmySet.fantasy &&
        frames?.army != ArmySet.modern) {
      final r = (108 * sy + 12) * scale;
      final bubble = Rect.fromCircle(center: centre, radius: r);
      c.drawCircle(
          centre,
          r,
          Paint()
            ..shader = ui.Gradient.radial(centre, r, [
              Colors.transparent,
              const Color(0x303FD5FF),
              const Color(0xA2FF9CFF)
            ], const [
              0,
              .76,
              1
            ]));
      c.drawCircle(
          centre,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = frost);
      c.drawArc(
          bubble.deflate(r * .1),
          3.69,
          .68,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 5
            ..color = frost);
    } else if (role == engine.PieceType.rook || role == engine.PieceType.pawn) {
      for (int i = 0; i < 4; i++) {
        final a = i * math.pi * .5 + u * 7;
        _star(c, centre + Offset(43 * math.cos(a), -48 + 10 * math.sin(a)),
            (1 - gone) * 10, colour);
      }
    }
  }

  // The bishop's spell leaves a puzzled little frog hopping out of the arena.
  void _frog(Canvas c, Offset at, double u) {
    final hop = math.sin(u * math.pi * 2).abs();
    final x = at.dx + 165 * u * u;
    final y = at.dy - 57 * hop;
    c.save();
    c.translate(x, y);
    c.scale(1.0, .78 + .22 * hop);
    void oval(double x, double y, double w, double h, Color colour) {
      final box = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
      c.drawOval(box.inflate(2), Paint()..color = _Soldier.ink);
      c.drawOval(box, Paint()..color = colour);
    }

    const green = Color(0xFF6CD16B);
    for (final s in [-1.0, 1.0]) {
      oval(23 * s, -9, 31, 17, green);
    }
    oval(0, -24, 52, 47, green);
    oval(0, -19, 34, 29, const Color(0xFFF7F6A1));
    oval(0, -48, 72, 42, green);
    for (final s in [-1.0, 1.0]) {
      oval(s * 20, -64, 24, 28, Colors.white);
      oval(s * 20 - 3, -64, 9, 14, _Soldier.ink);
    }
    oval(0, -42, 9, 8, _Soldier.ink);
    c.restore();
    if (u < .4) {
      for (int i = 0; i < 9; i++) {
        final p = at + Offset(0, -65) + Offset.fromDirection(i * .7, u * 171);
        c.drawCircle(p, 36 * (1 - u / .4), Paint()..color = frost);
      }
    }
  }

  void _spell(Canvas c, Offset origin, Offset target, double t, Color colour,
      double opacity) {
    final king = attacker.type == engine.PieceType.king;
    final queen = attacker.type == engine.PieceType.queen;
    final point = Offset.lerp(origin, target, t)!;
    for (int i = -1; i <= 1; i++) {
      final y = i * (king ? 43.0 : 23.0);
      final end = point + Offset(0, y * t);
      final curve = Path()
        ..moveTo(origin.dx, origin.dy)
        ..quadraticBezierTo(
            point.dx - 31, point.dy + y - (king ? 0 : 45) * t, end.dx, end.dy);
      for (final w in [12.0, 3.0]) {
        c.drawPath(
            curve,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = w
              ..color = (w > 4 ? colour : frost)
                  .withValues(alpha: opacity * (w > 4 ? .33 : .93)));
      }
      if (queen) _star(c, end, 13 * opacity, moon);
    }
    if (king) {
      for (int i = 1; i <= 3; i++) {
        final p = Offset.lerp(origin, point, i / 3)!;
        c.drawArc(
            Rect.fromCenter(center: p, width: i * 24 * t, height: i * 45 * t),
            -1.1,
            2.2,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..color = colour.withValues(alpha: opacity));
      }
    }
    glow(c, point, 55, colour.withValues(alpha: opacity));
  }

  void _burst(Canvas c, Offset target, double t, Color colour) {
    glow(c, target, 102 * (1 - t), colour);
    for (int i = 0; i < 21; i++) {
      final ray = Offset.fromDirection(i * 2 * math.pi / 21);
      final p =
          target + ray * (18 + t * (67 + i % 4 * 18)) + Offset(0, 48 * t * t);
      if (i % 3 == 1) {
        _star(c, p, 14 * (1 - t), colour);
      } else {
        c.drawLine(
            p,
            p + ray * 21 * (1 - t),
            Paint()
              ..strokeWidth = 4 * (1 - t)
              ..strokeCap = StrokeCap.round
              ..color = frost.withValues(alpha: 1 - t));
      }
    }
  }

  void _star(Canvas c, Offset p, double r, Color colour) {
    if (r < .1) return;
    glow(c, p, r * 2, colour);
    final star = Path();
    for (int i = 0; i < 10; i++) {
      final v = p +
          Offset.fromDirection(
              -math.pi / 2 + i * math.pi / 5, (i.isEven ? 1 : .43) * r);
      if (i == 0) {
        star.moveTo(v.dx, v.dy);
      } else {
        star.lineTo(v.dx, v.dy);
      }
    }
    c.drawPath(star..close(), Paint()..color = _Soldier.pearl);
  }

  void _surprise(Canvas c, Offset at, double scale) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(-.22);
    c.scale(scale);
    for (final (w, colour) in const [(14.0, _Soldier.ink), (8.0, sun)]) {
      final paint = Paint()
        ..color = colour
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round;
      c.drawLine(const Offset(0, -34), const Offset(0, -15), paint);
      c.drawCircle(Offset.zero, w * .53, paint);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Encounter oldDelegate) =>
      oldDelegate.frames?.image != frames?.image ||
      oldDelegate.attacker != attacker ||
      oldDelegate.defender != defender ||
      oldDelegate.motion != motion;
}
