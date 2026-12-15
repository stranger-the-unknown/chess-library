import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine/engine_service.dart' show EngineLevel;
import 'prefs_write.dart';

import '../l10n/app_strings.dart';
import '../theme/app_look.dart';
import '../theme/surface_tone.dart';

/// İzleme hızı: "İzle" ile oynatılırken hamleler arasındaki süre.
///
/// Sıra kalıcıdır: tercih sıra numarası olarak saklanıyor, yeni hızlar
/// yalnızca sona eklenir ([AppLanguage] ile aynı kural). Ekrandaki sıra
/// [ordered]. 10.7.0'da üç hız vardı (0 Yavaş, 1 Normal, 2 Hızlı); o
/// sürümün "Hızlı"sı 10.8.0'da "Çok hızlı" oldu, numarası değişmedi.
enum WatchSpeed {
  slow(Duration(milliseconds: 1500), 'settings.watchSlow'),

  /// 10.7.0'a kadar açılışlarda tek hız buydu; varsayılan o.
  normal(Duration(milliseconds: 900), 'settings.watchNormal'),
  veryFast(Duration(milliseconds: 500), 'settings.watchVeryFast'),
  verySlow(Duration(milliseconds: 2500), 'settings.watchVerySlow'),
  fast(Duration(milliseconds: 700), 'settings.watchFast');

  const WatchSpeed(this.pace, this._labelKey);

  /// İki hamle arasındaki süre.
  final Duration pace;
  final String _labelKey;

  /// Ekranda gösterilen ad.
  String get label => t(_labelKey);

  /// Ekrandaki sıra: yavaştan hızlıya.
  static const List<WatchSpeed> ordered = [
    verySlow,
    slow,
    normal,
    fast,
    veryFast,
  ];
}

enum BoardAngle {
  steep('studio.steep'),
  normal('studio.normal'),
  cinematic('studio.cinematic');

  const BoardAngle(this._labelKey);
  final String _labelKey;
  String get label => t(_labelKey);
}

enum CoordinateStyle {
  real('studio.real'),
  simple('studio.simple');

  const CoordinateStyle(this._labelKey);
  final String _labelKey;
  String get label => t(_labelKey);
}

enum ArmySet { citadel, ivory, fantasy, modern, miniature }

enum BoardModel {
  current(null),
  walnut('dark_wood'),
  palace('blue_marble'),
  obsidian('slate'),
  gallery('malachite');

  const BoardModel(this.surface);
  final String? surface;
}

/// Uygulama tercihlerini tutar ve değiştiğinde dinleyicilere haber verir.
///
/// `main.dart` içinde bir [AnimatedBuilder] ile dinlendiği için tema, tahta
/// görünümü ya da ses ayarı değiştiğinde tüm ekranlar anında güncellenir.
class SettingsService extends ChangeNotifier {
  static final SettingsService instance = SettingsService._();
  SettingsService._();

  SharedPreferences? _prefs;

  // Görünüm
  //
  // Tema varsayılanı **cihazın kendi ayarı**: telefon gece modundaysa
  // uygulama da gece modunda açılır. Kullanıcı ayarlardan açıkça birini
  // seçerse seçim kaydedilir ve cihazı izlemeyi bırakır.
  SurfaceTone _tone = SurfaceTone.system;
  AppLanguage _language = AppLanguage.system;

  /// Uygulamanın görünümü (vurgu rengi, zemin tonu, simge); koyu / açık
  /// kipten bağımsız (10.13.0).
  AppLook _appLook = AppLook.yesil;
  static const String _defaultPieceSet = 'cburnett';
  static const String _defaultBoardTheme = 'brown';

  String _pieceSet = _defaultPieceSet;
  String _boardTheme = _defaultBoardTheme;
  bool _cinematic = false;
  bool _duels = true;
  bool _soldiers = true;
  ArmySet _army = ArmySet.citadel;
  BoardModel _boardModel = BoardModel.current;
  String _galleryBoard = BoardModel.gallery.surface!;
  bool _showCoordinates = true;
  BoardAngle _boardAngle = BoardAngle.normal;
  CoordinateStyle _coordinateStyle = CoordinateStyle.real;
  bool _highlightSelected = true;
  bool _highlightTarget = true;

  /// Tahta boyutu seçeneği (0 küçük, 1 orta, 2 büyük). Yalnızca iki
  /// sütunlu masaüstü yerleşiminde etkili.
  int _boardSize = 1;

  /// Masaüstünde hamle listesi yanda mı (dikey), altta mı (yatay)?
  bool _showEngineArrows = true;

  /// Tahta teması -> seçim/ok rengi (0xAARRGGBB).
  final Map<String, int> _boardAccentColors = {};
  bool _showLegalMoves = true;
  bool _highlightLastMove = true;
  bool _animateMoves = true;

  // Davranış
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;
  int _engineLevel = EngineLevel.defaultIndex;

  /// Bulmaca listelerinde "bugün çözülen" sayısı gösterilsin mi?
  bool _showDailyCount = true;

  /// Kaydedilmiş veriyi silmeyen onaylar sorulsun mu?
  ///
  /// Kapalıyken kaydedilmemiş hamlelerle oyundan çıkma, pencereyi kapatma,
  /// pes etme ve oyunu yeniden başlatma sorulmuyor. Kayıtlı veriyi geri
  /// dönüşsüz silen onaylar (liste silme, verileri sıfırlama...) bu ayardan
  /// bağımsız, her zaman soruluyor.
  bool _askConfirmations = true;

