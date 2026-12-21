import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_store.dart';
import 'corrupt_data.dart';
import 'prefs_write.dart';

import '../models/playlist.dart';
import '../models/playlist_filters.dart';

/// Oyun listelerini cihazda saklar.
///
/// Listeler kimlikle (id) adreslenir; böylece bir liste yeniden
/// adlandırıldığında içindeki oyunlar kaybolmaz.
///
/// Bir [ChangeNotifier]'dır: veri değiştiğinde açık ekranlar haberdar olur
/// ve kendini tazeler (ör. PGN dosyasından yeni liste oluşturulduğunda
/// "Listelerim" sekmesi anında güncellenir).
class StorageService extends ChangeNotifier {
  static final StorageService instance = StorageService._();
  StorageService._();

  static const _key = 'playlists_v2';
  static const _legacyKey = 'playlists';

  List<Playlist>? _cache;

  /// Siyah tarafından okunan listelerin kimlikleri (bkz. [blackPlaylists]).
  static const _blackKey = 'playlists_black_v1';

  /// "Oyuncunun gözünden oku" adları (bkz. [playlistPlayers]).
  static const _playerKey = 'playlists_player_v1';
  Map<String, String>? _players;
  Set<String>? _black;

  /// 9.0.0'da kaldırılan analiz listelerinin anahtarı.
  ///
  /// Özellik gitti; telefonlarda kalan veri kimsenin göremediği bir yer
  /// kaplıyor, ilk açılışta bir kereliğine siliniyor.
  static const _legacyAnalysisKey = 'analysis_lists_v1';

  /// Bellekteki önbelleği boşaltır ve açık ekranları uyarır.
  ///
  /// Yedek geri yüklendiğinde ve testlerde soğuk başlangıç için kullanılır.
  void resetCache() {
    _cache = null;
    _black = null;
    _players = null;
    notifyListeners();
  }

  /// Çakışan oyun kimliklerini onarır; bir şey değiştiyse true döner.
  bool _repairDuplicateIds(List<Playlist> playlists) {
    bool changed = false;
    final seen = <String>{};
    for (final playlist in playlists) {
      for (int i = 0; i < playlist.games.length; i++) {
        final game = playlist.games[i];
        if (seen.add(game.id)) continue;
        playlist.games[i] = SavedGame(
          name: game.name,
          uciMoves: game.uciMoves,
          variations: game.variations,
          createdAt: game.createdAt,
          result: game.result,
          startFen: game.startFen,
          white: game.white,
          black: game.black,
          note: game.note,
          read: game.read,
          favorite: game.favorite,
          tags: game.tags,
        );
        seen.add(playlist.games[i].id);
        changed = true;
      }
    }
    return changed;
  }

  /// Kullanıcının kendi listeleri.
  Future<List<Playlist>> loadPlaylists() async {
    if (_cache != null) return _cache!;
    final prefs = await SharedPreferences.getInstance();
    // Kaldırılan analiz listelerinden kalan veri bir kereliğine gidiyor.
    if (prefs.containsKey(_legacyAnalysisKey)) {
      await prefs.remove(_legacyAnalysisKey);
    }

    final store = AppStore.instance;
    final raw = await store.getString(_key);
    if (raw != null) {
      // Bozuk ya da yarım yazılmış bir kayıt yüzünden "Listelerim"
      // sekmesi hiç açılmasın: çözümlenemeyen veri bir kenara konuyor,
      // uygulama boş listeyle açılıyor. Eski veri silinmiyor, elle
      // kurtarılabilsin diye ayrı bir anahtara taşınıyor.
      try {
        _cache = (jsonDecode(raw) as List)
            .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        await store.setString('$_key${AppStore.quarantineSuffix}', raw);
        await store.remove(_key);
        corruptRecords.value++;
        _cache = <Playlist>[];
        return _cache!;
      }
      if (_repairDuplicateIds(_cache!)) await _save(notify: false);
      return _cache!;
    }

    final legacy = await store.getString(_legacyKey);
    if (legacy != null) {
      // v2 kaydı 9.0.3'te korunmuştu; eski anahtar açıkta kalmıştı.
      _cache = await readOrQuarantine<List<Playlist>>(
        _legacyKey,
        legacy,
        (decoded) => (decoded as List)
            .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        () => <Playlist>[],
      );
      await _save(notify: false);
      await store.remove(_legacyKey);
      return _cache!;
    }

    _cache = <Playlist>[];
    return _cache!;
  }

