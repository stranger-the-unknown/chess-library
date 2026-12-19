import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'android_sound.dart';
import 'linux_sound.dart';
import 'settings_service.dart';

/// Hamle sesleri ve titreşim.
///
/// 2B ses kümesi ve öncelik sırası chess.com ile aynıdır: şah çekilen hamle
/// "move-check", rok "castle", terfi "promote", alma "capture", kendi
/// hamlen "move-self", rakibin hamlesi "move-opponent".
///
/// "illegal" sesi yalnızca **şah altındayken** kural dışı bir hamle
/// denendiğinde çalar; bkz. [playIllegalMove].
///
/// Android'de sesleri SoundPool çalıyor ([AndroidSound]), Linux'ta
/// sistemin komutu ([LinuxSound]). Öteki yerlerde (Windows) her ses için
/// ayrı bir just_audio oynatıcısı önceden hazırlanır; çalmak yalnızca başa
/// sarıp `play()` demektir. (Tek oynatıcıya her seferinde `setAsset`
/// çağırmak ilk hamlede belirgin gecikmeye yol açıyordu.)
class SoundService {
  static final SoundService instance = SoundService._();
  SoundService._();

  static const String moveSelf = 'move-self';
  static const String moveOpponent = 'move-opponent';
  static const String capture = 'capture';
  static const String castle = 'castle';
  static const String promote = 'promote';
  static const String check = 'move-check';
  static const String illegal = 'illegal';
  static const String gameStart = 'game-start';
  static const String gameEnd = 'game-end';
  static const String notify = 'notify';

  // One WAV per cue for Android playback, MP4 recording and Linux.
  // Windows loads the matching MP3. Keep the same keys on all platforms.
  static const _march = '3d-march';
  static const _boots = '3d-boots';
  static const _tank = '3d-tank';
  static const _drive = '3d-drive';
  static const _gallop = '3d-gallop';
  static const _take = '3d-take';
  static const _armor = '3d-armor';
  static const _rider = '3d-rider';
  static const _spell = '3d-spell';
  static const _elephant = '3d-elephant';
  static const _dragon = '3d-dragon';
  static const _tracks = '3d-tracks';
  static const _rotor = '3d-rotor';
  static const _drone = '3d-drone';
  static const _clash = '3d-clash';
  static const _impact = '3d-impact';

  static const _cloak = '3d-cloak';
  static const _robe = '3d-robe';
  static const _tread = '3d-tread';
  static const _elf = '3d-elf';
  static const _hover = '3d-hover';
  static const _steel = '3d-steel';
  static const _sand = '3d-sand';
  static const _leaves = '3d-leaves';
  static const _wings = '3d-wings';
  static const _glide = '3d-glide';
  static const _roll = '3d-roll';
  static const _guard = '3d-guard';
  static const _scout = '3d-scout';
  static const _volley = '3d-volley';
  static const _cannon = '3d-cannon';
  static const _infantry = '3d-infantry';
  static const _bow = '3d-bow';
  static const _charge = '3d-charge';
  static const _captureCheck = '3d-check';

  static const List<String> _names = [
    moveSelf,
    moveOpponent,
    capture,
    castle,
    promote,
    check,
    illegal,
    gameStart,
    gameEnd,
    notify,
    _march,
    _boots,
    _drive,
    _tank,
    _gallop,
    _take,
    _armor,
    _rider,
    _spell,
    _elephant,
    _dragon,
    _tracks,
    _rotor,
    _drone,
    _clash,
    _impact,
    _cloak,
    _robe,
    _tread,
    _elf,
    _hover,
    _steel,
    _sand,
    _leaves,
    _wings,
    _glide,
    _roll,
    _guard,
    _scout,
    _infantry,
    _volley,
    _cannon,
    _bow,
    _charge,
    _captureCheck,
  ];

  /// Her ses kendi hazırlık Future'ını taşır.
  ///
  /// Eskiden on iki dosya sırayla yükleniyor ve "hazır" bayrağı ancak
  /// hepsi bitince kalkıyordu; uygulamanın ilk açılışında ilk hamle bu
  /// pencereye denk geldiğinde ses duyulmuyordu. Artık her ses bağımsız
  /// hazırlanır ve `play()` yalnızca **kendi** dosyasını bekler, hepsini
  /// değil. Aynı ses için ikinci bir yükleme de başlamaz.
  final Map<String, Future<AudioPlayer?>> _players = {};

  Future<AudioPlayer?> _playerFor(String name) {
    return _players.putIfAbsent(name, () async {
      try {
        // Ses odağı istenmiyor.
        //
        // Varsayılan davranışta just_audio **kalıcı** ses odağı alıyor;
        // bu, çalan müziğe "artık sus" demek oluyor ve müzik uygulaması
        // hamle sesi bitince geri dönmüyor. Hamle sesleri kısa arayüz
        // sesleri: müziğin üstüne karışmaları gerekiyor, onu
        // durdurmaları değil.
        final player = AudioPlayer(handleAudioSessionActivation: false);
        await player.setAsset('assets/sounds/$name.mp3');
        return player;
      } catch (_) {
        // Ses dosyası yüklenemezse o ses sessiz kalır, uygulama sürer.
        return null;
      }
    });
  }

