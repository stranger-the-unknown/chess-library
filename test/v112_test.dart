import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/chess_engine.dart' as engine;
import 'package:chess_pgn_reader/models/game_filter.dart';
import 'package:chess_pgn_reader/models/playlist.dart';
import 'package:chess_pgn_reader/models/playlist_filters.dart';
import 'package:chess_pgn_reader/screens/board_editor_screen.dart';
import 'package:chess_pgn_reader/screens/playlist_detail_screen.dart';
import 'package:chess_pgn_reader/services/backup_service.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/services/storage_service.dart';
import 'package:chess_pgn_reader/widgets/captured_pieces.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';
import 'package:chess_pgn_reader/widgets/cinematic_board.dart';
import 'package:chess_pgn_reader/widgets/piece_widget.dart';

import 'army_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final storage = StorageService.instance;
  final settings = SettingsService.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage.resetCache();
    await settings.load();
    Strings.language = AppLanguage.turkish;
  });

  test('Filters follow each playlist through save, backup, clear and delete',
      () async {
    final a = await storage.createPlaylist('A');
    final b = await storage.createPlaylist('B');
    const full = PlaylistFilters(
        games: GameFilter(
            white: 'Tal',
            black: 'Botvinnik',
            ignoreColor: true,
            result: ResultFilter.playerWins,
            winner: 'Tal',
            year: 1960),
        status: GameStatusFilter.favorites,
        range: (2, 8));
    await Future.wait([
      storage.setPlaylistFilters(a.id, full),
      storage.setPlaylistFilters(
          b.id, const PlaylistFilters(status: GameStatusFilter.read)),
    ]);
    storage.resetCache();
    expect((await storage.playlistFilters(a.id)).toJson(), full.toJson());
    expect(await BackupService.instance.exportAll(),
        contains('playlists_filters_v1'));
    final clear = storage.setPlaylistFilters(a.id, const PlaylistFilters());
    expect((await storage.playlistFilters(a.id)).isEmpty, isTrue);
    await clear;
    expect((await storage.playlistFilters(b.id)).status, GameStatusFilter.read);
    await storage.deletePlaylist(b.id);
    expect((await storage.playlistFilters(b.id)).isEmpty, isTrue);
    expect(
        PlaylistFilters.fromJson({
          'year': 'bad',
          'range': [7, 1],
          'status': 'bad'
        }).isEmpty,
        isTrue);
  });

  testWidgets('Reopening restores filters and clearing each one persists',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1000);
    addTearDown(tester.view.reset);
    final list = await storage.createPlaylistWithGames('Liste', [
      for (int i = 1; i <= 3; i++)
        SavedGame(
            name: 'Oyun $i',
            white: 'Beyaz $i',
            black: 'Siyah $i',
            uciMoves: const ['e2e4'],
            createdAt: DateTime(2026, 10, i),
            read: i == 1),
    ]);
    await storage.setPlaylistFilters(
        list.id,
        const PlaylistFilters(
            games: GameFilter(white: 'Beyaz'), range: (1, 2)));
    Future<void> reopen() async {
      await tester.pumpWidget(const SizedBox());
      storage.resetCache();
      await tester.pumpWidget(
          MaterialApp(home: PlaylistDetailScreen(playlistId: list.id)));
      await tester.pumpAndSettle();
    }

    await reopen();
    await tester.tap(find.text(t('lists.filterUnread')));
    await tester.pumpAndSettle();
    await reopen();
    expect(find.byTooltip(t('lists.filterClear')), findsOneWidget);
    expect(find.byTooltip(t('common.clearSelection')), findsOneWidget);
    expect((await storage.playlistFilters(list.id)).status,
        GameStatusFilter.unread);
    await tester.tap(find.byTooltip(t('lists.filterClear')));
    await tester.pumpAndSettle();
    expect((await storage.playlistFilters(list.id)).range, (1, 2));
    await tester.tap(find.byTooltip(t('common.clearSelection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('puzzles.filterAll')));
    await reopen();
    expect(find.byTooltip(t('lists.filterClear')), findsNothing);
    expect((await storage.playlistFilters(list.id)).isEmpty, isTrue);
  });

  Iterable<PiecePortrait> portraits(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((widget) => widget.painter)
      .whereType<PiecePortrait>();

  const fen = '5rk1/2P3pp/p7/8/1p3P2/8/P5PP/4R1K1 w - - 0 1';
  testWidgets('Dragon Realm promotion shows four figures and selects a knight',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    settings
      ..cinematic = true
      ..army = ArmySet.fantasy;
    await warmArmy(tester, settings.army);
    engine.ChessMove? chosen;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: SizedBox.square(
                    dimension: 320,
                    child: ChessBoardWidget(
                        game: engine.ChessGame.fromFen(fen),
                        onMove: (move) => chosen = move))))));
    final box = tester.getRect(find.byType(ChessBoardWidget));
    for (final y in [1.5, .5]) {
      await tester.tapAt(box.topLeft +
          BoardCamera(box.width, settings.boardAngle)
              .project(Offset(2.5, y) * (box.width / 8)));
      await tester.pumpAndSettle();
    }
    expect(portraits(tester), hasLength(4));
    for (final portrait in portraits(tester)) {
      expect(portrait.frames?.army, ArmySet.fantasy);
      expect(portrait.piece.color, engine.Color.white);
    }
    expect(find.byType(PieceWidget), findsNothing);
    await tester.tap(find.text(t('game.knight')));
    await tester.pumpAndSettle();
    expect(chosen?.promotion, engine.PieceType.knight);
  });

  testWidgets('Editor palette and captures follow the board mode',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 950);
    addTearDown(tester.view.reset);
    settings
      ..cinematic = true
      ..soldiers = false;
    await tester.pumpWidget(
        const MaterialApp(home: BoardEditorScreen(initialFen: fen)));
    await tester.pumpAndSettle();
    expect(portraits(tester), hasLength(12));
    expect(find.byType(PieceWidget), findsNothing);
    settings
      ..soldiers = true
      ..army = ArmySet.miniature;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CapturedPieces(
                side: engine.Color.white,
                game: engine.ChessGame.fromFen(fen)))));
    await tester.pumpAndSettle();
    expect(portraits(tester), isNotEmpty);
    expect(
        portraits(tester).every((p) =>
            p.soldiers &&
            p.frames == null &&
            p.piece.color == engine.Color.black),
        isTrue);
    settings.cinematic = false;
    await tester.pumpAndSettle();
    expect(find.byType(PieceWidget), findsWidgets);
    expect(portraits(tester), isEmpty);
  });
}
