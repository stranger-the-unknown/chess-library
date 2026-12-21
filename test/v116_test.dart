import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/game_filter.dart';
import 'package:chess_pgn_reader/models/pgn_parser.dart';
import 'package:chess_pgn_reader/models/playlist_filters.dart';
import 'package:chess_pgn_reader/models/study_book.dart';
import 'package:chess_pgn_reader/screens/game_screen.dart';
import 'package:chess_pgn_reader/screens/pgn_import_screen.dart';
import 'package:chess_pgn_reader/services/engine/engine_service.dart';
import 'package:chess_pgn_reader/services/pgn_import_service.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/services/storage_service.dart';

final _pgn = [
  for (final year in [2017, 2018, 2019, 2020, 2021])
    '[Event "Test $year"]\n[Date "$year.??.??"]\n[White "Ali"]\n[Black "Ada"]\n\n1. e4 c5 0-1',
  '[Event "Unknown"]\n[Date "????.??.??"]\n\n1. d4 d5 *',
  '[Event "Fallback"]\n[Date "????.??.??"]\n[UTCDate "2019.03.04"]\n\n1. d4 d5 1-0',
].join('\n\n');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'soundEnabled': false,
      'soundDefaultsRestored': true,
      'vibrationEnabled': false,
      'opponentLevel': 9,
    });
    StorageService.instance.resetCache();
    await SettingsService.instance.load();
    Strings.language = AppLanguage.turkish;
  });
  tearDown(() => Strings.language = AppLanguage.system);

  test('Inclusive years persist and either endpoint alone means one year',
      () async {
    final storage = StorageService.instance;
    final list = await storage.createPlaylist('Test');
    await storage.setPlaylistFilters(list.id,
        const PlaylistFilters(games: GameFilter(year: 2020, endYear: 2018)));
    storage.resetCache();
    final filter = (await storage.playlistFilters(list.id)).games;
    final all = PgnParser.parseAll(_pgn).map(PgnImportService.toSavedGame);
    expect(
        all.where(filter.matches).map((g) => g.year), [2018, 2019, 2020, 2019]);
    for (final f in [
      const GameFilter(endYear: 2018),
      PlaylistFilters.fromJson({'year': 2018}).games
    ]) {
      expect(all.where(f.matches).single.year, 2018);
    }
  });

  test('PGN prefilter uses movetext result and preserves file numbers',
      () async {
    const filter = GameFilter(
        year: 2018,
        endYear: 2020,
        white: 'ada',
        ignoreColor: true,
        result: ResultFilter.playerWins,
        winner: 'Ada');
    final parsed = await PgnParser.parseAllAsync(_pgn,
        include: (game) => filter.matches(PgnImportService.toSavedGame(game)));
    expect(parsed.map((game) => game.sourceNumber), [2, 3, 4]);
    expect(parsed.first.uciMoves, ['e2e4', 'c7c5']);
  });

  testWidgets('Save only visible PGN games on a phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: PgnImportScreen(
            games: PgnParser.parseAll(_pgn), suggestedName: 'Test')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Oyun filtrele'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Başlangıç'), '2018');
    await tester.enterText(find.widgetWithText(TextField, 'Bitiş'), '2020');
    await tester.tap(find.text('Filtrele'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yeni liste'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    StorageService.instance.resetCache();
    final list = (await StorageService.instance.loadPlaylists()).single;
    expect(list.games.map((g) => g.year), [2018, 2019, 2020, 2019]);
  });

  testWidgets('Full strength applies only to this game', (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: GameScreen(mode: GameMode.versusEngine)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Motor gücünü değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('strength-10')));
    await tester.pumpAndSettle();
    expect(find.text(EngineLevel.all[10].opponentLabel), findsOneWidget);
    expect(SettingsService.instance.engineLevel, 9);
    expect((await SharedPreferences.getInstance()).getInt('opponentLevel'), 9);
  });

  test('A single volume accepts over 5000 legal plies', () {
    final book = StudyBook.parse(jsonEncode({
      'format': 'chess-library-book/1',
      'id': 'long-book',
      'title': 'Test',
      'chapters': [
        for (var i = 0; i < 51; i++)
          {
            'title': 'Game $i',
            'intro': 'Repeat the knight moves.',
            'steps': [
              for (var j = 0; j < 25; j++)
                for (final m in ['g1f3', 'g8f6', 'f3g1', 'f6g8'])
                  {'move': m, 'text': m}
            ]
          }
      ]
    }));
    expect(book.chapters.last.steps.length, 100);
  });
}
