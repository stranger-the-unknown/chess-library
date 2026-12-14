import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../models/chess_engine.dart';

/// Both pieces follow one clock. The king leads by 20% of the move;
/// the rook passes on the inside of the rank to stay in the viewport.
class CastleMotion {
  CastleMotion._(this.rook, this.from, this.to);

  final Piece rook;
  final Position from, to;

  static CastleMotion? resolve(ChessGame game, ChessMove? move) {
    if (move == null ||
        move.from.col != 4 ||
        move.from.row != move.to.row ||
        (move.to.col - 4).abs() != 2) {
      return null;
    }
    final king = game.pieceAt(move.to);
    if (king == null || king.type != PieceType.king) return null;
    final row = king.color == Color.white ? 7 : 0;
    if (row != move.to.row) return null;
    final short = move.to.col == 6;
    final to = Position(row, short ? 5 : 3);
    final from = Position(row, short ? 7 : 0);
    final piece = game.pieceAt(to);
    if (piece == null ||
        piece.type != PieceType.rook ||
        piece.color != king.color ||
        game.pieceAt(from) != null) {
      return null;
    }
    return CastleMotion._(piece, from, to);
  }

  double kingTime(double t) => (t / .84).clamp(0.0, 1.0);
  double rookTime(double t) => ((t - .20) / .80).clamp(0.0, 1.0);
  bool inFront(bool flipped) => (from.row == 0) != flipped;

  Offset rookPoint(
      Offset start, Offset end, double cell, double t, bool flipped) {
    final u = rookTime(t);
    final slide = u * u * (3 - 2 * u);
    final detour = math.sin(math.pi * u) * .68 * cell;
    return Offset.lerp(start, end, slide)! +
        Offset(0, inFront(flipped) ? detour : -detour);
  }
}
