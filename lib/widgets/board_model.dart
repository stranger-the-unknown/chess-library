part of 'cinematic_board.dart';

/// Rails and labels live outside the hit-tested playing plane.
class BoardPlinth extends CustomPainter {
  const BoardPlinth(this.model,
      {required this.flipped,
      required this.coordinates,
      this.surface,
      this.angle = BoardAngle.normal,
      this.style = CoordinateStyle.real});
  final BoardAngle angle;
  final CoordinateStyle style;
  final String? surface;
  final BoardModel model;
  final bool flipped, coordinates;

  (Color, Color, Color, Color) get palette => switch (model) {
        BoardModel.gallery => _galleryPalette(surface ?? model.surface!),
        BoardModel.current => const (
            Color(0xff30261e),
            Color(0xffdfb97b),
            Color(0xffffe4b5),
            Color(0xff182538)
          ),
        BoardModel.walnut => const (
            Color(0xff492417),
            Color(0xffedb45b),
            Color(0xffffe7b5),
            Color(0xff33231e)
          ),
        BoardModel.palace => const (
            Color(0xffe4e3da),
            Color(0xffa87736),
            Color(0xff1d334e),
            Color(0xff465b74)
          ),
        BoardModel.obsidian => const (
            Color(0xff101f28),
            Color(0xff51c7ba),
            Color(0xffa1fff1),
            Color(0xff173b3d)
          ),
      };

  // Use the square colours also for textured assets. Keep a dark rail and
  // light lettering even for low-contrast boards such as Olive and Sand.
  static (Color, Color, Color, Color) _galleryPalette(String name) {
    final (light, dark) = BoardAssets.squareColors(name);
    final wood = _timber.contains(name);
    return (
      Color.lerp(Color(dark), const Color(0xff0a0a10), .62)!,
      wood
          ? const Color(0xffe7af64)
          : Color.lerp(Color(light), Color(dark), .3)!,
      Color.lerp(Color(light), Colors.white, .65)!,
      Color.lerp(Color(dark), const Color(0xff141624), .52)!,
    );
  }

  static const _timber = {
    'dark_wood',
    'walnut',
    'oak',
    'wood',
    'wood2',
    'wood3',
    'wood4',
    'maple',
    'maple2',
    'olive',
  };
  bool get _wood =>
      model == BoardModel.walnut ||
      model == BoardModel.gallery && _timber.contains(surface);

