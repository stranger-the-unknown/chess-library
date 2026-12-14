import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../models/chess_engine.dart' as engine;
import '../services/settings_service.dart'
    show ArmySet, BoardModel, BoardAssets, BoardAngle, CoordinateStyle;
import 'army_sheet.dart';
import 'castle_motion.dart';

part 'board_model.dart';
part 'encounter.dart';
part 'soldiers.dart';

/// Coordinates in the original square board remain the source of truth for
/// the texture, hints, arrows, recording and hit tests.
class BoardCamera {
  BoardCamera._(
      this.size, this._depth, this._width, this._height, this._center);

  // Keep both rails and the back rank inside the square viewport.
  factory BoardCamera(double size, [BoardAngle angle = BoardAngle.normal]) =>
      switch (angle) {
        BoardAngle.steep => BoardCamera._(size, .04, .875, .80, .502),
        BoardAngle.normal => BoardCamera._(size, .16, .82, .73, .51),
        BoardAngle.cinematic => BoardCamera._(size, .245, .778, .63, .51),
      };

  final double size, _depth, _width, _height, _center;

  Matrix4 get plane => Matrix4.identity()
    ..setEntry(0, 0, _width)
    ..setEntry(1, 1, _height)
    ..setEntry(3, 1, -_depth / size);

  double scale(double y) => _width / (1 - _depth * (y / size - .5));

  Offset project(Offset p) {
    final k = scale(p.dy);
    return Offset(size * .5 + (p.dx - size * .5) * k,
        size * _center + (p.dy - size * .5) * k * _height / _width);
  }

  Offset unproject(Offset p) {
    final dy = p.dy / size - _center;
    final y = dy / (_height + dy * _depth);
    return Offset(size * .5 + (p.dx - size * .5) * (1 - y * _depth) / _width,
        size * (y + .5));
  }

  Widget surface(Widget child) => Transform.translate(
        offset: Offset(0, size * (_center - .5)),
        child: Transform(
            alignment: Alignment.center, transform: plane, child: child),
      );
}

class SculptedArmy extends CustomPainter {
  SculptedArmy({
    required this.game,
    required this.flipped,
    required this.motion,
    required this.move,
    required this.dragFrom,
    required this.pointer,
    required this.capture,
    required this.duel,
    required this.soldiers,
    this.frames,
    this.angle = BoardAngle.normal,
    this.touchDrag = false,
    required this.selected,
  }) : super(repaint: motion);

