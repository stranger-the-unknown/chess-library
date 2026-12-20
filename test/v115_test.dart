import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/pgn_parser.dart';
import 'package:chess_pgn_reader/models/analysis_lines.dart';
import 'package:chess_pgn_reader/models/chess_engine.dart' as engine;
import 'package:chess_pgn_reader/models/move_entry.dart';
import 'package:chess_pgn_reader/models/playlist.dart';
import 'package:chess_pgn_reader/screens/game_screen.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';
import 'package:chess_pgn_reader/widgets/move_list.dart';
import 'package:chess_pgn_reader/widgets/piece_widget.dart';
import 'roboto_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'soundEnabled': false,
      'soundDefaultsRestored': true,
      'vibrationEnabled': false,
    });
    await SettingsService.instance.load();
    Strings.language = AppLanguage.turkish;
  });
  tearDown(() => Strings.language = AppLanguage.system);

  test('nested and sibling variations survive PGN and saved game round trips',
      () {
    final game = PgnParser.parseAll(
            '1.e4 (1.d4 d5) e5 (1...c5 2.Nf3 (2.Nc3 Nc6) d6) (1...e6 2.d4) 2.Nf3 Nc6 *')
        .single;
    expect(game.uciMoves, ['e2e4', 'e7e5', 'g1f3', 'b8c6']);
    expect(game.variations, [
      ['d2d4', 'd7d5'],
      ['e2e4', 'c7c5', 'g1f3', 'd7d6'],
      ['e2e4', 'c7c5', 'b1c3', 'b8c6'],
      ['e2e4', 'e7e6', 'd2d4']
    ]);
    final saved = SavedGame(
        name: 'Test',
        createdAt: DateTime.now(),
        uciMoves: game.uciMoves,
        variations: game.variations);
    final copy = SavedGame.fromJson(jsonDecode(jsonEncode(saved.toJson())));
    final pgn = PgnParser.buildPgn(
        uciMoves: copy.uciMoves, variations: copy.variations);
    final parsed = PgnParser.parseAll(pgn).single;
    expect(parsed.variations, game.variations);
    expect(parsed.uciMoves, game.uciMoves);
    expect(parsed.isClean, isTrue);
  });

  test('a black-to-move PGN uses the original FEN number', () {
    const fen = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 17';
    final pgn = PgnParser.buildPgn(uciMoves: [
      'e7e5',
      'g1f3'
    ], variations: [
      ['c7c5', 'g1f3']
    ], startFen: fen);
    expect(pgn, contains('17... e5 (17... c5 18. Nf3) 18. Nf3'));
    expect(PgnParser.parseAll(pgn).single.variations, [
      ['c7c5', 'g1f3']
    ]);
  });

  test('wrong first move, promote current branch and replay without duplicates',
      () {
    final lines = AnalysisLines();
    final board = engine.ChessGame();
    final moves = MoveEntry.fromUciList(['e2e4', 'e7e5', 'g1f3']);
    lines.current.addAll(moves);
    final d4 = MoveEntry.play(board, board.moveFromUci('d2d4')!);
    expect(lines.play(-1, d4), isTrue);
    expect(lines.mainMoves, ['e2e4', 'e7e5', 'g1f3']);
    lines.promote(1);
    expect(lines.selected, 0);
    expect(lines.mainMoves, ['d2d4']);
    expect(lines.play(-1, moves.first), isFalse);
    expect(lines.play(0, moves[1]), isFalse);
    expect(lines.current.last.uci, 'g1f3');
    expect(lines.variations, [
      ['e2e4', 'e7e5', 'g1f3']
    ]);
    lines.removeVariation(1);
    expect(lines.selected, 0);
    expect(lines.mainMoves, ['d2d4']);
    expect(lines.variations, isEmpty);
  });

  test('old games do not gain empty variations in backup files', () {
    final old = SavedGame.fromJson({
      'name': 'Game',
      'uciMoves': ['e2e4']
    });
    expect(old.variations, isEmpty);
    expect(old.toJson(), isNot(contains('variations')));
  });

  test('sound profile persists across reload', () async {
    final s = SettingsService.instance;
    expect(s.soundBalance, 0);
    s.soundBalance = 1;
    await pumpEventQueue();
    await s.load();
    expect(s.soundBalance, 1);
  });

  testWidgets('all small-screen piece sets rasterize', (tester) async {
    await tester.runAsync(() async {
      for (final set in BoardAssets.pieceSets) {
        final provider = SmoothPieceImage(BoardAssets.piecePath(set, 'wn'));
        final stream = provider.resolve(ImageConfiguration.empty);
        final frame = await _frame(stream);
        expect(frame.image.width, 240);
        frame.dispose();
      }
    });
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(363, 640), const Size(800, 400)]) {
    testWidgets('Edit a copy, branch, switch, promote and delete at $size',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      await tester.runAsync(loadRoboto);
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(fontFamily: 'Roboto'),
          home: const GameScreen(pgnContent: '1.e4 e5 2.Nf3 *')));
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target.first);
        await tester.tap(target.first);
        await tester.pumpAndSettle();
      }

      Future<void> play(String uci) async {
        final board =
            tester.widget<ChessBoardWidget>(find.byType(ChessBoardWidget));
        board.onMove!(board.game.moveFromUci(uci)!);
        await tester.pumpAndSettle();
      }

      List<String> moves() => tester
          .widget<MoveList>(find.byType(MoveList))
          .moves
          .map((e) => e.uci)
          .toList();
      await tap(find.byTooltip(t('game.forward')));
      await tap(find.byType(PopupMenuButton<String>));
      await tap(find.text(t('game.editCopy')));
      final extent = tester.getSize(find.byType(ChessBoardWidget));
      await play('c7c5');
      await play('g1f3');
      expect(moves(), ['e2e4', 'c7c5', 'g1f3']);
      expect(find.byTooltip(t('game.backToGame')), findsNothing);
      expect(tester.getSize(find.byType(ChessBoardWidget)), extent);
      await tap(find.byTooltip(t('game.variations')));
      await tap(find.text(t('game.mainLine')));
      expect(moves(), ['e2e4', 'e7e5', 'g1f3']);
      await tap(find.byTooltip(t('game.variations')));
      await tap(find.byKey(const ValueKey('line-options-1')));
      await tap(find.text(t('game.promoteLine')));
      await tap(find.byTooltip(t('game.variations')));
      await tap(find.text(t('game.mainLine')));
      expect(moves(), ['e2e4', 'c7c5', 'g1f3']);
      await tap(find.byTooltip(t('game.variations')));
      await tap(find.byKey(const ValueKey('line-options-1')));
      await tap(find.text(t('game.deleteLine')));
      await tap(find.text(t('common.delete')));
      expect(find.byTooltip(t('game.variations')), findsNothing);
      expect(moves(), ['e2e4', 'c7c5', 'g1f3']);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<ImageInfo> _frame(ImageStream stream) {
  final done = Completer<ImageInfo>();
  final listener = ImageStreamListener((image, _) => done.complete(image),
      onError: (error, stack) => done.completeError(error, stack));
  stream.addListener(listener);
  return done.future.whenComplete(() => stream.removeListener(listener));
}
