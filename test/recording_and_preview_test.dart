import 'package:chess_pgn_reader/models/chess_engine.dart' as engine;
import 'package:chess_pgn_reader/screens/board_editor_screen.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/widgets/cinematic_board.dart';
import 'package:chess_pgn_reader/widgets/mini_board.dart';
import 'package:chess_pgn_reader/widgets/piece_widget.dart';
import 'package:chess_pgn_reader/widgets/static_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'army_test_helper.dart';

void main() {
  final settings = SettingsService.instance;
  const fen = '4k3/8/8/8/8/8/3P4/4K3 b - - 0 1';
  final models = find
      .byWidgetPredicate((w) => w is CustomPaint && w.painter is SculptedArmy);
  SculptedArmy army(WidgetTester t) =>
      t.widget<CustomPaint>(models).painter! as SculptedArmy;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await settings.load();
    settings.cinematic = true;
    settings.army = ArmySet.modern;
    settings.soldiers = true;
  });

  testWidgets('MiniBoard follows the selected army, projection and orientation',
      (t) async {
    await warmArmy(t, settings.army);
    settings.selectGalleryBoard('fjord');
    await t.pumpWidget(const MaterialApp(
        home: Center(child: MiniBoard(fen: fen, flipped: true))));
    expect(army(t).frames?.army, ArmySet.modern);
    expect(army(t).flipped, isTrue);
    expect(army(t).game.board.whereType<engine.Piece>(), hasLength(3));
    expect(t.getSize(models), const Size.square(64));
    final plinth = t
        .widget<CustomPaint>(find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is BoardPlinth))
        .painter! as BoardPlinth;
    expect(plinth.surface, 'fjord');
    expect(plinth.coordinates, isFalse);
    settings.boardAngle = BoardAngle.steep;
    settings.soldiers = false;
    await t.pump();
    expect(army(t).soldiers, isFalse);
    expect(army(t).angle, BoardAngle.steep);
    settings.cinematic = false;
    await t.pumpAndSettle();
    expect(models, findsNothing);
    expect(find.byType(PieceWidget), findsNWidgets(3));
  });

  testWidgets('3D editor accepts incomplete positions and projected taps',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(420, 920);
    addTearDown(t.view.reset);
    settings.soldiers = false;
    settings.boardAngle = BoardAngle.cinematic;
    await t.pumpWidget(
        const MaterialApp(home: BoardEditorScreen(initialFen: fen)));
    await t.pumpAndSettle();
    final rect = t.getRect(find.byType(StaticBoard3D));
    final camera = BoardCamera(rect.width, settings.boardAngle);
    for (final pos in ['a8', 'd2', 'h1', 'e8']) {
      final square = engine.Position.fromAlgebraic(pos);
      final point = Offset(square.col + .5, square.row + .5) * (rect.width / 8);
      await t.tapAt(rect.topLeft + camera.project(point));
      await t.pump();
      expect(army(t).game.pieceAt(square)?.type,
          pos == 'd2' ? null : engine.PieceType.pawn);
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
