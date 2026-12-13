part of 'cinematic_board.dart';

/// Rails and labels live outside the hit-tested playing plane.
class BoardPlinth extends CustomPainter {
  const BoardPlinth(this.model,
      {required this.flipped, required this.coordinates});
  final BoardModel model;
  final bool flipped, coordinates;

  (Color, Color, Color, Color) get palette => switch (model) {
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

  Color get ink => palette.$3;
  Color get rail => palette.$1;
  String file(int i) => 'abcdefgh'[flipped ? 7 - i : i];
  String rank(int i) => (flipped ? i + 1 : 8 - i).toString();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final camera = BoardCamera(s);
    final (wood, edge, letter, back) = palette;
    final corners = [Offset.zero, Offset(s, 0), Offset(s, s), Offset(0, s)]
        .map(camera.project)
        .toList();
    final outline = Path()..addPolygon(corners, true);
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
    void layer(double drop, double width, Color color) {
      canvas.drawPath(
          outline.shift(Offset(0, s * drop)),
          p
            ..strokeWidth = width * s
            ..color = color);
    }

    final thickness = switch (model) {
      BoardModel.walnut => .031,
      BoardModel.palace => .021,
      BoardModel.obsidian => .012,
      BoardModel.current => .025,
    };
    layer(thickness + .004, .094, const Color(0xff08080c));
    layer(thickness, .092, Color.lerp(wood, Colors.black, .55)!);
    layer(thickness * .68, .09, edge);
    layer(thickness * .48, .092, Color.lerp(wood, Colors.black, .34)!);
    layer(0, .093, edge);
    layer(0, .087, wood);
    if (model == BoardModel.walnut) {
      for (int i = 0; i < 9; i++) {
        layer(.0008 * math.sin(i), .008 + i * .009,
            i.isEven ? const Color(0x0fffce9a) : const Color(0x17090000));
      }
    }
    layer(0, .008, edge);
    layer(0, .004, Color.lerp(wood, Colors.black, .55)!);
    p.style = PaintingStyle.fill;
    for (final corner in corners) {
      final x = corner.dx + (corner.dx < s / 2 ? -1 : 1) * s * .018;
      final y = corner.dy + (corner.dy < s / 2 ? -1 : 1) * s * .018;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.pi / 4);
      if (model == BoardModel.obsidian) {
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
    void label(String text, Offset center) {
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
      painter.paint(
          canvas, center - Offset(painter.width / 2, painter.height / 2));
      painter.dispose();
    }

    for (int i = 0; i < 8; i++) {
      final center = (i + .5) * s / 8;
      label(file(i), camera.project(Offset(center, s)) + Offset(0, s * .023));
      label(rank(i), camera.project(Offset(0, center)) - Offset(s * .023, 0));
      label(rank(i), camera.project(Offset(s, center)) + Offset(s * .023, 0));
    }
  }

  @override
  bool shouldRepaint(BoardPlinth oldDelegate) =>
      oldDelegate.model != model ||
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