  final engine.ChessGame game;
  final bool flipped;
  final Animation<double> motion;
  final engine.ChessMove? move;
  final engine.Position? dragFrom;
  final Offset? pointer;
  final ({engine.Piece piece, engine.Position square})? capture;
  final bool duel;
  final bool soldiers;
  final ArmyFrames? frames;
  final BoardAngle angle;
  final bool touchDrag;
  final engine.Position? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = BoardCamera(s, angle);
    final cell = s / 8;
    Offset origin(engine.Position pos) => Offset(
          ((flipped ? 7 - pos.col : pos.col) + .5) * cell,
          ((flipped ? 7 - pos.row : pos.row) + (soldiers ? .77 : .62)) * cell,
        );
    void draw(engine.Piece piece, Offset at,
        {double lift = 0, double zoom = 1, bool ready = false, double? walk}) {
      final p = c.project(at);
      final unit = cell * c.scale(at.dy);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.scale(unit);
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(.055, .025), width: .88, height: .51),
          Paint()
            ..shader = ui.Gradient.radial(const Offset(0, 0), .46,
                [const Color(0xB0080910), const Color(0x00000000)]));
      canvas.translate(0, -lift);
      if (soldiers) {
        final facing =
            (piece.color == engine.Color.white) != flipped ? 1.0 : -1.0;
        final run = walk != null && walk > 0 && walk < 1;
        final speed = run ? math.sin(walk * math.pi) : 0.0;
        final phase = run ? walk * math.pi * 4 : 0.0;
        final stride = math.min(1.0, speed * 4);
        final sheet = frames;
        if (sheet != null) {
          final stance = facing > 0 ? 3 : 0;
          const strides = [0, 1, 0, 2];
          final pose = ready
              ? 1
              : run
                  ? strides[(walk * 8).floor() % 4]
                  : 0;
          canvas.translate(0, -.035 * stride.abs() * math.sin(phase).abs());
          sheet.draw(
              canvas, piece, stance + pose, zoom * (ready ? 1.24 : 1.08));
          canvas.restore();
          return;
        }
        final factor = zoom * (ready ? .005 : .00445);
        canvas.scale(factor * facing * 1.08, factor);
        if (run || ready) {
          _Soldier(canvas, piece).paint(
              step: stride * math.sin(phase),
              passing: stride * math.cos(phase),
              lean: .13 * speed,
              action: ready ? .46 : 0,
              wind: speed * 13,
              guard: ready ? .5 : 0);
        } else {
          _Soldier.atRest(canvas, piece);
        }
      } else {
        canvas.scale(zoom * .93, zoom * .84);
        Sculptures.paint(canvas, piece);
      }
      canvas.restore();
    }

    final dest = move?.to;
    final castle = CastleMotion.resolve(game, move);
    void drawRook(CastleMotion path) {
      if (path.to == dragFrom) return;
      draw(path.rook, path.rookPoint(origin(path.from), origin(path.to),
          cell, motion.value, flipped), walk: path.rookTime(motion.value));
    }
    final t = !duel
        ? castle?.kingTime(motion.value) ?? motion.value
        : motion.value < .2
            ? motion.value * 2.5
            : .5 + .5 * ((motion.value - .8) / .2).clamp(0.0, 1.0);
    for (int i = 0; i < 64; i++) {
      final index = flipped ? 63 - i : i;
      // Draw the captured piece in depth order, even if its square is
      // empty after the move. During a duel remove it behind the cutaway.
      if (index == capture?.square.index) {
        if (duel ? motion.value < Encounter.contact : t < .78) {
          draw(capture!.piece, origin(capture!.square),
              zoom: duel ? 1 : 1 - Curves.easeIn.transform(t / .78));
        }
      }
      final piece = game.board[index];
      if (piece == null) continue;
      final pos = engine.Position.fromIndex(index);
      if (pos == dragFrom || pos == dest || pos == castle?.to) continue;
      draw(piece, origin(pos), ready: pos == selected);
    }
    if (castle != null && !castle.inFront(flipped)) drawRook(castle);
    if (dest != null && dest != dragFrom) {
      final piece = game.pieceAt(dest);
      if (piece != null) {
        final end = origin(dest);
        final progress =
            soldiers ? t * t * (3 - 2 * t) : Curves.easeInOutCubic.transform(t);
        final point = Offset.lerp(origin(move!.from), end, progress)!;
        final arc = math.sin(t * math.pi);
        draw(piece, point,
            walk: t,
            lift: arc *
                (piece.type == engine.PieceType.knight
                    ? .50
                    : (soldiers ? 0 : .22)));
        if (capture != null && t > .58) {
          final progress = (t - .58) / .42;
          final hit = c.project(origin(capture!.square));
          final spark = Paint()
            ..strokeWidth = cell * .035
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFFFDF91).withValues(alpha: 1 - progress);
          for (int i = 0; i < 12; i++) {
            final ray = Offset.fromDirection(i * math.pi / 6, cell);
            canvas.drawLine(hit + ray * (.12 + .42 * progress),
                hit + ray * (.34 + .34 * progress), spark);
          }
        }
      }
    }
    if (castle != null && castle.inFront(flipped)) drawRook(castle);
    if (dragFrom != null && pointer != null) {
      final piece = game.pieceAt(dragFrom!);
      if (piece != null) {
        final at = c.unproject(pointer!);
        // Lift the figure, keeping its shadow and drop point under the finger.
        final unit = cell * c.scale(at.dy);
        final lift = touchDrag
            ? math.min(.85, math.max(.0, pointer!.dy / unit - 1.04))
            : .14;
        draw(piece, at, lift: lift, zoom: 1.17, ready: true);
      }
    }
  }

  @override
  bool shouldRepaint(SculptedArmy oldDelegate) => true;
}

/// Fixed camera. Build each of the twelve projected meshes once, in units
/// of a square. Ring profiles are (height, radius); their normals determine
/// the diffuse key, cool rim light and glossy highlights.
class Sculptures {
  static final _cache = <(engine.PieceType, engine.Color), ui.Picture>{};

  static void paint(Canvas canvas, engine.Piece piece) {
    final key = (piece.type, piece.color);
    canvas.drawPicture(_cache.putIfAbsent(key, () {
      final recorder = ui.PictureRecorder();
      final surface = Canvas(recorder, const Rect.fromLTRB(-2, -2, 4, 4));
      _Sculptor(surface, piece.color == engine.Color.white).build(piece.type);
      return recorder.endRecording();
    }));
  }
}

class _Sculptor {
  _Sculptor(this.canvas, this.ivory);
  final Canvas canvas;
  final bool ivory;
  static const gold = Color(0xFFE4AE5B);
  Color get deep => ivory ? const Color(0xFF715039) : const Color(0xFF070D19);
  Color get shine => ivory ? const Color(0xFFFFF9DE) : const Color(0xFF8098B8);

