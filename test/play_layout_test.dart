import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/screens/home_screen.dart';
import 'package:chess_pgn_reader/screens/home_shell.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/theme/app_look.dart';
import 'package:chess_pgn_reader/theme/app_theme.dart';

import 'roboto_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRoboto);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.instance.load();
  });
  tearDown(() => Strings.language = AppLanguage.system);

  Future<void> show(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    const bars = FakeViewPadding(top: 28, bottom: 48);
    tester.view.padding = bars;
    tester.view.viewPadding = bars;
    addTearDown(tester.view.reset);
    final theme = AppTheme.darkFor(AppLook.gece);
    await tester.pumpWidget(MaterialApp(
        theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
        home: const HomeShell()));
    await tester.pumpAndSettle();
  }

  final scrollable = find.descendant(
      of: find.byType(HomeScreen), matching: find.byType(Scrollable));
  for (final language in [AppLanguage.turkish, AppLanguage.english]) {
    testWidgets('Play cards fit above Android navigation in ${language.name}',
        (tester) async {
      Strings.language = language;
      for (final size in const [
        Size(360, 720),
        Size(360, 800),
        Size(390, 844),
        Size(412, 915)
      ]) {
        await show(tester, size);
        expect(
            tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
            0,
            reason: '$size');
        expect(find.text(t('studio.blind')), findsNothing);
        final nav = tester.getTopLeft(find.byType(NavigationBar)).dy;
        for (final key in [
          'home.playEngine',
          'home.loadPgn',
          'home.freeBoard',
          'books.title',
          'home.setup'
        ]) {
          final button = find.widgetWithText(InkWell, t(key));
          expect(button.hitTestable(), findsOneWidget);
          expect(tester.getRect(button).bottom, lessThanOrEqualTo(nav));
        }
        expect(find.text(t('home.setupSub')), findsOneWidget);
      }
    });
  }
  testWidgets('Short screens retain descriptions and scroll to the last card',
      (tester) async {
    Strings.language = AppLanguage.turkish;
    await show(tester, const Size(320, 480));
    expect(tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        greaterThan(0));
    await tester.drag(scrollable, const Offset(0, -480));
    await tester.pumpAndSettle();
    expect(find.text(t('home.setupSub')).hitTestable(), findsOneWidget);
    expect(find.text(t('home.setup')).hitTestable(), findsOneWidget);
  });
}
