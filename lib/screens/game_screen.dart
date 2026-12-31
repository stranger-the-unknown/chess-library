import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';

import '../widgets/responsive.dart';

import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../models/move_entry.dart';
import '../models/analysis_lines.dart';
import '../models/video_title.dart';
import '../widgets/engine_line_picker.dart';
import '../widgets/engine_strength_sheet.dart';
import '../models/repetition.dart';
import '../models/pgn_parser.dart';
import '../models/playlist.dart';
import '../services/board_image_service.dart';
import '../services/engine/engine_service.dart';
import '../services/engine/maia/maia_player.dart';
import '../services/unsaved_work.dart';
import '../services/study_draft.dart';
import '../services/settings_service.dart';
import '../services/recording_session.dart';
import '../services/screen_awake.dart';
import '../services/screen_recording.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/captured_pieces.dart';
import '../widgets/chess_board_widget.dart';
import '../widgets/fullscreen_board.dart';
import '../widgets/move_list.dart';
import '../widgets/recording_frame.dart';
import '../widgets/watch_speed_button.dart';
import 'board_editor_screen.dart';
import '../widgets/cursors.dart';

enum GameMode {
  /// PGN okuma / serbest analiz.
  analysis,

  /// Cihazdaki motora karşı oyun.
  versusEngine,
}

/// Önceki / sonraki oyuna geçerken yeni oyuna taşınanlar.
typedef GameCarry = ({bool analysisOn, bool flipped});

/// Oyun listesinden açılan oyunda listedeki sıra ve komşu oyunlara geçiş.
class GameSequence {
  const GameSequence({
    required this.position,
    required this.length,
    this.onPrevious,
    this.onNext,
    this.number,
    this.total,
    this.read = false,
    this.favorite = false,
    this.onToggleRead,
    this.onToggleFavorite,
  });

  /// Açılan sıradaki yer (1'den) ve o sıranın uzunluğu.
  final int position;
  final int length;

  /// Yazıda gösterilecek numara ve toplam: listedeki gerçek numara ve
  /// listedeki oyun sayısı ("Oyun 62 / 211"). Null ise [position] ve
  /// [length].
  final int? number;
  final int? total;

  /// Null ise o yönde oyun yok (listenin başı ya da sonu).
  final void Function(GameCarry carry)? onPrevious;
  final void Function(GameCarry carry)? onNext;

  /// Oyunun listedeki işaretleri ve onları değiştiren düğmeler (10.13.0):
  /// oyunu bitirince listeye dönmeden okundu işaretlenebiliyor. Null ise
  /// düğme yok.
  final bool read;
  final bool favorite;
  final VoidCallback? onToggleRead;
  final VoidCallback? onToggleFavorite;
}

/// Tahta ekranı: PGN okuma, serbest oynama, analiz ve motora karşı oyun.
class GameScreen extends StatefulWidget {
  final GameMode mode;
  final String? pgnContent;
  final List<String>? uciMoves;
  final List<List<String>> variations;
  final ({int line, int cursor, List<String> trial})? editFrom;
  final String? startFen;
  final String? title;
  final String? initialResult;

  /// Motora karşı oyunda kullanıcının rengi.
  final engine.Color playerColor;

  /// Motora karşı oyunda seviye (yoksa ayarlardaki seviye).
  final int? engineLevelIndex;

  final bool startBlindfold;

  /// Oyuncuların adları (PGN'den). Tahtanın üstünde ve altında
  /// gösterilir; tahta döndüğünde yer değiştirirler.
  final String? whiteName;
  final String? blackName;

  final bool workspace;
  final StudyDraft? draft;
  const GameScreen({
    this.workspace=false, this.draft,
    super.key,
    this.mode = GameMode.analysis,
    this.pgnContent,
    this.uciMoves,
    this.variations = const [],
    this.editFrom,
    this.startFen,
    this.title,
    this.showTitle = true,
    this.initialResult,
    this.playerColor = engine.Color.white,
    this.engineLevelIndex,
    this.startBlindfold = false,
    this.whiteName,
    this.blackName,
    this.pgnTags,
    this.initialWarning,
    this.startFlipped = false,
    this.startWithAnalysis = false,
    this.initialTrial = const [],
    this.sequence,
  });

  /// Motor analizi açık başlasın (listede önceki oyundan taşınıyor).
  final bool startWithAnalysis;

  /// A frozen engine line requested by a study screen, never saved as PGN.
  final List<String> initialTrial;

  /// Kayıtlı oyunun PGN başlıkları (tarih, turnuva, puanlar); "PGN
  /// kopyala" bunları da yazıyor.
  final Map<String, String>? pgnTags;

  /// [title] üst çubukta yazsın mı.
  ///
  /// Listeden ya da PGN'den açılan oyunda yazmıyor (24 Kasım 2026,
  /// kullanıcının isteği): adı çoğu zaman "Beyaz - Siyah" ve iki ad
  /// tahtanın yanındaki oyuncu satırlarında zaten tam yazıyor; telefonda
  /// üst çubuğa hiç sığmıyor, oyun okurken ve ekran kaydında kesik
  /// duruyordu. [title] yine kullanılıyor (kaydetme, PGN'in Event'i,
  /// ekran kaydının dosya adı). Serbest tahta, motora karşı gibi
  /// ekranların kısa başlıkları yazmaya devam ediyor.
  final bool showTitle;

  /// Listeden açılan oyunda önceki / sonraki oyun; yoksa null.
  final GameSequence? sequence;

  /// Tahta siyahın gözünden açılsın (ör. siyah tarafından çalışılan bir
  /// açılıştan "Analiz tahtasında aç"). Motora karşı oyunda siyah
  /// oynayınca zaten çevrili.
  final bool startFlipped;

  /// Açılışta gösterilecek uyarı (ör. eksik okunan PGN).
  ///
  /// Tek oyunluk bir PGN dosyası ayrıştırıldıktan sonra buraya hamle
  /// listesi olarak geliyor; atlanan hamle, okunamayan FEN ya da
  /// kapanmamış yorum bilgisi yolda kayboluyordu.
  final String? initialWarning;

  /// Mat skorunun yazısı. Motor sayıyı sırası gelen tarafa göre veriyor:
  /// pozitifse o taraf mat ediyor, negatifse mat oluyor, **sıfırsa zaten
  /// mat olmuş**. Sıfırın işareti yok; eskiden "mat eden" diye sırası
  /// gelen tarafın rakibi yerine kendisi yazılıyordu: beyaz mat edince
  /// "Siyah mat ediyor (0)" çıkıyordu. Açılış çalışma ekranı da kullanıyor.
  static String mateText(int mate, engine.Color sideToMove) {
    final sideToMoveMates = mate > 0;
    final whiteMates = (sideToMove == engine.Color.white) == sideToMoveMates;
    if (mate == 0) {
      return t(whiteMates ? 'game.matedByWhite' : 'game.matedByBlack');
    }
    return t(
      whiteMates ? 'game.mateWhite' : 'game.mateBlack',
      {'n': mate.abs()},
    );
  }

  /// Testler için canlı analizin yerine geçer (motor olmadan hangi
  /// konumun sorulduğu görülebilsin).
  @visibleForTesting
  static Future<SearchResult> Function(String fen)? debugAnalyze;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late String _startFen;
  String? _pgnVideoTitle;
  late engine.ChessGame _game;

  final _lines = AnalysisLines();
  List<MoveEntry> get _history => _lines.current;
  final _results = <List<MoveEntry>, String>{};
  Map<String, String> _tags = {};
  int _cursor = -1;

  bool _flipped = false;
  String? get _resultText => _results[_history];
  set _resultText(String? result) {
    if (result == null) {
      _results.remove(_history);
    } else {
      _results[_history] = result;
    }
  }
  String? _warning;

  /// Pes edildi mi? (Oyun bitmiş sayılır, tahta kilitlenir.)
  bool _resigned = false;

  /// Oyun bir listeye kaydedildi mi?
  ///
  /// Kaydedilmemiş bir oyunda geri tuşu hamleleri sessizce siliyordu.
  bool _savedToList = false;

  /// Motor hamlesi aramalarının nesil sayacı.
  ///
  /// Motor düşünürken hamle listesinde gezinmek konumu değiştiriyor;
  /// dönen sonuç artık geçersiz. Eskiden yalnızca FEN'e bakılıyordu:
  /// aynı konuma geri dönüldüğünde (ya da yeniden başlatıp aynı
  /// başlangıca gelince) iki arama birden geçerli sayılıp çift hamle
  /// oynanabiliyordu. Sayaç, yalnızca en son aramanın hamlesini kabul
  /// ediyor.
  int _engineToken = 0;

  /// Motor cevap veremedi mi?
  ///
  /// Motora karşı oyunda tahta yalnızca senin rengine açık. Motor boş
  /// cevap dönerse sıra motorda kalıyor ve hiç hamle yapamıyordun: tek
  /// çıkış oyunu yeniden başlatmaktı. Bu bayrak açıkken tahta iki tarafa
  /// da açılıyor, oyuna elle devam edebiliyorsun.
  bool _engineStalled = false;

  /// Başlangıç konumunda sıra siyahta mı? (Hamle listesi numarası.)
  bool _blackFirst = false;

  /// Son hamle canlandırılsın mı? Geri giderken ve uzağa atlarken
  /// kapatılıyor: taşın ileri doğru kayması geriye gidişte yanıltıyor.
  bool _animateBoard = true;

  /// Kayıtlı bir oyunu incelerken denenen hamleler.
  ///
  /// Bu hamleler oyunun kendisine yazılmaz: hamle listesinde görünmezler,
  /// PGN'e girmezler ve ekrandan çıkınca kaybolurlar. Amaç "şu hamle
  /// oynansaydı motor ne derdi?" sorusunu tahtada denemektir.
  final List<MoveEntry> _explore = [];

  /// Ekran hazır bir oyunu (PGN ya da kayıtlı oyun) gösteriyor mu?
  ///
  /// Böyle bir oyunda tahtaya oynanan hamleler oyunu değiştirmez, deneme
  /// sayılır. Serbest tahtada ise hamleler oyunun kendisidir. Okunamayan
  /// bir PGN hamle üretmediyse ekran yine serbest tahta gibi davranır.
  /// Kaybolacak bir şey var mı? (Kayıtlı bir oyunu okurken yok: oradaki
  /// hamleler deneme sayılıyor ve oyunun kendisine yazılmıyor.)
  bool get _unsaved =>
      (!widget.workspace || _draftFailed) && !_replayMode && _history.isNotEmpty && !_savedToList;

