import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/analysis_lines.dart';
import 'package:chess_pgn_reader/models/move_entry.dart';
import 'package:chess_pgn_reader/models/chess_engine.dart' show ChessGame;
import 'package:chess_pgn_reader/models/study_book.dart';
import 'package:chess_pgn_reader/models/book_view.dart';
import 'package:chess_pgn_reader/services/app_store.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/services/phone_book_store.dart';
import 'package:chess_pgn_reader/services/book_store.dart';
import 'package:chess_pgn_reader/services/study_draft.dart';
import 'package:chess_pgn_reader/screens/game_screen.dart';
import 'package:chess_pgn_reader/screens/book_reader.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';
import 'package:chess_pgn_reader/widgets/book_reference.dart';
import 'package:chess_pgn_reader/widgets/move_list.dart';

const sample =
    '''{"format":"chess-library-book/1","id":"sample","title":"Test","chapters":[
{"title":"First","intro":"d4–e5","steps":[{"move":"e2e4"},{"move":"e7e5","text":[]},{"move":"g1f3","text":" ","question":"Knight?"}]}]}''';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fen = ChessGame().fen;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'soundEnabled': false,
      'soundDefaultsRestored': true,
      'vibrationEnabled': false
    });
    AppStore.instance = PrefsStore();
    await SettingsService.instance.load();
  });
  tearDown(() {
    AppStore.instance = PrefsStore();
  });
  AnalysisLines tree() {
    final l = AnalysisLines();
    l.current
        .addAll(MoveEntry.fromUciList(['e2e4', 'e7e5', 'g1f3'], startFen: fen));
    l.load([
      ['e2e4', 'c7c5', 'g1f3', 'd7d6'],
      ['e2e4', 'c7c5', 'g1f3', 'b8c6'],
      ['d2d4', 'd7d5']
    ], fen);
    return l;
  }

  test('Shared stems counted once. Siblings and main line survive cuts', () {
    final l = tree()..selected = 1;
    expect(l.previewCut(1).moves, 4);
    expect(l.previewCut(1).branches, 2);
    l.cut(1);
    expect(l.mainMoves, ['e2e4', 'e7e5', 'g1f3']);
    expect(l.variations.single, ['d2d4', 'd7d5']);
    l.cut(2);
    expect(l.mainMoves, ['e2e4', 'e7e5']);
    l.cut(0);
    expect(l.mainMoves, ['d2d4', 'd7d5']);
    l.cut(0);
    expect(l.lines, [[]]);
  });
  test('Serialized autosaves preserve latest selected branch and restart',
      () async {
    final l = tree();
    final first = StudyDraft.write(fen, l, 0, false, List.filled(4, null));
    l.selected = 2;
    await StudyDraft.write(fen, l, 2, true, List.filled(4, null));
    await first;
    final d = (await StudyDraft.read())!;
    expect((d.active, d.cursor, d.flipped), (2, 2, true));
    expect(d.paths[2].last, 'b8c6');
    l.reset();
    await StudyDraft.write(fen, l, -1, false, [null]);
    expect(await StudyDraft.read(), isNull);
  });
  test('Missing notes are optional but malformed moves and notes remain errors',
      () {
    expect(
        StudyBook.parse(sample)
            .chapters
            .single
            .steps
            .every((s) => s.text.isEmpty),
        isTrue);
    expect(() => StudyBook.parse(sample.replaceFirst('e2e4', 'a1a4')),
        throwsFormatException);
    expect(() => StudyBook.parse(sample.replaceFirst('"text":[]', '"text":42')),
        throwsFormatException);
    expect(StudyBook.maxSteps, greaterThanOrEqualTo(100000));
  });
  test('Phone migration, shelf metadata, backup and delete stay consistent',
      () async {
    final dir = await Directory.systemTemp.createTemp('shelf');
    addTearDown(() => dir.delete(recursive: true));
    final legacy = jsonEncode({
      'sample': {'title': 'Test', 'source': sample, 'count': 1}
    });
    final original = AppStore.instance;
    await original.setString(BookStore.books, legacy);
    final phone = PhoneBookStore(dir);
    AppStore.instance = phone;
    final meta = (await BookStore.catalog())['sample'];
    expect(meta['source'], isNull);
    expect(await BookStore.source(meta), sample);
    expect(await original.getString(BookStore.books), isNull);
    await BookStore.mark('sample', 0, 2);
    await BookStore.setRead('sample', {0});
    expect(await BookStore.location(StudyBook.parse(sample)), (0, 2));
    final raw = (await phone.readAll())[BookStore.books] as String;
    expect(jsonDecode(raw), jsonDecode(legacy));
    await BookStore.remove('sample');
    expect(await BookStore.readChapters('sample'), isEmpty);
    expect(await BookStore.catalog(), isEmpty);
    await phone.setString(BookStore.books, raw);
    await BookStore.save(StudyBook.parse(sample), sample);
    expect(
        await BookStore.source((await BookStore.catalog())['sample']), sample);
    expect(await phone.getString('unrelated'), isNull);
    await phone.clear();
    expect(await BookStore.catalog(), isEmpty);
  });
  test('A guide isolates only one file, rank, square or relationship', () {
    expect(BoardReference.parse('f dikeyi').squares.map((s) => s.col).toSet(),
        {5});
    expect(BoardReference.parse('7. yatay').squares.map((s) => s.row).toSet(),
        {1});
    expect(BoardReference.parse('g2').squares.single.algebraic, 'g2');
    expect(
        BoardReference.parse('b2’den e5’e').arrows.single.to.algebraic, 'e5');
  });
  testWidgets('Tap a reference, toggle read status, advance and clear',
      (tst) async {
    await tst.pumpWidget(MaterialApp(
        home: BookReader(
            book: StudyBook.parse(sample),
            initialView: const BookView(guides: true))));
    await tst.pumpAndSettle();
    final text = find.byType(ReferenceText);
    await tst.tapAt(tst.getTopLeft(text) + const Offset(8, 10));
    await tst.pumpAndSettle();
    expect(
        tst
            .widget<ChessBoardWidget>(find.byType(ChessBoardWidget))
            .arrows
            .length,
        1);
    await tst.tap(find.byTooltip(t('books.contents')));
    await tst.pumpAndSettle();
    await tst.tap(find.byKey(const ValueKey('read-0')));
    await tst.pumpAndSettle();
    expect(await BookStore.readChapters('sample'), {0});
    await tst.tap(find.byKey(const ValueKey('read-0')));
    await tst.pumpAndSettle();
    expect(await BookStore.readChapters('sample'), isEmpty);
  });
  testWidgets(
      'Engine playback extends, branches, persists, switches to end and prunes',
      (tst) async {
    tst.view.devicePixelRatio = 1;
    tst.view.physicalSize = const Size(360, 740);
    addTearDown(tst.view.reset);
    final d = StudyDraft(
        fen,
        [
          ['e2e4', 'e7e5', 'g1f3']
        ],
        0,
        0,
        false,
        [null]);
    await tst.pumpWidget(MaterialApp(
        home: GameScreen(
            workspace: true,
            draft: d,
            startWithAnalysis: true,
            initialTrial: const ['c7c5', 'g1f3'])));
    await tst.pump(const Duration(milliseconds: 360));
    await tst.pump(const Duration(seconds: 5));
    final list = find.byType(MoveList);
    MoveList moves() => tst.widget<MoveList>(list);
    expect(moves().moves.map((e) => e.uci), ['e2e4', 'c7c5', 'g1f3']);
    expect((await StudyDraft.read())!.paths.length, 2);
    await tst.tap(find.byTooltip(t('game.analysisOff')));
    await tst.pumpAndSettle();
    await tst.tap(find.byTooltip(t('game.variations')));
    await tst.pumpAndSettle();
    await tst.tap(find.text(t('game.mainLine')));
    await tst.pumpAndSettle();
    expect(moves().currentIndex, 2);
    await tst.longPress(find.text('e5').first);
    await tst.pumpAndSettle();
    expect(find.text(t('game.cutCount', {'n': 2, 'v': 1})), findsOneWidget);
    await tst.tap(find.text(t('common.delete')));
    await tst.pumpAndSettle();
    expect(moves().moves.map((e) => e.uci), ['e2e4', 'c7c5', 'g1f3']);
    expect(moves().currentIndex, 0);
    await tst.pumpWidget(const SizedBox());
    expect((await StudyDraft.read())!.paths.length, 1);
  });
}
