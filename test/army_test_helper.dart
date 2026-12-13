import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/widgets/army_sheet.dart';

// Real WebP decoding needs a real clock. Warm only the chosen atlas before
// entering tests that use the fake animation clock.
Future<void> warmArmy(WidgetTester tester, ArmySet army) async {
  final key = GlobalKey();
  await tester.pumpWidget(SizedBox(key: key));
  final image = ArmySheet.asset(army);
  await tester.runAsync(() => precacheImage(image, key.currentContext!));
  await tester.pump();
}
