import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/study_book.dart';
import '../models/book_view.dart';
import 'app_store.dart';
import 'phone_book_store.dart';

/// Book contents and locations are separate so turning a page never
/// rewrites a whole library. No persistent cache across backup restores.
class BookStore {
  static const books = 'study_books_v1';
  static const readKey = 'study_book_read_v1';
  static Future<Set<int>> readChapters(String id) async {
    await _pending;
    final value = (await _map(readKey))[id];
    return value is List ? value.whereType<int>().toSet() : <int>{};
  }

  static Future<void> setRead(String id, Set<int> chapters) =>
      _edit(readKey, id, chapters.isEmpty ? null : (chapters.toList()..sort()));

  static const places = 'study_book_places_v1';
  static const views = 'study_book_views_v1';
  // '@' cannot occur in a book ID. Store both scopes in one atomic write
  // and let the existing full backup merge views by key.
  static const _layout = '@layout';
  static Future<void>? _pending;

  static Future<BookView> view(String id, {bool authorDefault = false}) async {
    await _pending;
    final map = await _map(views);
    final local = map[id];
    final layout = map[_layout];
    return BookView.fromMap({
      if (layout is Map) ...layout,
      if (authorDefault) 'side': ReadingSide.author.name,
      if (local is Map) ...{'side': local['side'], 'player': local['player']},
    });
  }

  static Future<void> setView(String id, BookView view) =>
      _edit(views, id, view.perspective, layout: view.layout);

  static Future<Map<String, dynamic>> _map(String key) async {
    final raw = await AppStore.instance.getString(key);
    if (raw == null) return {};
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic>) throw FormatException(key);
    // Previews stored a whole layout per book. Use the last stored legacy
    // layout as a common starting point and keep every book's perspective.
    if (key == views && !data.containsKey(_layout)) {
      final old = data.values
          .whereType<Map>()
          .where((v) => v.containsKey('font'))
          .lastOrNull;
      if (old != null) data[_layout] = BookView.fromMap(old).layout;
    }
    return data;
  }

  static Future<void> _edit(String key, String id, Object? value,
      {Map<String, dynamic>? layout}) {
    final job = (_pending ?? Future<void>.value()).then((_) async {
      final store = AppStore.instance;
      if (key == books && store is PhoneBookStore) {
        await store.edit(id, value as Map<String, dynamic>?);
        return;
      }
      final map = await _map(key);
      if (layout != null) map[_layout] = layout;
      if (value == null) {
        if (!map.containsKey(id)) return;
        map.remove(id);
      } else {
        map[id] = value;
      }
      final ok = map.isEmpty
          ? await AppStore.instance.remove(key)
          : await AppStore.instance.setString(key, jsonEncode(map));
      if (!ok) throw StateError(key);
    });
    final pending = job.catchError((Object _) {});
    _pending = pending;
    pending.then((_) {
      if (identical(_pending, pending)) _pending = null;
    });
    return job;
  }

  static Future<Map<String, dynamic>> catalog() async {
    await _pending;
    final store = AppStore.instance;
    if (store is PhoneBookStore) return store.catalog();
    return _map(books);
  }

  static Future<String> source(Map meta) async {
    final store = AppStore.instance;
    if (store is PhoneBookStore) return store.source(meta);
    if (meta['source'] is! String) throw const FormatException('source');
    return meta['source'] as String;
  }

  static Future<StudyBook> validate(String raw) async {
    // Validate moves away from the UI thread for book-sized files.
    if (raw.length < 4096) return StudyBook.parse(raw);
    return compute(StudyBook.parse, raw);
  }

  static Future<void> save(StudyBook book, String raw) async {
    await _edit(books, book.id, {
      'title': book.title,
      'author': book.author,
      'count': book.chapters.length,
      'source': raw
    });
    await _edit(places, book.id, null);
    await _edit(readKey, book.id, null);
  }

  static Future<void> remove(String id) async {
    await _edit(books, id, null);
    await _edit(places, id, null);
    await _edit(views, id, null);
    await _edit(readKey, id, null);
  }

  static Future<void> mark(String id, int chapter, int ply) =>
      _edit(places, id, [chapter, ply]);

  static Future<(int, int)> location(StudyBook book) async {
    await _pending;
    final place = (await _map(places))[book.id];
    if (place case [int chapter, int ply]) {
      if (chapter >= 0 &&
          chapter < book.chapters.length &&
          ply >= 0 &&
          ply <= book.chapters[chapter].steps.length) {
        return (chapter, ply);
      }
    }
    return (0, 0);
  }
}
