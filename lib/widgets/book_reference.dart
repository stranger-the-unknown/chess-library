import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../models/chess_engine.dart' as engine;
import 'chess_board_widget.dart';

/// Literal text references only: never guess which of two pieces can move.
/// Reuse the board's own coordinate system for both cameras.
class BoardReference {
  final String label;
  final List<engine.Position> squares;
  final List<BoardArrow> arrows;
  const BoardReference(this.label, this.squares, this.arrows);
  static final pattern = RegExp(
      r"(?<![A-Za-z0-9_])(?:(?:[KQRBN]x?|[a-h]x)?[a-h][1-8](?:(?:\s*[–—→-]\s*|[’'](?:den|dan|ten|tan)\s+)[a-h][1-8])?|[a-h]\s+(?:dikey|sütun|hatt|düşey|file)\w*|[1-8]\.?\s*(?:yatay|sıra|rank)\w*)(?![A-Za-z0-9_])",
      unicode: true);
  factory BoardReference.parse(String label) {
    final coords = RegExp('[a-h][1-8]')
        .allMatches(label)
        .map((m) => engine.Position.fromAlgebraic(m[0]!))
        .toList();
    if (coords.isNotEmpty) {
      return BoardReference(label, coords, [
        if (coords.length == 2 && coords.first != coords.last)
          BoardArrow(coords.first, coords.last, const Color(0xF6007A95))
      ]);
    }
    final rank = int.tryParse(label[0]);
    return BoardReference(label, [
      for (int i = 0; i < 8; i++)
        rank == null
            ? engine.Position(i, label.codeUnitAt(0) - 97)
            : engine.Position(8 - rank, i)
    ], []);
  }
}

class ReferenceText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final ValueChanged<BoardReference> onTap;
  const ReferenceText(this.text,
      {required this.style, required this.onTap, super.key});
  @override
  State<ReferenceText> createState() => _ReferenceTextState();
}

class _ReferenceTextState extends State<ReferenceText> {
  final _taps = <TapGestureRecognizer>[];
  void _release() {
    for (final r in _taps) {
      r.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  void didUpdateWidget(ReferenceText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text != oldWidget.text) _release();
  }

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    int prev = 0, index = 0;
    for (final m in BoardReference.pattern.allMatches(widget.text)) {
      final label = m[0]!;
      if (m.start > prev) {
        spans.add(TextSpan(text: widget.text.substring(prev, m.start)));
      }
      if (index == _taps.length) {
        _taps.add(TapGestureRecognizer()
          ..onTap = () => widget.onTap(BoardReference.parse(label)));
      }
      spans.add(TextSpan(
          text: label,
          recognizer: _taps[index++],
          style: TextStyle(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: Theme.of(context).colorScheme.primary)));
      prev = m.end;
    }
    spans.add(TextSpan(text: widget.text.substring(prev)));
    return Text.rich(TextSpan(children: spans), style: widget.style);
  }
}
