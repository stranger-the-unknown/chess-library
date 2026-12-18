import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../models/study_book.dart';
import '../services/book_store.dart';
import '../services/sound_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/chess_board_widget.dart';
import 'game_screen.dart';

class BookReader extends StatefulWidget {
  const BookReader(
      {super.key,
      required this.book,
      this.initial = (0, 0),
      this.variation,
      this.flipped});
  final StudyBook book;
  final (int, int) initial;
  final BookLine? variation;
  final bool? flipped;

  @override
  State<BookReader> createState() => _BookReaderState();
}

class _BookReaderState extends State<BookReader> {
  late int _chapter = widget.initial.$1;
  late int _ply = widget.initial.$2;
  bool get _branch => widget.variation != null;
  BookLine get _line => widget.variation ?? widget.book.chapters[_chapter];
  late bool _flipped = widget.flipped ?? _line.flipped;
  late engine.ChessGame _game = engine.ChessGame.fromFen(_line.position(_ply));
  bool _animate = false, _hint = false, _wrong = false, _correct = false;
  BookStep? get _current => _ply == 0 ? null : _line.steps[_ply - 1];
  BookStep? get _next => _ply == _line.steps.length ? null : _line.steps[_ply];
  final _text = ScrollController();
  final _notation = ScrollController();
  final _active = GlobalKey();

  @override
  void initState() {
    super.initState();
    _focusMove();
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
    final play = chapter == null && ply == _ply + 1;
    if (chapter == null && ply == _ply) return;
    setState(() {
      if (chapter != null) {
        _chapter = chapter;
        _flipped = _line.flipped;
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

  void _try(engine.ChessMove move) {
    final expected = _next;
    if (expected?.question == null) return;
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

  Future<void> _contents() async {
    final index = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (context) => SafeArea(
                child: ListView.builder(
              shrinkWrap: true,
              itemCount: widget.book.chapters.length + 1,
              itemBuilder: (context, i) => i == 0
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Text(t('books.contents'),
                          style: Theme.of(context).textTheme.titleLarge))
                  : ListTile(
                      selected: i - 1 == _chapter,
                      leading: Text('$i'),
                      title: Text(widget.book.chapters[i - 1].title),
                      onTap: () => Navigator.pop(context, i - 1)),
            )));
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

  void _analyze() {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GameScreen(
                startFen: _game.fen,
                startFlipped: _flipped,
                title: _line.title)));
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
    final variation = _current?.variation;
    return Column(children: [
      _moves(colors),
      Expanded(
          child: SingleChildScrollView(
              controller: _text,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        _branch
                            ? t('books.variation')
                            : t('books.part', {
                                'n': _chapter + 1,
                                'total': widget.book.chapters.length
                              }),
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: colors.primary)),
                    const SizedBox(height: 3),
                    Text(_line.title,
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    if (_correct)
                      Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text('✓  ${t('books.correct')}',
                              style: TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.bold))),
                    const SizedBox(height: 9),
                    SelectableText(_current?.text ?? _line.intro,
                        style:
                            theme.textTheme.bodyLarge?.copyWith(height: 1.48)),
                    if (variation != null)
                      Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                              icon: const Icon(Icons.alt_route_rounded),
                              label: Text(
                                  "${t('books.variation')} · ${variation.title}"),
                              onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => BookReader(
                                          book: widget.book,
                                          variation: variation,
                                          flipped: _flipped))))),
                    if (pending != null && pending.question != null)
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
                                Text(pending.question!,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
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
                                      child: Text(pending.hint!,
                                          style: TextStyle(
                                              color:
                                                  colors.onPrimaryContainer))),
                              ])),
                  ]))),
      _controls(),
    ]);
  }

  Widget _controls() {
    final question = _next?.question != null;
    final label = _next != null
        ? (question ? t('books.reveal') : t('common.next'))
        : _branch
            ? t('books.return')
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
          const SizedBox(width: 8),
          Expanded(
              child: FilledButton(
                  onPressed: _forward,
                  key: const Key('book-next'),
                  child: Text(label, textAlign: TextAlign.center))),
        ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(_branch ? t('books.variation') : widget.book.title),
            actions: [
              if (!_branch)
                IconButton(
                    tooltip: t('books.contents'),
                    onPressed: _contents,
                    icon: const Icon(Icons.format_list_numbered_rounded)),
              IconButton(
                  tooltip: t('common.flipBoard'),
                  onPressed: () => setState(() => _flipped = !_flipped),
                  icon: const Icon(Icons.swap_vert_rounded)),
              IconButton(
                  tooltip: t('common.openInAnalysis'),
                  onPressed: _analyze,
                  icon: const Icon(Icons.insights_rounded)),
            ]),
        body: SafeArea(child: LayoutBuilder(builder: (context, box) {
          final wide =
              box.maxWidth >= 700 || box.maxWidth > box.maxHeight * 1.45;
          final side = wide
              ? math.min(box.maxHeight - 12, box.maxWidth * .51)
              : math.min(box.maxWidth - 24, box.maxHeight * .48);
          final board = Center(
              child: SizedBox.square(
                  dimension: math.max(0.0, side),
                  child: ChessBoardWidget(
                    key: ValueKey(_chapter),
                    game: _game,
                    flipped: _flipped,
                    interactive: _next?.question != null,
                    onMove: _try,
                    lastMove: _current?.move,
                    animateLastMove: _animate,
                  )));
          if (wide) {
            return Row(children: [
              Expanded(child: board),
              SizedBox(
                  width: math.min(560, box.maxWidth * .47),
                  child: _body(context))
            ]);
          }
          return Column(children: [
            const SizedBox(height: 6),
            board,
            const SizedBox(height: 6),
            Expanded(child: _body(context))
          ]);
        })),
      );
}
