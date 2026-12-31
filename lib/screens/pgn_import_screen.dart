import 'package:flutter/material.dart';

import '../widgets/responsive.dart';

import '../l10n/app_strings.dart';
import '../models/pgn_parser.dart';
import '../models/game_filter.dart';
import '../widgets/game_filter_dialog.dart';
import '../widgets/range_dialog.dart';
import '../models/playlist.dart';
import '../services/pgn_import_service.dart';
import '../services/storage_service.dart';
import '../widgets/app_dialogs.dart';
import 'game_screen.dart';
import '../widgets/cursors.dart';

typedef ImportPreview = ({List<PgnGame> games, GameFilter filter});

Future<ImportPreview?> readPgnImport(BuildContext context, String text,
    {GameFilter? chosen}) async {
  var filter = chosen ?? GameFilter.none;
  if (chosen == null && text.length >= PgnParser.prefilterThreshold) {
    final answer = await showDialog<GameFilter>(
        context: context,
        builder: (_) => const GameFilterDialog(
            filter: GameFilter.none, beforeImport: true));
    if (!context.mounted || answer == null) return null;
    filter = answer;
  }
  var variants = 0;
  final games = await AppDialogs.runWithProgress<List<PgnGame>>(context,
      message: t('pgn.reading'),
      task: (report) => PgnParser.parseAllAsync(
            text,
            include: filter.isActive
                ? (game) => filter.matches(PgnImportService.toSavedGame(game))
                : null,
            onProgress: (done, total) => report(total == 0 ? 0 : done / total),
            onSkippedVariants: (count) => variants = count,
          ));
  if (!context.mounted) return null;
  if (variants > 0) {
    AppDialogs.snack(context, t('pgn.variantSkipped', {'count': variants}));
  }
  if (games.isEmpty && !filter.isActive && chosen == null) {
    if (variants == 0) AppDialogs.snack(context, t('pgn.noGames'));
    return null;
  }
  return (games: games, filter: filter);
}

/// Bir PGN dosyasındaki oyunları listeler; seçilenleri kaydeder ya da açar.
class PgnImportScreen extends StatefulWidget {
  final List<PgnGame> games;
  final GameFilter initialFilter;
  final String? sourceText;

  /// Yeni liste adı önerisi (dosya adından üretilir).
  final String suggestedName;

  const PgnImportScreen({
    super.key,
    required this.games,
    required this.suggestedName,
    this.initialFilter = GameFilter.none,
    this.sourceText,
  });

  @override
  State<PgnImportScreen> createState() => _PgnImportScreenState();
}

class _PgnImportScreenState extends State<PgnImportScreen> {
  bool _saving = false;
  bool _hidePartial = false;
  late GameFilter _filter = widget.initialFilter;
  late List<PgnGame> _games = widget.games;
  late bool _prefiltered = widget.sourceText != null && _filter.isActive;
  (int, int)? _range;

  // Only remember deviations from the default. Hidden games never enter
  // either save path. Re-reading a file preserves manual selections by number.
  final Map<int, bool> _choices = {};
  int _number(int i) => _games[i].sourceNumber ?? i + 1;
  bool _selected(int i) => _choices[_number(i)] ?? _games[i].isClean;
  late int _partialCount = _games.where((g) => !g.isClean).length;
  late List<int> _shown = _visible();

  List<int> _visible() {
    final range = _range;
    return [
      for (int i = 0; i < _games.length; i++)
        if ((!_hidePartial || _games[i].isClean) &&
            (range == null ||
                (_number(i) >= range.$1 && _number(i) <= range.$2)) &&
            (_prefiltered ||
                !_filter.isActive ||
                _filter.matches(PgnImportService.toSavedGame(_games[i]))))
          i,
    ];
  }

  List<PgnGame> get _selectedGames => [
        for (final i in _shown)
          if (_selected(i)) _games[i]
      ];

  void _toggleAll() {
    final value = !_shown.every(_selected);
    setState(() {
      for (final i in _shown) {
        _choices[_number(i)] = value;
      }
    });
  }

  Future<void> _apply(GameFilter filter) async {
    if (_prefiltered) {
      final source =
          await readPgnImport(context, widget.sourceText!, chosen: filter);
      if (!mounted || source == null) return;
      _games = source.games;
      _partialCount = _games.where((g) => !g.isClean).length;
      _prefiltered = filter.isActive;
    }
    setState(() {
      _filter = filter;
      _shown = _visible();
    });
  }

