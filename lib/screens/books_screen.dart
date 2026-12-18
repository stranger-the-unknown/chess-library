import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/study_book.dart';
import '../services/book_store.dart';
import '../services/file_pick.dart';
import '../widgets/app_dialogs.dart';
import 'book_reader.dart';

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});
  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  Map<String, dynamic> _books = {};
  StudyBook? _sample;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(() async {
      final raw =
          await rootBundle.loadString('assets/books/f7_${Strings.code}.json');
      _sample = StudyBook.parse(raw);
      _books = await BookStore.catalog();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on FormatException catch (error) {
      if (mounted) {
        AppDialogs.snack(
            context,
            t('books.invalid',
                {'field': error.source == null ? error.message : 'JSON'}));
      }
    } on PickException catch (error) {
      if (mounted) AppDialogs.snack(context, pickFailureMessage(error));
    } catch (error) {
      if (mounted) {
        AppDialogs.snack(context,
            t(error is StateError ? 'books.saveError' : 'books.readError'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(StudyBook book) async {
    final place = await BookStore.location(book);
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => BookReader(book: book, initial: place)));
  }

  Future<void> _import(bool paste) => _run(() async {
        final raw = paste
            ? await AppDialogs.prompt(context,
                title: t('books.paste'), maxLines: 5)
            : (await pickTextFile(
                    extensions: const ['json', 'txt'],
                    maxBytes: StudyBook.maxBytes))
                ?.content;
        if (raw == null || !mounted) return;
        final book = await BookStore.validate(raw);
        if (!mounted) return;
        if (book.id == BookStore.demoId) throw const FormatException('id');
        if (_books.containsKey(book.id) &&
            !await AppDialogs.confirm(context,
                title: t('books.replace'),
                message: t('books.replaceText'),
                destructive: true,
                confirmLabel: t('books.replace'))) {
          return;
        }
        await BookStore.save(book, raw);
        _books = await BookStore.catalog();
        if (mounted) await _open(book);
      });

  Future<void> _delete(String id, String name) => _run(() async {
        if (!await AppDialogs.confirm(context,
            title: t('common.delete'),
            message: t('books.remove', {'name': name}),
            confirmLabel: t('common.delete'),
            destructive: true)) {
          return;
        }
        await BookStore.remove(id);
        _books = await BookStore.catalog();
      });

  Widget _item(String name, String description, VoidCallback onTap,
      {String? id}) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        leading: Container(
            width: 44,
            height: 54,
            decoration: BoxDecoration(
                color: id == null
                    ? scheme.primaryContainer
                    : scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.auto_stories_rounded,
                color: id == null
                    ? scheme.onPrimaryContainer
                    : scheme.onSecondaryContainer)),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(description),
        trailing: id == null
            ? const Icon(Icons.chevron_right_rounded)
            : IconButton(
                tooltip: t('common.delete'),
                onPressed: () => _delete(id, name),
                icon: const Icon(Icons.delete_outline)),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(t('books.title'))),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 700),
                    child: AbsorbPointer(
                        absorbing: _busy,
                        child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Wrap(spacing: 10, runSpacing: 8, children: [
                                FilledButton.icon(
                                    onPressed: () => _import(false),
                                    icon: const Icon(Icons.file_open_outlined),
                                    label: Text(t('books.file'))),
                                OutlinedButton.icon(
                                    onPressed: () => _import(true),
                                    icon: const Icon(Icons.content_paste),
                                    label: Text(t('books.paste'))),
                              ]),
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
                                  child: Text(t('books.guide'))),
                              if (_busy &&
                                  ModalRoute.isCurrentOf(context) == true)
                                const LinearProgressIndicator(),
                              for (final entry in _books.entries)
                                _stored(entry.key, entry.value),
                              if (_sample case final sample?)
                                _item(
                                    sample.title,
                                    "${t('books.example')} · ${t('books.count', {
                                          'n': sample.chapters.length
                                        })}",
                                    () => _run(() => _open(sample))),
                            ]))))),
      );

  Widget _stored(String id, Object? data) {
    final meta = data is Map ? data : const {};
    final title = meta['title'] is String ? meta['title'] as String : id;
    return _item(
        title,
        [
          if (meta['author'] is String && meta['author'] != '') meta['author'],
          t('books.count', {'n': meta['count'] ?? '?'})
        ].join(' · '),
        () => _run(() async {
              if (meta['source'] is! String) {
                throw const FormatException('source');
              }
              final book = await BookStore.validate(meta['source']);
              if (book.id != id) throw const FormatException('id');
              if (mounted) await _open(book);
            }),
        id: id);
  }
}
