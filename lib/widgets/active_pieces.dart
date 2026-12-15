import 'package:flutter/material.dart';

import '../models/chess_engine.dart' as engine;
import '../services/settings_service.dart';
import 'army_sheet.dart';
import 'cinematic_board.dart';
import 'piece_widget.dart';

typedef PieceIcon = Widget Function(engine.Piece piece, double size);

/// Resolve the selected set once for an entire row or palette. Never
/// substitute the last 2D set while an army atlas is being decoded.
class ActivePieces extends StatelessWidget {
  const ActivePieces({super.key, required this.builder});
  final Widget Function(PieceIcon icon) builder;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsService.instance;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        if (!settings.cinematic) {
          return builder(
              (piece, size) => PieceWidget(piece: piece, size: size));
        }
        return ArmySheet(
          army: settings.soldiers ? settings.army : null,
          loading: () =>
              builder((piece, size) => SizedBox.square(dimension: size)),
          builder: (frames) => builder((piece, size) => SizedBox.square(
                dimension: size,
                child: CustomPaint(
                    painter: PiecePortrait(piece, settings.soldiers, frames)),
              )),
        );
      },
    );
  }
}
