import 'package:flutter/material.dart';

import '../models/chess_engine.dart' as engine;
import '../services/settings_service.dart';
import 'piece_widget.dart';
import 'static_board.dart';
import 'board_background.dart';

/// Bulmaca ve oyun listelerinde kullanılan küçük, etkileşimsiz tahta.
///
/// Kareler görsel yerine doğrudan çizilir: liste binlerce satır olabilir
/// ve her satırda bir görsel çözmek kaydırmayı belirgin biçimde yavaşlatır.
///
/// Renkler **seçili tahtadan**, taşlar **seçili takımdan** gelir; böylece
/// önizleme oyun tahtasıyla aynı görünür. Ahşap tahtalarda dokunun yerine
/// o tahtanın temsilî iki rengi kullanılır.
class MiniBoard extends StatelessWidget {
  final String fen;
  final double size;
  final bool flipped;

  /// Belirtilmezse ayarlardaki tahta kullanılır.
  final String? boardTheme;

  const MiniBoard({
    super.key,
    required this.fen,
    this.size = 64,
    this.flipped = false,
    this.boardTheme,
  });

  @override
  Widget build(BuildContext context) {
    engine.ChessGame? game;
    try {
      game = engine.ChessGame.fromFen(fen);
    } catch (_) {
      game = null;
    }

    final settings = SettingsService.instance;
    return ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          if (settings.cinematic) {
            return SizedBox.square(
                dimension: size,
                child: StaticBoard3D(
                    game: game, flipped: flipped, surface: boardTheme));
          }
          final theme = boardTheme ?? settings.boardTheme;
          final (light, dark) = BoardAssets.squareColors(theme);

          final square = size / 8;
          return ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                children: [
                  CustomPaint(
                    size: Size(size, size),
                    painter: CheckerPainter(Color(light), Color(dark)),
                  ),
                  if (game != null)
                    for (int i = 0; i < 64; i++)
                      if (game.board[i] != null)
                        Positioned(
                          left: (flipped ? 7 - i % 8 : i % 8) * square,
                          top: (flipped ? 7 - i ~/ 8 : i ~/ 8) * square,
                          width: square,
                          height: square,
                          child:
                              PieceWidget(piece: game.board[i]!, size: square),
                        ),
                ],
              ),
            ),
          );
        });
  }
}
