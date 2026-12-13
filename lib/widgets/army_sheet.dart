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
/// boards. Null frames mean a deliberate choice of non-atlas pieces.
class ArmySheet extends StatefulWidget {
  const ArmySheet({
    super.key,
    required this.army,
    required this.builder,
    required this.loading,
  });

  static AssetImage asset(ArmySet army) =>
      AssetImage('assets/armies/${army.name}.webp');

  final Widget Function() loading;

  final ArmySet? army;
  final Widget Function(ArmyFrames?) builder;

  @override
  State<ArmySheet> createState() => _ArmySheetState();
}

class _ArmySheetState extends State<ArmySheet> {
  ImageStream? _stream;
  ImageInfo? _info;
  bool _failed = false;
  late final _listener = ImageStreamListener(_onImage, onError: (error, stack) {
    if (mounted) setState(() => _failed = true);
  });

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
    _failed = false;
    _info = info;
    if (!synchronous) setState(() {});
  }

  void _resolve() {
    _release();
    _failed = false;
    final army = widget.army;
    if (army == null || army == ArmySet.miniature) return;
    _stream = ArmySheet.asset(army).resolve(ImageConfiguration.empty);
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
  Widget build(BuildContext context) {
    if (_stream == null) return widget.builder(null);
    if (_failed) {
      return Center(
        child: IconButton(
          tooltip: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
          onPressed: () => setState(_resolve),
          icon: const Icon(Icons.refresh),
        ),
      );
    }
    if (_info == null) return widget.loading();
    return widget.builder(ArmyFrames(widget.army!, _info!.image));
  }
}
