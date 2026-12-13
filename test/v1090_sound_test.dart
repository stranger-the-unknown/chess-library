import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_pgn_reader/l10n/app_strings.dart';
import 'package:chess_pgn_reader/screens/game_screen.dart';
import 'package:chess_pgn_reader/widgets/chess_board_widget.dart';
import 'package:chess_pgn_reader/screens/settings_screen.dart';
import 'package:chess_pgn_reader/services/android_sound.dart';
import 'package:chess_pgn_reader/services/settings_service.dart';
import 'package:chess_pgn_reader/services/sound_service.dart';

/// 10.9.0: Android'de hamle sesleri SoundPool'la (`GameSounds.kt`).
///
/// Ekran kaydında bazı hamlelerde cızırtı vardı (aynı kayıtla YouTube
/// temizdi); her ses ayrı bir just_audio oynatıcısıyla, her çalışta
/// yeniden başlatılarak çalıyordu. Burada Dart tarafı sınanıyor: kanala
/// doğru istekler gidiyor mu, yüklenemeyen ses görünüyor mu. SoundPool'un
/// kendisi öykünücüde denendi (bkz. sürüm notu).

const _names = [
  'move-self',
  'move-opponent',
  'capture',
  'castle',
  'promote',
  'move-check',
  'illegal',
  'game-start',
  'game-end',
  'notify',
  '3d-march',
  '3d-gallop',
  '3d-drive',
  '3d-take',
  '3d-armor',
  '3d-rider',
  '3d-spell',
  '3d-dragon',
  '3d-elephant',
  '3d-drone',
  '3d-rotor',
  '3d-tracks',
  '3d-impact',
  '3d-clash',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];
  List<String> missing = const [];
  bool playResult = true;
  List<String> failures = const [];

  setUp(() async {
    calls.clear();
    missing = const [];
    playResult = true;
    failures = const [];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(AndroidSound.channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'load':
          return missing;
        case 'play':
          return playResult;
        case 'failures':
          return failures;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/wakelock'),
        (call) async => null);
    SharedPreferences.setMockInitialValues({
      'flutter.soundEnabled': true,
      'flutter.vibrationEnabled': false,
      'flutter.soundDefaultsRestored': true,
    });
    await SettingsService.instance.load();
    Strings.language = AppLanguage.turkish;
    SoundService.useSoundPool = true;
    AndroidSound.instance.reset();
  });

  tearDown(() {
    SoundService.useSoundPool = false;
    AndroidSound.instance.reset();
    Strings.language = AppLanguage.system;
  });

  test('açılışta 2B ve 3B sesler WAV kopyalarından bir kez yükleniyor',
      () async {
    await SoundService.instance.init();
    await SoundService.instance.init();
    expect(calls.map((c) => c.method), ['load'],
        reason: 'ikinci init yeniden yüklemiyor');
    final sounds = Map<String, String>.from(
        (calls.single.arguments as Map)['sounds'] as Map);
    expect(sounds.keys.toSet(), _names.toSet());
    for (final name in _names) {
      expect(sounds[name], 'assets/sounds/wav/$name.wav');
      expect(File('assets/sounds/$name.mp3').lengthSync(), greaterThan(512));
      final bytes = File(sounds[name]!).readAsBytesSync();
      expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
      expect(bytes.length, greaterThan(512));
    }
    expect(AndroidSound.instance.unavailable, isFalse);
  });

  test('hamle sesi SoundPool kanalından çalıyor', () async {
    await SoundService.instance.init();
    calls.clear();
    SoundService.instance.playForSan('Nxe5');
    SoundService.instance.playForSan('e4', opponent: true);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(calls.map((c) => '${c.method} ${(c.arguments as Map)['name']}'),
        ['play capture', 'play move-opponent']);
  });

  List<String> played() => calls
      .where((c) => c.method == 'play')
      .map((c) => (c.arguments as Map)['name'] as String)
      .toList();

  test('3B sesleri orduyu, taşı, kısa almayı ve körlemeyi izler', () async {
    final settings = SettingsService.instance;
    final sounds = SoundService.instance;
    settings.cinematic = true;
    settings.soldiers = true;
    settings.army = ArmySet.fantasy;
    sounds.playForSan('e4');
    sounds.playForSan('Nf3');
    sounds.playForSan('Nxd5');
    sounds.playForSan('Qxd5');
    sounds.playForSan('Bxd5');
    settings.army = ArmySet.ivory;
    sounds.playForSan('Bxd5');
    settings.army = ArmySet.modern;
    sounds.playForSan('Re1');
    sounds.playForSan('Bxd5');
    sounds.playForSan('Rxd5');
    sounds.playForSan('Qxd5');
    sounds.playForSan('Qxd5', animate: false);
    settings.duels = false;
    sounds.playForSan('exd5');
    sounds.playDuelImpact();
    settings.duels = true;
    settings.animateMoves = false;
    sounds.playForSan('Rxd5');
    sounds.playForSan('Qxd5', hidden: true);
    sounds.playForSan('Nf3+', opponent: true);
    sounds.playForSan('O-O');
    settings.cinematic = false;
    sounds.playForSan('Qxd5');
    await Future<void>.delayed(Duration.zero);
    expect(played(), [
      '3d-march',
      '3d-gallop',
      '3d-rider',
      '3d-dragon',
      '3d-spell',
      '3d-elephant',
      '3d-drive',
      '3d-drone',
      '3d-tracks',
      '3d-rotor',
      '3d-take',
      '3d-take',
      '3d-take',
      'capture',
      'move-check',
      'castle',
      'capture',
    ]);
  });

  for (final army in [ArmySet.fantasy, ArmySet.modern]) {
    testWidgets(
        '3B tahta temas anında tek ses çalar, geri alınırsa susar: $army',
        (tester) async {
      final settings = SettingsService.instance;
      settings.cinematic = true;
      settings.soldiers = true;
      settings.army = army;
      await tester.pumpWidget(const MaterialApp(
          home: GameScreen(uciMoves: ['e2e4', 'd7d5', 'e4d5', 'd8d5'])));
      await tester.pumpAndSettle();
      calls.clear();
      Future<void> step(String label) async {
        await tester.tap(find.byTooltip(t(label)).first);
        await tester.pump();
      }

      for (int i = 0; i < 2; i++) {
        await step('game.forward');
        await tester.pumpAndSettle();
      }
      expect(played(), ['3d-march', '3d-march']);
      await step('game.forward');
      expect(
          tester
              .widget<ChessBoardWidget>(find.byType(ChessBoardWidget))
              .lastMove
              ?.uci,
          'e4d5');
      await tester.pump(const Duration(milliseconds: 1000));
      expect(played().last, '3d-armor');
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();
      expect(played().skip(3),
          [army == ArmySet.modern ? '3d-impact' : '3d-clash']);
      await step('game.forward');
      await tester.pump(const Duration(milliseconds: 120));
      await step('common.previous');
      await tester.pumpAndSettle();
      expect(played().skip(4),
          [army == ArmySet.modern ? '3d-rotor' : '3d-dragon']);
    });
  }

  test('init beklenmeden çalınan ilk ses de yüklemeyi başlatıyor', () async {
    await SoundService.instance.play('move-self');
    expect(calls.map((c) => c.method), ['load', 'play']);
  });

  test('ses kapalıyken kanala hiçbir şey gitmiyor', () async {
    SettingsService.instance.soundEnabled = false;
    await SoundService.instance.play('move-self');
    expect(calls, isEmpty);
  });

  test('açılamayan ya da çözülemeyen ses sessizce geçmiyor', () async {
    missing = const ['castle'];
    await SoundService.instance.init();
    expect(AndroidSound.instance.failure, 'castle');

    AndroidSound.instance.reset();
    missing = const [];
    playResult = false;
    failures = const ['promote'];
    await SoundService.instance.play('promote');
    expect(AndroidSound.instance.failure, 'promote');
  });

  testWidgets('ayarlarda yüklenemeyen sesler yazıyor', (tester) async {
    AndroidSound.instance.failure = 'castle, promote';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pumpAndSettle();
    final text =
        find.text(t('settings.soundLoadFailed', {'error': 'castle, promote'}));
    await tester.scrollUntilVisible(text, 200,
        scrollable: find.byType(Scrollable).first);
    expect(text, findsOneWidget);
  });
}
