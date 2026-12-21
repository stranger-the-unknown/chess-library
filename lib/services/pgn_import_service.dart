import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import 'package:flutter/foundation.dart';

import '../l10n/app_strings.dart';
import 'file_pick.dart';

import '../models/pgn_parser.dart';
import '../models/playlist.dart';
import 'storage_service.dart';

/// PGN dosyalarını açar ve içindeki oyunları listelere kaydeder.
class PgnImportService {
  PgnImportService._();

  static const maxBytes = 64 * 1024 * 1024;

  /// Kullanıcıya PGN dosyası seçtirir ve içeriği metin olarak döner.
  ///
  /// İptal edilirse `null`; dosya uygun değilse [PickException].
  static Future<PickedPgn?> pickFile() async {
    final picked = await pickTextFile(extensions: const ['pgn', 'txt'], maxBytes: maxBytes);
    if (picked == null) return null;
    return PickedPgn(name: picked.name, content: picked.content);
  }

  /// Listeyi PGN dosyası olarak kaydeder.
  ///
  /// Kullanıcı bir konum seçer; iptal ederse ya da platform kaydetme
  /// penceresini desteklemiyorsa `null` döner (çağıran panoya kopyalamaya
  /// düşebilir).
  static Future<String?> exportPlaylist(
    Playlist playlist, {
    void Function(int done, int total)? onProgress,
  }) async {
    final text = await buildListPgnAsync(playlist, onProgress: onProgress);
    if (text.trim().isEmpty) return null;

    final safeName =
        playlist.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return FilePicker.platform.saveFile(
      fileName:
          '${safeName.isEmpty ? t('file.defaultGamesName') : safeName}.pgn',
      bytes: Uint8List.fromList(utf8.encode(text)),
    );
  }

  /// Seçilen oyunları yeni bir listeye yazar ve listeyi döner.
  static Future<Playlist> saveAsNewList(String listName, List<PgnGame> games) {
    return StorageService.instance.createPlaylistWithGames(
      listName,
      games.map(toSavedGame).toList(),
    );
  }

  /// Seçilen oyunları var olan bir listeye ekler; eklenen sayıyı döner.
  static Future<int> addToList(String playlistId, List<PgnGame> games) {
    return StorageService.instance.addGames(
      playlistId,
      games.map(toSavedGame).toList(),
    );
  }

  static SavedGame toSavedGame(PgnGame game) {
    final white = game.white == '?' ? null : game.white;
    final black = game.black == '?' ? null : game.black;
    var name = game.title.trim();
    if (name.isEmpty || name == '?' || name == '-') {
      name = 'PGN';
    }
    return SavedGame(
      name: name,
      uciMoves: game.uciMoves,
      variations: game.variations,
      createdAt: DateTime.now(),
      result: game.result,
      startFen: game.startFen,
      white: white,
      black: black,
      tags: game.headers,
      note: game.subtitle.isEmpty ? null : game.subtitle,
    );
  }
}

/// Bir listedeki tüm oyunları tek bir PGN metnine dönüştürür.
String buildListPgn(Playlist playlist) {
  final buffer = StringBuffer();
  for (final game in playlist.games) {
    buffer.write(_gameToPgn(playlist, game));
    buffer.writeln();
  }
  return buffer.toString();
}

/// [buildListPgn] ile aynı çıktıyı verir, ama arada olay döngüsüne dönerek
/// arayüzü dondurmaz ve ilerlemeyi bildirir. Büyük listelerde bunu kullan.
Future<String> buildListPgnAsync(
  Playlist playlist, {
  void Function(int done, int total)? onProgress,
}) async {
  final buffer = StringBuffer();
  final total = playlist.games.length;

  for (int i = 0; i < total; i++) {
    buffer.write(_gameToPgn(playlist, playlist.games[i]));
    buffer.writeln();

    if (i % 20 == 19 || i == total - 1) {
      onProgress?.call(i + 1, total);
      await Future<void>.delayed(Duration.zero);
    }
  }
  return buffer.toString();
}

String _gameToPgn(Playlist playlist, SavedGame game) {
  final tags = Map<String, String>.from(game.tags);
  final event = tags['Event']?.trim();
  if (event == null || event.isEmpty || event == '?' || event == '-') {
    tags['Event'] = playlist.name;
  }
  // Oyuncular kartta göründüğü gibi (alan, başlık ya da "A - B" biçimindeki
  // eski ad). Hiç oyuncu yoksa oyunun adı Event'e yazılıyor ve oyuncular
  // "?" kalıyor: dosya geri alınınca oyun aynı adla geliyor. Eskiden ad
  // White'a yazılıyordu; geri alınan oyunun adı "Oyun 2026-… - ?" oluyor,
  // beyaz oyuncusu da o ad çıkıyordu.
  final white = game.resolvedWhite;
  final black = game.resolvedBlack;
  if (white != null) tags['White'] = white;
  if (black != null) tags['Black'] = black;
  if (white == null && black == null && game.name.trim().isNotEmpty) {
    tags['Event'] = game.name.trim();
  }
  final date = tags['Date']?.trim();
  if (date == null || date.isEmpty || date == '?' || date.startsWith('?')) {
    final utc = tags['UTCDate']?.trim();
    tags['Date'] = (utc != null && utc.isNotEmpty && !utc.startsWith('?'))
        ? utc
        : game.createdAt
            .toIso8601String()
            .substring(0, 10)
            .replaceAll('-', '.');
  }
  if (game.result != null) tags['Result'] = game.result!;
  return PgnParser.buildPgn(
    uciMoves: game.uciMoves,
    variations: game.variations,
    startFen: game.startFen,
    result: game.result,
    tags: tags,
  );
}

/// Seçilen dosyanın adı ve içeriği.
class PickedPgn {
  final String name;
  final String content;

  const PickedPgn({required this.name, required this.content});

  /// Dosya adından uzantısız liste adı üretir.
  String get suggestedListName {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    return base.trim().isEmpty ? name : base.trim();
  }
}
