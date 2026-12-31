import 'move_entry.dart';

/// Each leaf is a complete line from the same FEN. The first line remains
/// the main line, even while a different continuation is on the board.
class AnalysisLines {
  final List<List<MoveEntry>> lines = [[]];
  int selected = 0;
  List<MoveEntry> get current => lines[selected];
  List<String> get mainMoves => lines.first.map((m) => m.uci).toList();
  List<List<String>> get variations =>
      [for (final line in lines.skip(1)) line.map((m) => m.uci).toList()];

  // Descendants share the full path THROUGH the chosen move. A sibling
  // replying differently at the same ply is outside the cut.
  ({int moves, int branches, List<List<MoveEntry>> leaves}) previewCut(int at) {
    RangeError.checkValidIndex(at, current);
    final leaves = [
      for (final line in lines)
        if (divergence(line, current) > at) line
    ];
    // Each shared prefix represents only one move on the board.
    final edges = <(int, String), int>{};
    for (final line in leaves) {
      var node = 0;
      for (final move in line.skip(at)) {
        node = edges.putIfAbsent((node, move.uci), () => edges.length + 1);
      }
    }
    return (moves: edges.length, branches: leaves.length, leaves: leaves);
  }

  void cut(int at) {
    final old = current;
    final deleted = previewCut(at).leaves;
    final main = deleted.contains(lines.first);
    lines.removeWhere(deleted.contains);
    final next = lines.where((l) => divergence(old, l) >= at).firstOrNull;
    if (next != null) {
      if (main) {
        lines.remove(next);
        lines.insert(0, next);
      }
      selected = lines.indexOf(next);
    } else {
      // Keep the shared stem if the cut also took its last continuation.
      selected = main ? 0 : lines.length;
      lines.insert(selected, old.take(at).toList());
    }
  }

  void promote(int index) {
    final active = current;
    lines.insert(0, lines.removeAt(index));
    selected = lines.indexOf(active);
  }

  void removeVariation(int index) {
    if (index == 0) return;
    final active = current;
    lines.removeAt(index);
    selected = lines.indexOf(active).clamp(0, lines.length - 1);
  }

  void reset() {
    lines
      ..clear()
      ..add([]);
    selected = 0;
  }

  void load(List<List<String>> variations, String fen) {
    for (final moves in variations) {
      final entries = MoveEntry.fromUciList(moves, startFen: fen);
      if (entries.length != moves.length || entries.isEmpty) continue;
      if (lines.every((other) => divergence(other, entries) < entries.length)) {
        lines.add(entries);
      }
    }
  }

  static int divergence(List<MoveEntry> a, List<MoveEntry> b) {
    var i = 0;
    while (i < a.length && i < b.length && a[i].uci == b[i].uci) {
      i++;
    }
    return i;
  }

  /// Replaying a known move navigates without shortening its continuation.
  bool play(int cursor, MoveEntry entry) {
    final next = cursor + 1;
    if (next < current.length && current[next].uci == entry.uci) return false;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.length > next &&
          line[next].uci == entry.uci &&
          divergence(current, line) >= next) {
        selected = i;
        return false;
      }
    }
    if (next < current.length) {
      lines.add(current.take(next).toList());
      selected = lines.length - 1;
    }
    current.add(entry);
    return true;
  }
}
