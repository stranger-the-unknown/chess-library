import 'dart:convert';

import 'chess_engine.dart';

/// A chapter (or a side line) starts at [fen]. Each step stores its verified
/// position, so jumping to a diagram never needs to replay a whole game.
class BookLine {
  const BookLine(this.title, this.intro, this.fen, this.steps, this.flipped);

  final String title, intro, fen;
  final bool flipped;
  final List<BookStep> steps;

  String position(int ply) => ply == 0 ? fen : steps[ply - 1].fen;
}

class BookStep {
  const BookStep(this.move, this.san, this.label, this.fen, this.text,
      this.question, this.hint, this.variation);

  final ChessMove move;
  final String san, label, fen, text;
  final String? question, hint;
  final BookLine? variation;
}

class StudyBook {
  const StudyBook(this.id, this.title, this.author, this.chapters);
  final String id, title, author;
  final List<BookLine> chapters;
  static const maxBytes = 2 * 1024 * 1024;

  static StudyBook parse(String input) {
    if (input.length > maxBytes || utf8.encode(input).length > maxBytes) {
      throw const FormatException('2 MB');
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
    if (chapters is! List || chapters.isEmpty || chapters.length > 200) {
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
  static final _uci = RegExp(r'^[a-h][1-8][a-h][1-8][qrbn]?$');

  BookLine line(Object? value, String path, {String? from}) {
    if (value is! Map) throw FormatException(path);
    final title = _field(value, 'title', path, 160);
    final intro = _field(value, 'intro', path);
    if (from != null && value.containsKey('fen')) {
      throw FormatException('$path.fen');
    }
    final fen = from ??
        (value['fen'] == null
            ? ChessGame().fen
            : _field(value, 'fen', path, 128));
    if (ChessGame.validateFen(fen) != null) throw FormatException('$path.fen');
    final game = ChessGame.fromFen(fen);
    final moves = value['steps'];
    if (moves is! List || moves.isEmpty || moves.length > 500) {
      throw FormatException('$path.steps');
    }
    final result = <BookStep>[];
    for (int i = 0; i < moves.length; i++) {
      final at = '$path.steps[${i + 1}]';
      final step = moves[i];
      if (step is! Map || ++count > 5000) throw FormatException(at);
      final uci = _field(step, 'move', at, 5);
      final move = _uci.hasMatch(uci) ? game.moveFromUci(uci) : null;
      if (move == null || move.uci != uci) {
        throw FormatException('$at.move ($uci)');
      }
      final text = _field(step, 'text', at);
      final question =
          step['question'] == null ? null : _field(step, 'question', at);
      final hint = step['hint'] == null ? null : _field(step, 'hint', at);
      if (question == null && hint != null) throw FormatException('$at.hint');
      BookLine? variation;
      if (step['variation'] != null) {
        if (from != null) throw FormatException('$at.variation');
        variation = line(step['variation'], '$at.variation', from: game.fen);
      }
      final san = game.sanFor(move);
      final label =
          "${game.fullmoveNumber}${game.sideToMove == Color.white ? '.' : '...'} $san";
      if (!game.makeMove(move)) throw FormatException('$at.move');
      result.add(BookStep(
          move, san, label, game.fen, text, question, hint, variation));
    }
    if (value.containsKey('flipped') && value['flipped'] is! bool) {
      throw FormatException('$path.flipped');
    }
    return BookLine(title, intro, fen, result, value['flipped'] == true);
  }
}
