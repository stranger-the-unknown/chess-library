import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/book_view.dart';
import '../models/study_book.dart';
import '../widgets/player_side.dart';
import '../services/display_orientation.dart';

Future<void> showBookOptions(
    BuildContext context,
    ValueNotifier<BookView> prefs,
    ValueChanged<BookView> onChanged,
    StudyBook book,
    BookLine chapter) {
  final counts = <String, int>{};
  for (final line in book.chapters) {
    for (final name in [line.white, line.black].whereType<String>()) {
      counts[name] = (counts[name] ?? 0) + 1;
    }
  }
  final players = counts.keys.toList()
    ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 620),
    builder: (context) => SafeArea(
        child: ValueListenableBuilder<BookView>(
      valueListenable: prefs,
      builder: (context, view, _) {
        final theme = Theme.of(context);
        final tracking = view.player.isNotEmpty;
        final matched = tracking
            ? book.chapters.where((c) => view.matchedSide(c) != null).length
            : 0;
        Future<void> choosePlayer() async {
          final player = await askPlayerSide(context,
              current: view.player, suggestions: players.take(4).toList());
          if (context.mounted && player != null) {
            onChanged(prefs.value.copyWith(player: player));
          }
        }

        Widget group<T>(String title, Map<T, String> labels, T? selected,
                ValueChanged<T> select) =>
            Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t(title),
                          style: theme.textTheme.labelLarge
                              ?.copyWith(color: theme.colorScheme.primary)),
                      const SizedBox(height: 4),
                      Wrap(spacing: 8, children: [
                        for (final entry in labels.entries)
                          ChoiceChip(
                              label: Text(t(entry.value)),
                              selected: entry.key == selected,
                              onSelected: (_) => select(entry.key))
                      ]),
                    ]));
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                  child: Text(t('books.options'),
                      style: theme.textTheme.titleLarge)),
              IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context))
            ]),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
                key: const Key('book-guides'),
                contentPadding: EdgeInsets.zero,
                title: Text(t('books.guides')),
                subtitle: Text(t('books.guideHelp')),
                value: view.guides,
                onChanged: (v) => onChanged(view.copyWith(guides: v))),
            group(
                'books.perspective',
                const {
                  ReadingSide.white: 'common.white',
                  ReadingSide.black: 'common.black',
                  ReadingSide.author: 'books.authorSide'
                },
                tracking ? null : view.side,
                (side) => onChanged(view.copyWith(side: side, player: ''))),
            ListTile(
              key: const Key('book-player'),
              dense: true,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              tileColor: theme.colorScheme.surfaceContainerHigh,
              selected: tracking,
              leading: const Icon(Icons.person_outline),
              title: Text(tracking
                  ? t('lists.playerSideNamed', {'name': view.player})
                  : t('lists.playerSide')),
              subtitle: Text(players.isEmpty
                  ? t('books.noPlayers')
                  : tracking
                      ? t('books.matches',
                          {'count': matched, 'total': book.chapters.length})
                      : t('books.trackHelp')),
              enabled: players.isNotEmpty || tracking,
              trailing: tracking
                  ? IconButton(
                      tooltip: t('lists.playerSideRemove'),
                      icon: const Icon(Icons.close),
                      onPressed: () => onChanged(view.copyWith(player: '')))
                  : const Icon(Icons.chevron_right),
              onTap: choosePlayer,
            ),
            if (tracking && view.matchedSide(chapter) == null)
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                      t('books.fallback', {
                        'color': t(view.flippedFor(chapter)
                            ? 'common.black'
                            : 'common.white')
                      }),
                      style: theme.textTheme.bodySmall)),
            const Divider(height: 28),
            Text(t('books.savedView'), style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            if (DisplayOrientation.mobile)
              group(
                  'books.rotation',
                  const {
                    ReadingRotation.portrait: 'books.portrait',
                    ReadingRotation.landscape: 'books.landscape'
                  },
                  view.rotation ?? DisplayOrientation.standard,
                  (rotation) => onChanged(view.copyWith(rotation: rotation))),
            group(
                'books.vertical',
                const {false: 'books.top', true: 'books.bottom'},
                view.bottom,
                (v) => onChanged(view.copyWith(bottom: v))),
            group(
                'books.horizontal',
                const {false: 'books.left', true: 'books.right'},
                view.right,
                (v) => onChanged(view.copyWith(right: v))),
            Row(children: [
              Expanded(
                  child: Text(t('books.size'),
                      style: TextStyle(fontSize: view.font.toDouble()))),
              IconButton(
                  tooltip: t('books.smaller'),
                  icon: const Icon(Icons.text_decrease),
                  onPressed: view.font <= 14
                      ? null
                      : () => onChanged(view.copyWith(font: view.font - 2))),
              Text('${view.font}'),
              IconButton(
                  tooltip: t('books.larger'),
                  icon: const Icon(Icons.text_increase),
                  onPressed: view.font >= 26
                      ? null
                      : () => onChanged(view.copyWith(font: view.font + 2))),
            ]),
          ]),
        );
      },
    )),
  );
}
