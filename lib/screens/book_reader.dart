import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../models/study_book.dart';
import '../models/book_view.dart';
import '../models/move_entry.dart';
import '../services/display_orientation.dart';
import '../services/settings_service.dart';
import 'book_options.dart';
import 'book_evaluation.dart';
import '../services/book_store.dart';
import '../services/sound_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/chess_board_widget.dart';
import '../widgets/book_reference.dart';
import 'game_screen.dart';

class BookReader extends StatefulWidget {
  const BookReader(
      {super.key,
      required this.book,
      this.initial = (0, 0),
      this.variation,
      this.reversed = false,
      this.sharedView,
      this.initialView});
  final StudyBook book;
  final (int, int) initial;
  final BookLine? variation;
  final bool reversed;
  final ValueNotifier<BookView>? sharedView;
  final BookView? initialView;

  @override
  State<BookReader> createState() => _BookReaderState();
}

class _BookReaderState extends State<BookReader> {
  late int _chapter = widget.initial.$1;
  late int _ply = widget.initial.$2;
  bool get _branch => widget.variation != null;
  BookLine get _line => widget.variation ?? widget.book.chapters[_chapter];
  late final _prefs = widget.sharedView ??
      ValueNotifier(widget.initialView ?? const BookView());
  BookLine get _mainLine => widget.book.chapters[_chapter];
  late bool _reversed = widget.reversed;
  bool get _flipped {
    final view = _prefs.value;
    final side = view.matchedSide(_mainLine) ??
        (view.side == ReadingSide.author
            ? _line.flipped
            : view.flippedFor(_mainLine));
    return side != _reversed;
  }

  void _flip() {
    final view = _prefs.value;
    if (view.player.isNotEmpty) {
      // Inspect the other side for this game without losing the player.
      setState(() => _reversed = !_reversed);
    } else {
      _changeView(view.copyWith(
          side: _flipped ? ReadingSide.white : ReadingSide.black));
    }
  }

  late BookView _previousView;
  void _perspectiveChanged() {
    final view = _prefs.value;
    if (view.side != _previousView.side ||
        view.player != _previousView.player) {
      _reversed = false;
    }
    _previousView = view;
  }

  final List<MoveEntry> _history = [];
  int _cursor = 0;
  bool _trial = false, _engine = false;
  Timer? _timer;
  bool get _playing => _timer != null;
  final _trialScroll = ScrollController();
  final _textKey = GlobalKey();
  final _boardKey = GlobalKey();

  late engine.ChessGame _game = engine.ChessGame.fromFen(_line.position(_ply));
  bool _animate = false, _hint = false, _wrong = false, _correct = false;
  BookStep? get _current => _ply == 0 ? null : _line.steps[_ply - 1];
  BookStep? get _next => _ply == _line.steps.length ? null : _line.steps[_ply];
  final _text = ScrollController();
  final _notation = ScrollController();
  final _active = GlobalKey();
  BoardReference? _reference;
  void _point(BoardReference ref) {
    setState(() => _reference = _reference?.label == ref.label ? null : ref);
  }

  Widget _prose(String value, TextStyle? style, {bool selectable = false}) {
    if (_prefs.value.guides && !_trial) {
      return ReferenceText(value, style: style, onTap: _point);
    }
    return selectable
        ? SelectableText(value, style: style)
        : Text(value, style: style);
  }

  @override
  void initState() {
    super.initState();
    _previousView = _prefs.value;
    _prefs.addListener(_perspectiveChanged);
    if (!_branch) {
      DisplayOrientation.reading(_prefs.value.rotation);
      if (widget.initialView == null) _loadView();
    }
    _focusMove();
  }

  Future<void> _loadView() async {
    final original = _prefs.value;
    try {
      final view = await BookStore.view(widget.book.id,
          authorDefault: widget.book.authorDefault);
      if (!mounted || !identical(original, _prefs.value)) return;
      _prefs.value = view;
      if (original.rotation != view.rotation) {
        DisplayOrientation.reading(view.rotation);
      }
    } catch (_) {
      if (mounted) AppDialogs.snack(context, t('books.readError'));
    }
  }

  Future<void> _changeView(BookView view) async {
    if (!view.guides) _reference = null;
    final rotate = view.rotation != _prefs.value.rotation;
    _prefs.value = view;
    if (rotate) DisplayOrientation.reading(view.rotation);
    try {
      await BookStore.setView(widget.book.id, view);
    } catch (_) {
      if (mounted) AppDialogs.snack(context, t('books.saveError'));
    }
  }