  /// İzleme bitince ya da durunca, izlemeden önce açık olan motor geri
  /// açılsın mı? (10.8.0'da hep açılıyordu; 10.9.0'da ayar.)
  bool _resumeEngineAfterWatch = true;

  /// Kayıtlı oyunda tahtaya deneme hamlesi oynanınca motor kendiliğinden
  /// açılsın mı?
  bool _exploreStartsEngine = true;

  /// Kayıtlı oyunda sonuç kartı yalnızca son hamlede görünsün mü?
  /// Ekran kaydıyla paylaşılan oyunda sonuç baştan belli olmasın diye.
  /// 10.10.1'den beri varsayılan açık (kullanıcının isteği).
  bool _resultAtEnd = true;

  /// Motora karşı oyunda son seçilen renk: 0 beyaz, 1 siyah, 2 rastgele.
  /// Zorluk gibi hatırlanıyor; eskiden pencere her açılışta "Beyaz"la
  /// geliyordu.
  int _engineColor = 0;

  // Hatırlanan seçimler (10.14.0): ayar ekranında yoklar, kullanıcı ne
  // seçtiyse bir dahaki sefere o geliyor.
  bool _openingPractice = false;
  String? _lastSaveList;
  int _lastTab = 0;

  /// Açılışlarda ve oyunlarda "İzle"nin hızı; ikisi ayrı ayar.
  WatchSpeed _openingWatchSpeed = WatchSpeed.normal;
  WatchSpeed _gameWatchSpeed = WatchSpeed.normal;

  /// Titreşim yalnızca telefonlarda var.
  ///
  /// Flutter'ın Windows gömülü katmanı dokunsal geri bildirimi
  /// karşılamıyor; orada anahtarı göstermek boş bir söz olurdu.
  static bool get vibrationSupported =>
      debugVibrationSupported ??
      (!kIsWeb && (Platform.isAndroid || Platform.isIOS));

  /// Testlerde platform desteğini taklit etmek için.
  @visibleForTesting
  static bool? debugVibrationSupported;

  SurfaceTone get tone => _tone;
  ThemeMode get themeMode => _tone.mode;
  AppLook get appLook => _appLook;
  AppLanguage get language => _language;
  String get pieceSet => _pieceSet;
  String get boardTheme => _boardTheme;
  bool get cinematic => _cinematic;
  ArmySet get army => _army;
  BoardModel get boardModel => _boardModel;
  String get galleryBoard => _galleryBoard;
  String get boardSurface {
    if (!_cinematic) return _boardTheme;
    if (_boardModel == BoardModel.gallery) return _galleryBoard;
    return _boardModel.surface ?? _boardTheme;
  }
  bool get soldiers => _soldiers;
  bool get duels => _duels;
  bool get playDuels => _cinematic && _duels && _animateMoves;

  static const duelTime = Duration(milliseconds: 1920);

  // Show the move on the intact board before starting the cutaway.
  // A recapture needs a little longer for the previous position to settle.
  Duration capturePreview(String nextSan, {String? previousSan}) {
    if (!playDuels || !nextSan.contains('x')) return Duration.zero;
    return previousSan?.contains('x') == true
        ? const Duration(milliseconds: 600)
        : const Duration(milliseconds: 400);
  }

  Duration get moveTime => cinematic
      ? Duration(milliseconds: soldiers ? 460 : 340)
      : const Duration(milliseconds: 170);

  // On recordings the two-second hold starts after the final 3D animation.
  Duration recordingFinish(String san) {
    if (!cinematic || !animateMoves || san.isEmpty) return Duration.zero;
    return playDuels && san.contains('x') ? duelTime : moveTime;
  }

  Duration moveDelay(String san, Duration pace) =>
      playDuels && san.contains('x') && pace < duelTime
          ? duelTime + const Duration(milliseconds: 80)
          : pace;
  bool get showCoordinates => _showCoordinates;
  BoardAngle get boardAngle => _boardAngle;
  CoordinateStyle get coordinateStyle => _coordinateStyle;
  bool get highlightSelected => _highlightSelected;
  bool get highlightTarget => _highlightTarget;

  int get boardSize => _boardSize;

  bool get showEngineArrows => _showEngineArrows;
  bool get showLegalMoves => _showLegalMoves;
  bool get highlightLastMove => _highlightLastMove;
  bool get animateMoves => _animateMoves;
  bool get soundEnabled => _soundEnabled;

  /// Hamlelerde dokunsal geri bildirim.
  ///
  /// Sesten ayrı bir anahtar, ama ona bağımlı: ses kapatılınca titreşim
  /// de kapanıyor ve açılamıyor. Ses yeniden açıldığında titreşim kendi
  /// kendine geri gelmiyor; kullanıcı isterse açar.
  bool get vibrationEnabled => _vibrationEnabled;
  int get engineLevel => _engineLevel;
  bool get showDailyCount => _showDailyCount;
  bool get askConfirmations => _askConfirmations;
  bool get resumeEngineAfterWatch => _resumeEngineAfterWatch;
  bool get exploreStartsEngine => _exploreStartsEngine;
  int get engineColor => _engineColor;
  bool get resultAtEnd => _resultAtEnd;
  WatchSpeed get openingWatchSpeed => _openingWatchSpeed;
  WatchSpeed get gameWatchSpeed => _gameWatchSpeed;