  Future<void> _editFilter() async {
    final choice = await showDialog<GameFilter>(
        context: context, builder: (_) => GameFilterDialog(filter: _filter));
    if (mounted && choice != null) await _apply(choice);
  }

  Future<void> _editRange() async {
    if (_games.isEmpty) return;
    final max = _number(_games.length - 1);
    final result = await showDialog<(int, int, bool)>(
        context: context,
        builder: (_) => RangeDialog(
            min: 1,
            max: max,
            title: t('pgn.range'),
            hint: t('lists.rangeHint', {'min': 1, 'max': max})));
    if (!mounted || result == null) return;
    if (result.$1 < 1 || result.$2 > max) {
      AppDialogs.snack(context, t('puzzles.rangeInvalid'));
      return;
    }
    setState(() {
      _range = (result.$1, result.$2);
      _shown = _visible();
    });
  }

  Future<void> _openGame(PgnGame game) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          uciMoves: game.uciMoves,
          variations: game.variations,
          pgnTags: game.headers,
          startFen: game.startFen,
          title: game.title,
          // Oyuncusu olmayan oyunda ad (Event) üst çubukta kalıyor.
          showTitle: game.white == '?' && game.black == '?',
          initialResult: game.result,
          whiteName: game.white == '?' ? null : game.white,
          blackName: game.black == '?' ? null : game.black,
        ),
      ),
    );
  }

  Future<void> _saveAsNewList() async {
    final games = _selectedGames;
    if (games.isEmpty) return;

    final name = await AppDialogs.prompt(
      context,
      title: t('pgn.saveAsNewList'),
      label: t('game.listName'),
      initialValue: widget.suggestedName,
    );
    if (name == null || !mounted) return;

    setState(() => _saving = true);
    try {
      await PgnImportService.saveAsNewList(name, games);
    } catch (_) {
      // Disk dolduğunda yazma başarısız oluyor. Eskiden hata hiç
      // yakalanmıyordu: çark sonsuza kadar dönüyor, kullanıcı ne
      // "kaydedildi" ne de bir hata görüyordu.
      if (!mounted) return;
      setState(() => _saving = false);
      AppDialogs.snack(context, t('lists.saveFailed'));
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    AppDialogs.snack(context, t('pgn.saved', {'count': games.length}));
    Navigator.pop(context, true);
  }

  Future<void> _addToExisting() async {
    final games = _selectedGames;
    if (games.isEmpty) return;

    final playlists = await StorageService.instance.loadPlaylists();
    if (!mounted) return;
    if (playlists.isEmpty) {
      AppDialogs.snack(context, t('pgn.noListYet'));
      return;
    }

    final target = await showDialog<Playlist>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(t('pgn.chooseList')),
        children: [
          for (final playlist in playlists)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, playlist),
              child: Text(
                '${playlist.name}  ·  '
                '${t('lists.gameCount', {'count': playlist.games.length})}',
              ),
            ),
        ],
      ),
    );
    if (target == null || !mounted) return;

    setState(() => _saving = true);
    final int added;
    try {
      added = await PgnImportService.addToList(target.id, games);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppDialogs.snack(context, t('lists.saveFailed'));
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    AppDialogs.snack(context, t('pgn.saved', {'count': added}));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = _shown;
    final selectedCount = shown.where(_selected).length;
    final allSelected = shown.isNotEmpty && selectedCount == shown.length;
    final filtering = _filter.isActive || _range != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(t('pgn.importTitle')),
        actions: [
          // Süzgeç çipiyle karışmasın diye simgeli: bu bir eylem,
          // aşağıdaki ise listeyi daraltan bir anahtar.
          TextButton.icon(
            onPressed: _saving || shown.isEmpty ? null : _toggleAll,
            icon: Icon(
              allSelected
                  ? Icons.remove_done_rounded
                  : Icons.checklist_rtl_rounded,
              size: 20,
            ),
            label: Text(
              allSelected ? t('pgn.clearSelection') : t('pgn.selectAll'),
            ),
          ),
        ],
      ),
      // Liste tüm genişliği kaplıyor, ortalama kendi dolgusuyla
      // yapılıyor: aksi hâlde kaydırma alanı da daralıyor ve imleç
      // pencerenin kenarına yakınken fare tekerleği hiçbir şey yapmıyor.
      // Üstteki özet, süzgeç ve alttaki düğmeler kaydırılmadığı için
      // eskisi gibi ortalanmış duruyor.
      body: SafeArea(top:false,child:Column(
        children: [
          ContentWidth(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              padding: const EdgeInsets.only(left: 12, right: 4),
              decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          t(filtering ? 'pgn.matches' : 'pgn.foundGames', {
                            'count': filtering ? shown.length : _games.length,
                            'selected': selectedCount
                          }),
                          style: TextStyle(
                              fontSize: 12.5,
                              color: scheme.onSecondaryContainer)),
                      if (filtering)
                        Text(
                            [
                              if (_filter.isActive) gameFilterSummary(_filter),
                              if (_range case (final start, final end))
                                t('pgn.rangeLabel', {'from': start, 'to': end})
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSecondaryContainer))
                    ])),
                IconButton(
                    tooltip: t('lists.filterGames'),
                    icon: Icon(_filter.isActive
                        ? Icons.filter_alt_rounded
                        : Icons.filter_alt_outlined),
                    onPressed: _saving ? null : _editFilter),
                IconButton(
                    tooltip: t('pgn.range'),
                    icon: const Icon(Icons.format_list_numbered_rounded),
                    onPressed: _saving || _games.isEmpty ? null : _editRange),
                if (filtering)
                  IconButton(
                      tooltip: t('lists.filterClear'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _saving
                          ? null
                          : () {
                              _range = null;
                              _apply(GameFilter.none);
                            }),
              ]),
            ),
          ),
          if (_partialCount > 0)
            ContentWidth(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: FilterChip(
                    selected: _hidePartial,
                    showCheckmark: false,
                    avatar: Icon(
                      _hidePartial
                          ? Icons.filter_alt_rounded
                          : Icons.filter_alt_off_rounded,
                      size: 18,
                    ),
                    label: Text(
                      t('pgn.hidePartial', {'count': _partialCount}),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    onSelected: (value) => setState(() {
                      _hidePartial = value;
                      _shown = _visible();
                    }),
                  ),
                ),
              ),
            ),
          Expanded(
            child: shown.isEmpty
                ? Center(child: Text(t('lists.noMatch')))
                : ContentInset(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    builder: (context, padding) => ListView.builder(
                      key: const Key('pgnGameList'),
                      padding: padding,
                      itemCount: shown.length,
                      itemBuilder: (context, index) => _gameTile(
                        shown[index],
                        _games[shown[index]],
                        scheme,
                      ),
                    ),
                  ),
          ),
          ContentWidth(
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        // Kaydedilecek küme `_selectedGames`; süzgeç
                        // açıkken seçili ama gizli oyunlar buna girmiyor.
                        // Düğmeler `_selected`e bakarsa, gizlenen oyunlar
                        // yüzünden kaydedilecek bir şey kalmadığında bile
                        // etkin görünüp hiçbir şey yapmıyorlar.
                        onPressed: _saving || selectedCount == 0
                            ? null
                            : _addToExisting,
                        icon: const Icon(Icons.playlist_add_rounded, size: 20),
                        label: Text(t('pgn.addToList')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _saving || selectedCount == 0
                            ? null
                            : _saveAsNewList,
                        icon: const Icon(
                          Icons.create_new_folder_outlined,
                          size: 20,
                        ),
                        label: Text(t('pgn.newList')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      )),
    );
  }

  Widget _gameTile(int index, PgnGame game, ColorScheme scheme) {
    final selected = _selected(index);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.12)
            : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          mouseCursor: kClickable,
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() {
            _choices[_number(index)] = !selected;
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 22,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        game.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text('#${_number(index)}  ',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: scheme.onSurfaceVariant)),
                          Text(
                            t('lists.moveCount', {'count': game.moveCount}),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (game.result != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              game.result == '1/2-1/2' ? '½-½' : game.result!,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (game.subtitle.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                game.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (game.fenRejected)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            t('pgn.fenIgnored'),
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.error,
                            ),
                          ),
                        ),
                      if (game.skippedCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            t('pgn.partial', {'count': game.skippedCount}),
                            style: TextStyle(fontSize: 11, color: scheme.error),
                          ),
                        ),
                      if (game.unclosed)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            t('pgn.unclosed'),
                            style: TextStyle(fontSize: 11, color: scheme.error),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: t('pgn.preview'),
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  onPressed: () => _openGame(game),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