  Color get ink => palette.$3;
  Color get rail => palette.$1;
  String file(int i) => 'abcdefgh'[flipped ? 7 - i : i];
  String rank(int i) => (flipped ? i + 1 : 8 - i).toString();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final camera = BoardCamera(s, angle);
    final (wood, edge, letter, back) = palette;
    final corners = [Offset.zero, Offset(s, 0), Offset(s, s), Offset(0, s)]
        .map(camera.project)
        .toList();
    final outline = Path()..addPolygon(corners, true);
    // Leave space for the back rank's crowns and wings below the top files.
    final frame = Path()
      ..addPolygon([
        corners[0] - Offset(0, s * .042),
        corners[1] - Offset(0, s * .042),
        ...corners.skip(2),
      ], true);
    final p = Paint();
    canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * .036)),
        p
          ..shader = ui.Gradient.radial(
              Offset(.43 * s, .13 * s), s, [back, const Color(0xff080d16)]));
    p.shader = null;
    p.style = PaintingStyle.stroke;
    p.strokeJoin =
        model == BoardModel.palace ? StrokeJoin.round : StrokeJoin.bevel;
    void layer(double drop, double width, Color color, {bool inner = false}) {
      canvas.drawPath(
          (inner ? outline : frame).shift(Offset(0, s * drop)),
          p
            ..strokeWidth = width * s
            ..color = color);
    }

    final thickness = switch (model) {
      BoardModel.walnut => .031,
      BoardModel.palace => .021,
      BoardModel.obsidian => .012,
      BoardModel.current => .025,
      BoardModel.gallery => _wood ? .031 : .019,
    };
    layer(thickness + .004, .094, const Color(0xff08080c));
    layer(thickness, .092, Color.lerp(wood, Colors.black, .55)!);
    layer(thickness * .68, .09, edge);
    layer(thickness * .48, .092, Color.lerp(wood, Colors.black, .34)!);
    layer(0, .093, edge);
    layer(0, .087, wood);
    if (_wood) {
      for (int i = 0; i < 9; i++) {
        layer(.0008 * math.sin(i), .008 + i * .009,
            i.isEven ? const Color(0x0fffce9a) : const Color(0x17090000));
      }
    }
    layer(0, .008, edge, inner: true);
    layer(0, .004, Color.lerp(wood, Colors.black, .55)!, inner: true);
    p.style = PaintingStyle.fill;
    for (final corner in corners) {
      final x = corner.dx + (corner.dx < s / 2 ? -1 : 1) * s * .018;
      final y = corner.dy + (corner.dy < s / 2 ? -.061 : .018) * s;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.pi / 4);
      if (model == BoardModel.gallery && !_wood) {
        canvas.drawCircle(Offset.zero, s * .012, p..color = edge);
        canvas.drawCircle(Offset.zero, s * .008, p..color = wood);
        canvas.drawRect(
            Rect.fromCenter(
                center: Offset.zero, width: s * .008, height: s * .008),
            p..color = edge);
      } else if (model == BoardModel.obsidian) {
        canvas.drawCircle(Offset.zero, s * .007, p..color = edge);
      } else {
        final r = s * (model == BoardModel.palace ? .017 : .012);
        canvas.drawRect(Rect.fromLTRB(-r, -r, r, r), p..color = edge);
        canvas.drawRect(Rect.fromLTRB(-r * .65, -r * .65, r * .65, r * .65),
            p..color = wood);
        canvas.drawCircle(Offset.zero, r * .3, p..color = edge);
      }
      canvas.restore();
    }
    if (!coordinates) return;
    void label(String text, Offset center, {bool opposite = false}) {
      final painter = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
              text: text,
              style: TextStyle(
                  color: letter,
                  fontSize: s * .029,
                  height: 1,
                  fontWeight: FontWeight.w700)));
      painter.layout();
      canvas.save();
      canvas.translate(center.dx, center.dy);
      if (opposite) canvas.rotate(math.pi);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      painter.dispose();
    }

    for (final mark in labels(camera)) {
      label(mark.text, mark.center, opposite: mark.opposite);
    }
  }

  /// Files and ranks always follow the displayed squares. Only the glyph
  /// orientation changes when a rail is read from the other seat.
  Iterable<({String text, Offset center, bool opposite})> labels(
      BoardCamera camera) sync* {
    if (!coordinates) return;
    final s = camera.size;
    final real = style == CoordinateStyle.real;
    for (int i = 0; i < 8; i++) {
      final mid = (i + .5) * s / 8;
      if (real) {
        yield (
          text: file(i),
          center: camera.project(Offset(mid, 0)) - Offset(0, s * .064),
          opposite: true
        );
        yield (
          text: rank(i),
          center: camera.project(Offset(0, mid)) - Offset(s * .023, 0),
          opposite: false
        );
      }
      yield (
        text: file(i),
        center: camera.project(Offset(mid, s)) + Offset(0, s * .023),
        opposite: false
      );
      yield (
        text: rank(i),
        center: camera.project(Offset(s, mid)) + Offset(s * .023, 0),
        opposite: real
      );
    }
  }

  @override
  bool shouldRepaint(BoardPlinth oldDelegate) =>
      oldDelegate.model != model ||
      oldDelegate.surface != surface ||
      oldDelegate.angle != angle ||
      oldDelegate.style != style ||
      oldDelegate.flipped != flipped ||
      oldDelegate.coordinates != coordinates;
}

/// Raised wood, polished marble, or inset slate tiles.
class TileFinish extends CustomPainter {
  const TileFinish(this.model);
  final BoardModel model;
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    final p = Paint();
    final night = model == BoardModel.obsidian;
    final marble = model == BoardModel.palace;
    for (int i = 0; i < 64; i++) {
      final r = Rect.fromLTWH(i % 8 * cell, i ~/ 8 * cell, cell, cell);
      if (night || (marble && (i % 8 + i ~/ 8).isOdd)) {
        final light = (i % 8 + i ~/ 8).isEven;
        canvas.drawRect(
            r,
            p
              ..color = night
                  ? (light ? const Color(0x8062a69f) : const Color(0xd4061220))
                  : const Color(0x9f142c4e));
      }
      p.strokeWidth = cell *
          (night
              ? .028
              : marble
                  ? .012
                  : .018);
      p.color = const Color(0x55ffffff);
      canvas.drawLine(r.topLeft, r.topRight, p);
      canvas.drawLine(r.topLeft, r.bottomLeft, p);
      p.color = const Color(0x5904070d);
      canvas.drawLine(r.bottomLeft, r.bottomRight, p);
      canvas.drawLine(r.topRight, r.bottomRight, p);
      if (night) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                r.deflate(cell * .05), Radius.circular(cell * .05)),
            p
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * .009
              ..color = const Color(0x606fd3ce));
        p.style = PaintingStyle.fill;
      }
    }
  }

  @override
  bool shouldRepaint(TileFinish oldDelegate) => oldDelegate.model != model;
}