  /// Ses ve titreşim varsayılanlarını bir kez geri getirir.
  ///
  /// Bazı cihazlarda saklanmış bir `soundEnabled=false` duruyordu ve
  /// Android'in otomatik yedeklemesi uygulama silinip yeniden kurulsa
  /// bile onu geri getiriyordu: sesler her açılışta kapalı geliyordu ve
  /// kullanıcının bunun sebebini göremiyordu.
  ///
  /// Bu sürümde iki ayar **bir kereliğine** varsayılana döndürülüyor ve
  /// bir işaret bırakılıyor; işaret varsa bir daha dokunulmuyor, yani
  /// kullanıcının bundan sonraki seçimi korunuyor. "Tüm verileri sıfırla"
  /// işareti de sildiği için sıfırlamadan sonra yine varsayılana dönülür.
  static const String _soundDefaultsKey = 'soundDefaultsRestored';

  Future<void> _resetSoundDefaults(SharedPreferences prefs) async {
    if (_bool(prefs, _soundDefaultsKey) == true) return;
    await prefs.setBool('soundEnabled', true);
    await prefs.setBool('vibrationEnabled', true);
    await prefs.setBool(_soundDefaultsKey, true);
  }

  /// Ayarları diskten okur.
  ///
  /// Açılışta bir kez, yedek geri yüklendiğinde bir kez daha çağrılır.
  /// Bu yüzden eksik bir anahtar **bellekteki eski değeri korumaz**,
  /// varsayılana döner: yoksa ayarı içermeyen bir yedek geri
  /// yüklendiğinde cihazın eski tercihi sessizce yerinde kalırdı.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    await _resetSoundDefaults(prefs);
    final legacyMode = ThemeMode.values[
        (_int(prefs, 'themeMode') ?? ThemeMode.system.index)
            .clamp(0, ThemeMode.values.length - 1)];
    _tone = SurfaceTone.fromStored(_string(prefs, 'surfaceTone'), legacyMode);
    _language = AppLanguage.values[
        (_int(prefs, 'language') ?? AppLanguage.system.index)
            .clamp(0, AppLanguage.values.length - 1)];
    Strings.language = _language;
    // Bilinmeyen ad (ya da başka türde bir değer) varsayılana düşer.
    final storedLook = prefs.get('appLook');
    _appLook = AppLook.byId(storedLook is String ? storedLook : null);
    // Kayitli ad artik listede yoksa (eski surumden guncelleme) varsayilana
    // donulur; aksi halde bulunamayan bir varlik yuklenmeye calisilir.
    final storedPieceSet = _string(prefs, 'pieceSet');
    _pieceSet =
        storedPieceSet != null && BoardAssets.pieceSets.contains(storedPieceSet)
            ? storedPieceSet
            : _defaultPieceSet;
    final storedBoard = _string(prefs, 'boardTheme');
    _boardTheme =
        storedBoard != null && BoardAssets.boards.contains(storedBoard)
            ? storedBoard
            : _defaultBoardTheme;
    final gallery = _string(prefs, 'galleryBoard');
    _galleryBoard = gallery != null && BoardAssets.boards.contains(gallery)
        ? gallery
        : BoardModel.gallery.surface!;
    final storedModel = _string(prefs, 'boardModel');
    _boardModel = BoardModel.values.firstWhere((model) => model.name == storedModel,
        orElse: () => BoardModel.current);
    final storedArmy = _string(prefs, 'army');
    _army = ArmySet.values.firstWhere((set) => set.name == storedArmy,
        orElse: () => ArmySet.citadel);
    _soldiers = _bool(prefs, 'soldiers') ?? true;
    _duels = _bool(prefs, 'duels') ?? true;
    _cinematic = _bool(prefs, 'cinematic') ?? false;
    _showCoordinates = _bool(prefs, 'showCoordinates') ?? true;
    final angle = _string(prefs, 'boardAngle');
    _boardAngle = BoardAngle.values.firstWhere((v) => v.name == angle,
        orElse: () => BoardAngle.normal);
    final style = _string(prefs, 'coordinateStyle');
    _coordinateStyle = CoordinateStyle.values.firstWhere((v) => v.name == style,
        orElse: () => CoordinateStyle.real);
    _highlightSelected = _bool(prefs, 'highlightSelected') ?? true;
    _highlightTarget = _bool(prefs, 'highlightTarget') ?? true;
    _boardSize = (_int(prefs, 'boardSize') ?? 1).clamp(0, 2);
    _showEngineArrows = _bool(prefs, 'showEngineArrows') ?? true;
    // Harita her yüklemede sıfırlanıyor: anahtar yoksa (sıfırlama ya da
    // yedekten dönme sonrası) bellekteki eski renkler kalıyordu.
    _boardAccentColors.clear();
    final accentJson = _string(prefs, 'boardAccentColors');
    if (accentJson != null) {
      try {
        final map = jsonDecode(accentJson) as Map<String, dynamic>;
        _boardAccentColors
          ..clear()
          ..addAll({
            for (final e in map.entries) e.key: (e.value as num).toInt(),
          });
      } catch (_) {}
    }
    _showLegalMoves = _bool(prefs, 'showLegalMoves') ?? true;
    _highlightLastMove = _bool(prefs, 'highlightLastMove') ?? true;
    _animateMoves = _bool(prefs, 'animateMoves') ?? true;
    _soundEnabled = _bool(prefs, 'soundEnabled') ?? true;
    _vibrationEnabled = _bool(prefs, 'vibrationEnabled') ?? true;
    // 10.4.0'da seviye listesi değişti (Maia geldi); numara yeni anahtarda.
    // Eski anahtar varsa eski seviye yeni listedeki karşılığına çevriliyor.
    final level = _int(prefs, 'opponentLevel');
    final legacy = _int(prefs, 'engineLevel');
    _engineLevel = (level ??
            (legacy != null
                ? EngineLevel.fromLegacyIndex(legacy)
                : EngineLevel.defaultIndex))
        .clamp(0, EngineLevel.all.length - 1);
    _showDailyCount = _bool(prefs, 'showDailyCount') ?? true;
    _askConfirmations = _bool(prefs, 'askConfirmations') ?? true;
    _resumeEngineAfterWatch = _bool(prefs, 'resumeEngineAfterWatch') ?? true;
    _exploreStartsEngine = _bool(prefs, 'exploreStartsEngine') ?? true;
    _engineColor = (_int(prefs, 'engineColor') ?? 0).clamp(0, 2);
    _resultAtEnd = _bool(prefs, 'resultAtEnd') ?? true;
    _openingPractice = _bool(prefs, 'openingPractice') ?? false;
    _lastSaveList = _string(prefs, 'lastSaveList');
    _lastTab = (_int(prefs, 'lastTab') ?? 0).clamp(0, 3);
    _openingWatchSpeed = _watchSpeed(_int(prefs, 'openingWatchSpeed'));
    _gameWatchSpeed = _watchSpeed(_int(prefs, 'gameWatchSpeed'));
    notifyListeners();
  }

  /// Ayarı türüne bakarak okur; başka türde bir değer (elle düzenlenmiş
  /// yedek, örn. `"themeMode": "2"`) yok sayılır ve ayar varsayılana
  /// düşer.
  ///
  /// `prefs.getInt` gibi türlü okumalar yanlış türde hata fırlatıyor;
  /// [load] açılışta `runApp`'ten önce çağrıldığı için öyle bir yedek geri
  /// yüklendikten sonra uygulama bir daha hiç açılmıyordu.
  static int? _int(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    return value is int ? value : null;
  }

  static bool? _bool(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    return value is bool ? value : null;
  }

  static String? _string(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    return value is String ? value : null;
  }

  /// Ayarı diske yazar; başarısız olursa bir kez daha dener ve
  /// kullanıcıya haber verilmesini sağlar.
  ///
  /// Eskiden dönüş değerine hiç bakılmıyordu: cihazda yer kalmadığında
  /// tema, ses ya da seviye seçimi sessizce kayboluyordu.
  /// Aynı ayarın bekleyen yazması (anahtar başına sıra).
  ///
  /// Eskiden her değişiklik beklenmeden gönderiliyordu; aynı ayarı art
  /// arda değiştirince diske ulaşma sırası garanti değildi ("ayarı
  /// değiştirdim, uygulamayı açınca eskiye dönmüş"). Sıra anahtar başına
  /// tutuluyor: ilgisiz ayarlar birbirini beklemiyor ve bekleyen bir
  /// yazma yoksa iş hemen başlıyor.
  static final Map<String, Future<void>> _writeQueues = {};

  void _set(String key, Object value) {
    final prefs = _prefs;
    if (prefs == null) return;
    final pending = _writeQueues[key];
    final job = pending == null
        ? _write(prefs, key, value)
        : pending.then((_) => _write(prefs, key, value));
    final guarded = job.catchError((_) {});
    _writeQueues[key] = guarded;
    guarded.whenComplete(() {
      if (identical(_writeQueues[key], guarded)) _writeQueues.remove(key);
    });
  }

  static Future<void> _write(
    SharedPreferences prefs,
    String key,
    Object value,
  ) async {
    Future<bool> attempt() {
      if (value is bool) return prefs.setBool(key, value);
      if (value is int) return prefs.setInt(key, value);
      return prefs.setString(key, value as String);
    }

    var ok = await attempt();
    if (!ok) ok = await attempt();
    if (!ok) reportWriteFailure();
  }

  static void unawaited(Future<void> future) {
    future.catchError((_) {});
  }

  set themeMode(ThemeMode value) =>
      tone = SurfaceTone.values.byName(value.name);

  set tone(SurfaceTone value) {
    _tone = value;
    _set('themeMode', value.mode.index);
    _set('surfaceTone', value.name);
    notifyListeners();
  }

  set appLook(AppLook value) {
    if (value == _appLook) return;
    _appLook = value;
    _set('appLook', value.id);
    notifyListeners();
  }

  set language(AppLanguage value) {
    _language = value;
    Strings.language = value;
    _set('language', value.index);
    notifyListeners();
  }

  set boardSize(int value) {
    _boardSize = value.clamp(0, 2);
    _set('boardSize', _boardSize);
    notifyListeners();
  }

  set pieceSet(String value) {
    _pieceSet = value;
    _set('pieceSet', value);
    notifyListeners();
  }

  set boardTheme(String value) {
    _boardTheme = value;
    _set('boardTheme', value);
    notifyListeners();
  }

  void selectGalleryBoard(String board) {
    if (!BoardAssets.boards.contains(board)) return;
    _galleryBoard = board;
    _set('galleryBoard', board);
    boardModel = BoardModel.gallery;
  }

  set boardModel(BoardModel value) {
    _boardModel = value;
    _set('boardModel', value.name);
    notifyListeners();
  }

  set army(ArmySet value) {
    _army = value;
    _set('army', value.name);
    notifyListeners();
  }

  set soldiers(bool value) {
    _soldiers = value;
    _set('soldiers', value);
    notifyListeners();
  }

  set duels(bool value) {
    _duels = value;
    _set('duels', value);
    notifyListeners();
  }

  set cinematic(bool value) {
    _cinematic = value;
    _set('cinematic', value);
    notifyListeners();
  }

  set boardAngle(BoardAngle value) {
    _boardAngle = value;
    _set('boardAngle', value.name);
    notifyListeners();
  }

  set coordinateStyle(CoordinateStyle value) {
    _coordinateStyle = value;
    _set('coordinateStyle', value.name);
    notifyListeners();
  }

  set highlightSelected(bool value) {
    _highlightSelected = value;
    _set('highlightSelected', value);
    notifyListeners();
  }

  set highlightTarget(bool value) {
    _highlightTarget = value;
    _set('highlightTarget', value);
    notifyListeners();
  }

  set showCoordinates(bool value) {
    _showCoordinates = value;
    _set('showCoordinates', value);
    notifyListeners();
  }

  set showEngineArrows(bool value) {
    _showEngineArrows = value;
    _set('showEngineArrows', value);
    notifyListeners();
  }

  /// Bu tahta için seçim/ok rengi (kullanıcı seçimi veya varsayılan).
  int accentColorFor(String board) =>
      _boardAccentColors[board] ?? BoardAssets.defaultMarkColor(board);

  void setBoardAccent(String board, int color) {
    _boardAccentColors[board] = color;
    _set('boardAccentColors', jsonEncode(_boardAccentColors));
    notifyListeners();
  }

  List<int> get accentPalette => BoardAssets.accentPalette;

  set showLegalMoves(bool value) {
    _showLegalMoves = value;
    _set('showLegalMoves', value);
    notifyListeners();
  }

  set highlightLastMove(bool value) {
    _highlightLastMove = value;
    _set('highlightLastMove', value);
    notifyListeners();
  }

  set animateMoves(bool value) {
    _animateMoves = value;
    _set('animateMoves', value);
    notifyListeners();
  }

  set soundEnabled(bool value) {
    _soundEnabled = value;
    _set('soundEnabled', value);
    // Ses kapatılınca titreşim de düşüyor. Geri açıldığında kendiliğinden
    // dönmüyor: kullanıcı iki ayarı ayrı ayrı yönetiyor.
    if (!value && _vibrationEnabled) {
      _vibrationEnabled = false;
      _set('vibrationEnabled', false);
    }
    notifyListeners();
  }

  set vibrationEnabled(bool value) {
    // Ses kapalıyken açılamaz; arayüzde de anahtar sönük duruyor.
    if (value && !_soundEnabled) return;
    _vibrationEnabled = value;
    _set('vibrationEnabled', value);
    notifyListeners();
  }

  set engineLevel(int value) {
    _engineLevel = value;
    _set('opponentLevel', value);
    notifyListeners();
  }

  set showDailyCount(bool value) {
    _showDailyCount = value;
    _set('showDailyCount', value);
    notifyListeners();
  }

  set askConfirmations(bool value) {
    _askConfirmations = value;
    _set('askConfirmations', value);
    notifyListeners();
  }

  set resumeEngineAfterWatch(bool value) {
    _resumeEngineAfterWatch = value;
    _set('resumeEngineAfterWatch', value);
    notifyListeners();
  }

  set exploreStartsEngine(bool value) {
    _exploreStartsEngine = value;
    _set('exploreStartsEngine', value);
    notifyListeners();
  }

  set resultAtEnd(bool value) {
    _resultAtEnd = value;
    _set('resultAtEnd', value);
    notifyListeners();
  }

  /// Açılış çalışma ekranı son kullanılan kipte açılıyor: `true`
  /// "Alıştırma", `false` "İzle". Eskiden her varyant "İzle"de açılıyor,
  /// alıştırma yapan her seferinde yeniden seçiyordu.
  bool get openingPractice => _openingPractice;
  set openingPractice(bool value) {
    if (_openingPractice == value) return;
    _openingPractice = value;
    _set('openingPractice', value);
  }

  /// "Listeye kaydet" penceresinde son seçilen liste (kimliği); eskiden
  /// hep ilk liste seçili geliyordu.
  String? get lastSaveList => _lastSaveList;
  set lastSaveList(String? value) {
    if (value == null || _lastSaveList == value) return;
    _lastSaveList = value;
    _set('lastSaveList', value);
  }

  /// Uygulama son açık sekmede açılıyor (Ayarlar hariç: 0–3).
  int get lastTab => _lastTab;
  set lastTab(int value) {
    if (value < 0 || value > 3 || _lastTab == value) return;
    _lastTab = value;
    _set('lastTab', value);
  }

  set engineColor(int value) {
    _engineColor = value.clamp(0, 2);
    _set('engineColor', _engineColor);
    notifyListeners();
  }

  set openingWatchSpeed(WatchSpeed value) {
    _openingWatchSpeed = value;
    _set('openingWatchSpeed', value.index);
    notifyListeners();
  }

  set gameWatchSpeed(WatchSpeed value) {
    _gameWatchSpeed = value;
    _set('gameWatchSpeed', value.index);
    notifyListeners();
  }

  /// Saklanan sıra numarası; yoksa ya da tanınmıyorsa Normal.
  static WatchSpeed _watchSpeed(int? index) =>
      index != null && index >= 0 && index < WatchSpeed.values.length
          ? WatchSpeed.values[index]
          : WatchSpeed.normal;
}