  Future<void> _onPopInvoked(bool didPop, Object? result) async {
    // Kayıt sürerken geri tuşu bir şey yapmıyor (bkz. [_recordScreen]).
    if (didPop || !mounted || _recordingLocked) return;
    final leave = await AppDialogs.confirm(
      context,
      title: t('game.exitTitle'),
      message: t('game.exitMessage'),
      confirmLabel: t('game.exitConfirm'),
      destructive: true,
      optional: true,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  /// Serbest tahta: kayıtlı bir oyunu okumuyoruz, hamleler oyunun
  /// kendisi.
  ///
  /// Böyle bir tahtada geçmişe gidip başka bir hamle denemek mümkün
  /// olmalı — "analiz tahtası" bunun için var. Eskiden tahta yalnızca
  /// canlı uçta açıktı; `_onBoardMove` içindeki "sonrasını sil" kodu bu
  /// yüzden hiç çalışmıyordu.
  bool get _freeBoard =>
      widget.mode == GameMode.analysis && !_replayMode;

  bool get _canTryLine =>
      widget.mode == GameMode.analysis && !_blindfold && !_recordingLocked;

  bool get _replayMode => widget.mode == GameMode.analysis && _loadedGame;

  /// Ekranda kayıtlı bir oyun mu okunuyor ([_loadInitialPosition] yükledi
  /// ve konum sonradan değiştirilmedi).
  ///
  /// Eskiden bu, "hamle listesi boş değil" diye **hesaplanıyordu**. Kayıtlı
  /// oyunda "FEN yapıştır" ya da "Pozisyonu düzenle" listeyi boşaltınca
  /// tahta serbest oluyor, ilk hamle oyuna giriyor, liste dolunca da aynı
  /// tahta yeniden "kayıtlı oyun" sayılıp ikinci hamleden itibaren her şey
  /// deneme hamlesi oluyordu: gezinince hamleler siliniyor, "Listeye
  /// kaydet" tek hamlelik oyun kaydediyordu.
  bool _loadedGame = false;

  // Motor
  late bool _blindfold = widget.startBlindfold;
  bool _peeking = false;
  bool get _hidden => _blindfold && !_peeking;
  bool _analysisOn = false;
  bool _fullscreen = false;
  final GlobalKey _boardImageKey = GlobalKey();
  bool _thinking = false;
  SearchResult? _analysis;
  /// Beyaz bakisi; hamle degisse bile yeni sonuc gelene kadar sabit.
  int? _evalScoreCp;
  Timer? _analysisDebounce;
  int _analysisToken = 0;
  final Queue<MoveEntry> _lineMoves = Queue<MoveEntry>();
  Timer? _lineTimer;
  // An isolated exercise preview must not replace the home study or
  // start an unsaved game. A position set inside the workspace is editable.
  bool get _keepEngineLine => _freeBoard &&
      (widget.workspace || widget.editFrom != null || widget.startFen == null);
  ({List<MoveEntry> path, int cursor})? _beforeEngine;

  void _returnFromEngine() {
    final bookmark=_beforeEngine;
    if(bookmark==null || !_lines.lines.contains(bookmark.path))return;
    _stopAutoPlay();
    _cancelLine();
    setState((){
      _lines.selected=_lines.lines.indexOf(bookmark.path);
      _cursor=bookmark.cursor;
      _game=_positionAt(_cursor);
      _animateBoard=false;
      _beforeEngine=null;
    });
    _afterPositionChanged();
  }

  late EngineLevel _level;

  /// "İzle": hamleler ayardaki hızla kendiliğinden ilerliyor. Null ise
  /// izleme kapalı.
  Timer? _autoTimer;
  engine.ChessMove? _previewMove;
  bool get _autoPlaying => _autoTimer != null;

  /// Düşünürken ekran sönmesin; sayaç her hamlede sıfırlanıyor, oyun
  /// bitince bırakılıyor.
  final ScreenAwake _awake = ScreenAwake();

  @override
  void initState() {
    super.initState();
    _awake.keep();
    _level = EngineLevel.all[
        (widget.engineLevelIndex ?? SettingsService.instance.engineLevel)
            .clamp(0, EngineLevel.all.length - 1)];
    // Maia'nın ağı ilk hamleden önce hazır olsun (ağırlıklar ~10 MB).
    if (widget.mode == GameMode.versusEngine && _level.isMaia) {
      unawaited(MaiaPlayer.instance.warmUp());
    }
    _flipped = widget.startFlipped ||
        (widget.playerColor == engine.Color.black &&
            widget.mode == GameMode.versusEngine);
    _loadInitialPosition();
    final draft=widget.draft;
    if (widget.workspace && draft!=null) {
      _startFen=draft.fen;
      _blackFirst=engine.ChessGame.fromFen(_startFen).sideToMove==engine.Color.black;
      _history.addAll(MoveEntry.fromUciList(draft.paths.first,startFen:_startFen));
      _lines.load(draft.paths.skip(1).toList(),_startFen);
      if(_lines.lines.length==draft.paths.length && _lines.lines.indexed.every((p)=>p.$2.length==draft.paths[p.$1].length)){
        _lines.selected=draft.active;
        _cursor=draft.cursor;
        _flipped=draft.flipped;
        for(final (i,result) in draft.results.indexed){
          if(result!=null) _results[_lines.lines[i]]=result;
        }
        _game=_positionAt(_cursor);
        _animateBoard=false;
      }else{
        _loadInitialPosition();
        _warning=t('game.draftError');
        _draftFailed=true;
        _unreadable=true;
      }
    }
    // Listede önceki oyundan geçildiyse analiz açık kalıyor. Motor hemen
    // sorulmuyor: önceki oyunun ekranı kapanırken motordaki her işi
    // iptal ediyor ve bu, aynı karede başlatılan isteği de düşürürdü.
    if (!_blindfold && widget.startWithAnalysis && widget.mode != GameMode.versusEngine) {
      _analysisOn = true;
      if (widget.initialTrial.isNotEmpty) {
        _lineMoves.addAll(MoveEntry.fromUciList(widget.initialTrial, startFen: _game.fen));
      }
      if (_lineMoves.isEmpty) {
        _analysisDebounce =
            Timer(const Duration(milliseconds: 700), _runAnalysis);
      } else {
        _lineTimer = Timer(const Duration(milliseconds: 350), _playLineStep);
      }
    }
    // Pencere kapatılırken (Windows) kaydedilmemiş hamle var mı diye
    // uygulama düzeyinde sorulabilsin.
    UnsavedWork.register(_hasUnsavedWork);
  }

  bool _draftFailed=false;
  bool _unreadable=false;
  Future<void> _remember() async {
    if(!widget.workspace || !_freeBoard || _unreadable) return;
    try{
      await StudyDraft.write(_startFen,_lines,_cursor,_flipped,
        [for(final line in _lines.lines) _results[line]]);
      if(mounted && _draftFailed) setState(()=>_draftFailed=false);
    }catch(_){
      if(mounted && !_draftFailed){
        setState(()=>_draftFailed=true);
        AppDialogs.snack(context,t('game.draftError'));
      }
    }
  }

  bool _hasUnsavedWork() => _unsaved;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Menü açıkken süresi dolan hamle, tahta tekrar görününce oynanır.
    if (_lineMoves.isNotEmpty &&
        _lineTimer == null &&
        ModalRoute.isCurrentOf(context) == true) {
      _lineTimer = Timer(Duration.zero, _playLineStep);
    }
  }

  @override
  void dispose() {
    UnsavedWork.unregister(_hasUnsavedWork);
    _cancelLine();
    _autoTimer?.cancel();
    _awake.release();
    _analysisDebounce?.cancel();
    _analysisToken++;
    // Ekran kapanıyor: motorun hamlesi de dahil bekleyen her şey iptal.
    EngineService.instance.stopAll();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Kurulum
  // -------------------------------------------------------------------------

  void _loadInitialPosition() {
    _lines.reset();
    _results.clear();
    _resultText = widget.initialResult;
    _tags = {...?widget.pgnTags};
    var variations = widget.variations;
    _startFen = widget.startFen ?? engine.ChessGame().fen;
    // Bozuk bir kayıttan gelen FEN ekranı düşürüyordu: `fromFen`
    // FormatException atıyor, hata da initState içinde olduğu için ekran
    // hiç açılmıyor, kullanıcı kırmızı hata sayfası görüyordu. Artık
    // başlangıç konumuna dönülüyor ve durum yazıyla söyleniyor.
    if (engine.ChessGame.validateFen(_startFen) != null) {
      _startFen = engine.ChessGame().fen;
      _warning = t('game.fenCorrupt');
    }

    if (widget.pgnContent != null) {
      final parser = PgnParser();
      if (parser.parse(widget.pgnContent!)) {
        _tags.addAll(parser.headers);
        variations = parser.variations;
        _pgnVideoTitle = videoTitle(parser.headers['White'], parser.headers['Black']);
        _startFen = parser.startFen ?? _startFen;
        _history
          ..clear()
          ..addAll(MoveEntry.fromUciList(parser.moves, startFen: _startFen));
        _resultText ??= parser.gameResult;
        if (parser.skippedTokens.isNotEmpty) {
          _warning = t('game.pgnSkipped', {
            'count': parser.skippedTokens.length,
            'tokens': parser.skippedTokens.take(4).join(', '),
          });
        }
        // Birden fazla uyarı olabilir; eskiden yalnızca sonuncusu
        // görünüyordu (atlanan hamle + bozuk FEN aynı anda olabiliyor).
        final notes = <String>[
          if (_warning != null) _warning!,
          if (parser.startFenRejected) t('game.pgnFenIgnored'),
          if (parser.unclosedAnnotation) t('pgn.unclosed'),
          if (parser.moves.isEmpty) t('game.pgnNoMoves'),
        ];
        if (notes.isNotEmpty) _warning = notes.join('  ·  ');
      } else {
        _warning = t('game.pgnUnreadable');
      }
    } else if (widget.uciMoves != null) {
      _history
        ..clear()
        ..addAll(MoveEntry.fromUciList(widget.uciMoves!, startFen: _startFen));
    }
    final initialWarning = widget.initialWarning;
    if (initialWarning != null) {
      _warning = _warning == null
          ? initialWarning
          : '$_warning  ·  $initialWarning';
    }

    _loadedGame = (widget.pgnContent != null || widget.uciMoves != null) &&
        _history.isNotEmpty;

    _cursor = -1;
    _game = engine.ChessGame.fromFen(_startFen);
    _blackFirst = _game.sideToMove == engine.Color.black;

    if (_loadedGame && widget.mode == GameMode.analysis) {
      _lines.load(variations, _startFen);
      final edit = widget.editFrom;
      if (edit != null) {
        _loadedGame = false;
        _savedToList = true;
        _lines.selected = edit.line.clamp(0, _lines.lines.length - 1);
        _cursor = edit.cursor.clamp(-1, _history.length - 1);
        _game = _positionAt(_cursor);
        for (final uci in edit.trial) {
          final move = _game.moveFromUci(uci);
          if (move == null) break;
          if (_lines.play(_cursor, MoveEntry.play(_game, move))) {
            _savedToList = false;
            _resultText = null;
          }
          _cursor++;
        }
      }
    }
    if (widget.mode == GameMode.versusEngine) {
      SoundService.instance.playGameStart();
      // Kullanıcı siyahsa motor ilk hamleyi yapar.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybePlayEngineMove(),
      );
    }
  }

  /// Konumu [_startFen] üzerinden [index] hamleye kadar yeniden kurar.
  engine.ChessGame _positionAt(int index) {
    final position = engine.ChessGame.fromFen(_startFen);
    for (int i = 0; i <= index && i < _history.length; i++) {
      position.makeMove(_history[i].move);
    }
    return position;
  }

  // -------------------------------------------------------------------------
  // Hamleler
  // -------------------------------------------------------------------------

  void _onBoardMove(engine.ChessMove move, {bool fromLine=false}) {
    _stopAutoPlay();
    // Kayıtlı oyunda tahtaya oynamak oyunu değiştirmez, denemedir.
    if (_replayMode || _explore.isNotEmpty) {
      _exploreMove(move);
      return;
    }

    final entry = MoveEntry.play(_game, move);
    setState(() {
      _animateBoard = true;
      if (_freeBoard) {
        if (_lines.play(_cursor, entry)) {
          _resultText = null;
          _savedToList = false;
        }
        _cursor++;
      } else {
        if (_cursor + 1 < _history.length) {
          _history.removeRange(_cursor + 1, _history.length);
        }
        _history.add(entry);
        _cursor = _history.length - 1;
        _resultText = null;
        _savedToList = false;
      }
      _resigned = false;
    });

    _announce(entry);
    _afterPositionChanged(fromLine:fromLine);

    if (widget.mode == GameMode.versusEngine) _maybePlayEngineMove();
  }

  /// Deneme hamlesi oynar; oyunun kendisine dokunmaz.
  void _exploreMove(engine.ChessMove move, {bool fromLine = false}) {
    final entry = MoveEntry.play(_game, move);
    setState(() {
      _animateBoard = true;
      _explore.add(entry);
      // Denemenin amacı değerlendirmeyi görmek; analiz kapalıysa açılır.
      // 10.9.0'dan beri ayarla ("Deneme hamlesinde motoru aç").
      if (!_blindfold && SettingsService.instance.exploreStartsEngine) _analysisOn = true;
    });
    SoundService.instance.playForSan(entry.san, hidden: _hidden);
    _afterPositionChanged(fromLine: fromLine);
  }

  /// Son deneme hamlesini geri alır.
  void _undoExplore() {
    if (_explore.isEmpty) return;
    setState(() {
      // Geri almak da geri gidiş: önceki hamle yeniden oynanıyormuş gibi
      // kaymasın (bkz. [_goTo]).
      _animateBoard = false;
      _explore.removeLast();
      _game = _positionWithExplore();
    });
    _afterPositionChanged();
  }

  /// Tüm denemeleri atıp oyunun kendisine döner.
  void _clearExplore() {
    if (_explore.isEmpty) return;
    setState(() {
      _animateBoard = false;
      _explore.clear();
      _game = _positionAt(_cursor);
    });
    _afterPositionChanged();
  }

  /// Ana hattın üzerine deneme hamleleri uygulanmış konum.
  engine.ChessGame _positionWithExplore() {
    final position = _positionAt(_cursor);
    for (final entry in _explore) {
      position.makeMove(entry.move);
    }
    return position;
  }

  void _goTo(int index) {
    final clamped = index.clamp(-1, _history.length - 1);
    final forward = clamped > _cursor;
    // Yalnızca tek adım ileri giderken canlandırılıyor; geri dönüşte ve
    // başa/sona atlarken taşın kayması olan biteni anlatmıyor.
    _animateBoard = clamped == _cursor + 1;
    final position = _positionAt(clamped);

    setState(() {
      // Oyunda gezinmek denemeleri sonlandırır.
      _explore.clear();
      _cursor = clamped;
      _game = position;
    });

    if (forward && clamped >= 0) {
      _announce(_history[clamped], replay: true);
    }
    _afterPositionChanged();

    // Motor düşünürken gezinmek aramayı geçersiz kılıyor; canlı konuma
    // dönüldüğünde kimse motoru yeniden çağırmıyordu ve sıra motorda
    // olduğu için tahta kilitli kalıyordu. Tek çıkış yeniden başlatmaktı.
    if (widget.mode == GameMode.versusEngine && !_thinking) {
      _maybePlayEngineMove();
    }
  }

  // -------------------------------------------------------------------------
  // İzleme
  // -------------------------------------------------------------------------

  /// İzlemeyi başlatır ya da durdurur. Oyunun sonundaysa başa dönüp
  /// baştan izletir (tuş o zaman "Baştan izle").
  void _toggleAutoPlay() {
    if (_autoPlaying) {
      _stopAutoPlay();
      return;
    }
    if (_history.isEmpty) return;
    if (_cursor >= _history.length - 1) {
      _goTo(-1);
    } else if (_explore.isNotEmpty) {
      // Deneme hamleleri hemen kalkıyor: önce oyunun denemeden önceki
      // konumu görünüyor, sıradaki hamle bir tempo sonra geliyor.
      // Eskiden deneme konumu kalıyor ve ilk tıkta doğrudan oyunun
      // sonraki hamlesine geçiliyordu.
      _clearExplore();
    }
    // İzlerken motor duruyor, düğmesi kilitli: hamleler akarken her
    // konumu motora sormanın anlamı yok. İzleme bitince ya da durunca
    // önceden açıksa kendiliğinden geri açılıyor.
    _engineWasOn = _analysisOn;
    if (_analysisOn) _setAnalysis(false);
    _startAutoTimer();
  }

  /// İzleme başlarken motor açık mıydı ([_stopAutoPlay] geri açar).
  bool _engineWasOn = false;

  /// İzleme bitince motor geri açılacak mı: önceden açıktı ve ayar
  /// ("İzleme bitince motoru geri aç") açık.
  bool get _resumesEngine =>
      _engineWasOn && SettingsService.instance.resumeEngineAfterWatch;

  void _startAutoTimer() {
    if (_previewMove != null) return;
    _autoTimer?.cancel();
    final pace = SettingsService.instance.gameWatchSpeed.pace;
    final delay = !_blindfold && _cursor >= 0 && _cursor < _history.length
        ? SettingsService.instance.moveDelay(_history[_cursor].san, pace)
        : pace;
    setState(() => _autoTimer = Timer(delay, _autoStep));
  }

  /// Ekrandaki hız düğmesi: ayara yazıyor, izleme sürüyorsa hemen geçerli.
  void _setWatchSpeed(WatchSpeed speed) {
    SettingsService.instance.gameWatchSpeed = speed;
    if (_lineMoves.isNotEmpty && (_explore.isNotEmpty || (_keepEngineLine && _cursor>=0))) { _scheduleLineStep(); }
    if (_autoPlaying) _startAutoTimer();
    setState(() {});
  }

  /// Motor analizini açar ya da kapatır (uygulama çubuğundaki düğme ve
  /// izlemenin durdurup geri açması).
  void _setAnalysis(bool on) {
    if (!on) _cancelLine();
    setState(() => _analysisOn = on);
    if (on) {
      // Sıra motordayken analiz başlatmak motorun aramasını keser ve
      // motor daha zayıf bir hamle oynar. Motor oynayınca analiz
      // kendiliğinden başlıyor.
      if (!_engineAboutToMove) _runAnalysis();
    } else {
      _analysisToken++;
      _analysisDebounce?.cancel();
      // `stopAnalysis` yalnızca analiz/ipucu isteklerini iptal ediyor;
      // motorun hamlesine dokunamıyor (bkz. EngineCoordinator).
      EngineService.instance.stopAnalysis();
      setState(() {
        _analysis = null;
        _evalScoreCp = null;
        _thinking = false;
      });
    }
  }

  void _autoStep() {
    if (!mounted || _cursor >= _history.length - 1) {
      _stopAutoPlay();
      return;
    }
    // İzlerken ekrana dokunulmuyor; ekran açık kalma süresi her hamlede
    // yenileniyor, uzun bir oyunun ortasında sönmesin.
    _awake.keep();
    if (_previewMove == null && !_hidden) {
      final next = _history[_cursor + 1];
      final lead = SettingsService.instance.capturePreview(next.san,
          previousSan: _cursor >= 0 ? _history[_cursor].san : null);
      if (lead > Duration.zero) {
        _autoTimer?.cancel();
        setState(() => _previewMove = next.move);
        _autoTimer = Timer(lead, _autoStep);
        return;
      }
    }
    _previewMove = null;
    _goTo(_cursor + 1);
    // Son hamlede hemen duruyor: tuş bir tur beklemeden "Baştan izle"ye
    // dönsün.
    if (_cursor >= _history.length - 1) {
      _stopAutoPlay();
    } else {
      _startAutoTimer();
    }
  }

  /// İzlemeyi durdurur; [resumeEngine] ise izleme başlarken açık olan
  /// motoru geri açar.
  void _stopAutoPlay({bool resumeEngine = true}) {
    _previewMove = null;
    final timer = _autoTimer;
    final done = _watchDone;
    _watchDone = null;
    if (done != null && !done.isCompleted) done.complete();
    if (timer == null) return;
    timer.cancel();
    if (!mounted) {
      _autoTimer = null;
      return;
    }
    setState(() => _autoTimer = null);
    if (resumeEngine && _resumesEngine) _setAnalysis(true);
    _engineWasOn = false;
  }

  // -------------------------------------------------------------------------
  // Ekran kaydı
  // -------------------------------------------------------------------------

  /// Kayıt sürüyor: ekran dokunuşlara ve geri tuşuna kapalı.
  bool _recordingLocked = false;
  bool _verticalRecording = false;
  bool _recordingFinished = false;

  /// İzleme bitince (ya da durunca) tamamlanır; kayıt bunu bekliyor.
  Completer<void>? _watchDone;

  bool get _canRecord =>
      ScreenRecording.platformSupported &&
      widget.mode != GameMode.versusEngine &&
      _history.isNotEmpty;

  /// İzlemeyi baştan başlatır; bitince tamamlanır.
  Future<void> _watchToEnd() {
    final done = Completer<void>();
    _watchDone = done;
    _toggleAutoPlay();
    // Kayıt girişindeki bekleme yeterli. İlk hamleye bir tempo daha ekleme.
    if (_autoPlaying) _autoStep();
    if (!_autoPlaying && !done.isCompleted) done.complete();
    return done.future;
  }

  /// "Ekran kaydı al": kaydı uygulama başlatıp bitiriyor
  /// ([RecordingSession]).
  Future<void> _recordScreen({bool vertical = false}) => RecordingSession.run(
        vertical: vertical,
        context: context,
        title: widget.title ?? t('game.board'),
        rewind: () {
          _stopAutoPlay();
          // Motor kayıt boyunca kapalı: açıkken başlangıç konumunda ve
          // sondaki bekleyişte motor satırı ve en iyi hamle oku videoya
          // giriyordu. Kayıt bitince eski hâline dönüyor.
          _analysisBeforeRecording = _analysisOn;
          if (_analysisOn) _setAnalysis(false);
          _goTo(-1);
        },
        watch: _watchToEnd,
        finalAnimation: () => _hidden || _history.isEmpty
            ? Duration.zero
            : SettingsService.instance.recordingFinish(_history.last.san),
        onFinalPosition: () {
          if (mounted) setState(() => _recordingFinished = true);
        },
        stopWatch: _stopAutoPlay,
        setLocked: (locked) {
          if (!mounted) return;
          setState(() {
            _recordingLocked = locked;
            _verticalRecording = locked && vertical;
            _recordingFinished = false;
          });
          if (!locked && _analysisBeforeRecording) {
            _analysisBeforeRecording = false;
            _setAnalysis(true);
          }
        },
      );

  /// Kayıt başlamadan önce motor açık mıydı ([_recordScreen] geri açar).
  bool _analysisBeforeRecording = false;

  /// Kullanıcının kendi gezinmesi (düğmeler, hamleye dokunma) izlemeyi
  /// durduruyor: tahtayı o anda kendisi yönetmek istiyor.
  void _userGoTo(int index) {
    _stopAutoPlay();
    _goTo(index);
  }

  /// Listede önceki / sonraki oyun: analiz ve tahtanın yönü taşınıyor.
  void _stepGame(void Function(GameCarry carry)? step) {
    if (step == null) return;
    // İzlerken geçilirse motorun izlemeden önceki durumu taşınıyor; bu
    // ekranda geri açmaya gerek yok, yeni oyun kendi açıyor.
    final analysisOn = _autoPlaying ? _resumesEngine : _analysisOn;
    _stopAutoPlay(resumeEngine: false);
    step((analysisOn: analysisOn, flipped: _flipped));
  }

  /// Hamlenin sesini çalar ve oyun bittiyse sonucu yazar.
  void _announce(
    MoveEntry entry, {
    bool opponent = false,
    bool replay = false,
  }) {
    // Elli hamle, yetersiz materyal ve üç tekrar da oyunu bitiriyor;
    // eskiden `_autoResult()` bunları biliyordu ama kimse sormuyordu,
    // yani şah ve piyon kalmayan oyun sonsuza kadar sürüyordu.
    //
    // Kayıtlı oyunda gezinirken (replay) yalnızca mat ve pat bitiş
    // sayılıyor: gerçek oyuncular üç tekrardan sonra oynamaya devam
    // etmiş olabilir — beraberlik talep edilir, kendiliğinden olmaz.
    // Orada bitiş sesi çalmak yanlış olurdu.
    final result = _autoResult();
    final gameOver =
        replay ? (_game.isCheckmate || _game.isStalemate) : result != null;

    final watching2d =
        replay && _autoPlaying && !SettingsService.instance.cinematic;
    if (gameOver) {
      SoundService.instance.playGameEnd(watching2d: watching2d);
    } else {
      SoundService.instance.playForSan(entry.san,
          opponent: opponent,
          hidden: _hidden,
          animate: _animateBoard,
          watching2d: watching2d);
    }

    // Oyun sürerken ekran açık kalsın, bitince bıraksın.
    if (!replay) {
      if (gameOver) {
        _awake.release();
      } else {
        _awake.keep();
      }
    }

    if (!replay && gameOver) {
      setState(() => _resultText = result);
    }
  }

  /// Oyun bitince incelemeyi teklif eder.
  /// Aynı konum üçüncü kez mi tekrarlandı?
  ///
  /// Anahtar, FEN'in ilk dört alanı: taş dizilimi, sıra, rok hakları ve
  /// geçerken alma karesi. Son iki alan (yarım hamle sayacı ve hamle
  /// numarası) tekrarı bozmamalı. Geçmiş zaten hamle hamle tutuluyor,
  /// başlangıç konumu da sayıma giriyor.
  bool get _isThreefold => isThreefold(
        [
          _positionAt(-1).fen,
          for (var i = 0; i <= _cursor && i < _history.length; i++)
            _history[i].fenAfter,
        ],
        _game.fen,
      );

  String? _autoResult() {
    if (_game.isCheckmate) {
      return _game.sideToMove == engine.Color.white ? '0-1' : '1-0';
    }
    if (_game.isStalemate) return '1/2-1/2';
    // Üç tekrar kendiliğinden beraberlik: uygulamada saat ve "beraberlik
    // iste" yok, mat/pat gibi doğrudan bitiriliyor.
    if (_isThreefold) return '1/2-1/2';
    if (_game.fiftyMoveRule) return '1/2-1/2';
    if (_game.insufficientMaterial) return '1/2-1/2';
    return null;
  }

  /// Motora karşı oyunda motor şimdi hamle yapacak mı?
  ///
  /// Yalnızca **canlı konumda** (hamle listesinin sonunda), oyun
  /// bitmemişken ve sıra motordayken. Analiz ve ok o anda başlamıyor:
  /// motorun hamlesini beklerken göstermenin anlamı yok ve ok rakibe akıl
  /// verirdi. Eskiden kural yalnızca "sıra motorda mı" diye bakıyordu;
  /// eski bir hamleye gidilince, o konumda sıra motordaysa motor
  /// açılmıyordu ("bazen çalışmıyor": yalnızca motorun sırasındaki
  /// konumlarda).
  bool get _engineAboutToMove =>
      widget.mode == GameMode.versusEngine &&
      _resultText == null &&
      !_resigned &&
      _cursor == _history.length - 1 &&
      _game.sideToMove != widget.playerColor;

  void _afterPositionChanged({bool fromLine = false}) {
    unawaited(_remember());
    if (!fromLine) _cancelLine();
    if (!_analysisOn) return;
    _analysisDebounce?.cancel();
    _analysisToken++;
    EngineService.instance.stopAnalysis();

    // Konuma bağlı olan her şey hemen gidiyor: en iyi hamle oku, ana
    // varyant ve derinlik. Eskiden bunlar yeni sonuç gelene kadar
    // duruyordu, yani bir buçuk saniye boyunca **önceki konumun**
    // hamlesi tahtada ok olarak çiziliyordu.
    //
    // Skor (`_evalScoreCp`) bilerek duruyor: sayının her hamlede
    // kaybolup gelmesi şeridi titretiyordu ve eski skor yeni konum için
    // de kaba bir tahmin. İşaret ters dönmesin diye beyaz bakışında
    // saklanıyor.
    setState(() {
      _analysis = null;
      _thinking = false;
    });

    // Motora karşı oyunda sıra motordayken canlı analiz başlatılmıyor:
    // motorun hamlesini beklerken analiz göstermenin anlamı yok ve ok
    // rakibe akıl verirdi. (Artık motoru kesme sakıncası yok; kuyruk
    // bunu engelliyor. Kalan sebep bu ikisi.)
    //
    // Oyun bittiyse kural işlemiyor: orada artık inceleme yapılıyor ve
    // motorun oynayacağı bir hamle yok. Eskiden mat olduktan sonra geri
    // sarınca motorun hamlelerinde analiz şeridi boş kalıyordu.
    // The continuation is already known. Analyze only its final position.
    if (_engineAboutToMove || _lineMoves.isNotEmpty) return;

    _analysisDebounce = Timer(const Duration(milliseconds: 700), _runAnalysis);
  }

  // -------------------------------------------------------------------------
  // Motor
  // -------------------------------------------------------------------------

  Future<void> _runAnalysis() async {
    if (!_analysisOn) return;
    final fen = _game.fen;
    final side = _game.sideToMove;
    final token = ++_analysisToken;
    // Ara skor / spinner yok; sadece nihai sonuc.
    final debug = GameScreen.debugAnalyze;
    final result = debug != null
        ? await debug(fen)
        : await EngineService.instance.analyze(
            fen,
            depth: 22,
            movetimeMs: 800,
          );
    if (!mounted || token != _analysisToken) return;
    // Başka bir istek (motorun hamlesi, ipucu) bu aramayı düşürdüyse
    // ekranda bir şey değiştirmiyoruz: sonuç motorun sözü değil.
    if (result.cancelled) return;
    final sign = side == engine.Color.white ? 1 : -1;
    setState(() {
      _analysis = result;
      // Mat skoru ±(100000 − n) olarak geliyor; sonraki konum düşünülürken
      // şeritte "+999.97" diye görünüyordu. Mat varken eski skor tutulmuyor.
      _evalScoreCp = result.mateIn != null ? null : result.scoreCp * sign;
      _thinking = false;
    });
  }

  /// Motor hamle veremediğinde gösterilen yazı.
  ///
  /// Maia açılamadıysa bunu sebebiyle birlikte söylüyor. Eskiden bu
  /// durumda sessizce Stockfish oynuyordu; bir hata böylece gözden
  /// kaçabilirdi.
  String _stalledMessage() {
    final maia = MaiaPlayer.instance;
    if (_level.isMaia && maia.unavailable) {
      return t('game.maiaUnavailable', {'error': maia.failure ?? '?'});
    }
    return t('game.engineStalled');
  }

  /// Motor hamlesinin ekranda görünmesi için geçmesi gereken en kısa süre.
  static const Duration _minEngineThink = Duration(milliseconds: 700);

  Future<void> _changeEngineStrength() async {
    final chosen = await showModalBottomSheet<EngineLevel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => EngineStrengthSheet(current: _level),
    );
    if (!mounted || chosen == null || chosen == _level) return;
    // Invalidate even a completed search waiting for the animation delay.
    ++_engineToken;
    if (_thinking) unawaited(EngineService.instance.stopPlay());
    setState(() {
      _level = chosen;
      _thinking = false;
      _engineStalled = false;
    });
    if (_level.isMaia) unawaited(MaiaPlayer.instance.warmUp());
    if (_engineAboutToMove) await _maybePlayEngineMove();
  }

