import 'dart:convert';
import '../models/analysis_lines.dart';
import '../models/chess_engine.dart';
import 'app_store.dart';

/// One private workspace, distinct from a replay, a PGN copy or a puzzle.
class StudyDraft {
  static const key = 'study_board_v1';
  static Future<void>? _tail;
  final String fen;
  final List<List<String>> paths;
  final int active, cursor;
  final bool flipped;
  final List<String?> results;
  const StudyDraft(this.fen, this.paths, this.active, this.cursor, this.flipped,
      this.results);

  static Future<StudyDraft?> read() async {
    await _tail;
    final raw = await AppStore.instance.getString(key);
    if (raw == null) return null;
    final m = jsonDecode(raw) as Map;
    final fen = m['fen'] as String;
    final paths = [
      for (final path in m['paths'] as List) List<String>.from(path)
    ];
    final active = m['active'] as int, cursor = m['cursor'] as int;
    final results = List<String?>.from(m['results']);
    if (ChessGame.validateFen(fen) != null ||
        active < 0 ||
        active >= paths.length ||
        cursor < -1 ||
        cursor >= paths[active].length ||
        results.length != paths.length) {
      throw const FormatException('study board');
    }
    return StudyDraft(
        fen, paths, active, cursor, m['flipped'] as bool, results);
  }

  static Future<void> write(String fen, AnalysisLines tree, int cursor,
      bool flipped, List<String?> results) {
    final store = AppStore.instance;
    final empty = tree.lines.length == 1 &&
        tree.current.isEmpty &&
        fen == ChessGame().fen &&
        !flipped;
    final raw = empty
        ? null
        : jsonEncode({
            'fen': fen,
            'paths': [tree.mainMoves, ...tree.variations],
            'cursor': cursor,
            'active': tree.selected,
            'flipped': flipped,
            'results': results
          });
    final job = (_tail ?? Future<void>.value()).then((_) async {
      final ok = raw == null
          ? await store.remove(key)
          : await store.setString(key, raw);
      if (!ok) throw StateError(key);
    });
    final pending = job.catchError((Object _) {});
    _tail = pending;
    pending.then((_) {
      if (identical(_tail, pending)) _tail = null;
    });
    return job;
  }
}