  /// Kimliğine göre liste.
  Future<Playlist?> playlistById(String id) async {
    final lists = await loadPlaylists();
    for (final playlist in lists) {
      if (playlist.id == id) return playlist;
    }
    return null;
  }

  /// Diske yazar; yazma başarısız olursa bir kez daha dener.
  ///
  /// `setString` disk dolduğunda ya da depo kilitliyken `false` dönüyor
  /// ve eskiden bu sessizce yutuluyordu: kullanıcı kaydettiğini sanıp
  /// veriyi kaybedebilirdi. Şimdi tekrar deniyor, yine olmazsa hata
  /// fırlatıyor — çağıran yolun sessizce "kaydedildi" demesindense
  /// görünür bir hata iyidir.
  Future<void> _save({bool notify = true}) async {
    final payload = jsonEncode(_cache!.map((p) => p.toJson()).toList());
    final ok = await writeString(_key, payload);
    if (!ok) throw StateError('listeler diske yazılamadı');
    if (notify) notifyListeners();
  }

  Future<Playlist> createPlaylist(String name) async {
    final playlists = await loadPlaylists();
    final playlist = Playlist(name: name);
    playlists.add(playlist);
    await _save();
    return playlist;
  }

  Future<void> renamePlaylist(String id, String name) async {
    final playlists = await loadPlaylists();
    final index = playlists.indexWhere((p) => p.id == id);
    if (index == -1) return;
    playlists[index].name = name;
    await _save();
  }

  /// Listeleri [ids] sırasına dizer (listeler ekranındaki sıra).
  ///
  /// Sıra kaydın kendisi: liste dizisi yeni sırayla yazılıyor, ayrı bir
  /// sıra anahtarı yok; yedekte de öyle taşınıyor. [ids] içinde olmayan
  /// bir liste (ör. sıralama ekranı açıkken içe aktarılan) sonda, eski
  /// sırasıyla kalıyor; bilinmeyen kimlikler yok sayılıyor.
  Future<void> reorderPlaylists(List<String> ids) async {
    final playlists = await loadPlaylists();
    final rank = <String, int>{
      for (var i = 0; i < ids.length; i++) ids[i]: i,
    };
    final ordered = [
      for (final playlist in playlists)
        if (rank.containsKey(playlist.id)) playlist,
    ]..sort((a, b) => rank[a.id]!.compareTo(rank[b.id]!));
    final next = [
      ...ordered,
      for (final playlist in playlists)
        if (!rank.containsKey(playlist.id)) playlist,
    ];
    if (!next.indexed.any((e) => playlists[e.$1] != e.$2)) return;
    playlists
      ..clear()
      ..addAll(next);
    await _save();
  }

  Future<void> deletePlaylist(String id) async {
    final playlists = await loadPlaylists();
    playlists.removeWhere((p) => p.id == id);
    await _save();
    // Silinen listenin işaretleri asılı kalmasın.
    await setPlaylistBlack(id, false);
    await setPlaylistPlayer(id, null);
    await setPlaylistFilters(id, const PlaylistFilters());
  }

  static const _filterKey = 'playlists_filters_v1';

  // Serialize read-modify-write across lists. A quick clear followed by
  // back and re-open must see the clear, not the older selection.
  Future<void>? _filterWrites;