  Future<void> _maybePlayEngineMove() async {
    if (widget.mode != GameMode.versusEngine) return;
    if (!mounted || _resigned) return;
    if (_game.sideToMove == widget.playerColor) return;
    // Oyun bittiyse motor oynamıyor. Eskiden yalnızca mat ve pat
    // bakılıyordu: üç tekrar ya da elli hamleyle beraberlik yazısı
    // çıktıktan sonra motor oynamaya devam ediyordu.
    if (_autoResult() != null) return;
    if (_cursor != _history.length - 1) return;

    final token = ++_engineToken;
    setState(() {
      _thinking = true;
      _engineStalled = false;
    });
    final fen = _game.fen;
    // Maia son sekiz konuma bakıyor; oyunun konumları eskiden yeniye.
    final history = [
      _startFen,
      for (final entry in _history) entry.fenAfter,
    ];
    final started = DateTime.now();
    var result = await EngineService.instance
        .bestMoveForLevel(fen, _level, history: history);
    // İsteği başka bir ekranın kapanışı düşürmüş olabilir: `stopAll()`
    // motordaki her işi iptal ediyor ve kapanan ekranın temizliği,
    // alttaki ekran çoktan canlıyken çalışıyor. Konum hâlâ motorun
    // sırasında, o yüzden bir kez daha soruyoruz. Tek tekrar: döngüye
    // dönmesin.
    // Yalnızca bu istek hâlâ geçerliyse: ekran kapandıysa (çıkarken
    // `stopAll` bu isteği düşürür) ya da konum değiştiyse yeniden sormak
    // motoru saniyelerce boşuna çalıştırıyor, sonraki ekranın analizi de
    // onun arkasında bekliyordu.
    if (result.cancelled && mounted && token == _engineToken) {
      result = await EngineService.instance
          .bestMoveForLevel(fen, _level, history: history);
    }
    // Alt kademelerde arama derinliği 1-2 olduğu için cevap neredeyse
    // anında geliyordu: taşın nereden nereye gittiği, bir taş alındıysa
    // neyin alındığı görülmüyor, hamle ekranda çakıyordu. Aşağıdaki
    // alt sınır hamleyi izlenebilir kılıyor; usta kademesi zaten daha
    // uzun düşündüğü için ona dokunmuyor.
    final thought = DateTime.now().difference(started);
    final minimum = _history.isEmpty || _blindfold ? _minEngineThink :
        SettingsService.instance.moveDelay(_history.last.san, _minEngineThink);
    if (thought < minimum) {
      await Future<void>.delayed(minimum - thought);
    }
    if (!mounted || token != _engineToken) return;
    setState(() => _thinking = false);

    // Pes etmek konumu değiştirmediği için aşağıdaki FEN denetimi bunu
    // yakalamıyordu: motor düşünürken pes edersen hamle yine oynanıyor,
    // ekranda "pes ettin" yazarken tahta oynuyordu.
    if (_resigned || _resultText != null) return;

    // Konum denetimi önce: kullanıcı bu sırada geri aldıysa arama iptal
    // edilmiş olabilir ve boş dönen sonuç "motor cevap vermedi" değil,
    // "bu arama artık geçersiz" demektir. Sıra tersken yanlış uyarı
    // çıkıyor ve tahta gereksiz yere iki tarafa açılıyordu.
    if (_game.fen != fen) return;
    // İkinci deneme de düştüyse sonuç boş kalıyor ve aşağıdaki denetim
    // "motor cevap vermedi" yazısını çıkarıp tahtayı iki tarafa açıyor.
    // Eskiden burada sessizce çıkılıyordu: motor hiç oynamıyor, uyarı da
    // yok, tahta yalnızca kullanıcının rengine açık olduğu için hiçbir
    // taş tutmuyordu.

    if (result.bestMoveUci.isEmpty) {
      setState(() {
        _engineStalled = true;
        _warning = _stalledMessage();
      });
      return;
    }

    final move = _game.moveFromUci(result.bestMoveUci);
    if (move == null) {
      setState(() {
        _engineStalled = true;
        _warning = _stalledMessage();
      });
      return;
    }

    final entry = MoveEntry.play(_game, move);
    setState(() {
      _animateBoard = true;
      _history.add(entry);
      _cursor = _history.length - 1;
    });
    _announce(entry, opponent: true);
    // Sıra kullanıcıya geçti: analiz artık güvenle çalışabilir.
    _afterPositionChanged();
  }