/// Uygulamayla birlikte gelen tahta ve taş takımları.
///
/// Görsellerin tamamı bu depo için üretilmiştir; dışarıdan alınmış,
/// telif kısıtı olan bir varlık içermez.
/// Uygulamanın sürümü.
///
/// Tek kaynak burasıdır; `pubspec.yaml` ile aynı olduğu testle denetlenir.
/// Hakkında bölümünde ve yedek dosyasının başlığında görünür.
const String appVersionName = '11.2';

class BoardAssets {
  BoardAssets._();

  /// Tahta görünümleri.
  ///
  /// [flatBoards] içindekiler doğrudan çizilir (görsel dosyası yoktur);
  /// kalanlar `assets/boards/<ad>.png` dosyasından gelir.
  static const List<String> boards = [
    'brown',
    'green',
    'tournament',
    'blue',
    'gray',
    'slate',
    'sand',
    'purple',
    'ivory',
    'rose',
    'teal',
    'midnight',
    'eclipse',
    'fjord',
    'sakura',
    'malachite',
    'copper',
    'glacier',
    'amethyst',
    'terracotta',
    'lagoon',
    'graphite',
    'moss',
    'saffron',
    'dark_wood',
    'walnut',
    'oak',
    'wood',
    'wood2',
    'wood3',
    'wood4',
    'maple',
    'maple2',
    'marble',
    'blue_marble',
    'stone',
    'metal',
    'leather',
    'canvas',
    'olive',
    'green_plastic',
    'pink_pyramid',
    'purple_diag',
    'horsey',
  ];

