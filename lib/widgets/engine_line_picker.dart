import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../models/move_entry.dart';

/// Freeze the line and number moves from the displayed position, including
/// variations that start with Black or partway through the game.
Future<int?> chooseLineLength(
    BuildContext context, engine.ChessGame game, List<MoveEntry> entries) {
  final start =
      game.fullmoveNumber * 2 + (game.sideToMove == engine.Color.black ? 1 : 0);
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 580),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t('studio.line'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(t('studio.through')),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 52)),
              onPressed: () => Navigator.pop(context, entries.length),
              icon: const Icon(Icons.playlist_play_rounded),
              label: Text(t('studio.all')),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (int i = 0; i < entries.length; i++)
                  OutlinedButton(
                    key: ValueKey('pv-$i'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(88, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => Navigator.pop(context, i + 1),
                    child: Text(
                        '${(start + i) ~/ 2}${(start + i).isEven ? "." : "..."} ${entries[i].san}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
