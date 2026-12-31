import 'package:flutter/material.dart';

import '../widgets/responsive.dart';

import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/playlist.dart';
import '../services/pgn_import_service.dart';
import '../services/storage_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/black_side_badge.dart';
import '../widgets/player_side.dart';
import 'playlist_detail_screen.dart';
import 'playlist_order_screen.dart';
import '../widgets/cursors.dart';

/// Kayıtlı oyun listeleri.
class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({super.key});

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  final StorageService _storage = StorageService.instance;
  List<Playlist> _playlists = [];

  /// Siyah tarafından okunan listelerin kimlikleri.
  Set<String> _black = const {};

  /// Liste kimliği → "oyuncunun gözünden oku" adı.
  Map<String, String> _players = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // PGN içe aktarma gibi başka ekranlardaki değişiklikler de yansısın.
    _storage.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _storage.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final playlists = (await _storage.loadPlaylists()).toList();
    final black = await _storage.blackPlaylists();
    final players = await _storage.playlistPlayers();
    if (!mounted) return;
    setState(() {
      _playlists = playlists;
      _black = black;
      _players = Map<String, String>.from(players);
      _loading = false;
    });
  }

  /// Diske yazan bir işi çalıştırır; başarısız olursa kullanıcıya söyler.
  ///
  /// `StorageService._save` cihazda yer kalmadığında hata fırlatıyor.
  /// Oluşturma, yeniden adlandırma ve silme bunu yakalamıyordu: işlem ya
  /// sessizce düşüyor ya da kırmızı ekran veriyordu.
  Future<bool> _guard(Future<void> Function() task) async {
    try {
      await task();
      return true;
    } catch (_) {
      if (mounted) AppDialogs.snack(context, t('lists.saveFailed'));
      return false;
    }
  }

  Future<void> _create() async {
    final name = await AppDialogs.prompt(
      context,
      title: t('lists.newList'),
      label: t('game.listName'),
    );
    if (name == null) return;
    if (!await _guard(() => _storage.createPlaylist(name))) return;
    await _load();
  }

  Future<void> _rename(Playlist playlist) async {
    final name = await AppDialogs.prompt(
      context,
      title: t('common.rename'),
      label: t('game.listName'),
      initialValue: playlist.name,
    );
    if (name == null) return;
    if (!await _guard(() => _storage.renamePlaylist(playlist.id, name))) {
      return;
    }
    await _load();
  }

  /// Listenin oyunları siyahın gözünden açılsın mı?
  Future<void> _toggleBlack(Playlist playlist) async {
    final black = !_black.contains(playlist.id);
    if (!await _guard(() => _storage.setPlaylistBlack(playlist.id, black))) {
      return;
    }
    await _load();
  }

  /// Listenin oyunları adı yazılan oyuncunun gözünden açılsın.
  Future<void> _pickPlayer(Playlist playlist) async {
    final name = await askPlayerSide(context, current: _players[playlist.id]);
    if (name == null) return;
    if (!await _guard(() => _storage.setPlaylistPlayer(playlist.id, name))) {
      return;
    }
    await _load();
  }

  Future<void> _delete(Playlist playlist) async {
    final confirmed = await AppDialogs.confirm(
      context,
      title: t('lists.deleteList'),
      message: t('lists.deleteListMessage', {
        'name': playlist.name,
        'count': playlist.games.length,
      }),
      confirmLabel: t('common.delete'),
      destructive: true,
    );
    if (!confirmed) return;
    if (!await _guard(() => _storage.deletePlaylist(playlist.id))) return;
    await _load();
  }

  /// Sıralama ekranı: tutamaçla sürükle, düğmeyle en üste al.
  Future<void> _openOrder() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PlaylistOrderScreen()),
    );
    await _load();
  }

  /// Listeyi en üste taşır; sıralama ekranına girmeden.
  Future<void> _moveToTop(Playlist playlist) async {
    final ids = [
      playlist.id,
      for (final p in _playlists)
        if (p.id != playlist.id) p.id,
    ];
    if (!await _guard(() => _storage.reorderPlaylists(ids))) return;
    await _load();
  }

  /// Listeyi PGN dosyası olarak kaydeder; kaydedilemezse panoya kopyalar.
  Future<void> _exportPgn(Playlist playlist) async {
    if (playlist.games.isEmpty) {
      AppDialogs.snack(context, t('lists.exportEmpty'));
      return;
    }

    String? path;
    Object? failure;
    try {
      path = await AppDialogs.runWithProgress<String?>(
        context,
        message: t('lists.exporting'),
        task: (report) => PgnImportService.exportPlaylist(
          playlist,
          onProgress: (done, total) => report(total == 0 ? 0 : done / total),
        ),
      );
    } catch (error) {
      failure = error;
    }
    if (!mounted) return;

    if (failure != null) {
      await Clipboard.setData(ClipboardData(text: buildListPgn(playlist)));
      if (mounted) AppDialogs.snack(context, t('lists.exportFallback'));
      return;
    }
    AppDialogs.snack(
      context,
      path == null ? t('lists.exportCancelled') : t('lists.exported'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(t('lists.title')),
        actions: [
          // Açılış başlıklarındaki "Başlıkları sırala"nın karşılığı.
          if (_playlists.length > 1)
            IconButton(
              tooltip: t('lists.order'),
              icon: const Icon(Icons.swap_vert_rounded),
              onPressed: _openOrder,
            ),
          IconButton(
            tooltip: t('lists.newList'),
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: _create,
          ),
        ],
      ),
      body: SafeArea(top:false,child:_body(scheme)),
    );
  }

  Widget _body(ColorScheme scheme) {
    return _loading
          ? const Center(child: CircularProgressIndicator())
          : _playlists.isEmpty
              ? _empty(scheme)
              : ContentInset(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  builder: (context, padding) => ListView.separated(
                    padding: padding,
                    itemCount: _playlists.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final playlist = _playlists[index];
                      return Material(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          mouseCursor: kClickable,
                          borderRadius: BorderRadius.circular(16),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PlaylistDetailScreen(
                                    playlistId: playlist.id),
                              ),
                            );
                            await _load();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.folder_rounded,
                                    color: scheme.secondary,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Ad satırı yalnızca adın: etiketler
                                      // alttaki sayı satırında. Eskiden
                                      // adın yanındaydılar ve dar telefonda
                                      // ada yer bırakmıyorlardı ("Siyah" +
                                      // uzun oyuncu adıyla ad harf harf
                                      // alt alta diziliyordu).
                                      Text(
                                        playlist.name,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      // Sığmayan etiket alt satıra iniyor.
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            // Okunan sayısı listeye girmeden
                                            // görünsün; eskiden listenin
                                            // içindeki süzgeç şeridindeydi
                                            // ve orada hem yer kaplıyordu
                                            // hem de ancak girince
                                            // görülüyordu.
                                            t('lists.gameCountRead', {
                                              'count': playlist.games.length,
                                              'read': playlist.games
                                                  .where((g) => g.read)
                                                  .length,
                                            }),
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                          if (_black.contains(playlist.id))
                                            BlackSideBadge(
                                              tooltip:
                                                  t('lists.blackSideShort'),
                                              margin: EdgeInsets.zero,
                                            ),
                                          if (_players[playlist.id] != null)
                                            PlayerSideBadge(
                                              name: _players[playlist.id]!,
                                              margin: EdgeInsets.zero,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'rename') _rename(playlist);
                                    if (value == 'toTop') _moveToTop(playlist);
                                    if (value == 'black') _toggleBlack(playlist);
                                    if (value == 'player') _pickPlayer(playlist);
                                    if (value == 'export') _exportPgn(playlist);
                                    if (value == 'delete') _delete(playlist);
                                  },
                                  itemBuilder: (context) => [
                                    PopupMenuItem(
                                      value: 'rename',
                                      child: Text(t('common.rename')),
                                    ),
                                    PopupMenuItem(
                                      value: 'toTop',
                                      enabled: index > 0,
                                      child: Text(t('openings.moveToTop')),
                                    ),
                                    // İşaretliyse bu listenin oyunları
                                    // siyahın gözünden açılıyor.
                                    CheckedPopupMenuItem<String>(
                                      value: 'black',
                                      checked: _black.contains(playlist.id),
                                      child: Text(t('lists.blackSide')),
                                    ),
                                    PopupMenuItem(
                                      value: 'player',
                                      child: Text(
                                        _players[playlist.id] == null
                                            ? t('lists.playerSide')
                                            : t('lists.playerSideNamed', {
                                                'name': _players[playlist.id],
                                              }),
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'export',
                                      child: Text(t('lists.exportPgn')),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(t('common.delete')),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
  }


  Widget _empty(ColorScheme scheme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.folder_open_rounded,
              size: 48,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              t('lists.empty'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              t('lists.emptyHint'),
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add_rounded),
              label: Text(t('lists.createList')),
            ),
          ],
        ),
      ),
    );
  }
}
