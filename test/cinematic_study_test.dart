import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/models/chess_engine.dart' as engine;
import 'package:chess_pgn_reader/models/puzzle.dart';
import 'package:chess_pgn_reader/models/opening.dart';
import 'package:chess_pgn_reader/screens/openings/opening_study_screen.dart';
import 'package:chess_pgn_reader/models/video_title.dart';
import 'package:chess_pgn_reader/screens/game_screen.dart';
import 'package:chess_pgn_reader/screens/home_screen.dart';
import 'package:chess_pgn_reader/screens/puzzles/puzzle_solve_screen.dart';
import 'package:chess_pgn_reader/services/engine/search_result.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/theme/app_look.dart';
import 'package:chess_pgn_reader/theme/app_theme.dart';
import 'package:chess_pgn_reader/theme/surface_tone.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';
import 'package:chess_pgn_reader/widgets/captured_pieces.dart';
import 'package:chess_pgn_reader/widgets/cinematic_board.dart';
import 'package:chess_pgn_reader/widgets/move_list.dart';
import 'package:chess_pgn_reader/widgets/piece_widget.dart';
import 'package:chess_pgn_reader/widgets/watch_speed_button.dart';

import 'army_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final settings = SettingsService.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? copied;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'soundEnabled': false,
      'soundDefaultsRestored': true,
      'hapticsEnabled': false,
    });
    await settings.load();
    Strings.language = AppLanguage.turkish;
    copied = null;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = call.arguments['text'] as String;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/wakelock'),
        (call) async => null);
  });

  tearDown(() {
    GameScreen.debugAnalyze = null;
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    Strings.language = AppLanguage.system;
  });

  Future<void> open(WidgetTester tester, Widget child) async {
    if (settings.cinematic && settings.soldiers && settings.army != ArmySet.miniature) {
      await warmArmy(tester, settings.army);
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(MaterialApp(home: Scaffold(body: Center(child: child))));
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String key) async {
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(t(key)));
    await tester.tap(find.text(t(key)));
    await tester.pumpAndSettle();
  }

  ChessBoardWidget board(WidgetTester tester) =>
      tester.widget<ChessBoardWidget>(find.byType(ChessBoardWidget).last);

  test('video titles keep compound surnames and accents', () {
    expect(videoTitle('Van der Wiel, John', 'José Raúl Capablanca'),
        'John Van der Wiel - José Raúl Capablanca');
    expect(videoTitle('?', 'A'), isNull);
    expect(videoTitle('A', null), isNull);
  });

  test('surface, accent and card text remain readable in all combinations', () {
    for (final tone in SurfaceTone.values.where((e) => e.background != null)) {
      for (final look in AppLook.values) {
        final brightness =
            tone.mode == ThemeMode.light ? Brightness.light : Brightness.dark;
        final s = AppTheme.surfaceScheme(look, brightness, tone);
        expect(s.surface, tone.background);
        for (final text in [
          s.onSurface,
          s.onSurfaceVariant,
          s.primary,
          s.secondary,
          s.error
        ]) {
          expect(AppTheme.contrast(text, s.surfaceContainerHighest),
              greaterThanOrEqualTo(4.5));
        }
      }
    }
  });

  test('legacy preferences and new preferences survive reload', () async {
    SharedPreferences.setMockInitialValues({'themeMode': ThemeMode.dark.index});
    await settings.load();
    expect(settings.tone, SurfaceTone.dark);
    settings.tone = SurfaceTone.mist;
    settings.cinematic = true;
    expect(settings.soldiers, isTrue);
    expect(settings.army, ArmySet.citadel);
    settings.army = ArmySet.ivory;
    settings.soldiers = false;
    settings.duels = false;
    await pumpEventQueue();
    await settings.load();
    expect(settings.tone, SurfaceTone.mist);
    expect(settings.cinematic, isTrue);
    expect(settings.soldiers, isFalse);
    expect(settings.army, ArmySet.ivory);
    expect(settings.playDuels, isFalse);
    expect(settings.appLook, AppLook.yesil);
  });

  test('a missing army falls back without changing the 2D set', () async {
    SharedPreferences.setMockInitialValues({
      'army': 'unknown',
      'pieceSet': 'merida',
    });
    await settings.load();
    expect(settings.army, ArmySet.citadel);
    expect(settings.pieceSet, 'merida');
  });

  testWidgets('black captures get white contours on a dark surface',
      (tester) async {
    final game = engine.ChessGame();
    for (final uci in ['e2e4', 'd7d5', 'e4d5']) {
      game.makeMove(game.moveFromUci(uci)!);
    }
    await open(
        tester,
        Theme(
            data: AppTheme.dark,
            child: CapturedPieces(side: engine.Color.white, game: game)));
    final outline = find.byWidgetPredicate((widget) =>
        widget is ColorFiltered &&
        widget.colorFilter ==
            const ColorFilter.mode(Colors.white, BlendMode.srcIn));
    expect(outline, findsNWidgets(4));
  });

  test(
      'coordinates are individually inked on the eight textured or muted boards',
      () {
    for (final name in [
      'sand',
      'ivory',
      'stone',
      'metal',
      'leather',
      'olive',
      'wood2',
      'marble'
    ]) {
      expect(BoardAssets.outlineCoordinates(name), isTrue);
      expect(BoardAssets.coordinateColor(name, onLightSquare: true),
          isNot(BoardAssets.coordinateColor(name, onLightSquare: false)));
    }
  });

  test('each frame labels the displayed board with high contrast', () {
    for (final model in BoardModel.values) {
      for (final flipped in [false, true]) {
        final frame = BoardPlinth(model, flipped: flipped, coordinates: true);
        expect(List.generate(8, frame.file).join(),
            flipped ? 'hgfedcba' : 'abcdefgh');
        expect(List.generate(8, frame.rank).join(),
            flipped ? '12345678' : '87654321');
        final tones = [
          frame.ink.computeLuminance(),
          frame.rail.computeLuminance()
        ]..sort();
        expect((tones.last + .05) / (tones.first + .05), greaterThan(4.5));
      }
    }
  });

  test('3D board, army and 2D surface persist independently', () async {
    settings.boardTheme = 'wood2';
    settings.cinematic = true;
    for (final model in BoardModel.values) {
      settings.boardModel = model;
      settings.army =
          model == BoardModel.palace ? ArmySet.fantasy : ArmySet.modern;
      final expected = settings.army;
      await pumpEventQueue();
      await settings.load();
      expect(settings.army, expected);
      expect(settings.boardModel, model);
      expect(settings.boardSurface, model.surface ?? 'wood2');
    }
    settings.cinematic = false;
    expect(settings.boardSurface, 'wood2');
  });

  test('all gallery boards keep independent surfaces and readable rails',
      () async {
    settings.cinematic = true;
    settings.boardTheme = 'wood2';
    for (final name in BoardAssets.boards) {
      settings.selectGalleryBoard(name);
      expect(settings.boardSurface, name);
      final frame = BoardPlinth(BoardModel.gallery,
          surface: name, flipped: false, coordinates: true);
      expect(
          BoardAssets.contrastRatio(
              frame.rail.toARGB32(), frame.ink.toARGB32()),
          greaterThanOrEqualTo(4.5),
          reason: name);
    }
    await pumpEventQueue();
    await settings.load();
    expect(settings.boardSurface, BoardAssets.boards.last);
    settings.cinematic = false;
    expect(settings.boardSurface, 'wood2');
  });

  testWidgets('cold and cached boards never substitute miniatures', (tester) async {
    settings.cinematic = true;
    final game = engine.ChessGame();
    final army = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is SculptedArmy);
    Future<void> show() => tester.pumpWidget(
        MaterialApp(home: ChessBoardWidget(game: game)));
    SculptedArmy painter() => tester.widget<CustomPaint>(army).painter! as SculptedArmy;

    settings.army = ArmySet.modern;
    await show();
    expect(army, findsNothing);
    settings.army = ArmySet.fantasy;
    await tester.pump();
    expect(army, findsNothing);
    settings.army = ArmySet.miniature;
    await tester.pump();
    expect(painter().frames, isNull);
    expect(painter().soldiers, isTrue);
    // Warm a different atlas that has no outstanding load.
    settings.army = ArmySet.ivory;
    await warmArmy(tester, settings.army);
    await show();
    expect(painter().frames?.army, ArmySet.ivory);
    await tester.pumpWidget(const SizedBox());
    await show();
    expect(painter().frames?.army, ArmySet.ivory);
  });

  testWidgets('the coordinate switch reaches every 3D frame', (tester) async {
    settings.cinematic = true;
    for (final model in BoardModel.values) {
      settings.boardModel = model;
      for (final visible in [true, false]) {
        settings.showCoordinates = visible;
        await tester.pumpWidget(MaterialApp(
            home: ChessBoardWidget(game: engine.ChessGame(), flipped: true)));
        final frame = tester.widget<CustomPaint>(find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is BoardPlinth));
        expect((frame.painter as BoardPlinth).coordinates, visible);
      }
    }
  });

  test('camera, coordinate layout and feedback switches are persisted',
      () async {
    settings.boardAngle = BoardAngle.steep;
    settings.coordinateStyle = CoordinateStyle.simple;
    settings.highlightSelected = false;
    settings.highlightTarget = false;
    await pumpEventQueue();
    await settings.load();
    expect(settings.boardAngle, BoardAngle.steep);
    expect(settings.coordinateStyle, CoordinateStyle.simple);
    expect(settings.highlightSelected, isFalse);
    expect(settings.highlightTarget, isFalse);
    expect(
        CoordinateStyle.values, [CoordinateStyle.real, CoordinateStyle.simple]);
  });

  for (final angle in BoardAngle.values) {
    for (final flipped in [false, true]) {
      test('rails and 64 hit points: $angle flipped=$flipped', () {
        final camera = BoardCamera(360, angle);
        for (var i = 0; i < 64; i++) {
          final p = Offset(i % 8 + .5, i ~/ 8 + .5) * 45;
          expect((p - camera.unproject(camera.project(p))).distance,
              lessThan(.001));
        }
        for (final style in CoordinateStyle.values) {
          final rail = BoardPlinth(BoardModel.current,
              flipped: flipped, angle: angle, style: style, coordinates: true);
          final marks = rail.labels(camera).toList();
          final real = style == CoordinateStyle.real;
          expect(marks, hasLength(real ? 32 : 16));
          final files = flipped ? 'hgfedcba' : 'abcdefgh';
          final ranks = flipped ? '12345678' : '87654321';
          for (var i = 0; i < 8; i++) {
            final mid = (i + .5) * 45;
            final bottom = camera.project(Offset(mid, 360));
            final right = camera.project(Offset(360, mid));
            final file = marks.singleWhere(
                (m) => m.text == files[i] && m.center.dy > bottom.dy);
            final rank = marks.singleWhere(
                (m) => m.text == ranks[i] && m.center.dx > right.dx);
            expect(file.center.dx, closeTo(bottom.dx, .001));
            expect(rank.center.dy, closeTo(right.dy, .001));
            expect(file.opposite, isFalse);
            expect(rank.opposite, real);
            if (real) {
              final top = camera.project(Offset(mid, 0));
              final left = camera.project(Offset(0, mid));
              expect(
                  marks
                      .singleWhere(
                          (m) => m.text == files[i] && m.center.dy < top.dy)
                      .opposite,
                  isTrue);
              expect(
                  marks
                      .singleWhere(
                          (m) => m.text == ranks[i] && m.center.dx < left.dx)
                      .opposite,
                  isFalse);
            }
          }
          expect(
              BoardPlinth(BoardModel.current,
                      flipped: flipped, style: style, coordinates: false)
                  .labels(camera),
              isEmpty);
        }
      });

      testWidgets('touch pick and drag $angle flipped=$flipped',
          (tester) async {
        settings.cinematic = true;
        settings.boardAngle = angle;
        final game = engine.ChessGame();
        if (flipped) game.makeMove(game.moveFromUci('e2e4')!);
        String? move;
        await open(
            tester,
            ChessBoardWidget(
                game: game, flipped: flipped, onMove: (m) => move = m.uci));
        final rect = tester.getRect(find.byType(ChessBoardWidget));
        final cam = BoardCamera(rect.width, angle);
        Offset at(double row) =>
            rect.topLeft +
            cam.project(Offset(flipped ? 3.5 : 4.5, row) * (rect.width / 8));
        // Start just above the pawn's tile, on the projecting helmet.
        await tester.tapAt(at(5.96));
        await tester.pump();
        final army = find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is SculptedArmy);
        SculptedArmy painted() =>
            tester.widget<CustomPaint>(army).painter as SculptedArmy;
        expect(painted().selected?.index, flipped ? 12 : 52);
        await tester.tapAt(at(4.5));
        await tester.pump();
        expect(move, flipped ? 'e7e5' : 'e2e4');
        move = null;
        settings.highlightSelected = false;
        final drag = await tester.startGesture(at(6.5));
        await drag.moveTo(at(4.5));
        await tester.pump();
        expect(painted().selected, isNull);
        expect(painted().touchDrag, isTrue);
        expect(find.byKey(const Key('drag-target')), findsOneWidget);
        settings.highlightTarget = false;
        await tester.pump();
        expect(find.byKey(const Key('drag-target')), findsNothing);
        await drag.up();
        await tester.pump();
        expect(move, flipped ? 'e7e5' : 'e2e4');
      });
    }
  }

  testWidgets('full screen keeps the black position and closes before the game',
      (tester) async {
    settings.cinematic = true;
    await open(tester,
        const GameScreen(uciMoves: ['e2e4', 'e7e5'], startFlipped: true));
    final original = tester.getSize(find.byType(ChessBoardWidget));
    await menu(tester, 'studio.full');
    expect(find.byType(AppBar), findsNothing);
    expect(board(tester).flipped, isTrue);
    expect(tester.getSize(find.byType(ChessBoardWidget)).width,
        greaterThan(original.width));
    await tester.tap(find.byTooltip(t('studio.camera')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(
        CheckedPopupMenuItem<BoardAngle>, t('studio.steep')));
    await tester.pumpAndSettle();
    expect(settings.boardAngle, BoardAngle.steep);
    await tester.tap(find.byTooltip(t('game.forward')));
    await tester.pumpAndSettle();
    expect(board(tester).lastMove?.uci, 'e2e4');
    tester.view.physicalSize = const Size(700, 320);
    await tester.pumpAndSettle();
    expect(
        tester.getSize(find.byType(ChessBoardWidget)), const Size.square(320));
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
    expect(board(tester).lastMove?.uci, 'e2e4');
    expect(board(tester).flipped, isTrue);
  });

  testWidgets('full screen opens and closes in openings and puzzles',
      (tester) async {
    settings.cinematic = true;
    final puzzle =
        Puzzle(id: 'p', fen: engine.ChessGame().fen, solution: ['e2e4']);
    for (final screen in [
      OpeningStudyScreen(
          opening: Opening(
              id: 'o',
              eco: 'C20',
              family: 'X',
              variation: 'Y',
              uciMoves: const ['e2e4'],
              sanMoves: const ['e4'],
              custom: true)),
      PuzzleSolveScreen(
          collection: PuzzleCollection(id: 'c', name: 'X', puzzles: [puzzle]),
          puzzles: [puzzle],
          initialIndex: 0),
    ]) {
      await open(tester, screen);
      final fen = board(tester).game.fen;
      await menu(tester, 'studio.full');
      expect(board(tester).game.fen, fen);
      await tester.tap(find.byTooltip(t('studio.leave')));
      await tester.pumpAndSettle();
      expect(board(tester).game.fen, fen);
    }
  });

  test('perspective round trip on every square', () {
    final camera = BoardCamera(360);
    for (int i = 0; i < 64; i++) {
      final p = Offset((i % 8 + .5) * 45, (i ~/ 8 + .5) * 45);
      expect(
          (p - camera.unproject(camera.project(p))).distance, lessThan(.001));
    }
  });

  for (final flipped in [false, true]) {
    testWidgets('perspective board accepts e4, flipped=$flipped',
        (tester) async {
      settings.cinematic = true;
      String? move;
      await open(
          tester,
          ChessBoardWidget(
              game: engine.ChessGame(),
              flipped: flipped,
              onMove: (m) => move = m.uci));
      final rect = tester.getRect(find.byType(ChessBoardWidget));
      final camera = BoardCamera(rect.width);
      for (final row in [6, 4]) {
        final center =
            Offset(flipped ? 3.5 : 4.5, (flipped ? 7 - row : row) + .5) *
                (rect.width / 8);
        await tester.tapAt(rect.topLeft + camera.project(center));
        await tester.pump();
      }
      expect(move, 'e2e4');
    });
  }

  testWidgets('a drag on the near rank uses the projected target',
      (tester) async {
    settings.cinematic = true;
    String? move;
    await open(
        tester,
        ChessBoardWidget(
            game: engine.ChessGame(), onMove: (m) => move = m.uci));
    final rect = tester.getRect(find.byType(ChessBoardWidget));
    final camera = BoardCamera(rect.width);
    Offset at(double row) =>
        rect.topLeft + camera.project(Offset(.5, row) * (rect.width / 8));
    final gesture = await tester.startGesture(at(6.7));
    await gesture.moveTo(at(6.2));
    await tester.pump();
    await gesture.moveTo(at(4.5));
    await gesture.up();
    await tester.pump();
    expect(move, 'a2a4');
  });

  testWidgets('both armies march and all six captures resolve on e5',
      (tester) async {
    settings.cinematic = true;
    final game = engine.ChessGame.fromFen(
        'r6r/ppb1q1pp/5k2/4p3/2NP4/8/PP4PP/R3R1K1 w - - 0 1');
    final seen = <engine.PieceType>{};
    final duel = find
        .byWidgetPredicate((w) => w is CustomPaint && w.painter is Encounter);
    Future<void> show(engine.ChessMove? move) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: ChessBoardWidget(
                    game: game, lastMove: move, flipped: true)))));
    await warmArmy(tester, settings.army);
    await show(null);
    for (final uci in ['d4e5', 'e7e5', 'c4e5', 'c7e5', 'e1e5', 'f6e5']) {
      final move = game.moveFromUci(uci)!;
      final attacker = game.pieceAt(move.from)!;
      final victim = game.pieceAt(move.to)!;
      game.makeMove(move);
      await show(move);
      await tester.pump();
      final scene = tester.widget<CustomPaint>(duel).painter! as Encounter;
      seen.add(scene.attacker.type);
      expect(scene.attacker, same(attacker));
      expect(scene.defender, same(victim));
      for (int i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(duel, findsNothing);
      expect(game.pieceAt(move.to)?.type, attacker.type);
    }
    expect(seen, containsAll(engine.PieceType.values));
  });

  testWidgets('the army, duel and blindfold options remain independent',
      (tester) async {
    settings.cinematic = true;
    final game = engine.ChessGame();
    final army = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is SculptedArmy);
    Future<void> show({bool hidden = false}) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: ChessBoardWidget(game: game, hidePieces: hidden)))));
    await warmArmy(tester, settings.army);
    await show();
    expect((tester.widget<CustomPaint>(army).painter! as SculptedArmy).soldiers,
        isTrue);
    settings.soldiers = false;
    await show();
    expect((tester.widget<CustomPaint>(army).painter! as SculptedArmy).soldiers,
        isFalse);
    expect(settings.playDuels, isTrue);
    settings.soldiers = true;
    settings.duels = false;
    await show(hidden: true);
    expect(army, findsNothing);
    await show();
    expect((tester.widget<CustomPaint>(army).painter! as SculptedArmy).soldiers,
        isTrue);
    expect(settings.playDuels, isFalse);
  });

  for (final flipped in [false, true]) {
    for (final duel in [false, true]) {
      testWidgets('en passant keeps both victims on their rank, flipped=$flipped duel=$duel',
          (tester) async {
        settings.cinematic = true;
        settings.duels = duel;
        await warmArmy(tester, settings.army);
        for (final (fen, uci, victim) in [
          ('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2', 'e5d6', 'd5'),
          ('4k3/8/8/8/3Pp3/8/8/4K3 b - d3 0 2', 'e4d3', 'd4'),
        ]) {
          final game = engine.ChessGame.fromFen(fen);
          final move = game.moveFromUci(uci)!;
          final square = engine.Position.fromAlgebraic(victim);
          final pawn = game.pieceAt(square);
          Future<void> show(engine.ChessMove? lastMove) =>
              tester.pumpWidget(MaterialApp(home: ChessBoardWidget(
                  game: game, lastMove: lastMove, flipped: flipped)));
          await show(null);
          game.makeMove(move);
          await show(move);
          await tester.pump(const Duration(milliseconds: 60));
          final army = tester.widget<CustomPaint>(find.byWidgetPredicate(
              (w) => w is CustomPaint && w.painter is SculptedArmy)).painter! as SculptedArmy;
          expect(army.capture?.piece, same(pawn));
          expect(army.duel, duel);
          // Inspect actual canvas origins before the cutaway, not just game data.
          final canvas = TestRecordingCanvas();
          army.paint(canvas, const Size.square(400));
          final origins = canvas.invocations
              .where((call) => call.invocation.memberName == #translate)
              .map((call) => call.invocation.positionalArguments);
          List<double> projected(engine.Position p) {
            final point = BoardCamera(400, settings.boardAngle).project(Offset(
                ((flipped ? 7 - p.col : p.col) + .5) * 50,
                ((flipped ? 7 - p.row : p.row) + .77) * 50));
            return [point.dx, point.dy];
          }
          expect(origins, contains(equals(projected(square))));
          expect(origins, isNot(contains(equals(projected(move.to)))));
          await tester.pumpAndSettle();
          expect(game.pieceAt(square), isNull);
          expect(game.pieceAt(move.to)?.type, engine.PieceType.pawn);
        }
      });
    }
  }

  testWidgets('capture duel finishes and can be disabled', (tester) async {
    settings.cinematic = true;
    const pace = Duration(milliseconds: 500);
    expect(settings.moveDelay('exd5', pace),
        greaterThan(SettingsService.duelTime));
    expect(settings.moveDelay('e4', pace), pace);
    final game = engine.ChessGame();
    for (final uci in ['e2e4', 'd7d5']) {
      game.makeMove(game.moveFromUci(uci)!);
    }
    await open(tester, ChessBoardWidget(game: game));
    final move = game.moveFromUci('e4d5')!;
    game.makeMove(move);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body:
                Center(child: ChessBoardWidget(game: game, lastMove: move)))));
    await tester.pump();
    final duel = find
        .byWidgetPredicate((w) => w is CustomPaint && w.painter is Encounter);
    await tester.pump(const Duration(milliseconds: 700));
    expect(duel, findsOneWidget);
    await tester.pump(SettingsService.duelTime);
    await tester.pump();
    expect(duel, findsNothing);
    settings.duels = false;
    expect(settings.moveDelay('exd5', pace), pace);
    await tester.pump();
  });

  testWidgets('Free board still offers blindfold chess in its menu',
      (tester) async {
    await open(tester, const HomeScreen());
    await tester.tap(find.text(t('home.freeBoard')));
    await tester.pumpAndSettle();
    await menu(tester, 'studio.blind');
    expect(find.text(t('studio.peek')), findsOneWidget);
    await tester.tap(find.byTooltip(t('studio.show')));
    await tester.pumpAndSettle();
    expect(find.text(t('studio.peek')), findsNothing);
  });

  testWidgets(
      'blindfold hides the pieces and supports hold to peek and legal moves',
      (tester) async {
    await open(tester, const GameScreen(startBlindfold: true));
    final pieces = find.descendant(
        of: find.byType(ChessBoardWidget), matching: find.byType(PieceWidget));
    expect(pieces, findsNothing);
    final hold = await tester
        .startGesture(tester.getCenter(find.text(t('studio.peek'))));
    await tester.pump();
    expect(pieces, findsNWidgets(32));
    await hold.up();
    await tester.pump();
    expect(pieces, findsNothing);
    final rect = tester.getRect(find.byType(ChessBoardWidget));
    for (final row in [6.5, 4.5]) {
      await tester.tapAt(rect.topLeft + Offset(4.5, row) * (rect.width / 8));
      await tester.pump();
    }
    expect(board(tester).lastMove?.uci, 'e2e4');
    expect(pieces, findsNothing);
  });

  testWidgets('PGN title copied in White - Black order even when flipped',
      (tester) async {
    await open(
        tester,
        const GameScreen(
            startFlipped: true,
            uciMoves: ['e2e4'],
            whiteName: 'Fischer, Robert James',
            blackName: 'Spassky, Boris'));
    await menu(tester, 'studio.copy');
    expect(copied, 'Robert James Fischer - Boris Spassky');
  });

  testWidgets('only one speed has a check during dismissal', (tester) async {
    WatchSpeed? chosen;
    await open(
        tester,
        WatchSpeedButton(
            value: WatchSpeed.normal, onSelected: (v) => chosen = v));
    await tester.tap(find.byIcon(Icons.speed_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.tap(find.text(WatchSpeed.fast.label));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byIcon(Icons.check_rounded).evaluate().length,
        lessThanOrEqualTo(1));
    await tester.pumpAndSettle();
    expect(chosen, WatchSpeed.fast);
  });

  const line = ['e2e4', 'd7d5', 'e4d5', 'd8d5', 'b1c3', 'd5d8', 'g1f3'];
  Future<void> tryLine(WidgetTester tester, {int? through}) async {
    GameScreen.debugAnalyze = (fen) async => const SearchResult(
        bestMoveUci: 'e2e4', scoreCp: 25, depth: 16, nodes: 800, pvUci: line);
    await open(tester, const GameScreen(
        uciMoves: ['d2d4', 'd7d5'], startWithAnalysis: true));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.tap(find.byKey(const Key('try-engine-line')));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('pv-3'));
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await tester.tap(through == null
        ? find.text(t('studio.all'))
        : find.byKey(ValueKey('pv-$through')));
    await tester.pump();
    expect(board(tester).lastMove?.uci, line.first);
  }

  for (final depth in [false, true]) {
    for (final through in [3, null]) {
      testWidgets('engine playback 3D=$depth through=$through', (tester) async {
        settings.cinematic = depth;
        settings.gameWatchSpeed = WatchSpeed.normal;
        await tryLine(tester, through: through);
        final count = through == null ? line.length : through + 1;
        for (int i = 1; i < count; i++) {
          final ms = depth && (i == 3 || i == 4) ? 2000 : 900;
          await tester.pump(Duration(milliseconds: ms - 1));
          expect(board(tester).lastMove?.uci, line[i - 1]);
          await tester.pump(const Duration(milliseconds: 1));
          expect(board(tester).lastMove?.uci, line[i]);
        }
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(board(tester).lastMove?.uci, line[count - 1]);
        final list = tester.widget<MoveList>(find.byType(MoveList));
        expect(list.moves.map((e) => e.uci), ['d2d4', 'd7d5']);
        expect(list.currentIndex, -1);
      });
    }
  }

  testWidgets('a speed change reschedules the line and undo stops it',
      (tester) async {
    settings.gameWatchSpeed = WatchSpeed.verySlow;
    await tryLine(tester);
    await tester.pump(const Duration(milliseconds: 1300));
    expect(board(tester).lastMove?.uci, line.first);
    await tester.tap(find.byIcon(Icons.speed_rounded));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(board(tester).lastMove?.uci, line.first);
    await tester.tap(find.text(WatchSpeed.veryFast.label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 499));
    expect(board(tester).lastMove?.uci, line.first);
    await tester.pump(const Duration(milliseconds: 1));
    expect(board(tester).lastMove?.uci, line[1]);
    await tester.tap(find.byTooltip(t('game.undoExplore')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(board(tester).lastMove?.uci, line.first);
  });

  testWidgets('pausing before a duel keeps the position and clears preview',
      (tester) async {
    settings.cinematic = true;
    settings.gameWatchSpeed = WatchSpeed.veryFast;
    await open(tester, const GameScreen(uciMoves: line));
    await tester.tap(find.byTooltip(t('common.play')));
    for (int i = 0; i < 3; ++i) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(board(tester).previewMove?.uci, 'e4d5');
    await tester.tap(find.byTooltip(t('common.pause')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(board(tester).previewMove, isNull);
    expect(board(tester).lastMove?.uci, 'd7d5');
    settings.duels = false;
    await tester.tap(find.byTooltip(t('common.play')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(board(tester).lastMove?.uci, 'e4d5');
    await tester.tap(find.byTooltip(t('common.pause')));
    await tester.pumpAndSettle();
  });

  testWidgets('puzzle FEN and analysis use the visible ply', (tester) async {
    final puzzle = Puzzle(
        id: 'x',
        fen: engine.ChessGame().fen,
        solution: ['e2e4', 'e7e5', 'g1f3']);
    await open(
        tester,
        PuzzleSolveScreen(
            collection:
                PuzzleCollection(id: 'c', name: 'Study', puzzles: [puzzle]),
            puzzles: [puzzle],
            initialIndex: 0));
    final b = board(tester);
    b.onMove!(b.game.moveFromUci('e2e4')!);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final live = board(tester).game.fen;
    expect(live, isNot(puzzle.fen));
    await menu(tester, 'common.copyFen');
    expect(copied, live);
    tester.widget<MoveList>(find.byType(MoveList)).onMoveTap(0);
    await tester.pumpAndSettle();
    final visible = board(tester).game.fen;
    expect(visible, isNot(live));
    await menu(tester, 'common.copyFen');
    expect(copied, visible);
    await menu(tester, 'common.openInAnalysis');
    expect(board(tester).game.fen, visible);
  });
}