  Future<Map<String, dynamic>> _filterMap() async {
    final raw = await AppStore.instance.getString(_filterKey);
    if (raw == null) return {};
    return readOrQuarantine<Map<String, dynamic>>(
      _filterKey,
      raw,
      (data) => Map<String, dynamic>.from(data as Map),
      () => {},
    );
  }

  Future<PlaylistFilters> playlistFilters(String id) async {
    await _filterWrites;
    return PlaylistFilters.fromJson((await _filterMap())[id]);
  }

  Future<void> setPlaylistFilters(String id, PlaylistFilters filters) {
    final write = (_filterWrites ?? Future<void>.value()).then((_) async {
      final map = await _filterMap();
      if (filters.isEmpty) {
        if (map.remove(id) == null) return;
      } else {
        map[id] = filters.toJson();
      }
      final ok = map.isEmpty
          ? await AppStore.instance.remove(_filterKey)
          : await AppStore.instance.setString(_filterKey, jsonEncode(map));
      if (!ok) throw StateError('Liste filtresi kaydedilemedi');
    });
    // The caller handles a failed save. Keep later writes usable.
    final pending = write.catchError((Object _) {});
    _filterWrites = pending;
    pending.then((_) {
      if (identical(_filterWrites, pending)) _filterWrites = null;
    });
    return write;
  }

  /// Siyah tarafından okunan listeler (kimlikleri).
  ///
  /// Varsayılan beyaz: listedeki oyunlar tahta beyazın gözünden açılıyor.
  /// Listenin menüsündeki "Siyah tarafından oku" işaretliyse o listenin
  /// oyunları siyahın gözünden açılıyor. Açılışlardaki siyah tarafının
  /// (`openings_black_v1`) karşılığı; ama işaret listenin **kimliğine**
  /// bağlı, adına değil: listelerin adı tekil değil ve yeniden
  /// adlandırılabiliyor.
  ///
  /// Listelerin kendi kaydına (`playlists_v2`) alan olarak eklenmedi: eski
  /// bir sürüm listeleri yeniden yazdığında tanımadığı alanı düşürürdü.
  /// Ayrı küme olarak tam yedekte taşınıyor, birleştirmede birleşimi
  /// alınıyor.
  Future<Set<String>> blackPlaylists() async {
    if (_black != null) return _black!;
    _black = (await AppStore.instance.getStringList(_blackKey) ??
            const <String>[])
        .toSet();
    return _black!;
  }

  /// Liste kimliği → "oyuncunun gözünden oku" için yazılan ad.
  ///
  /// Adı yazılan oyuncunun oynadığı oyunlarda tahta onun tarafından
  /// açılıyor (kural `listGameFlipped`). Siyah işareti gibi listenin
  /// kimliğine bağlı ve listelerin kaydının dışında, ayrı anahtarda; tam
  /// yedekte taşınıyor, birleştirmede yedekteki ad geçerli.
  Future<Map<String, String>> playlistPlayers() async {
    if (_players != null) return _players!;
    final raw = await AppStore.instance.getString(_playerKey);
    return _players = raw == null
        ? <String, String>{}
        : await readOrQuarantine<Map<String, String>>(
            _playerKey,
            raw,
            (decoded) => Map<String, String>.from(decoded as Map),
            () => <String, String>{},
          );
  }

  /// [name] boş ya da null ise listenin oyuncusu kaldırılır.
  Future<void> setPlaylistPlayer(String id, String? name) async {
    final current = Map<String, String>.from(await playlistPlayers());
    final value = name?.trim() ?? '';
    final changed = value.isEmpty
        ? current.remove(id) != null
        : current[id] != value;
    if (!changed) return;
    if (value.isNotEmpty) current[id] = value;
    _players = current;
    final ok = await AppStore.instance.setString(_playerKey, jsonEncode(current));
    if (!ok) throw StateError('liste oyuncusu diske yazılamadı');
    notifyListeners();
  }