  /// Linux'ta sesleri sistemin komutu çalıyor (bkz. [LinuxSound]);
  /// `just_audio`'nun orada gerçekleştirmesi yok. Ayarlar ekranı da
  /// okuyor; testler değiştirebilir.
  static bool useSystemPlayer = !kIsWeb && Platform.isLinux;

  /// Android'de sesleri SoundPool çalıyor (bkz. [AndroidSound]). Ayarlar
  /// ekranı da okuyor; testler değiştirebilir.
  static bool useSoundPool = !kIsWeb && Platform.isAndroid;

  /// Bütün sesleri önceden hazırlar (uygulama açılışında çağrılır).
  ///
  /// Paralel yüklenir: sırayla yüklemek ilk hamleye kadar geçen süreyi
  /// gereksiz yere uzatıyordu.
  Future<void> init() => useSystemPlayer
      ? LinuxSound.instance.init(_names)
      : useSoundPool
          ? AndroidSound.instance.init(_names)
          : Future.wait(_names.map(_playerFor));

  /// Testler için: çalınan her sesin adını bildirir.
  ///
  /// Ses donanımı olmayan ortamda hangi sesin çalındığını (ya da
  /// çalınmadığını) doğrulamayı sağlar.
  @visibleForTesting
  void Function(String name)? debugOnPlay;

  Future<void> play(String name, {bool watching2d = false}) async {
    if (!SettingsService.instance.soundEnabled) return;
    debugOnPlay?.call(name);
    if (useSystemPlayer) {
      await LinuxSound.instance.play(name, _names);
      return;
    }
    if (useSoundPool) {
      await AndroidSound.instance.play(name, _names, watching2d: watching2d);
      return;
    }

    // Yalnızca bu sesin hazır olmasını bekler; diğerleri hâlâ
    // yükleniyor olabilir.
    final player = await _playerFor(name);
    if (player == null) return;

    try {
      // Başa sarma yalnızca gerektiğinde yapılır. Yeni yüklenmiş bir
      // oynatıcı zaten başta durur; oradaki gereksiz `seek` bazı
      // platformlarda ilk çalmayı yutuyordu.
      if (player.playing) await player.pause();
      if (player.position > Duration.zero) {
        await player.seek(Duration.zero);
      }
      unawaited(player.play());
    } catch (_) {
      // Oynatma hatası oyun akışını bölmemeli.
    }
  }

  static void unawaited(Future<void> future) {
    future.catchError((_) {});
  }