  /// Görsel dosyası olmayan, iki renkten çizilen tahtalar.
  ///
  /// Kareler doğrudan tuvale çizildiği için her ölçüde kusursuz keskin
  /// çıkar; ölçekleme bulanıklığı ya da JPEG halkalanması olmaz.
  static const Set<String> flatBoards = {
    'brown',
    'green',
    'tournament',
    'blue',
    'gray',
    'slate',
    'sand',
    'purple',
    'ivory',
    'rose',
    'teal',
    'midnight',
    'eclipse',
    'fjord',
    'sakura',
    'malachite',
    'copper',
    'glacier',
    'amethyst',
    'terracotta',
    'lagoon',
    'graphite',
    'moss',
    'saffron',
  };

  static bool isFlat(String name) => flatBoards.contains(name);

  /// `assets/pieces/<ad>/<w|b><p|n|b|r|q|k>.svg`
  ///
  /// Takımlar dışarıdan alınmıştır ve izin veren lisanslarla gelir;
  /// kaynak ve lisansları `ASSETS.md` içinde listelenir.
  static const List<String> pieceSets = [
    'cburnett',
    'chessnut',
    'rhosgfx',
    'fantasy',
    'spatial',
    'celtic',
    'kiwen-suwi',
    'firi',
    'totoy',
    'papercut',
    'merida',
    'mono',
    'letter',
    'pirouetti',
    'pixel',
    'mpchess',
  ];

