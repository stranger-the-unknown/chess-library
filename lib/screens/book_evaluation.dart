import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../models/move_entry.dart';
import '../services/engine/engine_service.dart';
import '../widgets/engine_line_picker.dart';
import 'game_screen.dart';

/// Mount for the current trial position only. A previous search can finish
/// after a new move, so it must never update a different position.
class BookEvaluation extends StatefulWidget {
  const BookEvaluation({super.key, required this.fen, required this.onPlay});
  final String fen;
  final ValueChanged<List<MoveEntry>> onPlay;
  @visibleForTesting
  static Future<SearchResult> Function(String fen)? debugAnalyze;

  @override
  State<BookEvaluation> createState() => _BookEvaluationState();
}

class _BookEvaluationState extends State<BookEvaluation> {
  late final engine.ChessGame position = engine.ChessGame.fromFen(widget.fen);
  Timer? _debounce;
  bool _running = false;
  List<MoveEntry> _moves = const [];
  String? _label;

  @override
  void initState() {
    super.initState();
    _debounce = Timer(const Duration(milliseconds: 300), _request);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (_running && BookEvaluation.debugAnalyze == null) {
      EngineService.instance.stopAnalysis();
    }
    super.dispose();
  }

  Future<void> _request() async {
    _running = true;
    try {
      final debug = BookEvaluation.debugAnalyze;
      final result = debug == null
          ? await EngineService.instance
              .analyze(widget.fen, depth: 22, movetimeMs: 800)
          : await debug(widget.fen);
      if (!mounted) return;
      final moves = MoveEntry.fromUciList(result.pvUci, startFen: widget.fen);
      final cp =
          result.scoreCp * (position.sideToMove == engine.Color.white ? 1 : -1);
      final mate = result.mateIn;
      final score = mate != null
          ? GameScreen.mateText(mate, position.sideToMove)
          : '${cp > 0 ? "+" : ""}${(cp / 100).toStringAsFixed(2)}';
      setState(() {
        _moves = moves;
        _label = result.cancelled ||
                (moves.isEmpty && !result.isGameOver && mate == null)
            ? t('books.unavailable')
            : [score, ...moves.take(6).map((e) => e.san)].join('  ');
      });
    } catch (_) {
      if (mounted) setState(() => _label = t('books.unavailable'));
    } finally {
      _running = false;
    }
  }

  Future<void> _choose() async {
    final count = await chooseLineLength(context, position, _moves);
    if (mounted && count != null) widget.onPlay(_moves.take(count).toList());
  }

  @override
  Widget build(BuildContext context) => Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: InkWell(
        key: const Key('try-engine-line'),
        onTap: _moves.isEmpty ? null : _choose,
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              const Icon(Icons.memory, size: 20),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(_label ?? t('books.thinking'),
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (_moves.isNotEmpty) const Icon(Icons.playlist_play_rounded)
            ])),
      ));
}
