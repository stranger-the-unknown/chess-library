import 'dart:convert';

import 'chess_engine.dart';

sealed class BookBlock {
  const BookBlock();
}

class BookParagraph extends BookBlock {
  const BookParagraph(this.value);
  final String value;
}

/// A chapter (or a side line) starts at [fen]. Each step stores its verified
/// position, so jumping to a diagram never needs to replay a whole game.
class BookLine extends BookBlock {
  const BookLine(this.title, this.intro, this.fen, this.steps, this.flipped,
      {this.white, this.black});

  final String title, fen;
  final List<BookBlock> intro;
  final bool flipped;
  // A chapter represents one game. Its examples share these players.
  final String? white, black;
  String? get pairing => white == null && black == null
      ? null
      : "${white ?? '?'} – ${black ?? '?'}";
  final List<BookStep> steps;

  String position(int ply) => ply == 0 ? fen : steps[ply - 1].fen;
}

class BookStep {
  const BookStep(this.move, this.san, this.label, this.fen, this.text,
      this.question, this.hint);

  final ChessMove move;
  final String san, label, fen;
  final List<BookBlock> text;
  final String? question, hint;
  BookLine? get variation => text.whereType<BookLine>().firstOrNull;
}

class StudyBook {
  const StudyBook(this.id, this.title, this.author, this.chapters,
      {this.authorDefault = false});
  final bool authorDefault;
  final String id, title, author;
  final List<BookLine> chapters;
  static const maxBytes = 32 * 1024 * 1024;
  static const maxSteps = 100000;
  static const maxChapters = 500;
  static const maxLineSteps = 1000;

  static StudyBook parse(String input) {
    if (input.length > maxBytes || utf8.encode(input).length > maxBytes) {
      throw const FormatException('32 MB');
    }
    final raw = jsonDecode(input.trim().replaceFirst('\uFEFF', ''));
    if (raw is! Map || raw['format'] != 'chess-library-book/1') {
      throw const FormatException('format');
    }
    final id = _field(raw, 'id', 'book', 80);
    if (!RegExp(r'^[a-z0-9][a-z0-9_-]*$').hasMatch(id)) {
      throw const FormatException('id');
    }
    final chapters = raw['chapters'];
    if (chapters is! List ||
        chapters.isEmpty ||
        chapters.length > maxChapters) {
      throw const FormatException('chapters');
    }
    final parser = _BookParser();
    return StudyBook(
      id,
      _field(raw, 'title', 'book', 160),
      raw['author'] == null ? '' : _field(raw, 'author', 'book', 160),
      [
        for (int i = 0; i < chapters.length; i++)
          parser.line(chapters[i], 'chapters[${i + 1}]')
      ],
      authorDefault: raw['orientation'] == 'author',
    );
  }
}

String _field(Map value, String key, String path, [int limit = 16000]) {
  final field = value[key];
  if (field is! String || field.trim().isEmpty || field.length > limit) {
    throw FormatException('$path.$key');
  }
  return field.trim();
}

class _BookParser {
  int count = 0;
  // Repeated opening moves occur thousands of times in long books. Cache
  // only deterministic transitions within this import, never annotations.
  final _seen = <(String, String), (ChessMove, String, String, String)>{};
  (ChessMove, String, String, String) _advance(
      String fen, String uci, String at) {
    final key = (fen, uci);
    final hit = _seen[key];
    if (hit != null) return hit;
    final game = ChessGame.fromFen(fen);
    final move = _uci.hasMatch(uci) ? game.moveFromUci(uci) : null;
    if (move == null || move.uci != uci) {
      throw FormatException('$at.move ($uci)');
    }
    final san = game.sanFor(move);
    final label =
        "${game.fullmoveNumber}${game.sideToMove == Color.white ? '.' : '...'} $san";
    if (!game.makeMove(move)) throw FormatException('$at.move');
    final result = (move, san, label, game.fen);
    if (_seen.length < 8192) _seen[key] = result;
    return result;
  }