  /// Her tahtanın açık ve koyu kare rengi.
  ///
  /// Kare adları bu renklere göre boyanır: yazı, üzerinde durduğu karenin
  /// karşıt kare rengini alır. Böylece koordinatlar her tahtayla uyumlu
  /// görünür ve ayrıca bir ayar gerekmez.
  static const Map<String, (int, int)> _squareColors = {
    'eclipse': (0xDCC69E, 0x37435A),
    'fjord': (0xCDE5DC, 0x386677),
    'sakura': (0xFFE1D9, 0x904967),
    'malachite': (0xE2D9AE, 0x286052),
    'copper': (0xFFE1C2, 0x904E37),
    'glacier': (0xEAF5FF, 0x566DAC),
    'amethyst': (0xE6D8FB, 0x675380),
    'terracotta': (0xF7CDAB, 0x884839),
    'lagoon': (0xBEF5EA, 0x116873),
    'graphite': (0xBFC4C8, 0x393E44),
    'moss': (0xE0E9B9, 0x536A3E),
    'saffron': (0xFFDF96, 0x8B5824),
    'brown': (0xF0D9B5, 0xB58863),
    'green': (0xEEEED2, 0x769656),
    'tournament': (0xE8E9CC, 0x5E8A4E),
    'blue': (0xDEE3E6, 0x8CA2AD),
    'gray': (0xDCDCDC, 0x8F8F8F),
    'slate': (0xC6CDD6, 0x69788A),
    'sand': (0xEDDCBE, 0xC0A47B),
    'purple': (0xE6E0EC, 0x9B8BB4),
    'ivory': (0xF2EDE3, 0xC3B7A4),
    'rose': (0xF3DFE2, 0xBE8A96),
    'teal': (0xD8E8E6, 0x74A09B),
    'midnight': (0xAEB7C4, 0x4B5A72),
    'dark_wood': (0xB79062, 0x53331F),
    'walnut': (0xC2A076, 0x654328),
    'oak': (0xDCBF92, 0x986D45),
    'wood': (0xD7A258, 0x965120),
    'wood2': (0x9D8355, 0x7F6435),
    'wood3': (0xBCB4AB, 0x8E6C46),
    'wood4': (0xC5A571, 0x7F5532),
    'maple': (0xDFBD92, 0xB97742),
    'maple2': (0xE0C69E, 0xAE775D),
    'marble': (0x829883, 0x647B63),
    'blue_marble': (0xE5E2D8, 0x959EAD),
    'stone': (0xA9A9A9, 0x878787),
    'metal': (0xC7C7C7, 0x8E8E8E),
    'leather': (0xCECEC6, 0xC08B12),
    'canvas': (0xD0D4E5, 0x7B8BA6),
    'olive': (0xADA694, 0x847B69),
    'green_plastic': (0xF1F6B2, 0x59935D),
    'pink_pyramid': (0xEFF0C2, 0xF27676),
    'purple_diag': (0xE6DBF1, 0x997DB5),
    'horsey': (0xF8ECD8, 0x8E6547),
  };