  void lathe(List<(double, double)> rings, {bool brass = false}) {
    const n = 36;
    final points = <Offset>[];
    final colors = <Color>[];
    final indices = <int>[];
    for (int i = 1; i < rings.length; i++) {
      final (z0, r0) = rings[i - 1];
      final (z1, r1) = rings[i];
      final angle = math.atan2(r0 - r1, z1 - z0);
      final nz = math.sin(angle), radial = math.cos(angle);
      for (int j = 0; j <= n; j++) {
        final a = 2 * math.pi * j / n;
        final x = math.cos(a), y = math.sin(a);
        final nx = radial * x, ny = radial * y;
        final key = math.max(0.0, -.72 * nx + .29 * ny + .63 * nz);
        final spec = math
            .pow(math.max(0.0, -.52 * nx + .79 * ny + .32 * nz), 14)
            .toDouble();
        final rim = math
            .pow(math.max(0.0, .94 * nx + .18 * ny + .28 * nz), 7)
            .toDouble();
        final diffuse = brass
            ? .29 + .70 * key
            : ivory
                ? .45 + .52 * key
                : .035 + .54 * key;
        final base = Color.lerp(brass ? const Color(0xFF693505) : deep,
            brass ? gold : shine, diffuse)!;
        final color = Color.lerp(
            base,
            brass || ivory ? const Color(0xFFFFF8DB) : const Color(0xFFC7E3FC),
            (spec * .7 + rim * .53).clamp(0.0, 1.0))!;
        final index = points.length;
        points.add(Offset(x * r0, .62 * y * r0 - .78 * z0));
        points.add(Offset(x * r1, .62 * y * r1 - .78 * z1));
        colors.addAll([color, color]);
        if (j < n && radial * math.sin(a + math.pi / n) * .78 + nz * .62 > 0) {
          indices.addAll(
              [index, index + 1, index + 2, index + 1, index + 3, index + 2]);
        }
      }
    }
    final mesh = ui.Vertices(ui.VertexMode.triangles, points,
        colors: colors, indices: indices);
    canvas.drawVertices(mesh, BlendMode.src, Paint()..isAntiAlias = true);
    mesh.dispose();
  }