  Future<void> _takeBack() async {
    if (_history.isEmpty) return;
    _stopAutoPlay();
    // Motora karşı oyunda kendi hamlemize dönmek için iki hamle geri al.
    final steps = widget.mode == GameMode.versusEngine ? 2 : 1;
    final target = (_history.length - steps).clamp(0, _history.length);
    setState(() {
      _animateBoard = false;
      _history.removeRange(target, _history.length);
      _cursor = _history.length - 1;
      _game = _positionAt(_cursor);
      _resultText = null;
      // Pes edip geri alınca tahta kilitli kalıyordu: sonuç siliniyor
      // ama "pes edildi" bayrağı duruyordu. Tahta kapalı (`atLive`
      // false), motor da oynamıyor (`_maybePlayEngineMove` ilk satırda
      // bu bayrağa bakıyor); tek çıkış oyunu baştan başlatmaktı.
      _resigned = false;
    });
    _afterPositionChanged();
    // Geri alınca sıra motora geçmiş olabilir (siyah oynarken ilk
    // hamleden sonra geri almak gibi). Eskiden kimse oynamıyordu:
    // tahta kilitli kalıyor, menüden yeniden başlatmak gerekiyordu.
    if (widget.mode == GameMode.versusEngine) _maybePlayEngineMove();
  }

  // -------------------------------------------------------------------------
  // Menü işlemleri
  // -------------------------------------------------------------------------

  String _buildPgn() {
    // Kayıtlı oyunda oyunun kendi başlıkları (tarih, turnuva, puanlar) ve
    // oyuncuları yazılıyor. Eskiden yalnızca Event (oyunun adı) yazılıyor,
    // oyuncular "?" kalıyor, tarih de bugünün tarihi oluyordu: metin geri
    // yapıştırılınca oyuncusuz ve yanlış yıllı bir oyun çıkıyordu.
    final white = widget.whiteName?.trim() ?? '';
    final black = widget.blackName?.trim() ?? '';
    final tags = <String, String>{
      ..._tags,
      if (_results[_lines.lines.first] == null) 'Result': '*',
      if (white.isNotEmpty) 'White': white,
      if (black.isNotEmpty) 'Black': black,
    };
    final event = (tags['Event'] ?? '').trim();
    if (event.isEmpty || event == '?' || event == '-') {
      tags['Event'] = widget.title ?? t('app.title');
    }
    return PgnParser.buildPgn(
      uciMoves: _lines.mainMoves,
      variations: _lines.variations,
      startFen: _startFen == engine.ChessGame().fen ? null : _startFen,
      result: _results[_lines.lines.first],
      tags: tags,
    );
  }

  Future<void> _copyNames(String title) async {
    await Clipboard.setData(ClipboardData(text: title));
    if (mounted) AppDialogs.snack(context, t('studio.copied'));
  }

  void _toggleBlindfold() {
    _stopAutoPlay();
    if (_analysisOn) _setAnalysis(false);
    setState(() {
      _blindfold = !_blindfold;
      _peeking = false;
    });
  }

  Widget _peekButton() => Center(
        child: Listener(
          onPointerDown: (_) => setState(() => _peeking = true),
          onPointerUp: (_) => setState(() => _peeking = false),
          onPointerCancel: (_) => setState(() => _peeking = false),
          child: Chip(
            avatar: const Icon(Icons.visibility_outlined, size: 18),
            label: Text(t('studio.peek')),
          ),
        ),
      );

  Future<void> _copyPgn() async {
    await Clipboard.setData(ClipboardData(text: _buildPgn()));
    if (mounted) AppDialogs.snack(context, t('game.pgnCopied'));
  }

  Future<void> _copyFen() async {
    await Clipboard.setData(ClipboardData(text: _game.fen));
    if (mounted) AppDialogs.snack(context, t('game.fenCopiedToClipboard'));
  }

  /// Tahtaya yeni bir başlangıç konumu kurar (yapıştırma, düzenleyici).
  ///
  /// Eskiden iki yol da kendi içinde yalnızca geçmişi ve sonucu
  /// siliyordu; "pes edildi", "motor tıkandı", "kaydedildi" bayrakları
  /// ve hamle listesi numarası olduğu gibi kalıyordu. Pes ettikten sonra
  /// bir FEN yapıştırmak tahtayı kilitli bırakıyor, sıra motordaysa da
  /// kimse oynamıyordu. 9.0.6'da geri alma için kapatılan kilit buradan
  /// geri geliyordu.
  void _applyNewPosition(String fen) {
    // Pano okuması ya da düzenleyici beklenirken ekrandan çıkılmış
    // olabilir; kapanmış ekrana yazmak hata veriyordu.
    if (!mounted) return;
    _stopAutoPlay();
    setState(() {
      _startFen = fen;
      // Artık kayıtlı oyun değil, bu konumdan başlayan serbest bir tahta.
      _loadedGame = false;
      _beforeEngine=null;
      _lines.reset();
      _results.clear();
      _tags.clear();
      _explore.clear();
      _cursor = -1;
      _game = engine.ChessGame.fromFen(fen);
      _blackFirst = _game.sideToMove == engine.Color.black;
      _resultText = null;
      _resigned = false;
      _engineStalled = false;
      _savedToList = false;
      _warning = null;
    });
    _afterPositionChanged();
    // Kurulan konumda sıra motordaysa motor oynasın.
    if (widget.mode == GameMode.versusEngine) _maybePlayEngineMove();
  }

