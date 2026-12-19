import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chess_pgn_reader/services/display_orientation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/book_view.dart';
import 'package:chess_pgn_reader/models/study_book.dart';
import 'package:chess_pgn_reader/screens/book_evaluation.dart';
import 'package:chess_pgn_reader/screens/book_reader.dart';
import 'package:chess_pgn_reader/services/backup_service.dart';
import 'package:chess_pgn_reader/services/book_store.dart';
import 'package:chess_pgn_reader/services/app_store.dart';
import 'package:chess_pgn_reader/services/engine/search_result.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';

const data = '''
{"format":"chess-library-book/1","id":"trial","title":"Study","chapters":[
  {"title":"Centre","intro":"Start here.","steps":[
    {"move":"e2e4","text":["First paragraph.",
      {"title":"Other first move","intro":"Queen pawn.","steps":[
        {"move":"d2d4","text":"Counterplay.","variations":[
          {"title":"Counter","from":"after","intro":"Reply.","steps":[
            {"move":"g8f6","text":"Control."}]}]}]},
      "Then compare.",
      {"title":"Reply","from":"after","intro":"English.","steps":[
        {"move":"c7c5","text":"Counterplay."},
        {"move":"g1f3","text":"Develop.","question":"Move?"}]}
    ]},
    {"move":"e7e5","question":"Your move?","hint":"Centre","text":"Good."}
  ]},
  {"title":"Next","intro":"Next","flipped":true,"steps":[{"move":"a2a3","text":"a3"}]}
]}
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final book = StudyBook.parse(data);
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'soundEnabled': false,
      'soundDefaultsRestored': true,
      'hapticsEnabled': false
    });
    await SettingsService.instance.load();
    Strings.language = AppLanguage.english;
  });
  tearDown(() {
    Strings.language = AppLanguage.system;
    BookEvaluation.debugAnalyze = null;
  });
  test(
      'Embedded lines anchor before or after a move and errors preserve the path',
      () {
    final first = book.chapters.first;
    final notes = first.steps.first.text;
    expect(notes.length, 4);
    expect((notes[1] as BookLine).fen, first.fen);
    expect((notes[3] as BookLine).fen, first.position(1));
    final inner = (notes[1] as BookLine).steps.first.variation!;
    expect(inner.steps.first.label, '1... Nf6');
    expect(
        () => StudyBook.parse(data.replaceFirst('g8f6', 'b1c3')),
        throwsA(isA<FormatException>().having((e) => e.message, 'field',
            contains('text[2].steps[1].variations[1].steps[1].move'))));
    expect(() => StudyBook.parse(data.replaceFirst('"after"', '"bad"')),
        throwsFormatException);
    Map<String, dynamic> deep = {'move': 'e2e4', 'text': 'leaf'};
    for (var i = 0; i < 9; i++) {
      deep = {
        'move': 'e2e4',
        'text': [
          'move',
          {
            'title': 'V',
            'intro': 'V',
            'steps': [deep]
          }
        ]
      };
    }
    final invalid = jsonDecode(data);
    invalid['chapters'][0]['steps'] = [deep];
    expect(() => StudyBook.parse(jsonEncode(invalid)), throwsFormatException);
  });
  Future<void> open(WidgetTester t,
      {Size size = const Size(390, 844), int ply = 0}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    await t.pumpWidget(
        MaterialApp(home: BookReader(book: book, initial: (0, ply))));
    await t.pumpAndSettle();
  }

  final boardFinder = find.byType(ChessBoardWidget);
  ChessBoardWidget board(WidgetTester t) =>
      t.widget<ChessBoardWidget>(boardFinder);
  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
    await tester.pumpAndSettle();
  }

  Future<void> move(WidgetTester t, String uci) async {
    final b = board(t);
    b.onMove!(b.game.moveFromUci(uci)!);
    await t.pumpAndSettle();
  }

  const next = Key('book-next');
  const back = Key('book-return');
  final named = StudyBook.parse(data
      .replaceFirst('"title":"Centre"',
          '"title":"Centre","white":"Ada Şahin","black":"Mina"')
      .replaceFirst('"title":"Next"',
          '"title":"Next","white":"Deniz","black":"Şahin, Ada"'));
  test(
      'Player matches are color-aware, tolerate surname order and fall back to the book',
      () {
    const follow = BookView(player: 'sahin ada', side: ReadingSide.black);
    expect(follow.flippedFor(named.chapters.first), isFalse);
    expect(follow.flippedFor(named.chapters.last), isTrue);
    expect(follow.matchedSide(book.chapters.first), isNull);
    expect(follow.flippedFor(book.chapters.first), isTrue);
    final tie = StudyBook.parse(data.replaceFirst('"title":"Next"',
        '"title":"Next","white":"Şahin, Ada","black":"Ada Şahin"'));
    expect(follow.matchedSide(tie.chapters.last), isNull);
    expect(follow.flippedFor(tie.chapters.last), isTrue);
    expect(
        const BookView(side: ReadingSide.author)
            .flippedFor(named.chapters.last),
        isTrue);
    expect(
        () => StudyBook.parse(data.replaceFirst(
            '"title":"Centre"', '"title":"Centre","white":3')),
        throwsFormatException);
  });

  test(
      'Legacy layouts are shared but perspectives remain separate after backup and deletion',
      () async {
    final snapshotDirectory = BackupService.snapshotDirectory;
    final dir = await Directory.systemTemp.createTemp('chess-book-test-');
    BackupService.snapshotDirectory = () async => dir;
    addTearDown(() async {
      BackupService.snapshotDirectory = snapshotDirectory;
      await dir.delete(recursive: true);
    });
    await AppStore.instance.setString(
        BookStore.views,
        jsonEncode({
          'first': {'side': 'black', 'rotation': 'portrait', 'font': 16},
          'other': {
            'side': 'white',
            'right': true,
            'font': 20,
            'rotation': 'landscape'
          }
        }));
    final first = await BookStore.view('first');
    expect(first.side, ReadingSide.black);
    expect(first.font, 20);
    expect(first.right, isTrue);
    await BookStore.setView(
        'first', first.copyWith(player: 'Ada', bottom: true));
    final other = await BookStore.view('other');
    expect(other.player, isEmpty);
    expect(other.side, ReadingSide.white);
    expect(other.bottom, isTrue);
    await BookStore.setView('other', other.copyWith(font: 24));
    expect((await BookStore.view('first')).player, 'Ada');
    expect((await BookStore.view('first')).font, 24);
    final snapshot = await BackupService.instance.exportAll();
    await BookStore.remove('first');
    await BookStore.remove('other');
    expect((await BookStore.view('first')).font, 24);
    expect((await BookStore.view('first')).player, isEmpty);
    final restored = await BackupService.instance.read(snapshot);
    await BackupService.instance.apply(restored.$2);
    expect((await BookStore.view('first')).player, 'Ada');
    expect((await BookStore.view('other')).player, isEmpty);
    expect((await BookStore.view('new')).font, 24);
  });

  testWidgets(
      'Follow a player across chapters, examples and trials and reopen the book',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        MaterialApp(home: BookReader(book: named, initial: const (0, 1))));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip(t('books.options')));
    await tap(tester, find.byKey(const Key('book-player')));
    await tap(tester, find.widgetWithText(ActionChip, 'Ada Şahin'));
    expect((await BookStore.view(named.id)).player, 'Ada Şahin');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(board(tester).flipped, isFalse);
    await tap(tester, find.text('1. d4'));
    expect(board(tester).flipped, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(next));
    await tap(tester, find.byKey(next));
    expect(board(tester).flipped, isTrue);
    await move(tester, 'd2d4');
    expect(board(tester).flipped, isTrue);
    await tap(tester, find.byKey(back));
    await tap(tester, find.byTooltip(t('common.flipBoard')));
    expect(board(tester).flipped, isFalse);
    expect((await BookStore.view(named.id)).player, 'Ada Şahin');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
        MaterialApp(home: BookReader(book: named, initial: const (1, 0))));
    await tester.pumpAndSettle();
    expect(board(tester).flipped, isTrue);
    await tap(tester, find.byTooltip(t('books.options')));
    await tap(tester, find.byTooltip(t('lists.playerSideRemove')));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(board(tester).flipped, isFalse);
    expect((await BookStore.view(named.id)).player, isEmpty);
  });
  test('Fixed orientation defaults do not depend on how the device is held',
      () {
    for (final phone in [const Size(390, 844), const Size(844, 390)]) {
      expect(DisplayOrientation.defaultFor(phone), ReadingRotation.portrait);
    }
    for (final tablet in [const Size(1280, 800), const Size(800, 1280)]) {
      expect(DisplayOrientation.defaultFor(tablet), ReadingRotation.landscape);
    }
    expect(BookView.fromMap({'rotation': 'auto'}).rotation, isNull);
  });

  testWidgets(
      'Only an explicit reader setting changes the locked phone orientation',
      (tester) async {
    final calls = <List<dynamic>>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        calls.add(call.arguments as List<dynamic>);
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    tester.view.display.size = const Size(390, 844);
    addTearDown(tester.view.display.resetSize);
    await open(tester);
    expect(calls.last, ['DeviceOrientation.portraitUp']);
    await tap(tester, find.byTooltip(t('books.options')));
    await tap(tester, find.text(t('books.landscape')));
    expect(calls.last, ['DeviceOrientation.landscapeLeft']);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect((await BookStore.view(book.id)).rotation, ReadingRotation.landscape);
    expect((await BookStore.view('other')).rotation, ReadingRotation.landscape);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(calls.last, ['DeviceOrientation.portraitUp']);
    await tester.pumpWidget(MaterialApp(home: BookReader(book: book)));
    await tester.pumpAndSettle();
    expect(calls.last, ['DeviceOrientation.landscapeLeft']);
    await tap(tester, find.byTooltip(t('books.options')));
    await tap(tester, find.text(t('books.portrait')));
    expect(calls.last, ['DeviceOrientation.portraitUp']);
    expect(calls.every((c) => c.length == 1), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets(
      'Trial history, undo, redo, alternate continuation and Android back',
      (tester) async {
    await open(tester, size: const Size(320, 640));
    final start = board(tester).game.fen;
    await move(tester, 'd2d4');
    await move(tester, 'd7d5');
    await tap(tester, find.byTooltip(t('game.undoExplore')));
    expect(board(tester).lastMove!.uci, 'd2d4');
    await tap(tester, find.byTooltip(t('books.redo')));
    expect(board(tester).lastMove!.uci, 'd7d5');
    await tap(tester, find.byTooltip(t('game.undoExplore')));
    await move(tester, 'g8f6');
    expect(board(tester).lastMove!.uci, 'g8f6');
    expect(find.text('d5'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(board(tester).game.fen, start);
    expect(find.byKey(back), findsNothing);
    expect(await BookStore.location(book), (0, 0));
    await tap(tester, find.byKey(next));
    await tap(tester, find.byKey(const Key('book-trial')));
    await move(tester, 'e7e5');
    expect(await BookStore.location(book), (0, 1));
    await tap(tester, find.byKey(back));
    expect(board(tester).game.fen, book.chapters.first.position(1));
    await move(tester, 'e7e5');
    expect(await BookStore.location(book), (0, 2));
  });
  testWidgets('Open a move from prose, nested trial and exact return',
      (tester) async {
    await open(tester, ply: 1);
    expect(find.text('2. Nf3'), findsNothing);
    await tap(tester, find.text('1. d4'));
    expect(board(tester).lastMove?.uci, 'd2d4');
    await tap(tester, find.text('1... Nf6'));
    expect(board(tester).lastMove?.uci, 'g8f6');
    await move(tester, 'c2c4');
    await tap(tester, find.byKey(back));
    expect(board(tester).lastMove?.uci, 'g8f6');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(board(tester).lastMove?.uci, 'd2d4');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(board(tester).lastMove?.uci, 'e2e4');
    await tap(tester, find.text('1... c5'));
    expect(board(tester).lastMove?.uci, 'c7c5');
    expect(find.text('2. Nf3'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(board(tester).game.fen, book.chapters.first.position(1));
  });
  testWidgets(
      'Four placements, rotation during trial, shared layout, backup and deletion',
      (tester) async {
    await open(tester);
    final marker = find.byType(SelectableText).first;
    double y() =>
        tester.getCenter(boardFinder).dy - tester.getCenter(marker).dy;
    double x() =>
        tester.getCenter(boardFinder).dx - tester.getCenter(marker).dx;
    expect(y(), lessThan(0));
    expect(board(tester).flipped, isFalse);
    await tap(tester, find.byTooltip(t('books.options')));
    await tap(tester, find.text(t('common.black')));
    await tap(tester, find.text(t('books.bottom')));
    await tap(tester, find.byTooltip(t('books.larger')));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(board(tester).flipped, isTrue);
    expect(y(), greaterThan(0));
    await move(tester, 'e2e4');
    tester.view.physicalSize = const Size(720, 360);
    await tester.pumpAndSettle();
    expect(x(), lessThan(0));
    await tap(tester, find.byTooltip(t('books.options')));
    await tap(tester, find.text(t('books.right')));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(x(), greaterThan(0));
    expect(board(tester).lastMove!.uci, 'e2e4');
    await tap(tester, find.byKey(back));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MaterialApp(home: BookReader(book: book)));
    await tester.pumpAndSettle();
    expect(x(), greaterThan(0));
    expect(board(tester).flipped, isTrue);
    expect((await BookStore.view(book.id)).font, 18);
    final other = await BookStore.view('other');
    expect(other.side, ReadingSide.white);
    expect(other.bottom, isTrue);
    expect(other.right, isTrue);
    expect(other.font, 18);
    expect(await BackupService.instance.exportAll(), contains(BookStore.views));
    await BookStore.remove(book.id);
    expect((await BookStore.view(book.id)).side, ReadingSide.white);
    expect((await BookStore.view(book.id)).font, 18);
  });
  testWidgets(
      'Engine line in trial stays on the page and does not answer the quiz',
      (tester) async {
    BookEvaluation.debugAnalyze = (fen) async => const SearchResult(
        bestMoveUci: 'c7c5',
        pvUci: ['c7c5', 'g1f3'],
        scoreCp: 25,
        depth: 18,
        nodes: 100);
    await open(tester, ply: 1);
    await tap(tester, find.byKey(const Key('book-trial')));
    await tap(tester, find.byTooltip(t('game.analysisOn')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('try-engine-line')));
    await tap(tester, find.text(t('studio.all')));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(board(tester).lastMove!.uci, 'g1f3');
    await tap(tester, find.byKey(back));
    expect(board(tester).lastMove!.uci, 'e2e4');
    expect(find.text('Your move?'), findsOneWidget);
  });
}