  /// Dokunsal geri bildirim.
  ///
  /// Kendi ayarı var ama sese bağımlı: ses kapatılınca titreşim de
  /// kapanıyor (bkz. [SettingsService.soundEnabled]), o yüzden burada
  /// tek bir denetim yetiyor.
  void _vibrate({bool strong = false}) {
    if (!SettingsService.instance.vibrationEnabled) return;
    if (strong) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  /// Oynanan hamlenin türüne göre uygun sesi çalar.
  ///
  /// [opponent] rakibin (ya da motorun) hamlesi için farklı bir ses çalar.
  void playMoveSound({
    bool isCapture = false,
    bool isCastle = false,
    bool isPromotion = false,
    bool isCheck = false,
    bool gameOver = false,
    bool opponent = false,
    String? boardCue,
    bool watching2d = false,
  }) {
    void cue(String name) => play(name, watching2d: watching2d);

    if (gameOver) {
      cue(gameEnd);
      _vibrate(strong: true);
      return;
    }
    // A checking capture has two phases during a duel. Play the approach
    // now and let the board play the check at contact. Without a duel,
    // play the combined cue immediately. Mate keeps its end-of-game cue.
    if (isCapture && boardCue != null && isCheck) {
      cue(boardCue == _take ? _captureCheck : boardCue);
      _vibrate(strong: true);
      return;
    }
    if (isCheck) {
      cue(check);
      _vibrate(strong: true);
      return;
    }
    if (isPromotion) {
      cue(promote);
    } else if (isCastle) {
      cue(castle);
    } else if (boardCue != null) {
      cue(boardCue);
    } else if (isCapture) {
      cue(capture);
    } else {
      cue(opponent ? moveOpponent : moveSelf);
    }
    _vibrate();
  }

  /// SAN gösteriminden hamle türünü çıkararak sesi çalar.
  void playForSan(
    String san, {
    bool opponent = false,
    bool hidden = false,
    bool animate = true,
    bool watching2d = false,
  }) {
    final settings = SettingsService.instance;
    san = san.trim().replaceFirst(_annotations, '');
    playMoveSound(
      watching2d: watching2d && !settings.cinematic,
      boardCue: settings.cinematic && !hidden
          ? _cinematicCue(settings, san, animate)
          : null,
      isCapture: san.contains('x'),
      isCastle: san.startsWith('O-O'),
      isPromotion: san.contains('='),
      isCheck: san.endsWith('+'),
      gameOver: san.endsWith('#'),
      opponent: opponent,
    );
  }

  static final _annotations = RegExp(r'[!?]+$');

  // SAN uses the moving piece, including on promotion and en passant.
  static String _cinematicCue(
      SettingsService settings, String san, bool animate) {
    final army = settings.soldiers ? settings.army : null;
    final modern = army == ArmySet.modern;
    final piece = san.isEmpty ? '' : san[0];
    final fantasy = army == ArmySet.fantasy;
    final elephant = army == ArmySet.ivory && piece == 'B';
    if (!san.contains('x')) {
      if (army == null) return moveSelf;
      if (piece == 'B') {
        return switch (army) {
          ArmySet.ivory => _tread,
          ArmySet.fantasy => _elf,
          ArmySet.modern => _hover,
          ArmySet.citadel => _cloak,
          ArmySet.miniature => _robe,
        };
      }
      if (army == ArmySet.miniature) {
        return const ['K', 'Q', 'N', 'R'].contains(piece) ? moveSelf : _steel;
      }
      if (modern) {
        return switch (piece) {
          'R' => _tank,
          'Q' || 'N' => _drive,
          'K' => _march,
          _ => _boots,
        };
      }
      if (fantasy && (piece == 'N' || piece == 'Q')) return _wings;
      if (piece == 'N') return _gallop;
      if (piece == 'R') return _roll;
      if (piece == 'K' || piece == 'Q') return _glide;
      if (fantasy) return _leaves;
      return army == ArmySet.ivory ? _sand : _steel;
    }
    if (!animate || !settings.playDuels) return _take;
    if (modern) {
      return switch (piece) {
        'B' => _drone,
        'Q' => _rotor,
        'R' => _cannon,
        'N' => _tracks,
        'K' => _infantry,
        _ => _volley,
      };
    }
    return switch (piece) {
      'Q' when fantasy => _dragon,
      'N' when fantasy => _wings,
      'B' when fantasy => _bow,
      'B' when elephant => _elephant,
      'B' || 'Q' || 'K' => _spell,
      'R' => _charge,
      'N' => _rider,
      _ when fantasy => _scout,
      _ when army == ArmySet.ivory => _guard,
      _ => _armor,
    };
  }

  void playDuelImpact({bool isCheck = false}) {
    final settings = SettingsService.instance;
    if (!settings.playDuels) return;
    if (isCheck) {
      play(_captureCheck);
      return;
    }
    play(settings.soldiers && settings.army == ArmySet.modern
        ? _impact
        : _clash);
  }

  /// Tahtada kural dışı bir hamle denemesi.
  ///
  /// Ses yalnızca hamle sırası olan taraf **şah altındayken** çalar:
  /// oradaki anlamı "bu hamle şahı kurtarmıyor" uyarısıdır. Şah yokken
  /// geçersiz bir kareye tıklamak sessizdir — kullanıcı tahtada
  /// dolaşırken, taş seçip vazgeçerken sürekli uyarı sesi duymamalı.
  /// (chess.com'un davranışı da böyledir.)
  void playIllegalMove({required bool inCheck}) {
    if (!inCheck) return;
    play(illegal);
    _vibrate(strong: true);
  }

  /// Kurallara uygun ama **yanlış** hamle: bulmacada çözüm değil,
  /// açılış alıştırmasında beklenen hamle değil.
  ///
  /// Bu bir kural dışılık uyarısı değil, "yanlış cevap" geri bildirimidir;
  /// bu yüzden şah durumundan bağımsız olarak her zaman çalar.
  void playWrong() {
    play(illegal);
    _vibrate(strong: true);
  }

  void playGameStart() => play(gameStart);

  void playGameEnd({bool watching2d = false}) {
    play(gameEnd, watching2d: watching2d);
    _vibrate(strong: true);
  }

  /// Bulmaca doğru çözüldüğünde / bildirim.
  void playNotify() {
    play(notify);
    _vibrate();
  }

  Future<void> dispose() async {
    // Hazırlığı süren oynatıcılar da kapatılmalı; yoksa yükleme bitince
    // ortada sahipsiz bir oynatıcı kalır.
    final pending = _players.values.toList();
    _players.clear();
    for (final future in pending) {
      try {
        (await future)?.dispose();
      } catch (_) {
        // Kapatma hatası önemsiz.
      }
    }
  }
}