  void _focusMove() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_notation.hasClients) return;
      final move = _active.currentContext?.findRenderObject();
      if (move != null) _notation.position.ensureVisible(move, alignment: .5);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _trialScroll.dispose();
    _prefs.removeListener(_perspectiveChanged);
    if (!_branch) {
      _prefs.dispose();
      DisplayOrientation.restore();
    }
    _text.dispose();
    _notation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_branch) return;
    try {
      await BookStore.mark(widget.book.id, _chapter, _ply);
    } catch (_) {
      if (mounted) AppDialogs.snack(context, t('books.saveError'));
    }
  }

  void _go(int ply, {int? chapter, bool correct = false}) {
    _reference = null;
    final play = chapter == null && ply == _ply + 1;
    if (chapter == null && ply == _ply) return;
    setState(() {
      if (chapter != null) {
        _chapter = chapter;
        _reversed = false;
      }
      _ply = ply;
      _game = engine.ChessGame.fromFen(_line.position(ply));
      _animate = play;
      _hint = false;
      _wrong = false;
      _correct = correct;
    });
    if (_text.hasClients) _text.jumpTo(0);
    _focusMove();
    if (play) SoundService.instance.playForSan(_current!.san);
    _save();
  }

  void _enterTrial() {
    setState(() => _trial = true);
  }

  void _stopPlayback() {
    _timer?.cancel();
    _timer = null;
  }

  void _exitTrial() {
    _stopPlayback();
    setState(() {
      _game = engine.ChessGame.fromFen(_line.position(_ply));
      _history.clear();
      _cursor = 0;
      _trial = false;
      _engine = false;
      _animate = false;
    });
    _focusMove();
  }

  void _seek(int cursor) {
    _stopPlayback();
    setState(() {
      _cursor = cursor;
      _game = engine.ChessGame.fromFen(
          cursor == 0 ? _line.position(_ply) : _history[cursor - 1].fenAfter);
      _animate = false;
    });
    _focusTrial();
  }

  final _trialMark = GlobalKey();
  void _focusTrial() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_trialScroll.hasClients) return;
      final node = _trialMark.currentContext?.findRenderObject();
      if (node != null) {
        _trialScroll.position.ensureVisible(node, alignment: .65);
      }
    });
  }

  void _trialMove(engine.ChessMove move) {
    _stopPlayback();
    final next = _game.copy();
    final entry = MoveEntry.play(next, move);
    setState(() {
      _trial = true;
      _animate = true;
      _history.removeRange(_cursor, _history.length);
      _history.add(entry);
      _cursor++;
      _game = next;
    });
    SoundService.instance.playForSan(entry.san);
    _focusTrial();
  }

  void _playLine(List<MoveEntry> moves) {
    int index = 0;
    void step() {
      if (!mounted || !_trial) return;
      if (ModalRoute.isCurrentOf(context) != true) {
        setState(_stopPlayback);
        return;
      }
      final entry = moves[index++];
      final move = _game.moveFromUci(entry.uci);
      if (move == null) {
        setState(_stopPlayback);
        return;
      }
      _trialMove(move);
      if (index < moves.length) {
        final settings = SettingsService.instance;
        _timer = Timer(
            settings.moveDelay(entry.san, settings.gameWatchSpeed.pace), step);
      }
    }

    if (moves.isNotEmpty) step();
  }

  void _try(engine.ChessMove move) {
    final expected = _next;
    if (_trial || expected?.question == null) {
      _trialMove(move);
      return;
    }
    if (expected!.move.sameAs(move)) {
      _go(_ply + 1, correct: true);
    } else {
      SoundService.instance.playWrong();
      setState(() {
        _wrong = true;
        _correct = false;
      });
      _showFeedback();
    }
  }

  void _showFeedback() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_text.hasClients || _next?.question == null) return;
      _text.animateTo(_text.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
    });
  }

  Widget _chapterButton(BuildContext context) {
    final total = widget.book.chapters.length;
    return Tooltip(
      message: t('books.contents'),
      child: TextButton(
        onPressed: _contents,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          foregroundColor: Theme.of(context).colorScheme.onSurface,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.format_list_numbered_rounded, size: 20),
          const SizedBox(width: 6),
          Flexible(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${_chapter + 1} / $total',
                      semanticsLabel:
                          t('books.part', {'n': _chapter + 1, 'total': total}),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w600)))),
          const Icon(Icons.expand_more_rounded, size: 18),
        ]),
      ),
    );
  }

  Future<void> _contents() async {
    Set<int> marked;
    try {
      marked = await BookStore.readChapters(widget.book.id);
    } catch (_) {
      if (mounted) AppDialogs.snack(context, t('books.readError'));
      return;
    }
    if (!mounted) return;
    bool saving = false;
    final active = GlobalKey();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = active.currentContext;
      if (row != null) Scrollable.ensureVisible(row, alignment: .35);
    });
    final index = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
          builder: (context, update) => SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ListTile(
                      title: Text(t('books.contents'),
                          style: Theme.of(context).textTheme.titleLarge),
                      subtitle: Tooltip(
                          message: widget.book.title,
                          child: Text(widget.book.title,
                              maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ),
                    Flexible(
                        child: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        for (final (i, chapter) in widget.book.chapters.indexed)
                          ListTile(
                            key: i == _chapter ? active : null,
                            selected: i == _chapter,
                            selectedTileColor: Theme.of(context)
                                .colorScheme
                                .secondaryContainer,
                            leading: Text('${i + 1}'),
                            trailing: IconButton(
                                key: ValueKey('read-$i'),
                                tooltip: t(marked.contains(i)
                                    ? 'books.unread'
                                    : 'books.read'),
                                icon: Icon(
                                    marked.contains(i)
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                    color: marked.contains(i)
                                        ? Theme.of(context).colorScheme.primary
                                        : null),
                                onPressed: () async {
                                  if (saving) return;
                                  saving = true;
                                  final next = {...marked};
                                  if (!next.add(i)) next.remove(i);
                                  try {
                                    await BookStore.setRead(
                                        widget.book.id, next);
                                    if (context.mounted) {
                                      update(() => marked = next);
                                    }
                                  } catch (_) {
                                    if (context.mounted) {
                                      AppDialogs.snack(
                                          context, t('books.saveError'));
                                    }
                                  } finally {
                                    saving = false;
                                  }
                                }),
                            title: Text(chapter.title),
                            subtitle: chapter.pairing == null ||
                                    chapter.pairing == chapter.title
                                ? null
                                : Text(chapter.pairing!),
                            onTap: () => Navigator.pop(context, i),
                          ),
                      ]),
                    )),
                  ]),
                ),
              )),
    );
    if (mounted && index != null) _go(0, chapter: index);
  }

  void _forward() {
    if (_next != null) {
      _go(_ply + 1);
      return;
    }
    if (_branch || _chapter == widget.book.chapters.length - 1) {
      Navigator.pop(context);
    } else {
      _go(0, chapter: _chapter + 1);
    }
  }

  Future<void> _analyze() async {
    final previous = _engine;
    setState(() {
      _stopPlayback();
      _engine = false;
    });
    DisplayOrientation.restore();
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GameScreen(
                startFen: _game.fen,
                startFlipped: _flipped,
                title: _line.title)));
    if (!mounted) return;
    DisplayOrientation.reading(_prefs.value.rotation);
    if (previous) setState(() => _engine = true);
  }

  Widget _moves(ColorScheme colors) {
    // Stop before the first unanswered exercise. Its SAN gives away the answer.
    int last = _ply;
    while (last < _line.steps.length && _line.steps[last].question == null) {
      last++;
    }
    return SizedBox(
        height: 48,
        child: SingleChildScrollView(
            controller: _notation,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              for (int i = 0; i <= last; i++)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Material(
                        key: i == _ply ? _active : null,
                        borderRadius: BorderRadius.circular(12),
                        color: i == _ply
                            ? colors.primary
                            : colors.surfaceContainer,
                        child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _go(i),
                            child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 13, vertical: 9),
                                child: Text(
                                    i == 0
                                        ? t('books.start')
                                        : _line.steps[i - 1].label,
                                    style: TextStyle(
                                        color: i == _ply
                                            ? colors.onPrimary
                                            : colors.onSurface,
                                        fontWeight: FontWeight.w700)))))),
            ])));
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pending = _next;
    final blocks = _current?.text ?? _line.intro;
    final prose = theme.textTheme.bodyLarge
        ?.copyWith(height: 1.5, fontSize: _prefs.value.font.toDouble());
    return Column(children: [
      if (_trial) ...[
        _trialStrip(),
        if (_engine && !_playing)
          BookEvaluation(
              key: ValueKey(_game.fen), fen: _game.fen, onPlay: _playLine),
      ] else
        Row(children: [
          Expanded(child: _moves(colors)),
          if (pending?.question != null)
            IconButton(
                tooltip: t('books.question'),
                icon: const Icon(Icons.quiz_outlined),
                onPressed: _showFeedback),
        ]),
      Expanded(
          child: SingleChildScrollView(
              controller: _text,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_ply == 0 && !_trial && !_branch) ...[
                      Text(_line.title,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      if (_mainLine.pairing != null &&
                          _line.title != _mainLine.pairing)
                        Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(_mainLine.pairing!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant))),
                      const SizedBox(height: 9),
                    ],
                    if (_trial && _cursor == 0)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(t('books.trialHint'),
                              style: theme.textTheme.bodySmall)),
                    if (!_trial && _correct)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Text('✓  ${t('books.correct')}',
                              style: TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.bold))),
                    for (final block in blocks)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: switch (block) {
                            BookParagraph(:final value) =>
                              _prose(value, prose, selectable: true),
                            BookLine line => _example(line, colors)
                          }),
                    if (!_trial &&
                        !_branch &&
                        _ply == 0 &&
                        pending?.question == null)
                      Text(t('books.reading'),
                          style: theme.textTheme.bodySmall),
                    if (!_trial && pending != null && pending.question != null)
                      Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(16)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(t('books.ask'),
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                            color: colors.onPrimaryContainer)),
                                const SizedBox(height: 5),
                                _prose(
                                    pending.question!,
                                    theme.textTheme.titleMedium?.copyWith(
                                        color: colors.onPrimaryContainer,
                                        fontWeight: FontWeight.w600)),
                                if (_wrong)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(t('books.wrong'),
                                          style: TextStyle(
                                              color: colors.onPrimaryContainer,
                                              fontWeight: FontWeight.bold))),
                                if (_hint)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: _prose(
                                          pending.hint!,
                                          TextStyle(
                                              color:
                                                  colors.onPrimaryContainer))),
                              ])),
                  ]))),
    ]);
  }

  Future<void> _exampleAt(BookLine line, int ply) async {
    final resumeEngine = _engine;
    if (_trial) {
      setState(() {
        _stopPlayback();
        _engine = false;
      });
    }
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => BookReader(
                book: widget.book,
                variation: line,
                initial: (_chapter, ply),
                sharedView: _prefs,
                reversed: _reversed)));
    if (mounted && resumeEngine) setState(() => _engine = true);
  }

  Widget _example(BookLine line, ColorScheme colors) {
    final shown =
        line.steps.takeWhile((step) => step.question == null).take(10).toList();
    return Material(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextButton.icon(
              style: TextButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart),
              icon: const Icon(Icons.alt_route_rounded),
              label: Text(line.title),
              onPressed: () => _exampleAt(line, 0)),
          if (shown.isNotEmpty)
            Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Wrap(spacing: 6, runSpacing: 4, children: [
                  for (int i = 0; i < shown.length; i++)
                    ActionChip(
                        label: Text(shown[i].label,
                            style: Theme.of(context).textTheme.labelLarge),
                        onPressed: () => _exampleAt(line, i + 1)),
                ])),
        ]));
  }

  Widget _trialStrip() {
    return SizedBox(
        height: 48,
        child: SingleChildScrollView(
            controller: _trialScroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              for (int i = 0; i <= _history.length; i++)
                Padding(
                    key: i == _cursor ? _trialMark : null,
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                        selected: i == _cursor,
                        showCheckmark: false,
                        label: Text(
                            i == 0 ? t('books.trial') : _history[i - 1].san,
                            style: Theme.of(context).textTheme.labelLarge),
                        onSelected: (_) => _seek(i))),
            ])));
  }

  Widget _trialControls() {
    return Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
        child: Row(children: [
          IconButton(
              tooltip: t('game.undoExplore'),
              icon: const Icon(Icons.undo_rounded),
              onPressed: _cursor > 0 ? () => _seek(_cursor - 1) : null),
          IconButton(
              tooltip: t('books.redo'),
              icon: const Icon(Icons.redo_rounded),
              onPressed:
                  _cursor < _history.length ? () => _seek(_cursor + 1) : null),
          if (_playing)
            IconButton(
                tooltip: t('books.trialPlaying'),
                icon: const Icon(Icons.stop_rounded),
                onPressed: () => setState(_stopPlayback))
          else
            IconButton(
                tooltip: t(_engine ? 'game.analysisOff' : 'game.analysisOn'),
                isSelected: _engine,
                icon: const Icon(Icons.memory),
                onPressed: () => setState(() => _engine = !_engine)),
          Expanded(
              child: FilledButton(
                  key: const Key('book-return'),
                  onPressed: _exitTrial,
                  child: Text(t('books.back'), textAlign: TextAlign.center))),
        ]));
  }

  Widget _controls() {
    final question = _next?.question != null;
    final label = _next != null
        ? (question ? t('books.reveal') : t('common.next'))
        : _branch
            ? t('books.parent')
            : _chapter + 1 < widget.book.chapters.length
                ? t('books.more')
                : t('books.finish');
    return Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 12, 8),
        child: Row(children: [
          IconButton(
              tooltip: t('common.previous'),
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _ply > 0
                  ? () => _go(_ply - 1)
                  : (!_branch && _chapter > 0)
                      ? () => _go(
                          widget.book.chapters[_chapter - 1].steps.length,
                          chapter: _chapter - 1)
                      : null),
          if (_next?.hint != null)
            IconButton(
                tooltip: t('books.hint'),
                icon: Icon(_hint ? Icons.lightbulb : Icons.lightbulb_outline),
                onPressed: () {
                  setState(() => _hint = !_hint);
                  if (_hint) _showFeedback();
                }),
          TextButton(
              key: const Key('book-trial'),
              onPressed: _enterTrial,
              child: Text(t('books.try'))),
          const SizedBox(width: 4),
          Expanded(
              child: FilledButton(
                  onPressed: _forward,
                  key: const Key('book-next'),
                  child: Text(label, textAlign: TextAlign.center))),
        ]));
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BookView>(
      valueListenable: _prefs,
      builder: (context, view, _) => PopScope<void>(
          canPop: !_trial,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _trial) _exitTrial();
          },
          child: Scaffold(
            appBar: AppBar(
                leading: _trial ? BackButton(onPressed: _exitTrial) : null,
                title: _trial
                    ? Text(t('books.trial'),
                        maxLines: 1, overflow: TextOverflow.ellipsis)
                    : _branch
                        ? Tooltip(
                            message: '${t('books.variation')} • ${_line.title}',
                            child: Text(_line.title,
                                maxLines: 1, overflow: TextOverflow.ellipsis))
                        : _chapterButton(context),
                titleSpacing: 4,
                actions: [
                  IconButton(
                      tooltip: t('common.flipBoard'),
                      onPressed: _flip,
                      icon: const Icon(Icons.swap_vert_rounded)),
                  IconButton(
                      tooltip: t('common.openInAnalysis'),
                      onPressed: _analyze,
                      icon: const Icon(Icons.insights_rounded)),
                  IconButton(
                      tooltip: t('books.options'),
                      onPressed: () {
                        if (_playing) setState(_stopPlayback);
                        showBookOptions(context, _prefs, _changeView,
                            widget.book, _mainLine);
                      },
                      icon: const Icon(Icons.tune_rounded)),
                ]),
            body: SafeArea(child: LayoutBuilder(builder: (context, box) {
              final wide =
                  MediaQuery.orientationOf(context) == Orientation.landscape;
              final side = wide
                  ? math.min(box.maxHeight - 12, box.maxWidth * .49)
                  : math.min(box.maxWidth - 24, box.maxHeight * .48);
              final board = Center(
                  key: _boardKey,
                  child: SizedBox.square(
                      dimension: math.max(0.0, side),
                      child: ChessBoardWidget(
                          key: ValueKey(_chapter),
                          game: _game,
                          flipped: _flipped,
                          interactive: true,
                          onMove: _try,
                          references: !_trial && _prefs.value.guides
                              ? _reference?.squares ?? const []
                              : const [],
                          arrows: !_trial && _prefs.value.guides
                              ? _reference?.arrows ?? const []
                              : const [],
                          lastMove: _cursor > 0
                              ? _history[_cursor - 1].move
                              : _current?.move,
                          animateLastMove: _animate)));
              final page = KeyedSubtree(key: _textKey, child: _body(context));
              final buttons = _trial ? _trialControls() : _controls();
              if (wide) {
                return Row(
                    textDirection:
                        view.right ? TextDirection.rtl : TextDirection.ltr,
                    children: [
                      Expanded(child: board),
                      SizedBox(
                          width: math.min(620, box.maxWidth * .5),
                          child: Column(
                              children: [Expanded(child: page), buttons]))
                    ]);
              }
              return Column(children: [
                Expanded(
                    child: Column(
                        verticalDirection: view.bottom
                            ? VerticalDirection.up
                            : VerticalDirection.down,
                        children: [
                      const SizedBox(height: 6),
                      board,
                      const SizedBox(height: 6),
                      Expanded(child: page)
                    ])),
                buttons,
              ]);
            })),
          )));
}
