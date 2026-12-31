import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'app_store.dart';

/// Android rewrites its preferences XML even for a small setting. Keep book
/// bodies outside that file. Publish a new manifest only after the bodies are
/// durable. The rest of the app and full backups still see the old JSON map.
class PhoneBookStore extends PrefsStore {
  PhoneBookStore(this.directory);
  final Directory directory;
  static const booksKey = 'study_books_v1';
  File get _manifest => File('${directory.path}/catalog.json');
  File _body(String name) {
    if (!RegExp(r'^body-[0-9]+-[0-9]+\.json$').hasMatch(name)) {
      throw const FormatException('book reference');
    }
    return File('${directory.path}/$name');
  }

  Future<Map<String, dynamic>> _index() async {
    if (!await _manifest.exists()) {
      final old = await super.getString(booksKey);
      if (old == null) return {};
      final decoded = await compute(_decode, old);
      await _commit(decoded);
      // Read back and verify before removing the legacy copy.
      final saved = await _readIndex();
      for (final id in decoded.keys) {
        if (await source(saved[id]) != decoded[id]['source']) {
          await _manifest.delete();
          throw const FileSystemException('book migration');
        }
      }
      await super.remove(booksKey);
      return saved;
    }
    return _readIndex();
  }

  static Map<String, dynamic> _decode(String raw) =>
      jsonDecode(raw) as Map<String, dynamic>;
  Future<Map<String, dynamic>> _readIndex() async =>
      _decode(await _manifest.readAsString());
  Future<String> source(Map meta) =>
      _body(meta['body'] as String).readAsString();
  Future<Map<String, dynamic>> catalog() => _index();

  Future<void> _commit(Map<String, dynamic> records) async {
    await directory.create(recursive: true);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final next = <String, dynamic>{};
    var n = 0;
    for (final e in records.entries) {
      final meta = Map<String, dynamic>.from(e.value as Map);
      if (meta.containsKey('source')) {
        final raw = meta.remove('source') as String;
        final name = 'body-$stamp-${n++}.json';
        await _body(name).writeAsString(raw, flush: true);
        meta['body'] = name;
      } else {
        if (!await _body(meta['body'] as String).exists()) {
          throw const FormatException('book body');
        }
      }
      next[e.key] = meta;
    }
    final tmp = File('${_manifest.path}.tmp');
    await tmp.writeAsString(jsonEncode(next), flush: true);
    await tmp.rename(_manifest.path);
    final live = {for (final row in next.values) row['body']};
    try {
      await for (final f in directory.list(followLinks: false)) {
        final name = f.uri.pathSegments.last;
        if (f is File && name.startsWith('body-') && !live.contains(name)) {
          await f.delete();
        }
      }
    } on FileSystemException {
      // Unreferenced bodies will be collected on the next commit.
    }
  }

  Future<void> edit(String id, Map<String, dynamic>? value) async {
    final records = await _index();
    if (value == null) {
      records.remove(id);
    } else {
      records[id] = value;
    }
    await _commit(records);
  }

  @override
  Future<String?> getString(String key) async {
    if (key != booksKey) return super.getString(key);
    final records = await _index();
    if (records.isEmpty) return null;
    for (final meta in records.values) {
      meta['source'] = await source(meta);
      meta.remove('body');
    }
    return compute(jsonEncode, records);
  }

  @override
  Future<bool> setString(String key, String value) async {
    if (key != booksKey) return super.setString(key, value);
    final records = await compute(_decode, value);
    if (records.values.any((row) => row is! Map || row['source'] is! String)) {
      throw const FormatException('book backup');
    }
    await _commit(records);
    await super.remove(booksKey);
    return true;
  }

  @override
  Future<Map<String, Object>> readAll() async {
    final all = await super.readAll();
    all.remove(booksKey);
    final raw = await getString(booksKey);
    if (raw != null) all[booksKey] = raw;
    return all;
  }

  @override
  Future<bool> remove(String key) async {
    if (key == booksKey) await _commit({});
    return super.remove(key);
  }

  @override
  Future<void> clear() async {
    await _commit({});
    await super.clear();
  }
}
