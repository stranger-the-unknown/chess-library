import 'package:chess_pgn_reader/models/chess_engine.dart';
import 'package:chess_pgn_reader/widgets/castle_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final side in ['w', 'b']) {
    for (final short in [true, false]) {
      final rank = side == 'w' ? 1 : 8;
      test('Castle $side ${short ? 'short' : 'long'}: king leads, then overlap',
          () {
        final game =
            ChessGame.fromFen('r3k2r/8/8/8/8/8/8/R3K2R $side KQkq - 0 1');
        final move = ChessMove(
            from: Position.fromAlgebraic('e$rank'),
            to: Position.fromAlgebraic('${short ? 'g' : 'c'}$rank'));
        expect(game.makeMove(move), isTrue);
        final path = CastleMotion.resolve(game, move)!;
        expect(path.from.algebraic, '${short ? 'h' : 'a'}$rank');
        expect(path.to.algebraic, '${short ? 'f' : 'd'}$rank');
        expect(path.kingTime(.15), greaterThan(0));
        expect(path.rookTime(.15), 0);
        expect(path.kingTime(.6), lessThan(1));
        expect(path.rookTime(.6), greaterThan(0));
        expect(path.kingTime(.9), 1);
        expect(path.rookTime(.9), lessThan(1));
        for (final flipped in [false, true]) {
          const a = Offset(0, 0), b = Offset(2, 0);
          expect(path.rookPoint(a, b, 1, 0, flipped), a);
          expect((path.rookPoint(a, b, 1, 1, flipped) - b).distance,
              lessThan(1e-8));
          final mid = path.rookPoint(a, b, 1, .6, flipped);
          expect(mid.dy.isNegative, (rank == 1) != flipped);
        }
      });
    }
  }
  test('A non-king two-file move is never a castle', () {
    final game = ChessGame.fromFen('4k3/8/8/8/8/8/K7/5RQ1 b - - 0 1');
    expect(
        CastleMotion.resolve(
            game,
            ChessMove(
                from: Position.fromAlgebraic('e1'),
                to: Position.fromAlgebraic('g1'))),
        isNull);
  });
}
