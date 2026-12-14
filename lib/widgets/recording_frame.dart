import 'package:flutter/material.dart';

import '../models/move_entry.dart';
import 'move_list.dart';

/// Keep all important content inside the middle 9:16 crop of a tall phone.
/// Regular screen recordings in landscape retain the interactive layout.
class RecordingFrame extends StatelessWidget {
  const RecordingFrame({
    super.key,
    required this.header,
    required this.board,
    required this.moves,
    required this.cursor,
    this.lowerPlayer,
    this.result,
    this.blackFirst = false,
  });

  static PopupMenuItem<String> menuItem() => const PopupMenuItem(
        value: 'vertical',
        child: ListTile(
          leading: Icon(Icons.stay_current_portrait_rounded),
          title: Text('Reels / Shorts'),
          subtitle: Text('9:16 · 1080 × 1920'),
        ),
      );

  final Widget header, board;
  final Widget? lowerPlayer, result;
  final List<MoveEntry> moves;
  final int cursor;
  final bool blackFirst;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // A fixed logical stage also prevents a long name or a system text zoom
    // from changing the placement halfway through the recording.
    return Center(
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: FittedBox(
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: 400,
              height: 400 * 16 / 9,
              child: Column(children: [
                SizedBox(height: lowerPlayer == null ? 84 : 54),
                SizedBox(width: 376, height: 36, child: Center(child: header)),
                SizedBox(
                  height: 372,
                  width: 376,
                  child: Column(children: [board]),
                ),
                if (lowerPlayer != null)
                  SizedBox(
                      width: 376,
                      height: 32,
                      child: Center(child: lowerPlayer)),
                const SizedBox(height: 4),
                Container(
                  height: 40,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    Expanded(
                      child: MoveList(
                        moves: moves,
                        currentIndex: cursor,
                        blackFirst: blackFirst,
                        recording: true,
                        onMoveTap: (_) {},
                      ),
                    ),
                    LinearProgressIndicator(
                      minHeight: 3,
                      value: moves.isEmpty ? 0 : (cursor + 1) / moves.length,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ]),
                ),
                if (result != null) SizedBox(height: 32, child: result),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
