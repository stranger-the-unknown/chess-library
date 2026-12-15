import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../services/settings_service.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import 'active_pieces.dart';
import 'piece_widget.dart';
import 'cursors.dart';
import 'board_background.dart';
import 'cinematic_board.dart';
import 'castle_motion.dart';
import 'army_sheet.dart';

/// Tahtaya çizilen ok (motor ipucu, çözüm gösterimi).
class BoardArrow {
  final engine.Position from;
  final engine.Position to;
  final Color color;

  /// Makinenin önerdiği ok mu?
  ///
  /// Kullanıcının sağ tıkla çizdiği ok kasıtlı ve kalıcı bir nottur;
  /// motorun oku her hamlede kendiliğinden değişen geçici bir öneridir.
  /// İkisi aynı renkte olduğu için ayrım kalınlık ve saydamlıkta:
  /// öneri daha ince ve daha sönük çiziliyor.
  final bool faint;

  const BoardArrow(this.from, this.to, this.color, {this.faint = false});
}

/// Etkileşimli satranç tahtası.
///
/// Tahta oyunu **değiştirmez**; seçilen hamleyi [onMove] ile üst widget'a
/// bildirir. Pozisyonun tek bir sahibi olması, PGN gezinme / geri alma /
/// motorla oynama gibi akışlarda tutarsızlığı önler.
class ChessBoardWidget extends StatefulWidget {
  final engine.ChessGame game;

  /// Tahta siyahın bakış açısıyla mı gösterilsin?
  final bool flipped;

  /// Kullanıcı hamle yapabilir mi?
  final bool interactive;

  /// Yalnızca bu renk oynatılabilir (motora karşı oyun, bulmaca).
  final engine.Color? movableSide;

  /// Vurgulanacak son hamle.
  final engine.ChessMove? lastMove;

  /// During automatic playback only the highlights change before a duel.
  /// The board, animation and sound still refer to the last committed move.
  final engine.ChessMove? previewMove;

  /// Kullanıcı geçerli bir hamle seçtiğinde çağrılır.
  final void Function(engine.ChessMove move)? onMove;

  /// Tahtaya çizilecek oklar.
  final List<BoardArrow> arrows;

  /// Ek kare renklendirmeleri (bulmaca geri bildirimi vb.).
  final Map<int, Color> squareTints;

  /// Son hamle canlandırılsın mı?
  ///
  /// Hamle listesinde **geri** giderken taşın ileri doğru kaymasını
  /// izlemek kafa karıştırıcı: konum geriye gidiyor ama animasyon
  /// hamleyi oynuyormuş gibi duruyor. Geri gidişte ve uzağa atlarken
  /// kapatılıyor.
  final bool animateLastMove;

  /// Blindfold practice hides occupancy as well as engine and legality hints.
  final bool hidePieces;

  const ChessBoardWidget({
    super.key,
    required this.game,
    this.flipped = false,
    this.interactive = true,
    this.movableSide,
    this.lastMove,
    this.previewMove,
    this.onMove,
    this.arrows = const [],
    this.squareTints = const {},
    this.hidePieces = false,
    this.animateLastMove = true,
  });

  @override
  State<ChessBoardWidget> createState() => _ChessBoardWidgetState();
}

