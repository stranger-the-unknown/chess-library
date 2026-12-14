import 'package:flutter/material.dart';

import '../models/chess_engine.dart' as engine;
import '../services/settings_service.dart';
import 'army_sheet.dart';
import 'board_background.dart';
import 'cinematic_board.dart';

/// A still board without move animation, hints, input listeners or game rules.
/// An editor position can temporarily have no kings, or several of them.
class StaticBoard3D extends StatelessWidget {
  const StaticBoard3D({
    super.key,
    required this.game,
    required this.flipped,
    this.surface,
    this.onSquare,
  });

  final engine.ChessGame? game;
  final bool flipped;
  final String? surface;
  final ValueChanged<int>? onSquare;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsService.instance;
    final board = surface ?? settings.boardSurface;
    final position = game;
    final thumbnail = onSquare == null;
    final (light, dark) = BoardAssets.squareColors(board);
    return LayoutBuilder(builder: (context, constraints) {
      final side = constraints.biggest.shortestSide;
      if (side <= 0) return const SizedBox.shrink();
      final camera = BoardCamera(side, settings.boardAngle);
      final plane = camera.surface(Stack(fit: StackFit.expand, children: [
        if (thumbnail)
          CustomPaint(painter: CheckerPainter(Color(light), Color(dark)))
        else
          BoardBackground(board: board),
        if (settings.boardModel != BoardModel.current)
          CustomPaint(painter: TileFinish(settings.boardModel)),
        if (!thumbnail)
          for (var i = 0; i < 64; i++)
            Positioned(
              left: (i % 8) * side / 8,
              top: (i ~/ 8) * side / 8,
              width: side / 8,
              height: side / 8,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSquare!(flipped ? 63 - i : i),
                ),
              ),
            ),
      ]));
      return RepaintBoundary(
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(
              painter: BoardPlinth(settings.boardModel,
                  surface: board,
                  angle: settings.boardAngle,
                  style: settings.coordinateStyle,
                  coordinates: !thumbnail && settings.showCoordinates,
                  flipped: flipped)),
          plane,
          if (position != null)
            IgnorePointer(
              child: ArmySheet(
                army: settings.soldiers ? settings.army : null,
                loading: () => const SizedBox.shrink(),
                builder: (frames) => CustomPaint(
                  painter: SculptedArmy(
                    game: position,
                    flipped: flipped,
                    motion: kAlwaysCompleteAnimation,
                    move: null,
                    dragFrom: null,
                    pointer: null,
                    capture: null,
                    duel: false,
                    soldiers: settings.soldiers,
                    frames: frames,
                    angle: settings.boardAngle,
                    selected: null,
                  ),
                ),
              ),
            ),
        ]),
      );
    });
  }
}
