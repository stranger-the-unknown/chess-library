import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/chess_engine.dart' as engine;
import 'package:chess_pgn_reader/models/opening.dart';
import 'package:chess_pgn_reader/models/pgn_parser.dart';
import 'package:chess_pgn_reader/models/playlist.dart';
import 'package:chess_pgn_reader/models/puzzle.dart';
import 'package:chess_pgn_reader/screens/pgn_import_screen.dart';
import 'package:chess_pgn_reader/screens/puzzles/puzzle_solve_screen.dart';
import 'package:chess_pgn_reader/models/study_book.dart';
import 'package:chess_pgn_reader/screens/book_reader.dart';
import 'package:chess_pgn_reader/screens/books_screen.dart';
import 'package:chess_pgn_reader/screens/game_screen.dart';
import 'package:chess_pgn_reader/screens/home_screen.dart';
import 'package:chess_pgn_reader/screens/list_game_screen.dart';
import 'package:chess_pgn_reader/screens/openings/opening_study_screen.dart';
import 'package:chess_pgn_reader/services/backup_service.dart';
import 'package:chess_pgn_reader/services/book_store.dart';
import 'package:chess_pgn_reader/services/engine/search_result.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';
import 'package:chess_pgn_reader/widgets/move_list.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final raw = File('examples/books/f7_tr.json').readAsStringSync();
  final example = StudyBook.parse(raw);
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'soundEnabled': false,
      'soundDefaultsRestored': true,
      'hapticsEnabled': false
    });
    await SettingsService.instance.load();
    Strings.language = AppLanguage.turkish;
  });
  tearDown(() {
    Strings.language = AppLanguage.system;
    GameScreen.debugAnalyze = null;
    OpeningStudyScreen.debugAnalyze = null;
  });
  test('Both book editions, side line, FEN and invalid AI moves', () {
    for (final lang in ['tr', 'en']) {
      final book = StudyBook.parse(
          File('examples/books/f7_$lang.json').readAsStringSync());
      final line = book.chapters.first;
      expect(line.steps[2].variation!.fen, line.position(2));
      expect(line.steps[2].variation!.steps.first.san, 'Nf3');
      expect(book.chapters[1].fen, line.steps.last.fen);
      expect(book.chapters[1].steps.last.san, 'Qxf7#');
      expect(book.chapters.last.flipped, isTrue);
    }
    for (final error in ['e2e5', 'e2e4q', 'e2e4z']) {
      expect(
          () => StudyBook.parse(raw.replaceFirst('e2e4', error)),
          throwsA(isA<FormatException>().having((e) => e.message, 'path',
              contains('chapters[1].steps[1].move'))));
    }
    expect(() => StudyBook.parse(raw.replaceFirst('g1f3', 'b8c6')),
        throwsFormatException);
    expect(() => StudyBook.parse(raw.replaceFirst('r1bqkbnr', 'invalid')),
        throwsFormatException);
  });
  test('Saved books, ordered progress, backup and deletion', () async {
    final data = raw.replaceAll(example.id, 'f7-edition');
    final book = StudyBook.parse(data);
    await BookStore.save(book, data);
    await Future.wait(
        [BookStore.mark(book.id, 0, 1), BookStore.mark(book.id, 2, 2)]);
    expect(await BookStore.location(book), (2, 2));
    expect((await BookStore.catalog())[book.id]['source'], data);
    final backup = await BackupService.instance.exportAll();
    expect(backup, contains(BookStore.books));
    expect(backup, contains(BookStore.places));
    await BookStore.remove(book.id);
    expect(await BookStore.location(book), (0, 0));
    expect(await BookStore.catalog(), isEmpty);
  });
  Future<void> open(WidgetTester t, Widget child,
      {Size size = const Size(390, 844)}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: child));
    await t.pumpAndSettle();
  }

  ChessBoardWidget board(WidgetTester t) =>
      t.widget<ChessBoardWidget>(find.byType(ChessBoardWidget));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  const next = Key('book-next');
  testWidgets('Read a question, try again, explore a branch and resume',
      (tester) async {
    await open(tester, BookReader(book: example), size: const Size(320, 640));
    for (var i = 0; i < 2; i++) {
      await tap(tester, find.byKey(next));
    }
    expect(find.text('2. Bc4'), findsNothing);
    expect(board(tester).interactive, isTrue);
    final fen = board(tester).game.fen;
    board(tester).onMove!(board(tester).game.moveFromUci('d2d4')!);
    await tester.pumpAndSettle();
    expect(board(tester).game.fen, fen);
    await tap(tester, find.byTooltip(t('books.hint')));
    board(tester).onMove!(board(tester).game.moveFromUci('f1c4')!);
    await tester.pumpAndSettle();
    expect(board(tester).lastMove?.uci, 'f1c4');
    expect(await BookStore.location(example), (0, 3));
    await tap(tester, find.textContaining('Önce atı'));
    expect(board(tester).game.fen, fen);
    await tap(tester, find.byKey(next));
    expect(board(tester).lastMove?.uci, 'g1f3');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(board(tester).lastMove?.uci, 'f1c4');
    expect(await BookStore.location(example), (0, 3));
    await tap(tester, find.byTooltip(t('books.contents')));
    await tap(tester, find.text(example.chapters.last.title));
    expect(board(tester).flipped, isFalse);
    await tap(tester, find.byKey(next));
    expect(board(tester).lastMove?.uci, 'g7g6');
    expect(await BookStore.location(example), (2, 1));
  });
  testWidgets('Paste book and open the visible position on the analysis board',
      (tester) async {
    GameScreen.debugAnalyze = (fen) async => const SearchResult(
        bestMoveUci: 'e7e5',
        scoreCp: 0,
        nodes: 30,
        depth: 9,
        pvUci: ['e7e5', 'g1f3']);
    await open(tester, const BooksScreen(), size: const Size(900, 500));
    expect(find.text(t('books.empty')), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    await tester.tap(find.text(t('books.paste')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), raw);
    await tester.tap(find.text(t('common.ok')));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(next));
    final fen = board(tester).game.fen;
    await tap(tester, find.byTooltip(t('common.openInAnalysis')));
    expect(board(tester).game.fen, fen);
    await tap(tester, find.byTooltip(t('game.analysisOn')));
    await tap(tester, find.byKey(const Key('try-engine-line')));
    await tap(tester, find.byKey(const ValueKey('pv-0')));
    expect(board(tester).lastMove?.uci, 'e7e5');
    await tap(tester, find.byTooltip(t('game.backToGame')));
    expect(board(tester).game.fen, fen);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(t('books.empty')), findsNothing);
    expect(find.text(example.title), findsOneWidget);
    await tap(tester, find.text(example.title).first);
    expect(board(tester).game.fen, fen);
  });
  testWidgets('Cancel, delete one book, reopen and remove the last book',
      (tester) async {
    final otherRaw = File('examples/books/f7_en.json').readAsStringSync();
    final other = StudyBook.parse(otherRaw);
    await BookStore.save(example, raw);
    await BookStore.save(other, otherRaw);
    await BookStore.mark(example.id, 1, 1);
    await BookStore.mark(other.id, 2, 1);
    await open(tester, const BooksScreen());

    Future<void> remove(StudyBook book, {bool cancel = false}) async {
      await tap(tester, find.byKey(ValueKey('delete-book-${book.id}')));
      expect(
          find.descendant(
              of: find.byType(AlertDialog),
              matching: find.textContaining(book.title)),
          findsOneWidget);
      await tap(
          tester,
          cancel
              ? find.text(t('common.giveUp'))
              : find.widgetWithText(ElevatedButton, t('common.delete')));
    }

    await remove(example, cancel: true);
    expect(await BookStore.location(example), (1, 1));
    expect(find.text(example.title), findsOneWidget);
    await remove(example);
    expect(find.text(example.title), findsNothing);
    expect(await BookStore.location(example), (0, 0));
    expect(await BookStore.location(other), (2, 1));
    expect((await BookStore.catalog()).keys, [other.id]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MaterialApp(home: BooksScreen()));
    await tester.pumpAndSettle();
    expect(find.text(other.title), findsOneWidget);
    expect(find.text(example.title), findsNothing);
    await remove(other);
    expect(find.text(t('books.empty')), findsOneWidget);
    expect(await BookStore.catalog(), isEmpty);
    expect(await BookStore.location(other), (0, 0));
    expect(find.text(t('books.file')), findsOneWidget);
    expect(find.text(t('books.paste')), findsOneWidget);
  });
  const moves = ['e2e4', 'e7e5', 'g1f3'];
  Future<SearchResult> analyze(String fen) async => const SearchResult(
      bestMoveUci: 'e2e4', scoreCp: 25, depth: 12, nodes: 90, pvUci: moves);
  testWidgets(
      'Puzzle to analysis board, try a move and leave the puzzle intact',
      (tester) async {
    GameScreen.debugAnalyze = analyze;
    final puzzle = Puzzle(
        id: 'p',
        fen: engine.ChessGame().fen,
        solution: ['e2e4', 'e7e5', 'g1f3']);
    await open(
        tester,
        PuzzleSolveScreen(
            collection:
                PuzzleCollection(id: 'c', name: 'Test', puzzles: [puzzle]),
            puzzles: [puzzle],
            initialIndex: 0));
    await tap(tester, find.byType(PopupMenuButton<String>));
    await tap(tester, find.text(t('common.openInAnalysis')));
    await tap(tester, find.byTooltip(t('game.analysisOn')));
    await tap(tester, find.byKey(const Key('try-engine-line')));
    await tap(tester, find.byKey(const ValueKey('pv-0')));
    expect(board(tester).lastMove?.uci, 'e2e4');
    await tap(tester, find.byTooltip(t('game.backToGame')));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(PuzzleSolveScreen), findsOneWidget);
    expect(board(tester).game.fen, puzzle.fen);
  });
  for (final full in [false, true]) {
    testWidgets('Setup to analysis board, trial full=$full and return',
        (tester) async {
      GameScreen.debugAnalyze = analyze;
      await open(tester, const HomeScreen(), size: const Size(410, 980));
      await tap(tester, find.text(t('home.setup')));
      await tap(tester, find.text(t('editor.usePosition')));
      await tap(tester, find.text(t('common.openInAnalysis')));
      final start = board(tester).game.fen;
      await tap(tester, find.byTooltip(t('game.analysisOn')));
      await tap(tester, find.byKey(const Key('try-engine-line')));
      await tap(
          tester,
          full
              ? find.text(t('studio.all'))
              : find.byKey(const ValueKey('pv-0')));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(board(tester).lastMove?.uci, full ? 'g1f3' : 'e2e4');
      await tap(tester, find.byTooltip(t('game.backToGame')));
      expect(board(tester).game.fen, start);
      await tester.pump(const Duration(seconds: 1));
    });
  }
  testWidgets('Opening line trials do not change the exercise', (tester) async {
    GameScreen.debugAnalyze = analyze;
    OpeningStudyScreen.debugAnalyze = analyze;
    await open(
        tester,
        OpeningStudyScreen(
            opening: Opening(
                id: 'test',
                eco: 'C20',
                family: 'Test',
                variation: 'Trial',
                uciMoves: const ['d2d4'],
                sanMoves: const ['d4'],
                custom: true)));
    final fen = board(tester).game.fen;
    await tap(tester, find.byTooltip(t('game.analysisOn')));
    await tap(tester, find.byKey(const Key('try-engine-line')));
    await tap(tester, find.byKey(const ValueKey('pv-0')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(board(tester).lastMove?.uci, 'e2e4');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(board(tester).game.fen, fen);
    expect(find.byType(OpeningStudyScreen), findsOneWidget);
  });
  testWidgets(
      'Trial from a black-to-move FEN uses correct numbering, preserves original moves',
      (tester) async {
    final start = engine.ChessGame()..makeUciMove('e2e4');
    GameScreen.debugAnalyze = (fen) async => const SearchResult(
        bestMoveUci: 'c7c5',
        scoreCp: 0,
        nodes: 30,
        depth: 9,
        pvUci: ['c7c5', 'g1f3']);
    await open(
        tester, GameScreen(startFen: start.fen, startWithAnalysis: true));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('try-engine-line')));
    await tap(tester, find.text('1... c5'));
    expect(board(tester).lastMove?.uci, 'c7c5');
    board(tester).onMove!(board(tester).game.moveFromUci('g1f3')!);
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip(t('game.backToGame')));
    expect(board(tester).game.fen, start.fen);
    await tester.pump(const Duration(seconds: 1));
  });

  for (final origin in ['list', 'pgn', 'opening', 'free', 'history']) {
    testWidgets(
        '3D engine line from $origin restores the original position and history',
        (tester) async {
      SettingsService.instance.cinematic = true;
      GameScreen.debugAnalyze = analyze;
      if (origin == 'list') {
        await open(
            tester,
            ListGameScreen(games: [
              SavedGame(
                  name: 'Test',
                  uciMoves: const ['d2d4', 'd7d5'],
                  createdAt: DateTime(2026, 12, 18))
            ], initialIndex: 0));
      } else if (origin == 'pgn') {
        await open(
            tester,
            PgnImportScreen(
                games: PgnParser.parseAll('1. d4 d5 *'),
                suggestedName: 'Test'));
        await tap(tester, find.byTooltip(t('pgn.preview')));
      } else if (origin == 'opening') {
        await open(
            tester,
            OpeningStudyScreen(
                opening: Opening(
                    id: 'o',
                    eco: 'C20',
                    family: 'Test',
                    variation: 'Test',
                    uciMoves: const ['d2d4'],
                    sanMoves: const ['d4'],
                    custom: true)));
        await tap(tester, find.byType(PopupMenuButton<String>));
        await tap(tester, find.text(t('common.openInAnalysis')));
      } else {
        await open(tester, const HomeScreen(), size: const Size(360, 740));
        await tap(tester, find.text(t('home.freeBoard')));
        if (origin == 'history') {
          for (final move in ['d2d4', 'd7d5']) {
            board(tester).onMove!(board(tester).game.moveFromUci(move)!);
            await tester.pumpAndSettle();
          }
          tester.widget<MoveList>(find.byType(MoveList)).onMoveTap(0);
          await tester.pumpAndSettle();
          GameScreen.debugAnalyze = (fen) async => const SearchResult(
              bestMoveUci: 'g8f6',
              scoreCp: 25,
              depth: 12,
              nodes: 100,
              pvUci: ['g8f6', 'c2c4']);
        }
      }
      final fen = board(tester).game.fen;
      await tap(tester, find.byTooltip(t('game.analysisOn')));
      await tap(tester, find.byKey(const Key('try-engine-line')));
      await tap(tester, find.text(t('studio.all')));
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 2));
      }
      await tester.pumpAndSettle();
      expect(
          board(tester).lastMove?.uci, origin == 'history' ? 'c2c4' : 'g1f3');
      await tap(tester, find.byTooltip(t('game.backToGame')));
      expect(board(tester).game.fen, fen);
      if (['history', 'list', 'pgn'].contains(origin)) {
        final list = tester.widget<MoveList>(find.byType(MoveList));
        expect(list.moves.map((e) => e.uci), ['d2d4', 'd7d5']);
        expect(list.currentIndex, origin == 'history' ? 0 : -1);
      }
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