class _ChessBoardWidgetState extends State<ChessBoardWidget>
    with SingleTickerProviderStateMixin {
  engine.Position? _selected;
  List<engine.ChessMove> _legalFromSelected = const [];

  /// Sağ tıkla işaretlenen kareler (kare dizini).
  final Set<int> _marked = {};

  /// Sağ tuşla sürüklenerek çizilen oklar.
  final List<(engine.Position, engine.Position)> _userArrows = [];

  /// Sürüklenmekte olan işaretin başlangıcı ve o anki ucu.
  engine.Position? _markFrom;
  engine.Position? _markTo;

  // Sürükleme durumu
  engine.Position? _dragFrom;
  Offset? _dragPosition;
  bool _touchDrag = false;

  // Hamle animasyonu
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 170),
  );
  engine.ChessMove? _animatingMove;
  CastleMotion? get _castle => CastleMotion.resolve(widget.game, _animatingMove);

  /// Parmağın/farenin bıraktığı son yer.
  ///
  /// Sürükleme başlamasa da tutuluyor: seçili bir taş varken hedef
  /// kareye azıcık kayarak dokunmak `onPan` tanıyıcısını kazandırıyor,
  /// `onTapUp` hiç gelmiyordu ve hamle sessizce kayboluyordu.
  Offset? _lastPointer;

  /// Terfi penceresi açık mı?
  ///
  /// Açıkken ikinci bir dokunuş ikinci bir pencere açıyor ve iki hamle
  /// birden bildirilebiliyordu.
  bool _askingPromotion = false;

  /// Hangi animasyonun sürdüğünü ayırt eden sayaç.
  ///
  /// `forward` yeniden çağrılınca önceki `TickerFuture` **iptal** oluyor
  /// ve `whenComplete` iptalde de çalışıyordu: eski animasyonun bitiş
  /// işi yeni animasyonun durumunu siliyor, hızlı ileri sarmada taş
  /// uçarken kayboluyordu.
  int _animationRun = 0;
  engine.Piece? _animatingPiece;
  ({engine.Piece piece, engine.Position square})? _capture;
  engine.Piece? _attacker;
  bool _duel = false;
  bool _impactPending = false;

  // Follow the actual animation clock. Undo, fast navigation and leaving
  // the board must not leave a delayed impact behind.
  void _onDuelFrame() {
    if (!_impactPending || _animation.value < Encounter.contact) return;
    _impactPending = false;
    if (widget.hidePieces) return;
    // Inspect the resulting position: the checking piece can be behind
    // the attacker (discovered check), including on en passant.
    final check = widget.game.isCheck;
    if (check && widget.game.isCheckmate) return;
    SoundService.instance.playDuelImpact(isCheck: check);
  }

  late List<engine.Piece?> _previousBoard;

  @override
  void initState() {
    super.initState();
    _animation.addListener(_onDuelFrame);
    _previousBoard = List.of(widget.game.board);
  }

  @override
  void didUpdateWidget(covariant ChessBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = _previousBoard;
    _previousBoard = List.of(widget.game.board);

    if (!identical(oldWidget.game, widget.game) ||
        oldWidget.hidePieces != widget.hidePieces ||
        oldWidget.flipped != widget.flipped) {
      _selected = null;
      _legalFromSelected = const [];
      // Sürükleme yarıda kalmışsa taş parmağın altında asılı kalıyordu.
      _dragFrom = null;
      _dragPosition = null;
    }
    if (!widget.interactive) {
      _dragFrom = null;
      _dragPosition = null;
      // Seçim de kalkıyor: bulmacada bir taş seçiliyken "Çözüm"e basınca
      // seçili kare ve hamle noktaları oynayan çözümün üstünde kalıyordu.
      _selected = null;
      _legalFromSelected = const [];
    }

    final previous = oldWidget.lastMove;
    final current = widget.lastMove;
    if (!widget.hidePieces &&
        widget.animateLastMove &&
        SettingsService.instance.animateMoves &&
        current != null &&
        current.uci != previous?.uci) {
      final piece = widget.game.pieceAt(current.to);
      if (piece != null) {
        final run = ++_animationRun;
        final settings = SettingsService.instance;
        _attacker = before[current.from.index] ?? piece;
        // The victim of en passant stays on its original rank until contact.
        var square = current.to;
        if (_attacker!.type == engine.PieceType.pawn &&
            current.to.col != current.from.col &&
            before[current.to.index] == null) {
          square = engine.Position(current.from.row, current.to.col);
        }
        final victim = before[square.index];
        _capture = victim != null && victim.color != piece.color
            ? (piece: victim, square: square)
            : null;
        _duel = settings.playDuels && _capture != null;
        _impactPending = _duel && settings.soundEnabled;
        _animation.duration = _duel
            ? SettingsService.duelTime
            : !settings.cinematic && CastleMotion.resolve(widget.game, current) != null
                ? const Duration(milliseconds: 320)
                : settings.moveTime;
        _animatingMove = current;
        _animatingPiece = piece;
        _animation.forward(from: 0).whenComplete(() {
          // İptal edilen animasyon da buraya düşüyor; yalnızca en son
          // başlatılan kendi izini silebilir.
          if (!mounted || run != _animationRun) return;
          setState(() {
            _animatingMove = null;
            _animatingPiece = null;
          });
        });
      }
    } else if (current?.uci != previous?.uci && _animatingMove != null) {
      // Geri giderken (animasyon kapalı) süren animasyon duruyor: eski
      // hamlenin uçan taşı yeni konumda başka bir taşı gizleyebiliyordu.
      _animationRun++;
      _impactPending = false;
      _animation.stop();
      _animatingMove = null;
      _animatingPiece = null;
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Yerleşim yardımcıları
  // -------------------------------------------------------------------------

  Offset _offsetFor(engine.Position position, double square) {
    final row = widget.flipped ? 7 - position.row : position.row;
    final col = widget.flipped ? 7 - position.col : position.col;
    return Offset(col * square, row * square);
  }

  engine.Position? _positionAt(Offset local, double square,
      {bool pickPiece = false}) {
    if (square <= 0 ||
        (_duel &&
            _animation.isAnimating &&
            SettingsService.instance.cinematic &&
            !widget.hidePieces)) {
      return null;
    }
    final settings = SettingsService.instance;
    final camera = BoardCamera(square * 8, settings.boardAngle);
    final point = settings.cinematic ? camera.unproject(local) : local;
    final col = (point.dx / square).floor();
    final row = (point.dy / square).floor();
    if (col < 0 || col > 7) return null;
    engine.Position at(int r) => widget.flipped
        ? engine.Position(7 - r, 7 - col)
        : engine.Position(r, col);
    final direct = row < 0 || row > 7 ? null : at(row);

    // A head can extend into the rank behind its base. Never redirect a
    // legal destination, a direct selection, a mark or a blindfold tap.
    if (!pickPiece || !settings.cinematic || widget.hidePieces ||
        row < -1 || row >= 7 ||
        (direct != null && (_isOwnPiece(direct) ||
            _legalFromSelected.any((m) => m.to == direct)))) {
      return direct;
    }
    final near = at(row + 1);
    final piece = widget.game.pieceAt(near);
    if (piece == null || (!_isOwnPiece(near) &&
        !_legalFromSelected.any((m) => m.to == near))) {
      return direct;
    }
    final origin = Offset(col + .5, row + 1 + (settings.soldiers ? .77 : .62)) * square;
    final delta = (local - camera.project(origin)) / (square * camera.scale(origin.dy));
    final height = switch (piece.type) {
      engine.PieceType.pawn => .82,
      engine.PieceType.rook => .81,
      _ => .99,
    };
    return delta.dx.abs() <= .29 && -delta.dy <= height ? near : direct;
  }

  bool get _canPlay =>
      widget.interactive &&
      widget.onMove != null &&
      (widget.movableSide == null ||
          widget.movableSide == widget.game.sideToMove);

  bool _isOwnPiece(engine.Position position) {
    final piece = widget.game.pieceAt(position);
    return piece != null && piece.color == widget.game.sideToMove;
  }

  void _select(engine.Position position) {
    setState(() {
      _selected = position;
      _legalFromSelected = widget.game.legalMovesFrom(position);
    });
  }

  void _clearSelection() {
    setState(() {
      _selected = null;
      _legalFromSelected = const [];
    });
  }

  // -------------------------------------------------------------------------
  // Etkileşim
  // -------------------------------------------------------------------------

  Future<void> _tryMoveTo(engine.Position target) async {
    final from = _selected;
    if (from == null) return;

    final candidates = _legalFromSelected.where((m) => m.to == target).toList();
    if (candidates.isEmpty) {
      if (!widget.hidePieces && _isOwnPiece(target)) {
        // Başka bir kendi taşına geçiş; kural dışı bir deneme değil.
        _select(target);
      } else {
        // Boş ya da rakip bir kareye kural dışı hamle denemesi.
        SoundService.instance.playIllegalMove(inCheck: widget.game.isCheck);
        _clearSelection();
      }
      return;
    }

    engine.ChessMove move = candidates.first;
    if (candidates.length > 1 && candidates.any((m) => m.promotion != null)) {
      if (_askingPromotion) return;
      _askingPromotion = true;
      final piece = widget.game.pieceAt(from);
      final chosen = await _askPromotion(piece!.color, candidates);
      _askingPromotion = false;
      // Diyalog açıkken ekran kapatılmış olabilir; aşağıdaki iki yol da
      // setState çağırıyor.
      if (!mounted) return;
      if (chosen == null) {
        _clearSelection();
        return;
      }
      move = chosen;
    }

    _clearSelection();
    widget.onMove?.call(move);
  }

  void _onTapUp(TapUpDetails details, double square) {
    // Sol tık tahtayı temizler: işaretler geçicidir, bir sonraki
    // hamleye kadar bile durmaları gerekmez.
    _clearMarks();
    if (!_canPlay) return;
    final position = _positionAt(details.localPosition, square, pickPiece: true);
    if (position == null) return;

    if (widget.hidePieces && _selected == null) {
      // Even an empty square can be selected. Do not leak occupancy or
      // legal destinations before a complete move is attempted.
      _select(position);
      return;
    }
    if (_selected == null) {
      // Seçim yokken herhangi bir kareye dokunmak bir hamle denemesi
      // değildir; uyarı sesi çalmaz.
      if (_isOwnPiece(position)) _select(position);
      return;
    }
    if (position == _selected) {
      _clearSelection();
      return;
    }
    _tryMoveTo(position);
  }

  // -------------------------------------------------------------- işaretler

  /// Sağ tuşla basıldı: işaretin başlangıcı belirlenir.
  void _onMarkStart(Offset local, double square) {
    final position = _positionAt(local, square);
    if (position == null) return;
    setState(() {
      _markFrom = position;
      _markTo = position;
    });
  }

  /// Sağ tuş basılıyken sürüklendi: okun ucu izlenir.
  void _onMarkUpdate(Offset local, double square) {
    if (_markFrom == null) return;
    final position = _positionAt(local, square);
    if (position == _markTo) return;
    setState(() => _markTo = position);
  }

  /// Sağ tuş bırakıldı.
  ///
  /// Aynı karede bırakıldıysa kare işareti açılıp kapanır; başka bir
  /// karede bırakıldıysa aradaki ok eklenir ya da varsa kaldırılır.
  void _onMarkEnd() {
    final from = _markFrom;
    final to = _markTo;
    setState(() {
      _markFrom = null;
      _markTo = null;
      if (from == null) return;
      // Tahtanın dışında bırakmak iptaldir. Eskiden `to` boş olduğu için
      // başlangıç karesi işaretleniyordu: yarım kalan bir ok istenmeyen
      // bir kare işareti bırakıyordu.
      if (to == null) return;
      if (to == from) {
        final index = from.index;
        if (!_marked.remove(index)) _marked.add(index);
        return;
      }
      final existing = _userArrows.indexWhere(
        (arrow) => arrow.$1 == from && arrow.$2 == to,
      );
      if (existing == -1) {
        _userArrows.add((from, to));
      } else {
        _userArrows.removeAt(existing);
      }
    });
  }

  /// Bütün işaretleri siler.
  void _clearMarks() {
    if (_marked.isEmpty && _userArrows.isEmpty) return;
    setState(() {
      _marked.clear();
      _userArrows.clear();
    });
  }

  void _onPanStart(DragStartDetails details, double square) {
    _lastPointer = details.localPosition;
    if (!_canPlay) return;
    final position = _positionAt(details.localPosition, square, pickPiece: true);
    if (position == null || (!widget.hidePieces && !_isOwnPiece(position))) {
      return;
    }
    setState(() {
      _touchDrag = details.kind == PointerDeviceKind.touch;
      _dragFrom = position;
      _dragPosition = details.localPosition;
      _selected = position;
      _legalFromSelected = widget.game.legalMovesFrom(position);
    });
  }

  /// Sürükleme yarıda kesildi (izin penceresi, gelen arama, ikinci
  /// parmak). Eskiden yalnızca `onPanEnd` temizliyordu: taş karesinden
  /// eksik, büyütülmüş kopyası parmağın son yerinde asılı kalıyordu.
  void _onPanCancel() {
    _lastPointer = null;
    if (_dragFrom == null && _dragPosition == null) return;
    setState(() {
      _dragFrom = null;
      _dragPosition = null;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    _lastPointer = details.localPosition;
    if (_dragFrom == null) return;
    setState(() => _dragPosition = details.localPosition);
  }

  void _onPanEnd(double square) {
    final from = _dragFrom;
    final at = _dragPosition ?? _lastPointer;
    final pointer = _lastPointer;
    _lastPointer = null;
    setState(() {
      _dragFrom = null;
      _dragPosition = null;
    });

    if (from == null) {
      // Sürükleme hiç başlamadı (hedef karede kendi taşın yok). Seçili
      // bir taş varsa bu bir hamle dokunuşudur: parmak birkaç piksel
      // kaydığı için tanıyıcı `onTapUp` yerine burayı çağırıyor.
      if (!_canPlay || _selected == null || pointer == null) return;
      final target = _positionAt(pointer, square);
      if (target == null || target == _selected) return;
      _tryMoveTo(target);
      return;
    }
    if (at == null) return;
    final target = _positionAt(at, square);
    if (target == null || target == from) {
      // Kısa sürükleme: seçim açık kalsın, kullanıcı hedefe dokunabilsin.
      return;
    }
    _tryMoveTo(target);
  }

  Future<engine.ChessMove?> _askPromotion(
    engine.Color color,
    List<engine.ChessMove> candidates,
  ) {
    final scheme = Theme.of(context).colorScheme;
    const names = {
      engine.PieceType.queen: 'game.queen',
      engine.PieceType.rook: 'game.rook',
      engine.PieceType.bishop: 'game.bishop',
      engine.PieceType.knight: 'game.knight',
    };

    Widget choice(BuildContext dialog, PieceIcon icon, engine.PieceType type,
        double width) {
      final radius = BorderRadius.circular(12);
      return SizedBox(
        width: width,
        child: Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: radius,
          child: InkWell(
            mouseCursor: kClickable,
            borderRadius: radius,
            onTap: () => Navigator.pop(
              dialog,
              candidates.firstWhere((m) => m.promotion == type),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon(engine.Piece(type, color), (width - 8).clamp(40.0, 60.0).toDouble()),
                  Text(t(names[type]!),
                      style: Theme.of(context).textTheme.labelMedium),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return showDialog<engine.ChessMove>(
      context: context,
      builder: (dialog) {
        const gap = 6.0;
        // Allow for dialog insets (2 × 12) and content padding (2 × 10).
        final available = MediaQuery.sizeOf(dialog).width - 44;
        final columns = available >= 250 &&
                MediaQuery.textScalerOf(dialog).scale(12) <= 16
            ? 4
            : 2;
        final width = (available.clamp(0.0, 298.0) - (columns - 1) * gap) / columns;
        return AlertDialog(
          title: Text(t('game.promotion')),
          insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
          contentPadding: const EdgeInsets.fromLTRB(10, 16, 10, 20),
          scrollable: true,
          content: SizedBox(
            width: 298,
            child: ActivePieces(
              builder: (icon) => Wrap(
                alignment: WrapAlignment.center,
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final type in names.keys)
                    if (candidates.any((m) => m.promotion == type))
                      choice(dialog, icon, type, width),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------------------
  // Çizim
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsService.instance,
      builder: (context, _) => _buildBoard(context),
    );
  }

  Widget _buildBoard(BuildContext context) {
    final settings = SettingsService.instance;
    final scheme = Theme.of(context).colorScheme;

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest.shortestSide;
          final square = size / 8;

          return ArmySheet(
            army: settings.cinematic && settings.soldiers && !widget.hidePieces
                ? settings.army
                : null,
            loading: () => _scene(settings, size, square, scheme, null, loading: true),
            builder: (frames) => _interactiveBoard(settings, size, square, scheme, frames),
          );
        },
      ),
    );
  }

  Widget _interactiveBoard(SettingsService settings, double size, double square,
      ColorScheme scheme, ArmyFrames? frames) {
    return MouseRegion(
      // Masaüstünde tahta oynanabilir olduğunda imleç el şeklini alır.
      cursor: _canPlay ? SystemMouseCursors.click : MouseCursor.defer,
      // Sağ tuş ayrı bir katmanda dinlenir: hamle tanıyıcıları
      // yalnızca sol tuşu kabul ettiği için ikisi çakışmaz ve
      // işaretleme tahta oynanamaz durumdayken de çalışır.
      child: Listener(
        onPointerDown: (event) {
          if (event.buttons & kSecondaryButton == 0) return;
          _onMarkStart(event.localPosition, square);
        },
        onPointerMove: (event) {
          if (event.buttons & kSecondaryButton == 0) return;
          _onMarkUpdate(event.localPosition, square);
        },
        onPointerUp: (_) => _onMarkEnd(),
        onPointerCancel: (_) => _onMarkEnd(),
        child: GestureDetector(
          dragStartBehavior: settings.cinematic
              ? DragStartBehavior.down
              : DragStartBehavior.start,
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _onTapUp(details, square),
          onPanStart: (details) => _onPanStart(details, square),
          onPanUpdate: _onPanUpdate,
          onPanEnd: (_) => _onPanEnd(square),
          onPanCancel: _onPanCancel,
          child: SizedBox(
            width: size,
            height: size,
            child: _scene(settings, size, square, scheme, frames),
          ),
        ),
      ),
    );
  }

  Widget _scene(SettingsService settings, double size, double square,
      ColorScheme scheme, ArmyFrames? frames, {bool loading = false}) {
    final depth = settings.cinematic;
    final camera = BoardCamera(size, settings.boardAngle);
    final hover = settings.highlightTarget && _dragFrom != null && _dragPosition != null
        ? _positionAt(_dragPosition!, square)
        : null;
    final visible = !widget.hidePieces && !loading;
    final surface =
        Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
      _buildBoardBackground(settings, size),
      if (depth)
        const DecoratedBox(
            decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0x48FFEBC1),
                Color(0x06000000),
                Color(0x36101D33)
              ]),
        )),
      ..._buildHighlights(square, scheme),
      if (settings.showCoordinates && !depth)
        _buildCoordinates(square, scheme, settings),
      if (visible && !depth) ..._buildPieces(square),
    ]);
    final overlays =
        Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
      if (hover != null && hover != _dragFrom)
        Positioned.fromRect(
          rect: (_offsetFor(hover, square) & Size.square(square)).deflate(1),
          child: DecoratedBox(
            key: const Key('drag-target'),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black87, width: 1.3),
            ),
            child: Padding(
              padding: const EdgeInsets.all(1.3),
              child: DecoratedBox(decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2.3),
              )),
            ),
          ),
        ),
      if (visible && settings.showLegalMoves) ..._buildLegalHints(square),
      if (visible && widget.arrows.isNotEmpty)
        CustomPaint(
            painter:
                _ArrowPainter(arrows: widget.arrows, flipped: widget.flipped)),
      if (!depth && visible && _animatingMove != null) ...[
        if (_castle case final castle? when !castle.inFront(widget.flipped))
          _buildAnimatedPiece(square, rook: castle),
        _buildAnimatedPiece(square),
        if (_castle case final castle? when castle.inFront(widget.flipped))
          _buildAnimatedPiece(square, rook: castle),
      ],
      if (!depth && visible && _dragFrom != null && _dragPosition != null)
        _buildDraggedPiece(square),
      if (_marked.isNotEmpty || _userArrows.isNotEmpty || _markFrom != null)
        CustomPaint(
            painter: _MarkPainter(
          squares: _marked,
          arrows: _pendingArrows,
          flipped: widget.flipped,
          color: Color(BoardAssets.markColor(settings.boardSurface)),
        )),
    ]);
    return IgnorePointer(
        child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
      if (depth)
        RepaintBoundary(
          child: CustomPaint(
            painter: BoardPlinth(
              settings.boardModel,
              surface: settings.boardSurface,
              angle: settings.boardAngle,
              style: settings.coordinateStyle,
              flipped: widget.flipped,
              coordinates: settings.showCoordinates,
            ),
          ),
        ),
      depth ? camera.surface(surface) : surface,
      if (depth && visible)
        RepaintBoundary(
            child: CustomPaint(
                painter: SculptedArmy(
          soldiers: settings.soldiers,
          frames: frames,
          angle: settings.boardAngle,
          touchDrag: _touchDrag,
          selected: settings.highlightSelected ? _selected : null,
          game: widget.game,
          flipped: widget.flipped,
          motion: _animation,
          move: _animatingMove,
          dragFrom: _dragFrom,
          pointer: _dragPosition,
          capture: _animatingMove == null ? null : _capture,
          duel: _duel,
        ))),
      depth ? camera.surface(overlays) : overlays,
      if (depth && visible && _duel && _animatingMove != null)
        RepaintBoundary(
            child: CustomPaint(
                painter: Encounter(
          attacker: _attacker!,
          frames: frames,
          defender: _capture!.piece,
          motion: _animation,
        ))),
    ]));
  }

  /// Çizilecek oklar: bitmişler ve sürüklenmekte olan.
  List<(engine.Position, engine.Position)> get _pendingArrows {
    final from = _markFrom;
    final to = _markTo;
    if (from == null || to == null || from == to) return _userArrows;
    return [..._userArrows, (from, to)];
  }

  Widget _buildBoardBackground(SettingsService settings, double size) {
    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(fit: StackFit.expand, children: [
          BoardBackground(board: settings.boardSurface),
          if (settings.cinematic && settings.boardModel != BoardModel.current)
            CustomPaint(painter: TileFinish(settings.boardModel)),
        ]),
      ),
    );
  }

  List<Widget> _buildHighlights(double square, ColorScheme scheme) {
    final widgets = <Widget>[];

    void add(engine.Position position, Color color) {
      final offset = _offsetFor(position, square);
      widgets.add(
        Positioned(
          left: offset.dx,
          top: offset.dy,
          width: square,
          height: square,
          child: IgnorePointer(child: ColoredBox(color: color)),
        ),
      );
    }

    final last = widget.previewMove ?? widget.lastMove;
    if (!widget.hidePieces &&
        last != null &&
        SettingsService.instance.highlightLastMove) {
      add(last.from, scheme.lastMove);
      add(last.to, scheme.lastMove);
    }

    if (!widget.hidePieces && widget.game.isCheck) {
      for (int i = 0; i < 64; i++) {
        final piece = widget.game.board[i];
        if (piece != null &&
            piece.type == engine.PieceType.king &&
            piece.color == widget.game.sideToMove) {
          widgets.add(_checkGlow(engine.Position.fromIndex(i), square, scheme));
          break;
        }
      }
    }

    widget.squareTints.forEach((index, color) {
      add(engine.Position.fromIndex(index), color);
    });

    final selected = _selected;
    if (selected != null && SettingsService.instance.highlightSelected) {
      add(
        selected,
        Color(BoardAssets.markColor(SettingsService.instance.boardSurface))
            .withValues(alpha: 0.55),
      );
    }

    return widgets;
  }

  Widget _checkGlow(engine.Position position, double square, ColorScheme s) {
    final offset = _offsetFor(position, square);
    return Positioned(
      left: offset.dx,
      top: offset.dy,
      width: square,
      height: square,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [s.checkSquare, s.checkSquare.withValues(alpha: 0)],
              stops: const [0.35, 1],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoordinates(
    double square,
    ColorScheme scheme,
    SettingsService settings,
  ) {
    const files = 'abcdefgh';

    // Tahta görseli çevrilmez; bu yüzden bir hücrenin açık mı koyu mu
    // olduğu her zaman ekrandaki satır/sütun toplamından gelir. Yazı,
    // üzerinde durduğu karenin karşıt rengini alır (chess.com'daki gibi):
    // böylece hangi tahta seçilirse seçilsin okunur kalır.
    TextStyle styleFor(bool onLightSquare) => TextStyle(
          fontSize: square * 0.20,
          shadows: BoardAssets.outlineCoordinates(settings.boardTheme)
              ? [
                  for (final d in const [
                    Offset(0.75, 0),
                    Offset(-0.75, 0),
                    Offset(0, 0.75),
                    Offset(0, -0.75)
                  ])
                    Shadow(
                        offset: d,
                        color: onLightSquare || settings.boardTheme == 'ivory'
                            ? Colors.white70
                            : Colors.black87)
                ]
              : null,
          fontWeight: FontWeight.w700,
          color: Color(
            BoardAssets.coordinateColor(
              settings.boardTheme,
              onLightSquare: onLightSquare,
            ),
          ),
        );

    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            for (int i = 0; i < 8; i++) ...[
              () {
                final column = widget.flipped ? 7 - i : i;
                // Alt satır 7; (sütun + 7) çift ise kare açıktır.
                return Positioned(
                  left: column * square + square * 0.06,
                  top: 7 * square + square * 0.72,
                  child: Text(files[i], style: styleFor((column + 7).isEven)),
                );
              }(),
              () {
                final row = widget.flipped ? 7 - i : i;
                return Positioned(
                  left: 7 * square + square * 0.80,
                  top: row * square + square * 0.05,
                  child: Text('${8 - i}', style: styleFor((7 + row).isEven)),
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildPieces(double square) {
    final widgets = <Widget>[];
    final rookDest = _castle?.to;
    for (int i = 0; i < 64; i++) {
      final piece = widget.game.board[i];
      if (piece == null) continue;
      final position = engine.Position.fromIndex(i);

      // Sürüklenen ya da animasyonu süren taş ayrı katmanda çizilir.
      if (_dragFrom == position || rookDest == position) continue;
      if (_animatingMove?.to == position && _animatingPiece != null) continue;

      final offset = _offsetFor(position, square);
      widgets.add(
        Positioned(
          left: offset.dx,
          top: offset.dy,
          width: square,
          height: square,
          child: IgnorePointer(
            child: Center(
              child: PieceWidget(piece: piece, size: square * 0.92),
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  List<Widget> _buildLegalHints(double square) {
    if (_selected == null) return const [];
    return _legalFromSelected.map((move) => move.to).toSet().map((target) {
      final offset = _offsetFor(target, square);
      final occupied = widget.game.pieceAt(target) != null;
      return Positioned(
        left: offset.dx,
        top: offset.dy,
        width: square,
        height: square,
        child: IgnorePointer(
          child: Center(
            child: occupied
                ? Container(
                    width: square * 0.92,
                    height: square * 0.92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.32),
                        width: square * 0.075,
                      ),
                    ),
                  )
                : Container(
                    width: square * 0.28,
                    height: square * 0.28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.28),
                    ),
                  ),
          ),
        ),
      );
    }).toList();
  }

  Widget _buildAnimatedPiece(double square, {CastleMotion? rook}) {
    final move = _animatingMove!;
    final castle = _castle;
    final start = _offsetFor(rook?.from ?? move.from, square);
    final end = _offsetFor(rook?.to ?? move.to, square);
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final t = _animation.value;
        final position = rook?.rookPoint(start, end, square, t, widget.flipped) ??
            Offset.lerp(start, end, castle == null ? Curves.easeOutCubic.transform(t) :
                Curves.easeInOut.transform(castle.kingTime(t)))!;
        return Positioned(
          left: position.dx,
          top: position.dy,
          width: square,
          height: square,
          child: IgnorePointer(child: child),
        );
      },
      child: Center(
        child: PieceWidget(piece: rook?.rook ?? _animatingPiece!, size: square * 0.92),
      ),
    );
  }

  Widget _buildDraggedPiece(double square) {
    final piece = widget.game.pieceAt(_dragFrom!);
    if (piece == null) return const SizedBox.shrink();
    final scale = 1.15;
    return Positioned(
      left: _dragPosition!.dx - square * scale / 2,
      top: _dragPosition!.dy - square * scale / 2 - (_touchDrag ? square * .8 : 0),
      width: square * scale,
      height: square * scale,
      child: IgnorePointer(
        child: Center(
          child: PieceWidget(piece: piece, size: square * 0.92 * scale),
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  final List<BoardArrow> arrows;
  final bool flipped;

  _ArrowPainter({required this.arrows, required this.flipped});

  @override
  void paint(Canvas canvas, Size size) {
    final square = size.width / 8;

    Offset center(engine.Position position) {
      final row = flipped ? 7 - position.row : position.row;
      final col = flipped ? 7 - position.col : position.col;
      return Offset((col + 0.5) * square, (row + 0.5) * square);
    }

    for (final arrow in arrows) {
      final from = center(arrow.from);
      final to = center(arrow.to);
      final direction = (to - from);
      final length = direction.distance;
      if (length == 0) continue;
      final unit = direction / length;

      final headLength = square * (arrow.faint ? 0.36 : 0.42);
      final shaftEnd = to - unit * headLength * 0.85;
      final shaftStart = from + unit * square * 0.28;

      final normal = Offset(-unit.dy, unit.dx);
      final half = square * (arrow.faint ? 0.068 : 0.085);
      final headHalf = headLength * 0.42;

      // Ok tek bir yolla, tek seferde boyanıyor: yarım daire kuyruk,
      // gövde ve uç üçgeni. Eskiden kuyruk ayrı bir yuvarlak uçlu
      // çizgiydi; gövdenin ilk yarım kalınlığı iki kez boyanıyor ve
      // yarı saydam renkte orada koyu bir leke görünüyordu.
      final path = Path()
        ..moveTo(
          shaftStart.dx + normal.dx * half,
          shaftStart.dy + normal.dy * half,
        )
        ..lineTo(
          shaftEnd.dx + normal.dx * half,
          shaftEnd.dy + normal.dy * half,
        )
        ..lineTo(
          shaftEnd.dx + normal.dx * headHalf,
          shaftEnd.dy + normal.dy * headHalf,
        )
        ..lineTo(to.dx, to.dy)
        ..lineTo(
          shaftEnd.dx - normal.dx * headHalf,
          shaftEnd.dy - normal.dy * headHalf,
        )
        ..lineTo(
          shaftEnd.dx - normal.dx * half,
          shaftEnd.dy - normal.dy * half,
        )
        ..lineTo(
          shaftStart.dx - normal.dx * half,
          shaftStart.dy - normal.dy * half,
        )
        // Kuyruğu kapatan yarım daire; geriye doğru şişiyor.
        ..arcToPoint(
          Offset(
            shaftStart.dx + normal.dx * half,
            shaftStart.dy + normal.dy * half,
          ),
          radius: Radius.circular(half),
          clockwise: false,
        )
        ..close();
      canvas.drawPath(path, Paint()..color = arrow.color);
    }
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) =>
      old.arrows != arrows || old.flipped != flipped;
}

/// Tahta görseli yüklenemezse kullanılan yedek çizim.

/// Sağ tıkla konan kare işaretleri ve kullanıcı okları.
///
/// Oklar ipucu oklarıyla aynı biçimde çizilir ama rengi tahtadan
/// türetilir; kare işaretleri hem dolgu hem çerçeveyle çizilir, böylece
/// açık ve koyu karede de, doku üstünde de seçilir.
class _MarkPainter extends CustomPainter {
  final Set<int> squares;
  final List<(engine.Position, engine.Position)> arrows;
  final bool flipped;
  final Color color;

  _MarkPainter({
    required this.squares,
    required this.arrows,
    required this.flipped,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final square = size.width / 8;

    Offset topLeft(engine.Position position) {
      final row = flipped ? 7 - position.row : position.row;
      final col = flipped ? 7 - position.col : position.col;
      return Offset(col * square, row * square);
    }

    final inset = square * 0.06;
    final fill = Paint()..color = color.withValues(alpha: 0.30);
    final border = Paint()
      ..color = color.withValues(alpha: 0.95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = square * 0.075;

    for (final index in squares) {
      final offset = topLeft(engine.Position.fromIndex(index));
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          offset.dx + inset,
          offset.dy + inset,
          square - inset * 2,
          square - inset * 2,
        ),
        Radius.circular(square * 0.14),
      );
      canvas.drawRRect(rect, fill);
      canvas.drawRRect(rect, border);
    }

    if (arrows.isEmpty) return;
    _ArrowPainter(
      arrows: [
        for (final arrow in arrows)
          BoardArrow(arrow.$1, arrow.$2, color.withValues(alpha: 0.85)),
      ],
      flipped: flipped,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.flipped != flipped ||
      old.color != color ||
      old.arrows.length != arrows.length ||
      !setEquals(old.squares, squares) ||
      !listEquals(old.arrows, arrows);
}
