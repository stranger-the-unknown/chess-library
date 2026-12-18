import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/book_view.dart';
import '../services/display_orientation.dart';

Future<void> showBookOptions(BuildContext context,
    ValueNotifier<BookView> prefs, ValueChanged<BookView> onChanged) {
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
        Widget group<T>(String title, Map<T, String> labels, T selected,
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
            group(
                'books.perspective',
                const {
                  ReadingSide.white: 'common.white',
                  ReadingSide.black: 'common.black',
                  ReadingSide.author: 'books.authorSide'
                },
                view.side,
                (side) => onChanged(view.copyWith(side: side))),
            if (DisplayOrientation.mobile)
              group(
                  'books.rotation',
                  const {
                    ReadingRotation.auto: 'books.auto',
                    ReadingRotation.portrait: 'books.portrait',
                    ReadingRotation.landscape: 'books.landscape'
                  },
                  view.rotation,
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
            const SizedBox(height: 10),
            Text(t('books.savedView'), style: theme.textTheme.bodySmall),
          ]),
        );
      },
    )),
  );
}