  Future<void> setPlaylistBlack(String id, bool black) async {
    final current = Set<String>.from(await blackPlaylists());
    final changed = black ? current.add(id) : current.remove(id);
    if (!changed) return;
    _black = current;
    final ok =
        await AppStore.instance.setStringList(_blackKey, current.toList()..sort());
    if (!ok) throw StateError('liste işareti diske yazılamadı');
    notifyListeners();
  }

  Future<void> addGame(String playlistId, SavedGame game) =>
      addGames(playlistId, [game]);

  Future<int> addGames(String playlistId, List<SavedGame> games) async {
    if (games.isEmpty) return 0;
    final playlists = await loadPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) return 0;
    final target = playlists[index].games;
    final start = target.length;
    target.addAll(games);
    try {
      await _save();
    } catch (_) {
      // An import retry must not append a second copy to a dirty cache.
      if (target.length >= start + games.length &&
          identical(target[start], games.first)) {
        target.removeRange(start, start + games.length);
      }
      rethrow;
    }
    return games.length;
  }

  Future<Playlist> createPlaylistWithGames(
    String name,
    List<SavedGame> games,
  ) async {
    final playlists = await loadPlaylists();
    final playlist = Playlist(name: name, games: List<SavedGame>.from(games));
    playlists.add(playlist);
    try {
      await _save();
    } catch (_) {
      playlists.remove(playlist);
      rethrow;
    }
    return playlist;
  }

  Future<void> updateGame(String playlistId, SavedGame game) async {
    final playlists = await loadPlaylists();
    final playlist = playlists.firstWhere(
      (p) => p.id == playlistId,
      orElse: () => Playlist(name: ''),
    );
    final index = playlist.games.indexWhere((g) => g.id == game.id);
    if (index == -1) return;
    playlist.games[index] = game;
    await _save();
  }

  Future<SavedGame?> _findGame(String playlistId, String gameId) async {
    final playlist = await playlistById(playlistId);
    if (playlist == null) return null;
    for (final game in playlist.games) {
      if (game.id == gameId) return game;
    }
    return null;
  }

  Future<bool> toggleGameRead(String playlistId, String gameId) async {
    final game = await _findGame(playlistId, gameId);
    if (game == null) return false;
    game.read = !game.read;
    await _save();
    return game.read;
  }

  Future<void> setAllRead(String playlistId, bool read) async {
    final playlists = await loadPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) return;
    for (final game in playlists[index].games) {
      game.read = read;
    }
    await _save();
  }

  Future<bool> toggleGameFavorite(String playlistId, String gameId) async {
    final game = await _findGame(playlistId, gameId);
    if (game == null) return false;
    game.favorite = !game.favorite;
    await _save();
    return game.favorite;
  }

  Future<int> markManyRead(
    String playlistId,
    Iterable<String> gameIds, {
    required bool read,
  }) async {
    final playlists = await loadPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) return 0;
    final wanted = gameIds.toSet();
    int changed = 0;
    for (final game in playlists[index].games) {
      if (!wanted.contains(game.id)) continue;
      if (game.read == read) continue;
      game.read = read;
      changed++;
    }
    if (changed > 0) await _save();
    return changed;
  }

  Future<void> deleteGame(String playlistId, String gameId) async {
    final playlists = await loadPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) return;
    playlists[index].games.removeWhere((g) => g.id == gameId);
    await _save();
  }

  Future<void> moveGame(
    String fromPlaylistId,
    String toPlaylistId,
    String gameId,
  ) async {
    if (fromPlaylistId == toPlaylistId) return;
    final playlists = await loadPlaylists();
    final from = playlists.indexWhere((p) => p.id == fromPlaylistId);
    final to = playlists.indexWhere((p) => p.id == toPlaylistId);
    if (from == -1 || to == -1) return;
    final index = playlists[from].games.indexWhere((g) => g.id == gameId);
    if (index == -1) return;
    final game = playlists[from].games.removeAt(index);
    playlists[to].games.add(game);
    await _save();
  }
}
