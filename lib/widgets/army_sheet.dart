import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/chess_engine.dart' as engine;
import '../services/settings_service.dart';

/// Front, rear, profile. Each view has a rest pose and two strides.
/// The last row of each team is the attack pose.
class ArmyFrames {
  const ArmyFrames(this.army, this.image);

  final ArmySet army;
  final ui.Image image;

  void draw(Canvas canvas, engine.Piece piece, int pose, double width) {
    final row = (piece.color == engine.Color.white ? 0 : 10) + pose;
    final cell = image.width / 6;
    final source =
        Rect.fromLTWH(piece.type.index * cell, row * cell, cell, cell);
    // In Blender the boots sit 66 world units below the tile centre.
    // The wider attack is offset in the atlas to keep its tip inside the cell.
    final x =
        pose == 9 && army != ArmySet.modern ? -width * 64 / 166 : -width / 2;
    final dest = Rect.fromLTWH(x, -width * 149 / 166, width, width);
    canvas.drawImageRect(image, source.deflate(.5), dest,
        Paint()..filterQuality = FilterQuality.medium);
  }
}

/// One selected atlas per board. Let Flutter's image cache share it across
/// boards. The procedural figures remain available while the asset loads.
class ArmySheet extends StatefulWidget {
  const ArmySheet({super.key, required this.army, required this.builder});

  final ArmySet? army;
  final Widget Function(ArmyFrames?) builder;

  @override
  State<ArmySheet> createState() => _ArmySheetState();
}

class _ArmySheetState extends State<ArmySheet> {
  ImageStream? _stream;
  ImageInfo? _info;
  late final _listener = ImageStreamListener(_onImage);

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(ArmySheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.army != oldWidget.army) _resolve();
  }

  void _onImage(ImageInfo info, bool synchronous) {
    _info?.dispose();
    _info = info;
    if (!synchronous) setState(() {});
  }

  void _resolve() {
    _release();
    final army = widget.army;
    if (army == null || army == ArmySet.miniature) return;
    _stream = AssetImage('assets/armies/${army.name}.webp')
        .resolve(ImageConfiguration.empty);
    _stream!.addListener(_listener);
  }

  void _release() {
    _stream?.removeListener(_listener);
    _stream = null;
    _info?.dispose();
    _info = null;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget
      .builder(_info == null ? null : ArmyFrames(widget.army!, _info!.image));
}