  Future<void> _pasteFen() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      if (mounted) AppDialogs.snack(context, t('common.noClipboardText'));
      return;
    }
    final error = engine.ChessGame.validateFen(text);
    if (error != null) {
      if (mounted) {
        AppDialogs.snack(context, t('common.invalidFen', {'error': error}));
      }
      return;
    }
    _applyNewPosition(text);
  }

  Future<void> _editPosition() async {
    // İzleme, düzenleyicinin arkasında oynamaya devam etmesin.
    _stopAutoPlay();
    final fen = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => BoardEditorScreen(initialFen: _game.fen),
      ),
    );
    if (fen == null || !mounted) return;
    _applyNewPosition(fen);
  }

  /// Kullanıcı pes eder; oyun rakibin kazancıyla biter.
  /// "Pes et" gösterilsin mi?
  ///
  /// Yalnızca kullanıcının kendi oynadığı bir oyunda anlamlı: motora
  /// karşı oyunda ya da serbest tahtada. Dışarıdan yüklenmiş bir oyunu
  /// (PGN, kayıtlı liste, analiz kaydı) okurken pes etmek anlamsızdı —
  /// menüde duruyor ama başkasının oyununa sonuç yazmaktan başka bir şey
  /// yapmıyordu.
  bool get _canResign {
    if (_history.isEmpty || _resultText != null) return false;
    if (widget.mode == GameMode.versusEngine) return true;
    return widget.uciMoves == null && widget.pgnContent == null;
  }

  Future<void> _resign() async {
    final confirmed = await AppDialogs.confirm(
      context,
      title: t('game.resign'),
      message: t('game.resignMessage'),
      confirmLabel: t('game.resign'),
      destructive: true,
      optional: true,
    );
    if (!confirmed || !mounted) return;

    // Motora karşı oyunda kullanıcının rengi, serbest tahtada sırası gelen
    // taraf pes etmiş sayılır.
    final loser = widget.mode == GameMode.versusEngine
        ? widget.playerColor
        : _game.sideToMove;

    setState(() {
      _resigned = true;
      _resultText = loser == engine.Color.white ? '0-1' : '1-0';
    });
    SoundService.instance.playGameEnd();
    unawaited(_remember());
  }

  Future<void> _restart({bool skipConfirm = false}) async {
    // Kayıtlı bir oyunu okurken "yeniden başlat" oyunu **silmiyor**:
    // hamleler yeniden kuruluyor ve başa dönülüyor. Eskiden geçmiş
    // boşaltılıyor, incelenen parti geri alınamayacak şekilde gidiyordu.
    final replay = _replayMode;
    final confirmed = skipConfirm ||
        await AppDialogs.confirm(
      context,
      title: t('game.restart'),
      message: replay ? t('game.restartReplayMessage') : t('game.restartMessage'),
      // Düğme "Sil" yazıyordu; yaptığı iş bu değil.
      confirmLabel: t('game.restart'),
      destructive: !replay,
      optional: true,
    );
    if (!confirmed || !mounted) return;
    _stopAutoPlay();

    // Uçan analiz yeni konuma yazılmasın: jeton ilerletiliyor ve
    // bekleyen istek iptal ediliyor. Eskiden eski konumun oku/skoru
    // sıfırlanan tahtaya düşebiliyordu.
    _analysisToken++;
    _analysisDebounce?.cancel();
    EngineService.instance.stopAnalysis();

    if (replay) {
      setState(() {
        _explore.clear();
        _warning = null;
        _resigned = false;
        _engineStalled = false;
        _analysis = null;
        _evalScoreCp = null;
        _loadInitialPosition();
      });
      _afterPositionChanged();
      return;
    }

    setState(() {
      _analysis = null;
      _evalScoreCp = null;
      _beforeEngine=null;
      _lines.reset();
      _results.clear();
      _tags.clear();
      _explore.clear();
      _cursor = -1;
      if(widget.workspace){
        _startFen=engine.ChessGame().fen;
        _blackFirst=false;
        _flipped=false;
        _unreadable=false;
        _warning=null;
      }
      _game = engine.ChessGame.fromFen(_startFen);
      _resultText = null;
      _analysis = null;
      _evalScoreCp = null;
      _resigned = false;
      _engineStalled = false;
      _savedToList = false;
    });
    // Analiz açıksa başlangıç konumu için de sürüyor. Eskiden burada
    // yeni konum motora hiç verilmiyordu: analiz düğmesi basılı kalıyor
    // ama şerit boş, motor duruyordu. (Motora karşı oyunda sıra motorda
    // ise kural aynı: analiz motorun hamlesinden sonra başlıyor.)
    _afterPositionChanged();
    if (widget.mode == GameMode.versusEngine) _maybePlayEngineMove();
  }

  Future<void> _saveGame() async {
    if (_history.isEmpty) {
      AppDialogs.snack(context, t('game.nothingToSave'));
      return;
    }

    final storage = StorageService.instance;
    var playlists = await storage.loadPlaylists();
    if (!mounted) return;

    if (playlists.isEmpty) {
      final name = await AppDialogs.prompt(
        context,
        title: t('game.newList'),
        label: t('game.listName'),
        initialValue: t('game.defaultListName'),
      );
      if (name == null || !mounted) return;
      try {
        await storage.createPlaylist(name);
      } catch (_) {
        if (mounted) AppDialogs.snack(context, t('lists.saveFailed'));
        return;
      }
      playlists = await storage.loadPlaylists();
      if (!mounted) return;
    }

    // Son kaydedilen liste seçili geliyor (silindiyse ilki).
    final lastList = SettingsService.instance.lastSaveList;
    String selectedId = playlists.any((p) => p.id == lastList)
        ? lastList!
        : playlists.first.id;
    // Kendi oynadığın oyunda (serbest tahta, motora karşı, kurulan konum)
    // ekranın başlığı oyunun adı değil: eskiden hepsi "Serbest tahta" adıyla
    // kaydediliyordu. Orada ad tarihten geliyor.
    final loaded = widget.uciMoves != null || widget.pgnContent != null;
    final nameController = TextEditingController(
      text: (loaded ? widget.title : null) ??
          t('game.defaultGameName', {
            'date': DateTime.now().toString().substring(0, 16),
          }),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          scrollable: true,
          title: Text(t('game.saveGame')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                mouseCursor: kClickable,
                // Uzun liste adı pencereden taşmasın (üç noktayla kısalsın).
                isExpanded: true,
                initialValue: selectedId,
                decoration: InputDecoration(labelText: t('game.list')),
                items: playlists
                    .map(
                      (p) => DropdownMenuItem(
                        value: p.id,
                        child: Text(p.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setLocalState(() => selectedId = value ?? selectedId),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                decoration: InputDecoration(labelText: t('game.gameName')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('common.cancel')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t('common.save')),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;

    final saveName = nameController.text.trim().isEmpty
        ? t('game.defaultSaveName')
        : nameController.text.trim();
    // PGN'den gelen oyuncu adları; yoksa "Beyaz - Siyah" biçimindeki
    // başlıktan ayırmayı dene (tek oyun yapıştırıp kaydetme yolu).
    String? white = _meaningfulName(widget.whiteName);
    String? black = _meaningfulName(widget.blackName);
    if (white == null && black == null) {
      final fromTitle = _splitPlayerTitle(widget.title ?? saveName);
      if (fromTitle != null) {
        white = fromTitle.$1;
        black = fromTitle.$2;
      }
    }
    // Diske yazma başarısız olabilir: cihazda yer kalmamışsa
    // `StorageService` hata fırlatıyor. Eskiden bu hata yakalanmıyordu,
    // yani ne kayıt oluyor ne de kullanıcıya bir şey söyleniyordu. PGN
    // içe aktarma tarafı 9.0.4'te düzeltilmişti, tahta tarafı açık
    // kalmıştı.
    try {
      await storage.addGame(
        selectedId,
        SavedGame(
          name: saveName,
          uciMoves: _lines.mainMoves,
          variations: _lines.variations,
          tags: Map.of(_tags)..remove('Result'),
          createdAt: DateTime.now(),
          result: _results[_lines.lines.first],
          startFen: _startFen == engine.ChessGame().fen ? null : _startFen,
          white: white,
          black: black,
        ),
      );
    } catch (_) {
      if (mounted) AppDialogs.snack(context, t('lists.saveFailed'));
      return;
    }
    SettingsService.instance.lastSaveList = selectedId;
    // `setState` gerekiyor: çıkış onayı bu bayrağa bakıyor ve yazı
    // tek başına yeniden çizim tetiklemiyordu.
    if (mounted) {
      setState(() => _savedToList = true);
      AppDialogs.snack(context, t('game.saved'));
    }
  }


  static String? _meaningfulName(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '?' || trimmed == '-') return null;
    return trimmed;
  }

  /// "Magnus Carlsen - Hikaru" gibi başlıklardan oyuncu çiftini çıkarır.
  static (String, String)? _splitPlayerTitle(String? title) {
    if (title == null) return null;
    final raw = title.trim();
    const sep = ' - ';
    final index = raw.indexOf(sep);
    if (index <= 0) return null;
    final left = raw.substring(0, index).trim();
    final right = raw.substring(index + sep.length).trim();
    if (left.isEmpty || right.isEmpty) return null;
    if ((left == '?' || left == '-') && (right == '?' || right == '-')) {
      return null;
    }
    return (left, right);
  }

  // -------------------------------------------------------------------------
  // Arayüz
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final atLive = _cursor == _history.length - 1 && !_resigned;
    // Motora karşı oyun bittiyse tahta da kapanıyor; yoksa hamle yapıp
    // beraberlik yazısını silmek mümkündü. Analiz/PGN kipinde tahta açık
    // kalıyor: orada oyunun devamını denemek isteyebilirsin.
    final finished =
        widget.mode == GameMode.versusEngine && _resultText != null;

    final title = videoTitle(widget.whiteName ?? widget.pgnTags?['White'],
        widget.blackName ?? widget.pgnTags?['Black']) ?? _pgnVideoTitle;
    final arrows = <BoardArrow>[];
    final best = _analysis?.bestMoveUci;
    // Motora karşı oyunda ok yalnızca senin sıranda çiziliyor: gösterilen
    // konumda sıra motordaysa o ok motorun hamlesini önerir, yani rakibe
    // akıl verir. Analiz/PGN okuma kipinde iki taraf için de anlamlı.
    final arrowAllowed = !_engineAboutToMove;
    if (_analysisOn &&
        !_blindfold && arrowAllowed &&
        SettingsService.instance.showEngineArrows &&
        best != null &&
        best.length >= 4) {
      final move = _game.moveFromUci(best);
      if (move != null) {
        arrows.add(
          BoardArrow(
            move.from,
            move.to,
            // Motor önerisi: senin çizdiğin oktan daha sönük ve ince.
            Color(BoardAssets.markColor(SettingsService.instance.boardSurface))
                .withValues(alpha: 0.7),
            faint: true,
          ),
        );
      }
    }

    // Geniş pencerede hamle listesi tahtanın yanına geçiyor. Ayar
    // yalnızca yerleşimin gerçekten sığdığı genişlikte gösteriliyor;
    // pencere küçülürse kendiliğinden alt şeride dönülüyor.
    final settings = SettingsService.instance;
    // Yerleşim seçeneği kaldırıldı: geniş pencerede hamleler her zaman
    // yanda. Tek karar pencerenin bunu taşıyıp taşımadığı.
    if (_fullscreen) {
      return FullscreenBoard(
        board: _boardArea(arrows: arrows, atLive: atLive, finished: finished,
            cap: double.infinity),
        onExit: () => setState(() => _fullscreen = false),
        previous: _explore.isNotEmpty ? _undoExplore :
            _cursor >= 0 ? () => _userGoTo(_cursor - 1) : null,
        next: _cursor < _history.length - 1 ? () => _userGoTo(_cursor + 1) : null,
        play: widget.mode != GameMode.versusEngine && _history.isNotEmpty
            ? _toggleAutoPlay : null,
        playing: _autoPlaying,
        extra: _blindfold ? _peekButton() : null,
      );
    }
    final twoColumn = Layout.isTwoColumn(context);
    final wideEnough = twoColumn;
    // Boyut tercihi yalnızca "Yanda" yerleşiminde geçerli; ayar da
    // yalnızca orada gösteriliyor.
    //
    // Alt şeritte tahtayı sınırlayan şey seçim değil **yükseklik**:
    // altındaki motor satırı, hamle şeridi ve gezinme düğmeleri ~300
    // piksel yiyor, tahtaya 509 kalıyordu ve üç seçenek de aynı sonucu
    // veriyordu. Oranlı bir ölçek üçünü ayırırdı ama ikisini bugünkünden
    // **küçük** yapardı; kullanıcıya daha kötü bir tahta seçtirmenin
    // anlamı yok. Alt şeritte tahta artık sığdığı kadar büyük.
    final cap =
        wideEnough ? Layout.maxWideBoardSide : Layout.narrowBoardCap;

    final screen = Scaffold(
      // Kayıt sürerken üst çubuk yok: ekran dokunuşlara kapalı, düğmeleri
      // videoda işe yaramıyor; videoda oyuncular, tahta ve hamleler kalıyor
      // (kullanıcının isteği). Kilit kayıt başlamadan önce devreye
      // giriyor; yerleşimin kayması videoya girmiyor (bkz.
      // [RecordingSession]).
      appBar: _recordingLocked ? null : AppBar(
        title: !widget.showTitle
            ? null
            : FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,
              child:Text(
                widget.title ??
                    (widget.mode == GameMode.versusEngine
                        // Düzey burada yazmıyor: dar ekranda başlığa
                        // sığmayıp üç noktaya iniyordu ve zaten tahtanın
                        // yanındaki oyuncu satırında yazıyor.
                        ? t('game.vsEngine')
                        : t('game.board')),
              )),
        actions: [
          IconButton(
            tooltip: t(settings.cinematic ? 'studio.2d' : 'studio.3d'),
            icon: Text(t(settings.cinematic ? 'studio.depth' : 'studio.flat'),
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: scheme.primary)),
            onPressed: () => setState(() => settings.cinematic = !settings.cinematic),
          ),
          IconButton(
            tooltip: t('common.flipBoard'),
            icon: const Icon(Icons.swap_vert_rounded),
            onPressed: () {setState(() => _flipped = !_flipped); unawaited(_remember());},
          ),
          if (_blindfold)
            IconButton(
              tooltip: t('studio.show'),
              icon: const Icon(Icons.visibility_off_outlined),
              onPressed: _toggleBlindfold,
            )
          else IconButton(
            tooltip: _analysisOn ? t('game.analysisOff') : t('game.analysisOn'),
            icon: Icon(
              Icons.insights_rounded,
              // Kilitliyken soluk, açıkça: uygulama çubuğu düğmelere kendi
              // rengini veriyor ve kapalı düğme de o renkte, açık gibi
              // görünüyordu.
              color: _autoPlaying
                  ? scheme.onSurface.withValues(alpha: 0.38)
                  : (_analysisOn ? scheme.primary : null),
            ),
            // İzlerken kilitli (bkz. [_toggleAutoPlay]).
            onPressed:
                _autoPlaying ? null : () => _setAnalysis(!_analysisOn),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'strength':
                  _changeEngineStrength();
                  break;
                case 'fullscreen':
                  setState(() => _fullscreen = true);
                  break;
                case 'editCopy':
                  _editCopy();
                  break;
                case 'save':
                  _saveGame();
                  break;
                case 'blind':
                  _toggleBlindfold();
                  break;
                case 'names':
                  if (title != null) _copyNames(title);
                  break;
                case 'pgn':
                  _copyPgn();
                  break;
                case 'fen':
                  _copyFen();
                  break;
                case 'png':
                  _saveBoardImage();
                  break;
                case 'paste':
                  _pasteFen();
                  break;
                case 'edit':
                  _editPosition();
                  break;
                case 'resign':
                  _resign();
                  break;
                case 'restart':
                  _restart();
                  break;
                case 'vertical':
                  _recordScreen(vertical: true);
                  break;
                case 'record':
                  _recordScreen();
                  break;
                case 'play':
                  _stopAutoPlay();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GameScreen(
                        mode: GameMode.versusEngine,
                        startFen: _game.fen,
                        playerColor: _game.sideToMove,
                        title: t('game.vsEngine'),
                      ),
                    ),
                  );
                  break;
              }
            },
            itemBuilder: (context) => [
              if (widget.mode == GameMode.versusEngine)
                PopupMenuItem(
                  value: 'strength',
                  child: ListTile(
                    leading: const Icon(Icons.tune_rounded),
                    title: Text(t('game.changeStrength')),
                    subtitle: Text(_level.opponentLabel),
                  ),
                ),
              // Kayıtlı oyunda en çok kullanılan iş en üstte (eskiden
              // dokuz maddenin sonuncusuydu).
              if (_canRecord && _replayMode)
                RecordingFrame.menuItem(),
              if (_canRecord && _replayMode)
                PopupMenuItem(
                  value: 'record',
                  child: ListTile(
                    leading: const Icon(Icons.videocam_outlined),
                    title: Text(t('record.menu')),
                  ),
                ),
              if (_replayMode)
                PopupMenuItem(
                  value: 'editCopy',
                  child: ListTile(
                    leading: const Icon(Icons.edit_note_rounded),
                    title: Text(t('game.editCopy')),
                    subtitle: Text(t('game.editCopyHint')),
                  ),
                ),
              FullscreenBoard.menuItem(),
              PopupMenuItem(
                value: 'save',
                child: ListTile(
                  leading: const Icon(Icons.bookmark_add_outlined),
                  title: Text(t('game.saveToList')),
                ),
              ),
              if (title != null)
                PopupMenuItem(
                  value: 'names',
                  child: ListTile(
                    leading: const Icon(Icons.people_outline_rounded),
                    title: Text(t('studio.copy')),
                    subtitle: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                ),
              PopupMenuItem(
                value: 'pgn',
                child: ListTile(
                  leading: const Icon(Icons.copy_all_rounded),
                  title: Text(t('game.copyPgn')),
                ),
              ),
              PopupMenuItem(
                value: 'fen',
                child: ListTile(
                  leading: const Icon(Icons.copy_rounded),
                  title: Text(t('common.copyFen')),
                ),
              ),
              PopupMenuItem(
                value: 'blind',
                child: ListTile(
                  leading: Icon(_blindfold ? Icons.visibility : Icons.visibility_off),
                  title: Text(t(_blindfold ? 'studio.show' : 'studio.blind')),
                ),
              ),
              PopupMenuItem(
                value: 'png',
                child: ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(t('board.savePng')),
                ),
              ),
              PopupMenuItem(
                value: 'paste',
                child: ListTile(
                  leading: const Icon(Icons.content_paste_rounded),
                  title: Text(t('common.pasteFen')),
                ),
              ),
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  leading: const Icon(Icons.dashboard_customize_outlined),
                  title: Text(t('common.editPosition')),
                ),
              ),
              if (_canResign)
                PopupMenuItem(
                  value: 'resign',
                  child: ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: Text(t('game.resign')),
                  ),
                ),
              // Bulmaca ve açılış ekranlarında vardı, burada yoktu.
              if (widget.mode != GameMode.versusEngine &&
                  !_game.isCheckmate &&
                  !_game.isStalemate)
                PopupMenuItem(
                  value: 'play',
                  child: ListTile(
                    leading: const Icon(Icons.smart_toy_outlined),
                    title: Text(t('common.playFromHere')),
                  ),
                ),
              // Kayıtlı oyunda "yeniden başlat" yalnızca başa sarıp
              // denemeleri kaldırıyordu (⏮ ve deneme kartındaki ✕ ile
              // aynı iş), üstelik onay sorarak; orada yok.
              if (!_replayMode)
                PopupMenuItem(
                  value: 'restart',
                  child: ListTile(
                    leading: const Icon(Icons.restart_alt_rounded),
                    title: Text(t('game.restart')),
                  ),
                ),
              // Oyunu baştan sona izletip kaydı kendisi alıyor.
              if (_canRecord && !_replayMode)
                RecordingFrame.menuItem(),
              if (_canRecord && !_replayMode)
                PopupMenuItem(
                  value: 'record',
                  child: ListTile(
                    leading: const Icon(Icons.videocam_outlined),
                    title: Text(t('record.menu')),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        // Üst çubuk yokken (kayıt) üstteki boşluğu SafeArea veriyor.
        top: _recordingLocked && !_verticalRecording,
        bottom: !_verticalRecording,
        left: !_verticalRecording,
        right: !_verticalRecording,
        child: _verticalRecording || (_recordingLocked &&
                MediaQuery.orientationOf(context) == Orientation.portrait)
            ? RecordingFrame(
                header: _playerRow(scheme, top: true),
                board: _boardArea(
                  arrows: arrows, atLive: atLive, finished: finished,
                  cap: double.infinity,
                ),
                lowerPlayer: _playerRow(scheme, top: false),
                moves: _history,
                cursor: _cursor,
                blackFirst: _blackFirst,
                result: _resultText == null ? null : _resultSlot(scheme, compact: true),
              )
            : twoColumn
            ? _wideBody(
                scheme,
                arrows: arrows,
                atLive: atLive,
                finished: finished,
                cap: cap,
                // Boyut yalnızca masaüstünde seçiliyor; telefon ve
                // tablette pencere sabit olduğu için tahta sığanın
                // tamamı kadar.
                scale: Layout.isDesktop
                    ? Layout.boardScales[settings.boardSize]
                    : 1.0,
              )
            : _narrowBody(
                scheme,
                _boardArea(
                  arrows: arrows,
                  atLive: atLive,
                  finished: finished,
                  cap: cap,
                  expand: false,
                ),
              ),
      ),
    );

    // Kaydedilmemiş oyunda geri tuşu hamleleri sessizce siliyordu:
    // yirmi hamlelik bir oyun sistem geri jestiyle yok oluyordu.
    // "Onay pencereleri" ayarı kapalıysa sorulmadan çıkılıyor.
    return PopScope(
      canPop: !_recordingLocked &&
          (!_unsaved || !SettingsService.instance.askConfirmations),
      onPopInvokedWithResult: _onPopInvoked,
      // Kayıt sürerken ekran dokunuşlara kapalı: yanlışlıkla bir dokunuş
      // izlemeyi ve kaydı bozmasın (kullanıcının isteği).
      child: AbsorbPointer(absorbing: _recordingLocked, child: screen),
    );
  }



  Widget _warningBanner(ColorScheme scheme) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: scheme.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _warning!,
              style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () => setState(() => _warning = null),
          ),
        ],
      ),
    );
  }

  Widget _playerRow(ColorScheme scheme, {required bool top}) {
    // Üst sıra her zaman tahtanın uzak tarafındaki oyuncudur.
    final isWhiteSide = top ? _flipped : !_flipped;
    final side = isWhiteSide ? engine.Color.white : engine.Color.black;
    final toMove = _game.sideToMove == side;

    String name;
    if (widget.mode == GameMode.versusEngine) {
      name = side == widget.playerColor
          ? t('game.you')
          : _level.opponentLabel;
    } else {
      // PGN'de adlar varsa onlar yazılır; listede kartta sığmayan adlar
      // burada tam görünüyor. Yoksa rengin adı.
      final given =
          side == engine.Color.white ? widget.whiteName : widget.blackName;
      name = (given != null && given.trim().isNotEmpty)
          ? given.trim()
          : (side == engine.Color.white
              ? t('common.white')
              : t('common.black'));
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        // Açıkça ortalı: yuvarlak, ad ve alınan taşlar aynı eksende.
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Sıranın kimde olduğunu **bu yuvarlak** söylüyor: sırası gelen
          // tarafınki vurgu rengiyle halkalanıyor.
          //
          // Eskiden sırayı adın rengi söylüyordu (koyu/soluk) ve bu,
          // adlardan biri kalınmış gibi okunuyordu. Adlar artık birbirinin
          // tıpatıp aynısı.
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: side == engine.Color.white
                  ? const Color(0xFFF2EEE7)
                  : const Color(0xFF3B3630),
              border: Border.all(
                color: toMove ? scheme.primary : scheme.outlineVariant,
                width: toMove ? 2.5 : 1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Önce ad yerleşiyor, alınan taşlar şeridi kalan yere sığıyor.
          //
          // Eskiden ad `Flexible`, şerit `Expanded` idi; ikisi de flex 1
          // olduğu için ad satırın en fazla yarısını alabiliyordu. Listede
          // tamamı görünen ad, 1536 piksellik pencerede bile oyun
          // ekranına girince üç noktaya düşüyordu. Şerit yer yetmezse
          // zaten kendini küçültüyor (bkz. [CapturedPieces]).
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final base = DefaultTextStyle.of(context).style.merge(
                      TextStyle(
                        // İki ad da aynı: ne kalınlık ne renk değişiyor.
                        // Sırayı soldaki yuvarlağın halkası söylüyor.
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                        // Satır kutusu harflere otursun: yanındaki
                        // yuvarlak, inişli harflerin bıraktığı boşluk
                        // yüzünden yazıya göre aşağıda duruyor gibi
                        // görünüyordu.
                        height: 1.1,
                      ),
                    );
                final fit = Layout.fitPlayerName(
                  name,
                  base,
                  constraints.maxWidth -
                      _nameStripGap -
                      Layout.minCapturedStripWidth,
                  MediaQuery.textScalerOf(context),
                );
                return Row(
                  children: [
                    SizedBox(
                      width: fit.width,
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: base.copyWith(fontSize: fit.fontSize),
                      ),
                    ),
                    const SizedBox(width: _nameStripGap),
                    Expanded(
                      child:
                          _hidden ? const SizedBox.shrink() : CapturedPieces(side: side, game: _game, size: 16),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Oyuncu adıyla alınan taşlar şeridi arasındaki boşluk.
  static const double _nameStripGap = 12;

  /// Tahta ve çevresindeki boşluk; kalan alana sığan en büyük kare.
  /// [expand]: tahta kalan bütün yeri alıp ortasına yerleşiyor (geniş
  /// yerleşim; orada grubun boyu zaten tahtaya göre). `false`: yalnızca
  /// tahtanın kendisi; yeri çağıran ayırıyor (dar yerleşim, [_narrowBody]).
  Widget _boardArea({
    required List<BoardArrow> arrows,
    required bool atLive,
    required bool finished,
    required double cap,
    bool expand = true,
  }) {
    final area = Padding(
      padding: _fullscreen ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = Layout.boardSide(
            constraints.maxWidth,
            constraints.maxHeight,
            cap,
          );
          return RepaintBoundary(
            key: _boardImageKey,
            child: SizedBox(
              width: side,
              height: side,
              child: ChessBoardWidget(
                hidePieces: _hidden,
                game: _game,
                flipped: _flipped,
                // Kayıtlı oyunda hamle oynamak oyunu değiştirmez;
                // deneme olarak çalışır.
                interactive:
                    (_replayMode || atLive || _freeBoard) && !finished,
                animateLastMove: _animateBoard,
                movableSide:
                    widget.mode == GameMode.versusEngine && !_engineStalled
                        ? widget.playerColor
                        : null,
                previewMove: _previewMove,
                lastMove: _explore.isNotEmpty
                    ? _explore.last.move
                    : (_cursor >= 0 ? _history[_cursor].move : null),
                onMove: _onBoardMove,
                arrows: arrows,
              ),
            ),
          );
        },
      ),
    );
    return expand ? Expanded(child: Center(child: area)) : area;
  }

  /// Telefon ve dar pencere: her şey alt alta.
  Widget _narrowBody(ColorScheme scheme, Widget board) {
    return ContentWidth(
      child: Column(
        children: [
          // Kayıt sürerken "Oyun 5 / 211" ve oklar videoda işe yaramıyor
          // (kullanıcının isteği; üst çubuk gibi).
          if (widget.sequence != null && !_recordingLocked)
            _sequenceBar(scheme),
          if (_warning != null) _warningBanner(scheme),
          // Adlar tahtaya yapışık; üçü tek blok olarak kalan yerin
          // ortasında (geniş yerleşimdeki gibi). Eskiden yalnızca tahta
          // ortalanıyordu ve artan boşluk adlarla tahtanın arasına
          // giriyordu: telefonda adlar tahtadan kopuk duruyordu, ekran
          // kaydında (üst çubuk ve telefonun çubukları yokken) aralık daha
          // da büyüyordu (kullanıcı, 24 Kasım 2026). Tahta yine sığdığı
          // kadar büyük: kalan yeri [Flexible] veriyor.
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _playerRow(scheme, top: true),
                Flexible(child: board),
                _playerRow(scheme, top: false),
              ],
            ),
          ),
          // Motor şeridi için sabit yükseklik: aç/kapa tahtayı kaydırmaz.
          SizedBox(
            height: _engineStripHeightFor(context, null),
            child: _blindfold && !_recordingLocked ? _peekButton() : _analysisOn ? _engineLine(scheme) : null,
          ),
          // Sonuç kartı ve deneme kartı aynı yerde (bkz. [_noticeSlot]).
          if (_resultText != null || _replayMode || _explore.isNotEmpty ||
              (_freeBoard && !_keepEngineLine))
            _noticeSlot(scheme),
          _controls(scheme),
        ],
      ),
    );
  }

  /// Tahtanın üstünde ve altında duran sabit yükseklikler: iki oyuncu
  /// satırı ve tahtanın kendi dikey boşluğu.
  ///
  /// Değer **gerçeğine yakın** olmalı, cömert değil. 10.0.4'te 88'di:
  /// tahta o zaman genişlikten sınırlandığı için fazla pay zararsızdı.
  /// Artık kenar bu paydan çıkarılarak hesaplanıyor, yani her fazla
  /// piksel doğrudan tahtadan gidiyor — 88 ile tahta 690 yerine 672'ye
  /// düşüyordu. `game_layout_test` ölçüyor.
  static const double _wideChromeHeight = 70;

  /// Tahtanın yatay boşluğu ([_boardArea] içindeki dolgu), iki yan.
  static const double _boardGutter = 16;

  /// Geniş pencere: solda tahta, sağda hamleler ve motor.
  ///
  /// Eskiden masaüstünde de telefon düzeni kullanılıyordu: tahta 520
  /// pikselde kalıyor, hamleler altta ince bir şeritte yan yana diziliyor
  /// ve pencerenin iki yanı boş duruyordu.
  Widget _wideBody(
    ColorScheme scheme, {
    required List<BoardArrow> arrows,
    required bool atLive,
    required bool finished,
    required double cap,
    required double scale,
  }) {
    // Tahta ve panel **tek bir grup**: ikisi birlikte ortalanıyor.
    //
    // Eskiden sol sütun kalan genişliğin tamamını alıyor, tahta da onun
    // ortasına oturuyordu. 1920 piksellik pencerede tahtayla panel
    // arasında ~470 piksel boşluk kalıyor, oyuncu satırları da tahtadan
    // çok daha geniş duruyordu (isim en solda, alınan taşlar tahtanın
    // epey sağında).
    //
    // Dikeyde de aynısı: `stretch` yüzünden panel gövdenin tamamını
    // kaplıyor, tahta ortada yüzüyordu. Panelin dibindeki gezinme
    // düğmeleri böylece pencerenin en altına iniyor, tahtadan uzaklaşıyordu.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Kenar **önce** hesaplanıyor; grubun eni ve boyu ona göre
        // kuruluyor. Doğrudan tavandan gidilseydi, tahta o tavana
        // ulaşamadığında (alçak pencerede yükseklik sınırlar) sol sütun
        // tahtadan geniş kalır ve kapatılan boşluk geri gelirdi.
        // Boşluk tahtanın oranı olduğu için kenar iki adımda
        // kesinleşiyor: önce boşluksuz hesap, sonra genişliğe sığdırma.
        final available =
            constraints.maxWidth - Layout.sidePanelWidth - _boardGutter;
        var side = Layout.boardSide(
              available,
              constraints.maxHeight -
                  _wideChromeHeight -
                  Layout.wideOuterMargin * 2,
              cap,
            ) *
            scale;
        final gap = Layout.panelGap(side);
        if (side > available - gap) {
          side = (available - gap).clamp(0.0, side);
        }
        final board = _boardArea(
          arrows: arrows,
          atLive: atLive,
          finished: finished,
          // Kenar kesinleşti; içeride bir daha sınırlanmasın.
          cap: side,
        );
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: side + _boardGutter + gap + Layout.sidePanelWidth,
              maxHeight: side + _wideChromeHeight,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      // Uyarı, deneme kartı ve sonuç afişi yan panelde:
                      // burada dursalardı grubun boyu değişken olurdu ve
                      // tahta onlar göründüğünde küçülürdü. Listeden
                      // açılan kayıtlı bir oyunda (sonuç afişi var)
                      // tahta 603 yerine 553 piksele iniyordu.
                      _playerRow(scheme, top: true),
                      board,
                      _playerRow(scheme, top: false),
                    ],
                  ),
                ),
                SizedBox(width: gap),
                SizedBox(
                  width: Layout.sidePanelWidth,
                  child: _sidePanel(scheme, side),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Sağ sütun: hamle listesi (dikey), motor satırı ve gezinme düğmeleri.
  Widget _sidePanel(ColorScheme scheme, double boardSide) {
    return Container(
      margin: const EdgeInsets.fromLTRB(4, 8, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Kayıt sürerken yok (bkz. dar yerleşim).
          if (widget.sequence != null && !_recordingLocked) ...[
            _sequenceBar(scheme),
            Divider(height: 1, color: scheme.outlineVariant),
          ],
          if (_warning != null) _warningBanner(scheme),
          if (_explore.isNotEmpty) _exploreCard(scheme),
          if (_resultText != null && _explore.isEmpty) _resultSlot(scheme),
          Expanded(child: _moveList(vertical: true)),
          Divider(height: 1, color: scheme.outlineVariant),
          SizedBox(
            height: _engineStripHeightFor(context, boardSide),
            child: _blindfold && !_recordingLocked ? _peekButton() : _analysisOn
                ? _engineLine(scheme, boardSide: boardSide)
                : null,
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          _navRow(scheme),
        ],
      ),
    );
  }

  /// Listeden açılan oyunda: listedeki sıra, önceki ve sonraki oyun.
  ///
  /// Açılış çalışma ekranının başlık satırıyla aynı düzen: yazı solda,
  /// yukarı / aşağı oklar sağda (listede bir üstteki ve bir alttaki oyun).
  /// Sağa / sola oklar hamleler için kullanılıyor.
  Widget _sequenceBar(ColorScheme scheme) {
    final sequence = widget.sequence!;
    // Tek oyunda sıra da ok da yok; satır yalnızca işaret düğmeleri için.
    final single = sequence.length < 2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 1, 6, 1),
      child: Row(
        children: [
          Expanded(
            child: Text(
              single
                  ? ''
                  : t('lists.gamePosition', {
                      'n': sequence.number ?? sequence.position,
                      'total': sequence.total ?? sequence.length,
                    }),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (sequence.onToggleRead != null)
            _markButton(
              sequence.read
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              sequence.read ? t('lists.markUnread') : t('lists.markRead'),
              sequence.read ? scheme.success : scheme.onSurfaceVariant,
              sequence.onToggleRead!,
            ),
          if (sequence.onToggleFavorite != null)
            _markButton(
              sequence.favorite
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              sequence.favorite
                  ? t('common.favoriteRemove')
                  : t('common.favoriteAdd'),
              sequence.favorite ? scheme.warning : scheme.onSurfaceVariant,
              sequence.onToggleFavorite!,
            ),
          if (!single) ...[
            if (sequence.onToggleRead != null ||
                sequence.onToggleFavorite != null)
              const SizedBox(width: 6),
            _sequenceButton(
              Icons.keyboard_arrow_up_rounded,
              t('lists.previousGame'),
              sequence.onPrevious,
            ),
            _sequenceButton(
              Icons.keyboard_arrow_down_rounded,
              t('lists.nextGame'),
              sequence.onNext,
            ),
          ],
        ],
      ),
    );
  }

  /// Sıra satırındaki "okundu" ve "favori" düğmeleri; liste kartındaki
  /// simgeler ve renklerle aynı.
  Widget _markButton(
    IconData icon,
    String tooltip,
    Color color,
    VoidCallback onPressed,
  ) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, color: color),
      iconSize: 21,
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 34),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
    );
  }

  Widget _sequenceButton(
    IconData icon,
    String tooltip,
    void Function(GameCarry carry)? step,
  ) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      iconSize: 24,
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 34),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: step == null ? null : () => _stepGame(step),
    );
  }

  Future<void> _editCopy() async {
    _stopAutoPlay();
    _cancelLine();
    final analyze = _analysisOn;
    if (analyze) _setAnalysis(false);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          startFen: _startFen,
          uciMoves: _lines.mainMoves,
          variations: _lines.variations,
          editFrom: (
            line: _lines.selected,
            cursor: _cursor,
            trial: _explore.map((e) => e.uci).toList(),
          ),
          initialResult: _results[_lines.lines.first],
          title: t('game.board'),
          whiteName: widget.whiteName,
          blackName: widget.blackName,
          pgnTags: _tags,
          startFlipped: _flipped,
          startWithAnalysis: analyze,
        ),
      ),
    );
    if (!mounted) return;
    _awake.keep();
    if (analyze) _setAnalysis(true);
  }

  Future<void> _chooseLine() async {
    _stopAutoPlay();
    _cancelLine();
    final first = engine.ChessGame.fromFen(_startFen).fullmoveNumber;
    final choice = await showModalBottomSheet<(int, String)>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: _lines.lines.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return ListTile(
                title: Text(t('game.variations'),
                    style: Theme.of(context).textTheme.titleMedium),
              );
            }
            final n = index - 1;
            final line = _lines.lines[n];
            final start = AnalysisLines.divergence(
                n == _lines.selected ? _lines.lines[n == 0 ? 1 : 0] : _history, line);
            final preview = <String>[];
            for (var i = start; i < line.length && i < start + 8; i++) {
              final ply = i + (_blackFirst ? 1 : 0);
              if (ply.isEven || i == start) {
                preview.add('${first + ply ~/ 2}${ply.isEven ? '.' : '...'}');
              }
              preview.add(line[i].san);
            }
            return ListTile(
              selected: n == _lines.selected,
              leading: Icon(n == _lines.selected
                  ? Icons.check_rounded : Icons.call_split_rounded),
              title: Text(n == 0 ? t('game.mainLine') : t('game.variation', {'n': n})),
              subtitle: Text(preview.join(' '), maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: !_freeBoard || n == 0 ? null : PopupMenuButton<String>(
                key: ValueKey('line-options-$n'),
                onSelected: (action) => Navigator.pop(context, (n, action)),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'promote', child: Text(t('game.promoteLine'))),
                  PopupMenuItem(value: 'delete', child: Text(t('game.deleteLine'))),
                ],
              ),
              onTap: () => Navigator.pop(context, (n, 'open')),
            );
          },
        ),
      ),
    );
    if (!mounted || choice == null) return;
    final (selected, action) = choice;
    if (action == 'promote') {
      setState(() {
        _lines.promote(selected);
        _savedToList = false;
      });
      unawaited(_remember());
      AppDialogs.snack(context, "${t('game.mainLine')} · ${t('game.variation', {'n': selected})}");
      return;
    }
    if (action == 'delete') {
      final confirm = await AppDialogs.confirm(context,
          title: t('game.deleteLine'),
          message: t('game.confirmDeleteLine'),
          confirmLabel: t('common.delete'),
          destructive: true);
      if (!mounted || !confirm) return;
      final removed = _lines.lines[selected];
      final switchBack = selected == _lines.selected;
      setState(() {
        _lines.removeVariation(selected);
        _results.remove(removed);
        _savedToList = false;
        if (switchBack) {
          _cursor = _history.length - 1;
          _game = _positionAt(_cursor);
          _animateBoard = false;
          _explore.clear();
          _resigned = false;
        }
      });
      if (switchBack) { _afterPositionChanged(); } else { unawaited(_remember()); }
      return;
    }
    if (selected == _lines.selected) return;
    setState(() {
      _beforeEngine=null;
      _lines.selected = selected;
      _cursor = _history.length - 1;
      _game = _positionAt(_cursor);
      _animateBoard = false;
      _explore.clear();
      _resigned = false;
    });
    _afterPositionChanged();
  }

  Future<void> _cutHere(int at) async {
    _stopAutoPlay();
    _cancelLine();
    final cut=_lines.previewCut(at);
    final move=_history[at].san;
    if(!await AppDialogs.confirm(context,title:t('game.cutHere',{'move':move}),
        message:t('game.cutCount',{'n':cut.moves,'v':cut.branches}),
        confirmLabel:t('common.delete'),destructive:true) || !mounted) {return;}
    setState((){
      for(final leaf in cut.leaves){ _results.remove(leaf); }
      _beforeEngine=null;
      _lines.cut(at);
      _cursor=at-1;
      _animateBoard=false;
      _savedToList=false;
      _resigned=false;
      _game=_positionAt(_cursor);
    });
    _afterPositionChanged();
  }

  Widget _moveList({required bool vertical}) {
    final moves = MoveList(
      key: ValueKey(_lines.selected),
      moves: _history,
      currentIndex: _cursor,
      onMoveTap: _userGoTo,
      onMoveLongPress: _freeBoard && !_recordingLocked ? _cutHere : null,
      blackFirst: _blackFirst,
      vertical: vertical,
    );
    final canReturn=_beforeEngine!=null && _lines.lines.contains(_beforeEngine!.path);
    if ((_lines.lines.length < 2 && !canReturn) || _recordingLocked) return moves;
    final button = IconButton(
      tooltip: t('game.variations'),
      onPressed: _chooseLine,
      icon: Badge.count(
        count: _lines.lines.length,
        child: const Icon(Icons.call_split_rounded),
      ),
    );
    return Flex(
      direction: vertical ? Axis.vertical : Axis.horizontal,
      children: [
        if (_lines.lines.length>1) button,
        if (canReturn) IconButton(
          tooltip:t('game.backToGame'),
          onPressed:_returnFromEngine,
          icon:const Icon(Icons.undo_rounded)),
        Expanded(child: moves)],
    );
  }

  /// Dar yerleşimde sonuç kartıyla deneme kartının ortak yeri.
  ///
  /// Yer hep sonuç kartının boyunda ve kayıtlı oyunda baştan ayrılı:
  /// eskiden deneme kartı (≈64 px) taş bırakılırken beliriyor, sonuç kartı
  /// (≈50 px) aynı anda kalkıyordu; adlar ve tahta 7–64 px kayıyor ya da
  /// kısa telefonda tahta küçülüyordu. Motor şeridi ve sonuç kartının yeri
  /// zaten ayrılıydı; kayan tek şey buydu.
  Widget _noticeSlot(ColorScheme scheme) {
    final exploring = _explore.isNotEmpty;
    return Stack(
      children: [
        Visibility(
          // Deneme sırasında tahtadaki konum oyunun sonucunu yansıtmaz.
          visible: !exploring && _resultText != null && !_resultHidden,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: _resultBanner(scheme),
        ),
        if (exploring)
          Positioned.fill(child: _exploreCard(scheme, compact: true)),
      ],
    );
  }

  /// Denenen hamleleri ve bunların kaydedilmediğini gösteren şerit.
  ///
  /// [compact]: dar yerleşimde sonuç kartının yerine oturuyor
  /// ([_noticeSlot]); boyu oradan geliyor, düğmeler küçük.
  Widget _exploreCard(ColorScheme scheme, {bool compact = false}) {
    final sanMoves = _explore.map((e) => e.san).join(' ');
    final moves = Text(
      sanMoves,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: scheme.onSecondaryContainer,
      ),
    );
    final hint = Text(
      t('game.exploreHint'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        color: scheme.onSecondaryContainer.withValues(alpha: 0.8),
      ),
    );
    final buttonStyle = compact
        ? IconButton.styleFrom(
            minimumSize: const Size(36, 32),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )
        : null;

    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 4 : 2),
      padding: compact
          ? const EdgeInsets.fromLTRB(12, 0, 4, 0)
          : const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.alt_route_rounded,
            size: 17,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Açıklama satırı yalnızca sığıyorsa (büyük yazı boyunda
                // kart taşmasın); hamleler her zaman.
                final scaler = MediaQuery.textScalerOf(context);
                final fits = !constraints.hasBoundedHeight ||
                    constraints.maxHeight >=
                        (scaler.scale(13.5) + scaler.scale(11)) * 1.3;
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Satır uzayınca en yeni hamleler görünsün: eskiden üç
                    // noktayla kesilen, son oynananlardı.
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      child: moves,
                    ),
                    if (fits) hint,
                  ],
                );
              },
            ),
          ),
          IconButton(
            style: buttonStyle,
            tooltip: t('game.undoExplore'),
            icon: const Icon(Icons.undo_rounded, size: 20),
            color: scheme.onSecondaryContainer,
            onPressed: _undoExplore,
          ),
          IconButton(
            style: buttonStyle,
            tooltip: t('game.backToGame'),
            icon: const Icon(Icons.close_rounded, size: 20),
            color: scheme.onSecondaryContainer,
            onPressed: _clearExplore,
          ),
        ],
      ),
    );
  }

  Future<void> _saveBoardImage() async {
    final result = await BoardImageService.saveBoardPng(
      _boardImageKey,
      fileName: 'chess-library-board.png',
    );
    if (!mounted) return;
    AppDialogs.snack(context, t('board.saveResult.$result'));
  }

  void _cancelLine() {
    _lineTimer?.cancel();
    _lineTimer = null;
    _lineMoves.clear();
  }

  void _scheduleLineStep() {
    _lineTimer?.cancel();
    final settings = SettingsService.instance;
    final delay = settings.moveDelay(
        _keepEngineLine ? _history[_cursor].san : _explore.last.san, settings.gameWatchSpeed.pace);
    _lineTimer = Timer(delay, _playLineStep);
  }

  void _playLineStep() {
    if (!mounted || !_analysisOn || !_canTryLine || _lineMoves.isEmpty) return;
    _lineTimer = null;
    if (ModalRoute.isCurrentOf(context) != true) return;
    final next = _lineMoves.removeFirst();
    if (_keepEngineLine) {
      _onBoardMove(next.move, fromLine:true);
    } else {
      _exploreMove(next.move, fromLine: true);
    }
    if (_lineMoves.isNotEmpty) _scheduleLineStep();
  }

  Future<void> _tryLine(SearchResult result) async {
    final moves = MoveEntry.fromUciList(result.pvUci, startFen: _game.fen);
    if (moves.isEmpty) return;
    final token = _analysisToken;
    final count = await chooseLineLength(context, _game, moves);
    if (!mounted ||
        count == null ||
        token != _analysisToken ||
        !_analysisOn ||
        !_canTryLine) {
      return;
    }
    _cancelLine();
    if (_keepEngineLine) _beforeEngine=(path:_history,cursor:_cursor);
    _lineMoves.addAll(moves.take(count));
    _playLineStep();
  }

  Widget _engineLine(ColorScheme scheme, {double? boardSide}) {
    final analysis = _analysis;
    final score = _evalScoreCp;
    // Yeni sonuç beklenirken yalnızca skor yazıyor: ana varyant ve
    // derinlik önceki konuma ait, onları göstermek yanlış olurdu.
    // Hiçbiri yoksa yazı yok; dışardaki sabit yükseklik tahtayı tutar.
    if (analysis == null && score == null) return const SizedBox.expand();
    final text =
        analysis == null ? _formatScoreCp(score!) : _describeAnalysis(analysis);

    final canTry = _canTryLine &&
        analysis != null &&
        analysis.pvUci.isNotEmpty &&
        _game.moveFromUci(analysis.pvUci.first) != null;
    final strip = Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          // Simge yazıyla birlikte büyüyor; eskiden 16 pikselde sabitti
          // ve yanındaki yazının yanında iyice küçük kalıyordu.
          Icon(
            Icons.memory_rounded,
            size: Layout.engineFontSize(boardSide) * 1.45,
            color: scheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              // Şerit sabit yükseklikli: sığmayan metin kırpılıyor,
              // taşmıyor.
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: Layout.engineFontSize(boardSide),
                height: 1.25,
              ),
            ),
          ),
          if (canTry) Icon(Icons.playlist_play_rounded, color: scheme.primary),
        ],
      ),
    );
    if (!canTry) return strip;
    return Tooltip(
      message: t('studio.line'),
      child: InkWell(
        key: const Key('try-engine-line'),
        onTap: () => _tryLine(analysis),
        child: strip,
      ),
    );
  }

  /// Motor şeridinin yüksekliği.
  ///
  /// Sabit, çünkü aç/kapa tahtayı kaydırmasın — ama puntodan türüyor:
  /// yazı tahtayla büyüyünce şeridin de büyümesi gerekiyor, yoksa iki
  /// satırlık metin taşardı. İçinde: iki satır metin, dikey dolgu (16)
  /// ve kenar boşluğu (4).
  ///
  /// [MediaQuery.textScalerOf] hesaba katılıyor: masaüstü ölçeği ve
  /// kullanıcının kendi yazı büyütmesi de yüksekliğe yansısın.
  double _engineStripHeightFor(BuildContext context, double? boardSide) {
    final font = Layout.engineFontSize(boardSide);
    final scaled = MediaQuery.textScalerOf(context).scale(font);
    return scaled * 1.25 * 2 + 14;
  }

  /// Beyaz bakisi; pozitifte acik +.
  String _formatScoreCp(int cp) {
    final body = (cp.abs() / 100).toStringAsFixed(2);
    if (cp > 0) return '+$body';
    if (cp < 0) return '-$body';
    return '0.00';
  }

  String _describeAnalysis(SearchResult analysis) {
    // Kimin mat ettiği yazıyla söyleniyor. Eskiden yalnızca mutlak
    // değer vardı (mat olurken de mat ederken de "Mat 3"), sonra işaretli
    // sayıya çevrildi ("Mat -3") — ikisi de okunaksızdı.
    final mate = analysis.mateIn;
    final String evaluation;
    if (mate != null) {
      evaluation = GameScreen.mateText(mate, _game.sideToMove);
    } else {
      // Mat yoksa santipiyon skoru. Bu hesap eskiden mat **olmadığında
      // da** çalışıyordu ve `mateIn` null iken sıra beyazdayken null
      // denetimi patlıyordu: analiz açılan her konumda ekran kırmızıya
      // düşüyordu.
      evaluation = _formatScoreCp(_evalScoreCp ?? analysis.scoreCp);
    }

    // Ana varyantı SAN'a çevir.
    final position = _game.copy();
    final sanMoves = <String>[];
    for (final uci in analysis.pvUci.take(6)) {
      final move = position.moveFromUci(uci);
      if (move == null) break;
      sanMoves.add(position.sanFor(move));
      position.makeMove(move);
    }

    return '$evaluation  ·  ${sanMoves.isEmpty ? "—" : sanMoves.join(" ")}';
  }

  /// "Sonucu oyunun sonunda göster" açıkken kayıtlı oyunda sonuç kartı
  /// son hamleye kadar gizli: ekran kaydıyla paylaşılan oyunda sonuç
  /// baştan belli olmasın.
  bool get _resultHidden =>
      SettingsService.instance.resultAtEnd &&
      (_recordingLocked ? !_recordingFinished :
          _replayMode && _cursor < _history.length - 1);

  /// Sonuç kartı; gizliyken de yeri ayrılı, son hamlede kart çıkınca tahta
  /// kaymasın (videoda tam sonuç anında sıçrardı).
  Widget _resultSlot(ColorScheme scheme, {bool compact = false}) => Visibility(
        visible: !_resultHidden,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: _resultBanner(scheme, compact: compact),
      );

  Widget _resultBanner(ColorScheme scheme, {bool compact = false}) {
    // Sonuç yokken yalnızca yer tutuyor ([_noticeSlot], görünmez).
    final result = _resultText ?? '*';
    final label = switch (result) {
      '1-0' => t('game.whiteWon'),
      '0-1' => t('game.blackWon'),
      '1/2-1/2' => t('game.drawn'),
      _ => result,
    };
    final color = switch (result) {
      '1-0' => scheme.success,
      '0-1' => scheme.error,
      _ => scheme.drawColor,
    };

    if (compact) {
      return Container(
        width: 328,
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: color.withValues(alpha: .18),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('$label  ($result)',
            style: TextStyle(
              color: Color.lerp(color, scheme.onSurface, .42),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            )),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: EdgeInsets.symmetric(vertical: _replayMode ? 7 : 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _resigned
                ? '$label · ${t('game.resigned')}  ($result)'
                : '$label  ($result)',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          // Motora karşı oyun bitince sıradaki iki iş burada: eskiden
          // ikisi de ⋮ menüsündeydi (yeni oyun: "Yeniden başlat" + onay).
          if (widget.mode == GameMode.versusEngine && _resultText != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton.icon(
                    // Kaydedilmiş oyunda sorulacak bir şey yok.
                    onPressed: () => _restart(skipConfirm: _savedToList),
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: Text(t('game.newGame')),
                  ),
                  TextButton.icon(
                    onPressed: _savedToList ? null : _saveGame,
                    icon: Icon(
                      _savedToList
                          ? Icons.check_rounded
                          : Icons.bookmark_add_outlined,
                      size: 18,
                    ),
                    label: Text(t(_savedToList
                        ? 'game.savedToList'
                        : 'game.saveToList')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _controls(ColorScheme scheme) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          SizedBox(height: 52, child: _moveList(vertical: false)),
          Divider(height: 1, color: scheme.outlineVariant),
          _navRow(scheme),
        ],
      ),
    );
  }

  /// Gezinme düğmeleri; iki yerleşim de aynı satırı kullanıyor.
  Widget _navRow(ColorScheme scheme) {
    final atEnd = _cursor >= _history.length - 1;
    return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (widget.mode == GameMode.versusEngine)
                  _navButton(
                    Icons.undo_rounded,
                    // Motor düşünürken geri almak iki aramayı
                    // çakıştırıyordu.
                    _history.isEmpty || _thinking ? null : _takeBack,
                    t('game.takeBack'),
                  )
                else
                  _navButton(
                    Icons.first_page_rounded,
                    _cursor >= 0 ? () => _userGoTo(-1) : null,
                    t('game.toStart'),
                  ),
                _navButton(
                  Icons.chevron_left_rounded,
                  _cursor >= 0 ? () => _userGoTo(_cursor - 1) : null,
                  t('common.previous'),
                ),
                // İzle / duraklat; sonda "Baştan izle". Motora karşı
                // oyunda yok: orada hamleleri oynayan sensin.
                if (widget.mode != GameMode.versusEngine)
                  _navButton(
                    _autoPlaying
                        ? Icons.pause_rounded
                        : (atEnd
                            ? Icons.replay_rounded
                            : Icons.play_arrow_rounded),
                    _history.isEmpty ? null : _toggleAutoPlay,
                    _autoPlaying
                        ? t('common.pause')
                        : (atEnd
                            ? t('common.watchAgain')
                            : t('common.play')),
                  ),
                _navButton(
                  Icons.chevron_right_rounded,
                  _cursor < _history.length - 1
                      ? () => _userGoTo(_cursor + 1)
                      : null,
                  t('game.forward'),
                ),
                // Oyunun sonunda sönük duran "sona git" yerine sıradaki
                // oyun: eskiden tek yol üstteki küçük oktu. Kayıt sürerken
                // değişmiyor (videonun son saniyelerinde düğme oynamasın).
                if (atEnd &&
                    !_recordingLocked &&
                    widget.sequence?.onNext != null)
                  IconButton.filledTonal(
                    key: const ValueKey('nextGameAtEnd'),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    iconSize: 26,
                    tooltip: t('lists.nextGame'),
                    onPressed: () => _stepGame(widget.sequence!.onNext),
                  )
                else
                  _navButton(
                    Icons.last_page_rounded,
                    _cursor < _history.length - 1
                        ? () => _userGoTo(_history.length - 1)
                        : null,
                    t('game.toEnd'),
                  ),
                // İzleme hızı; yalnızca izlenebilen oyunda.
                if (widget.mode != GameMode.versusEngine)
                  WatchSpeedButton(
                    value: SettingsService.instance.gameWatchSpeed,
                    onSelected: _setWatchSpeed,
                    iconSize: 26,
                  ),
              ],
            ),
    );
  }

  Widget _navButton(IconData icon, VoidCallback? onPressed, String tooltip) {
    return IconButton(
      icon: Icon(icon),
      iconSize: 26,
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}