  static const (int, int) _fallbackSquares = (0xECD3AE, 0xAE815D);

  /// Kare adlarının rengi.
  ///
  /// [onLightSquare] yazının açık karede olup olmadığını söyler; renk
  /// olarak karşıt karenin rengi döner, böylece okunabilirlik korunur.
  /// Bir tahtanın açık ve koyu kare rengi (0xAARRGGBB).
  static (int, int) squareColors(String board) {
    final pair = _squareColors[board] ?? _fallbackSquares;
    return (0xFF000000 | pair.$1, 0xFF000000 | pair.$2);
  }

  /// Bir rengin göreli parlaklığı (WCAG).
  static double _luminance(int rgb) {
    double channel(int value) {
      final c = value / 255.0;
      return c <= 0.04045
          ? c / 12.92
          : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * channel((rgb >> 16) & 0xFF) +
        0.7152 * channel((rgb >> 8) & 0xFF) +
        0.0722 * channel(rgb & 0xFF);
  }

  /// İki rengin karşıtlık oranı (1 ile 21 arasında).
  @visibleForTesting
  static double contrastRatio(int a, int b) {
    final first = _luminance(a);
    final second = _luminance(b);
    final high = first > second ? first : second;
    final low = first > second ? second : first;
    return (high + 0.05) / (low + 0.05);
  }

  /// Kare adının okunabilir sayılması için gereken en düşük karşıtlık.
  ///
  /// Klasik kahve tahtanın kendi oranı 2,24; eşik onun altında tutuldu ki
  /// alışılmış tahtaların görünümü değişmesin.
  static const double _minCoordinateContrast = 2.0;

  // Dokularda ortalama kare rengi, köşenin tonuyla örtüşmeyebiliyor.
  // Açık ve koyu zeminde ayrı mürekkepler kullan.
  static const _inks = {
    'sand': (0xFF653F18, 0xFFFFF8E7),
    'ivory': (0xFF564532, 0xFF473525),
    'stone': (0xFF242529, 0xFFFAFBFF),
    'metal': (0xFF192938, 0xFFF2FAFF),
    'leather': (0xFF543819, 0xFFFFF9E6),
    'olive': (0xFF302E15, 0xFFFFFFE9),
    'wood2': (0xFF301A07, 0xFFFFE9B6),
    'marble': (0xFF102D20, 0xFFF0FFF4),
  };

  static bool outlineCoordinates(String board) => _inks.containsKey(board);

  static int coordinateColor(String board, {required bool onLightSquare}) {
    final pair = _squareColors[board] ?? _fallbackSquares;
    final ink = _inks[board];
    if (ink != null) return onLightSquare ? ink.$1 : ink.$2;
    final background = onLightSquare ? pair.$1 : pair.$2;
    final opposite = onLightSquare ? pair.$2 : pair.$1;
    if (contrastRatio(opposite, background) >= _minCoordinateContrast) {
      return 0xFF000000 | opposite;
    }
    // Taş, mermer, zeytin gibi tahtalarda iki kare rengi birbirine çok
    // yakın; karşıt kare rengi yazıldığında koordinatlar zeminde
    // kayboluyor. Böyle tahtalarda siyah ya da beyaza düşülür.
    const black = 0xFF000000;
    const white = 0xFFFFFFFF;
    return contrastRatio(0x000000, background) >=
            contrastRatio(0xFFFFFF, background)
        ? black
        : white;
  }

  static const List<int> accentPalette = <int>[
    0xFFE8A317, // altın
    0xFFE2571E, // turuncu
    0xFF2E9E3F, // yeşil
    0xFF1E6FD9, // mavi
    0xFF9B27B0, // mor
    0xFF2A8F7A, // teal
    0xFFC45C6A, // gül
  ];

  /// Seçim ve motor oku rengi — her tahta için kullanıcı seçimi veya paletin
  /// en solundaki varsayılan.
  static int markColor(String board) =>
      SettingsService.instance.accentColorFor(board);

  static int defaultMarkColor(String board) => accentPalette.first;

  static const Map<String, String> _labels = {
    'amethyst': 'Ametist',
    'terracotta': 'Kiremit',
    'lagoon': 'Lagün',
    'graphite': 'Grafit',
    'moss': 'Yosun',
    'saffron': 'Safran',
    'eclipse': 'Tutulma',
    'fjord': 'Fiyort',
    'sakura': 'Kiraz Çiçeği',
    'malachite': 'Malakit',
    'copper': 'Bakır',
    'glacier': 'Buzul',
    'purple': 'Mor',
    'ivory': 'Fildişi',
    'rose': 'Gül',
    'teal': 'Deniz Yeşili',
    'midnight': 'Gece Mavisi',
    'walnut': 'Ceviz',
    'oak': 'Meşe',
    'dark_wood': 'Koyu Ahşap',
    'brown': 'Kahve',
    'tournament': 'Turnuva',
    'green': 'Yeşil',
    'blue': 'Mavi',
    'gray': 'Gri',
    'slate': 'Arduvaz',
    'sand': 'Kum',
    'wood': 'Ahşap',
    'wood2': 'Ahşap II',
    'wood3': 'Ahşap III',
    'wood4': 'Ahşap IV',
    'maple': 'Akçaağaç',
    'maple2': 'Akçaağaç II',
    'blue_marble': 'Mavi Mermer',
    'stone': 'Taş',
    'metal': 'Metal',
    'leather': 'Deri',
    'canvas': 'Kanvas',
    'olive': 'Zeytin',
    'green_plastic': 'Yeşil Plastik',
    'pink_pyramid': 'Pembe Piramit',
    'purple_diag': 'Mor Çizgi',
    'horsey': 'Horsey',
    'marble': 'Mermer',
  };

  static const Map<String, String> _labelsEn = {
    'amethyst': 'Amethyst',
    'terracotta': 'Terracotta',
    'lagoon': 'Lagoon',
    'graphite': 'Graphite',
    'moss': 'Moss',
    'saffron': 'Saffron',
    'eclipse': 'Eclipse',
    'fjord': 'Fjord',
    'sakura': 'Cherry Blossom',
    'malachite': 'Malachite',
    'copper': 'Copper',
    'glacier': 'Glacier',
    'purple': 'Purple',
    'ivory': 'Ivory',
    'rose': 'Rose',
    'teal': 'Teal',
    'midnight': 'Midnight',
    'walnut': 'Walnut',
    'oak': 'Oak',
    'dark_wood': 'Dark wood',
    'brown': 'Brown',
    'tournament': 'Tournament',
    'green': 'Green',
    'blue': 'Blue',
    'gray': 'Gray',
    'slate': 'Slate',
    'sand': 'Sand',
    'wood': 'Wood',
    'wood2': 'Wood II',
    'wood3': 'Wood III',
    'wood4': 'Wood IV',
    'maple': 'Maple',
    'maple2': 'Maple II',
    'blue_marble': 'Blue marble',
    'stone': 'Stone',
    'metal': 'Metal',
    'leather': 'Leather',
    'canvas': 'Canvas',
    'olive': 'Olive',
    'green_plastic': 'Green plastic',
    'pink_pyramid': 'Pink pyramid',
    'purple_diag': 'Purple diagonal',
    'horsey': 'Horsey',
    'marble': 'Marble',
  };

  static const Map<String, Map<String, String>> _labelTables = {
    'tr': _labels,
    'en': _labelsEn,
  };

  /// Taş takımı adları özel isimdir; hiçbir dilde çevrilmez.
  static const Map<String, String> _pieceSetLabels = {
    'chessnut': 'Chessnut',
    'rhosgfx': 'RhosGFX',
    'fantasy': 'Fantasy',
    'spatial': 'Spatial',
    'celtic': 'Celtic',
    'kiwen-suwi': 'Kiwen Suwi',
    'firi': 'Firi',
    'totoy': 'Totoy',
    'papercut': 'Papercut',
    'cburnett': 'Cburnett',
    'merida': 'Merida',
    'mono': 'Mono',
    'letter': 'Letter',
    'pirouetti': 'Pirouetti',
    'pixel': 'Pixel',
    'mpchess': 'MPChess',
  };

  static String label(String name) {
    final pieceSet = _pieceSetLabels[name];
    if (pieceSet != null) return pieceSet;
    final table = _labelTables[Strings.code] ?? _labelsEn;
    return table[name] ??
        _labelsEn[name] ??
        name[0].toUpperCase() + name.substring(1).replaceAll('_', ' ');
  }

  /// Görselli tahtaların dosya adları.
  ///
  /// Dosya uzantısı tahtadan tahtaya değişiyor: fotoğraf dokuları JPEG,
  /// düz desenli olanlar PNG olarak daha küçük duruyor. Uzantıyı burada
  /// tutmak, hepsini tek biçime çevirip boyut şişirmekten iyi.
  static const Map<String, String> _imageBoards = {
    'dark_wood': 'dark_wood.png',
    'walnut': 'walnut.png',
    'oak': 'oak.png',
    'wood': 'wood.jpg',
    'wood2': 'wood2.jpg',
    'wood3': 'wood3.jpg',
    'wood4': 'wood4.jpg',
    'maple': 'maple.jpg',
    'maple2': 'maple2.jpg',
    'marble': 'marble.jpg',
    'blue_marble': 'blue_marble.jpg',
    'stone': 'stone.jpg',
    'metal': 'metal.jpg',
    'leather': 'leather.jpg',
    'canvas': 'canvas.jpg',
    'olive': 'olive.jpg',
    'green_plastic': 'green_plastic.png',
    'pink_pyramid': 'pink_pyramid.png',
    'purple_diag': 'purple_diag.png',
    'horsey': 'horsey.jpg',
  };

  static String boardPath(String name) =>
      'assets/boards/${_imageBoards[name] ?? '$name.png'}';

  static String piecePath(String set, String code) =>
      'assets/pieces/$set/$code.svg';
}
