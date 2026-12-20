import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/study_book.dart';
import 'package:chess_pgn_reader/models/chess_engine.dart' as engine;
import 'package:chess_pgn_reader/screens/book_reader.dart';
import 'package:chess_pgn_reader/screens/home_shell.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/services/storage_service.dart';
import 'package:chess_pgn_reader/services/puzzle_service.dart';
import 'package:chess_pgn_reader/widgets/keyboard_recovery.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';
import 'roboto_test_helper.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'soundEnabled': false,
      'soundDefaultsRestored': true,
      'hapticsEnabled': false
    });
    StorageService.instance.resetCache();
    PuzzleService.instance.resetCache();
    await SettingsService.instance.load();
    Strings.language = AppLanguage.turkish;
  });
  tearDown(() => Strings.language = AppLanguage.system);
  for (final puzzles in [false, true]) {
    testWidgets(
        'Android list dialog resumes with a stale inset, puzzles=$puzzles',
        (tst) async {
      await tst.runAsync(loadRoboto);
      tst.view.devicePixelRatio = 1;
      tst.view.physicalSize = const Size(360, 720);
      addTearDown(tst.view.reset);
      await tst.pumpWidget(MaterialApp(
          theme: ThemeData(fontFamily: 'Roboto'),
          builder: (_, child) => KeyboardRecovery(child: child!),
          home: const HomeShell()));
      await tst.pumpAndSettle();
      await tst.tap(find.text(t(puzzles ? 'nav.puzzles' : 'nav.lists')).last);
      await tst.pumpAndSettle();
      await tst.tap(find.byTooltip(t('lists.newList')));
      await tst.pumpAndSettle();
      final input = find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextField));
      await tst.enterText(input, 'Sicilya');
      tst.view.viewInsets = const FakeViewPadding(bottom: 338);
      await tst.pumpAndSettle();
      final nav = find.byType(Navigator).first;
      double inset() => MediaQuery.viewInsetsOf(tst.element(nav)).bottom;
      expect(inset(), 338);
      expect(tst.testTextInput.isVisible, isTrue);
      void lifecycle(AppLifecycleState s) =>
          tst.binding.handleAppLifecycleStateChanged(s);
      lifecycle(AppLifecycleState.inactive);
      await tst.pump();
      expect(tst.testTextInput.isVisible, isTrue);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.paused);
      await tst.pump();
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.resumed);
      await tst.pumpAndSettle();
      expect(inset(), 0);
      expect(tst.testTextInput.isVisible, isFalse);
      expect(tst.widget<TextField>(input).controller!.text, 'Sicilya');
      await tst.tap(input);
      await tst.pumpAndSettle();
      expect(inset(), 338);
      expect(tst.testTextInput.isVisible, isTrue);
      await tst.enterText(input, 'Sicilya 2');
      tst.view.viewInsets = FakeViewPadding.zero;
      await tst.pumpAndSettle();
      await tst.tap(find.widgetWithText(
          ElevatedButton, t(puzzles ? 'common.add' : 'common.ok')));
      await tst.pumpAndSettle();
      expect(find.text('Sicilya 2'), findsOneWidget);
      expect(tst.takeException(), isNull);
    });
  }
  testWidgets(
      'Same letter shapes and weight on all eight surfaces and reference boards',
      (tst) async {
    final settings = SettingsService.instance;
    settings.cinematic = false;
    settings.showCoordinates = true;
    for (final theme in [
      'brown',
      'green',
      'blue',
      'sand',
      'ivory',
      'stone',
      'metal',
      'leather',
      'olive',
      'wood2',
      'marble'
    ]) {
      settings.boardTheme = theme;
      for (final flipped in [true, false]) {
        await tst.pumpWidget(MaterialApp(
            home: Scaffold(
                body: SizedBox.square(
                    dimension: 360,
                    child: ChessBoardWidget(
                        game: engine.ChessGame(),
                        flipped: flipped,
                        hidePieces: true)))));
        await tst.pump();
        for (int i = 0; i < 8; i++) {
          for (final glyph in ['abcdefgh'[i], '${8 - i}']) {
            final style = tst.widget<Text>(find.text(glyph)).style!;
            expect(style.shadows, isNull, reason: theme);
            expect(style.fontWeight, FontWeight.w700);
            expect(style.fontSize, 9);
            expect(
                style.color,
                Color((flipped ? i.isEven : i.isOdd)
                    ? BoardAssets.squareColors(theme).$2
                    : BoardAssets.squareColors(theme).$1));
          }
        }
      }
    }
  });
  for (final size in [const Size(320, 640), const Size(720, 360)]) {
    testWidgets(
        'Long book, active chapter, paired players and move text at $size',
        (tst) async {
      await tst.runAsync(loadRoboto);
      tst.view.devicePixelRatio = 1;
      tst.view.physicalSize = size;
      addTearDown(tst.view.reset);
      final book = StudyBook.parse(jsonEncode({
        'format': 'chess-library-book/1',
        'id': 'large',
        'title': 'Siyahla Sicilya',
        'chapters': [
          for (int i = 1; i <= 200; i++)
            {
              'title': '$i. Fil nereye gidecek?',
              'white': 'Ada',
              'black': 'Deniz',
              'intro': 'İlk konum',
              'steps': [
                {'move': 'e2e4', 'text': 'Merkezi tut.'}
              ]
            }
        ]
      }));
      await tst.pumpWidget(MaterialApp(
          theme: ThemeData(fontFamily: 'Roboto'),
          home: BookReader(book: book, initial: const (158, 1))));
      await tst.pumpAndSettle();
      expect(find.text('159 / 200'), findsOneWidget);
      expect(find.text('159. Fil nereye gidecek?'), findsNothing);
      expect(find.text('Ada – Deniz'), findsNothing);
      expect(find.byType(SelectableText), findsOneWidget);
      await tst.tap(find.byTooltip(t('books.contents')));
      await tst.pumpAndSettle();
      expect(find.text(book.title), findsOneWidget);
      final row = find.text('159. Fil nereye gidecek?');
      expect(row.hitTestable(), findsOneWidget);
      await tst.tap(row);
      await tst.pumpAndSettle();
      expect(find.text('Ada – Deniz'), findsOneWidget);
      expect(row, findsOneWidget);
      await tst.tap(find.byKey(const Key('book-next')));
      await tst.pumpAndSettle();
      expect(row, findsNothing);
      expect(tst.takeException(), isNull);
    });
  }
}