  void build(engine.PieceType kind) {
    final pawn = kind == engine.PieceType.pawn;
    if (pawn) canvas.scale(.84);
    lathe(const [
      (0, .32),
      (.025, .365),
      (.07, .365),
      (.09, .34),
      (.12, .34),
      (.17, .29),
      (.18, .25),
      (.21, .26),
      (.23, .235),
      (.24, 0)
    ]);
    lathe(const [(.065, .368), (.09, .367), (.105, .34)], brass: true);
    switch (kind) {
      case engine.PieceType.pawn:
        stem(.51);
        ball(const Offset(0, -.535), .222);
      case engine.PieceType.knight:
        horse();
      case engine.PieceType.bishop:
        stem(.69);
        lathe(const [
          (.69, .06),
          (.78, .17),
          (.88, .205),
          (.96, .19),
          (1.13, .035),
          (1.14, 0)
        ]);
        canvas.drawLine(
            const Offset(-.12, -.845),
            const Offset(.014, -.681),
            Paint()
              ..color = deep
              ..strokeWidth = .037);
        ball(const Offset(0, -.91), .052, brass: true);
      case engine.PieceType.rook:
        lathe(const [
          (.23, .25),
          (.55, .205),
          (.62, .225),
          (.66, .29),
          (.83, .29),
          (.85, .26),
          (.85, 0)
        ]);
        lathe(const [(.60, .23), (.64, .26)], brass: true);
        canvas.drawOval(const Rect.fromLTRB(-.202, -.773, .202, -.55),
            Paint()..color = deep);
        for (int i = 0; i < 6; i++) {
          final a = math.pi * (i / 3 + .16);
          final p = Offset(.23 * math.cos(a), -.69 + .145 * math.sin(a));
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: p, width: .132, height: .145),
                  const Radius.circular(.015)),
              metal());
          canvas.drawOval(
              Rect.fromCenter(
                  center: p - const Offset(0, .067), width: .131, height: .064),
              Paint()..color = shine);
        }
      case engine.PieceType.queen:
        stem(.72);
        lathe(const [(.73, .12), (.92, .245), (.98, .25), (.98, 0)]);
        lathe(const [(.925, .252), (.98, .264), (.99, .23)], brass: true);
        for (int i = -2; i <= 2; i++) {
          final p = Offset(i * .131, -.936 + .046 * i.abs());
          final q = Offset(i * .096, -.704);
          canvas.drawPath(
              Path()
                ..moveTo(q.dx - .065, q.dy)
                ..lineTo(p.dx, p.dy)
                ..lineTo(q.dx + .065, q.dy)
                ..close(),
              metal());
          ball(p, .052, brass: true);
        }
      case engine.PieceType.king:
        stem(.77);
        lathe(const [
          (.76, .12),
          (.83, .214),
          (.96, .268),
          (1.01, .24),
          (1.01, 0)
        ]);
        lathe(const [(.954, .27), (.99, .266), (1.005, .243)], brass: true);
        final cross = Path()
          ..moveTo(0, -.79)
          ..lineTo(0, -1.09)
          ..moveTo(-.135, -.994)
          ..lineTo(.135, -.994);
        canvas.drawPath(
            cross,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = deep
              ..strokeWidth = .105);
        canvas.drawPath(
            cross,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = gold
              ..strokeWidth = .074);
    }
  }

  Paint metal() => Paint()
    ..shader = ui.Gradient.linear(const Offset(-.31, 0), const Offset(.31, 0), [
      deep,
      shine,
      ivory ? const Color(0xFFE6CB9F) : const Color(0xFF273855),
      deep,
      shine
    ], [
      0,
      .25,
      .42,
      .86,
      1
    ]);

  void stem(double h) {
    lathe([
      (.225, .23),
      (.29, .185),
      (h * .79, .115),
      (h - .10, .124),
      (h - .056, .21),
      (h - .025, .225),
      (h, .165),
      (h, 0)
    ]);
    lathe([(h - .074, .195), (h - .044, .22), (h - .024, .216)], brass: true);
  }

  void ball(Offset center, double radius, {bool brass = false}) {
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = ui.Gradient.radial(
              center - Offset(radius * .34, radius * .49), radius * 1.59, [
            const Color(0xFFFFFDF1),
            brass ? gold : shine,
            brass ? const Color(0xFF934A16) : deep,
            brass ? gold : shine
          ], [
            0,
            .22,
            .79,
            1
          ]));
  }

  void horse() {
    if (!ivory) canvas.scale(-1, 1);
    final shape = Path()
      ..moveTo(-.25, -.18)
      ..quadraticBezierTo(-.33, -.64, -.11, -.826)
      ..lineTo(-.09, -.987)
      ..lineTo(.035, -.88)
      ..lineTo(.155, -.914)
      ..lineTo(.149, -.786)
      ..lineTo(.329, -.572)
      ..lineTo(.281, -.464)
      ..lineTo(.114, -.478)
      ..lineTo(.028, -.571)
      ..quadraticBezierTo(-.04, -.395, .222, -.19)
      ..quadraticBezierTo(.01, -.096, -.25, -.18)
      ..close();
    canvas.drawPath(
        shape.shift(const Offset(.026, .024)), Paint()..color = deep);
    canvas.drawPath(shape, metal());
    canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = shine
          ..strokeWidth = .014);
    for (int i = 0; i < 5; i++) {
      final z = i * .09;
      canvas.drawLine(
          Offset(-.104 - z * .30, -.78 + z),
          Offset(-.224 - z * .32, -.704 + z),
          Paint()
            ..color = gold
            ..strokeWidth = .021);
    }
    canvas.drawCircle(const Offset(.093, -.722), .044, Paint()..color = deep);
    canvas.drawCircle(const Offset(.099, -.731), .022, Paint()..color = gold);
    canvas.drawLine(
        const Offset(.175, -.516),
        const Offset(.248, -.631),
        Paint()
          ..color = gold
          ..strokeWidth = .027);
  }
}

/// A close-up of the same set used in play.
class StudioCover extends CustomPainter {
  const StudioCover(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .81, size.height * .46);
    final radius = math.min(size.width * .18, size.height * .38);
    canvas.drawCircle(
        center,
        radius * 1.65,
        Paint()
          ..shader = ui.Gradient.radial(center, radius * 1.65,
              [accent.withValues(alpha: .66), accent.withValues(alpha: 0)]));
    for (final multiple in [1.0, 1.08]) {
      canvas.drawCircle(
          center,
          radius * multiple,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0x66F5D6A3)
            ..strokeWidth = .8);
    }
    void display(engine.Piece piece, double x, double y, double scale) {
      canvas.save();
      canvas.translate(center.dx + radius * x, center.dy + radius * y);
      canvas.scale(radius * scale);
      canvas.drawOval(const Rect.fromLTRB(-.42, -.14, .47, .27),
          Paint()..color = Colors.black38);
      Sculptures.paint(canvas, piece);
      canvas.restore();
    }

    display(const engine.Piece(engine.PieceType.king, engine.Color.black), .34,
        .55, 1.45);
    display(const engine.Piece(engine.PieceType.knight, engine.Color.white),
        -.30, .84, 1.38);
  }

  @override
  bool shouldRepaint(StudioCover oldDelegate) => accent != oldDelegate.accent;
}