  static final _uci = RegExp(r'^[a-h][1-8][a-h][1-8][qrbn]?$');

  /// Prose and playable examples can alternate in the same paragraph.
  /// Start a replacement before the annotated move, a continuation after it.
  List<BookBlock> passage(Map source, String key, String path, String before,
      String after, int depth, bool flipped) {
    final blocks = <BookBlock>[];
    void branch(Object? raw, String field) {
      if (raw is! Map || depth >= 8) throw FormatException(field);
      final anchor = raw['from'] ?? 'before';
      if (anchor != 'before' && anchor != 'after') {
        throw FormatException('$field.from');
      }
      blocks.add(line(raw, field,
          from: anchor == 'after' ? after : before,
          depth: depth + 1,
          inherited: flipped));
    }

    final content = source[key];
    if (key == 'text' &&
        (content == null ||
            (content is String && content.trim().isEmpty) ||
            (content is List && content.isEmpty))) {
      // A quiet move may still have a question or a legacy variation.
    } else if (content is List) {
      if (content.isEmpty || content.length > 500) {
        throw FormatException('$path.$key');
      }
      for (int i = 0; i < content.length; i++) {
        final item = content[i];
        final at = '$path.$key[${i + 1}]';
        if (item is String) {
          if (item.trim().isEmpty || item.length > 16000) {
            throw FormatException(at);
          }
          blocks.add(BookParagraph(item.trim()));
        } else {
          branch(item, at);
        }
      }
    } else {
      blocks.add(BookParagraph(_field(source, key, path)));
    }
    // Older books have a single variation alongside a plain text field.
    if (key == 'text' && source['variation'] != null) {
      branch(source['variation'], '$path.variation');
    }
    final alternatives = source['variations'];
    if (alternatives != null) {
      if (alternatives is! List) throw FormatException('$path.variations');
      for (int i = 0; i < alternatives.length; i++) {
        branch(alternatives[i], '$path.variations[${i + 1}]');
      }
    }
    return blocks;
  }

  BookLine line(Object? value, String path,
      {String? from, int depth = 0, bool inherited = false}) {
    if (value is! Map) throw FormatException(path);
    final title = _field(value, 'title', path, 160);
    if (from != null && value.containsKey('fen')) {
      throw FormatException('$path.fen');
    }
    final fen = from ??
        (value['fen'] == null
            ? ChessGame().fen
            : _field(value, 'fen', path, 128));
    if (ChessGame.validateFen(fen) != null) throw FormatException('$path.fen');
    final flipped =
        value.containsKey('flipped') ? value['flipped'] == true : inherited;
    final intro = passage(value, 'intro', path, fen, fen, depth, flipped);
    var position = fen;
    final moves = value['steps'];
    if (moves is! List ||
        moves.isEmpty ||
        moves.length > StudyBook.maxLineSteps) {
      throw FormatException('$path.steps');
    }
    final result = <BookStep>[];
    for (int i = 0; i < moves.length; i++) {
      final at = '$path.steps[${i + 1}]';
      final step = moves[i];
      if (step is! Map || ++count > StudyBook.maxSteps) {
        throw FormatException(at);
      }
      final uci = _field(step, 'move', at, 5);
      final (move, san, label, after) = _advance(position, uci, at);
      final question =
          step['question'] == null ? null : _field(step, 'question', at);
      final hint = step['hint'] == null ? null : _field(step, 'hint', at);
      if (question == null && hint != null) throw FormatException('$at.hint');
      final text = passage(step, 'text', at, position, after, depth, flipped);
      result.add(BookStep(move, san, label, after, text, question, hint));
      position = after;
    }
    if (value.containsKey('flipped') && value['flipped'] is! bool) {
      throw FormatException('$path.flipped');
    }
    String? player(String key) {
      if (from != null || value[key] == null) return null;
      final name = _field(value, key, path, 160);
      return name == '?' || name == '-' ? null : name;
    }

    return BookLine(title, intro, fen, result, flipped,
        white: player('white'), black: player('black'));
  }
}
