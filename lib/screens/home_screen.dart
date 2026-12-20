import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../widgets/responsive.dart';

import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../models/pgn_parser.dart';
import '../services/file_pick.dart';
import '../services/pgn_import_service.dart';
import '../services/engine/engine_service.dart';
import '../services/settings_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_logo.dart';
import '../widgets/engine_robot.dart';
import 'board_editor_screen.dart';
import 'books_screen.dart';
import 'game_screen.dart';
import 'pgn_import_screen.dart';
import '../widgets/cursors.dart';

/// Ana sekme: hızlı başlangıç eylemleri.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Motora karşı oyunda "Rastgele" rengin kaynağı.
  ///
  /// İşletim sisteminin rastgele kaynağı: her oyunda yeni bir `Random()`
  /// kurulmasının sorun çıkardığı ölçülmedi (40 oyunda iki renk de
  /// geldi), ama telefonda "hep beyaz" görüldü; tohumlamaya bağlı bir
  /// şüphe kalmasın. Testler sırayı bilinen bir kaynakla değiştiriyor.
  @visibleForTesting
  static math.Random random = math.Random.secure();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: LayoutBuilder(builder: _menu)),
      );

  Widget _menu(BuildContext context, BoxConstraints bounds) {
    final scheme = Theme.of(context).colorScheme;
    // Sistem çubukları ve alt menü çıktıktan sonra kalan yüksekliğe göre
    // yalnızca boşlukları ayarla. Gerekirse tüm açıklamalarla kaydırılabilir.
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    final height = bounds.maxHeight / math.max(1.0, scale);
    final room = ((height - 560) / 140).clamp(0.0, 1.0);
    final narrow = bounds.maxWidth < 375;
    final gap = SizedBox(height: 8 + 4 * room);
    final cardPadding = EdgeInsets.symmetric(
        horizontal: narrow ? 12 : 16, vertical: 8 + 8 * room);

    return ContentInset(
      padding: EdgeInsets.symmetric(
          horizontal: narrow ? 16 : 20, vertical: 12 + 12 * room),
      builder: (context, padding) => ListView(
        padding: padding,
        children: [
          Row(
            children: [
              _logo(scheme),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('app.title'),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('app.subtitle'),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12 + 16 * room),
          _primaryCard(
            context,
            compact: height < 610 || narrow,
            title: t('home.playEngine'),
            subtitle: t('home.playEngineSub'),
            onTap: () => _startEngineGame(context),
          ),
          gap,
          _card(
            context,
            padding: cardPadding,
            icon: Icons.content_paste_rounded,
            title: t('home.loadPgn'),
            subtitle: t('home.loadPgnSub'),
            onTap: () => _loadPgn(context),
          ),
          gap,
          _card(
            context,
            padding: cardPadding,
            icon: Icons.grid_on_rounded,
            title: t('home.freeBoard'),
            subtitle: t('home.freeBoardSub'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GameScreen(title: t('home.freeBoard')),
              ),
            ),
          ),
          gap,
          _card(
            context,
            padding: cardPadding,
            icon: Icons.auto_stories_rounded,
            title: t('books.title'),
            subtitle: t('books.subtitle'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BooksScreen()),
            ),
          ),
          gap,
          _card(
            context,
            padding: cardPadding,
            icon: Icons.dashboard_customize_outlined,
            title: t('home.setup'),
            subtitle: t('home.setupSub'),
            onTap: () => _openEditor(context),
          ),
        ],
      ),
    );
  }

  /// Logo, seçili görünümün simgesiyle aynı (bkz. [AppLogo]).
  Widget _logo(ColorScheme scheme) =>
      AppLogo(look: SettingsService.instance.appLook);

  Widget _primaryCard(
    BuildContext context, {
    required bool compact,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final ink = Color.lerp(const Color(0xFF0A101E), scheme.primary, .17)!;
    return Material(
      color: ink,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        mouseCursor: kClickable,
        onTap: onTap,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(
                child: IgnorePointer(
                    child: CustomPaint(
              painter: EngineRobot(scheme.primary),
            ))),
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(16, 12, 10, 12)
                  : const EdgeInsets.fromLTRB(20, 20, 10, 18),
              child: FractionallySizedBox(
                widthFactor: .63,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            height: 1.12,
                            letterSpacing: -.45,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 7),
                    Text(subtitle,
                        style: const TextStyle(
                            color: Color(0xFFDFE5EA),
                            fontSize: 12.5,
                            height: 1.35)),
                    SizedBox(height: compact ? 8 : 14),
                    const DecoratedBox(
                      decoration: ShapeDecoration(
                          color: Color(0xFFFFD790), shape: StadiumBorder()),
                      child: Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                          child: Icon(Icons.arrow_forward_rounded,
                              color: Color(0xFF181F2E), size: 20)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required EdgeInsets padding,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        mouseCursor: kClickable,
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: padding,
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 22, color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------

  Future<void> _openEditor(BuildContext context) async {
    final fen = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => BoardEditorScreen(
          initialFen: engine.ChessGame().fen,
          title: t('home.setup'),
        ),
      ),
    );
    if (fen == null || !context.mounted) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.insights_rounded),
              title: Text(t('common.openInAnalysis')),
              onTap: () => Navigator.pop(sheetContext, 'analyze'),
            ),
            ListTile(
              leading: const Icon(Icons.smart_toy_rounded),
              title: Text(t('home.playEngine')),
              onTap: () => Navigator.pop(sheetContext, 'play'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;

    if (action == 'play') {
      await _startEngineGame(context, fen: fen);
      return;
    }
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            GameScreen(startFen: fen, title: t('home.setupPositionTitle')),
      ),
    );
  }

  Future<void> _startEngineGame(BuildContext context, {String? fen}) async {
    final settings = SettingsService.instance;
    int levelIndex = settings.engineLevel;
    // null = rastgele renk. Son seçim zorluk gibi hatırlanıyor; eskiden
    // pencere her açılışta "Beyaz"la geliyordu.
    engine.Color? color = switch (settings.engineColor) {
      1 => engine.Color.black,
      2 => null,
      _ => engine.Color.white,
    };
    String? startFen = fen;

    final start = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setLocalState) {
          final scheme = Theme.of(context).colorScheme;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('home.playEngine'),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    t('home.difficulty'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    t('home.maiaTitle'),
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t('home.maiaHint'),
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Dokuz puan seviyesi alt alta çok yer kaplıyordu; puanlar
                  // yan yana, seçilenin açıklaması altta.
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final level in EngineLevel.all)
                        if (level.isMaia)
                          ChoiceChip(
                            label: Text(level.name),
                            selected: levelIndex == level.index,
                            showCheckmark: false,
                            onSelected: (_) => setLocalState(() {
                              levelIndex = level.index;
                              settings.engineLevel = level.index;
                            }),
                          ),
                    ],
                  ),
                  // Stockfish seçilince açıklama kalkıyor; sayfa alttan
                  // tutunduğu için üstteki puanlar kayıyor. Kayma
                  // animasyonlu, sıçramasın.
                  AnimatedSize(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    alignment: Alignment.topLeft,
                    child: EngineLevel.all[levelIndex].isMaia
                        ? Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              EngineLevel.all[levelIndex].description,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t('home.stockfishTitle'),
                    style: const TextStyle(fontSize: 14),
                  ),
                  for (int i = 0; i < EngineLevel.all.length; i++)
                    if (!EngineLevel.all[i].isMaia)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        // Zorluk seçilir seçilmez kaydediliyor. Eskiden
                        // yalnızca oyun başlatılırsa kaydediliyordu; geri
                        // çıkan kullanıcı ayarı eski hâlinde buluyordu.
                        // Açılış çalışırken "bu konumdan motora karşı oyna"
                        // zorluk sormadan başladığı için, zorluğu önceden
                        // buradan ayarlayabilmek gerekiyor.
                        onTap: () => setLocalState(() {
                          levelIndex = i;
                          settings.engineLevel = i;
                        }),
                        leading: Icon(
                          levelIndex == i
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: levelIndex == i
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        title: Text(
                          EngineLevel.all[i].name,
                          style: const TextStyle(fontSize: 14),
                        ),
                        subtitle: Text(
                          EngineLevel.all[i].description,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  const SizedBox(height: 12),
                  Text(
                    t('home.yourColor'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 0,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(t('common.white')),
                        ),
                        icon: const Icon(Icons.circle_outlined),
                      ),
                      ButtonSegment(
                        value: 1,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(t('common.black')),
                        ),
                        icon: const Icon(Icons.circle),
                      ),
                      ButtonSegment(
                        value: 2,
                        // Rastgele/Random: Android büyük yazıda son harf kesilmesin.
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(t('common.random')),
                          ),
                        ),
                        icon: const Icon(Icons.casino_outlined),
                      ),
                    ],
                    selected: {
                      color == null ? 2 : (color == engine.Color.white ? 0 : 1),
                    },
                    onSelectionChanged: (selection) => setLocalState(() {
                      // Zorluk gibi seçilir seçilmez kaydediliyor.
                      settings.engineColor = selection.first;
                      switch (selection.first) {
                        case 0:
                          color = engine.Color.white;
                          break;
                        case 1:
                          color = engine.Color.black;
                          break;
                        default:
                          color = null;
                      }
                    }),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    t('home.startPosition'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          startFen == null
                              ? t('home.normalSetup')
                              : t('home.customSetup'),
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (startFen != null)
                        TextButton(
                          onPressed: () => setLocalState(() => startFen = null),
                          child: Text(t('common.reset')),
                        ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => BoardEditorScreen(
                                initialFen: startFen ?? engine.ChessGame().fen,
                                title: t('home.startPosition'),
                              ),
                            ),
                          );
                          if (picked != null) {
                            setLocalState(() => startFen = picked);
                          }
                        },
                        icon: const Icon(
                          Icons.dashboard_customize_outlined,
                          size: 18,
                        ),
                        label: Text(t('home.setup')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(sheetContext, true),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(t('common.start')),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (start != true || !context.mounted) return;
    settings.engineLevel = levelIndex;

    final resolvedColor =
        color ?? (random.nextBool() ? engine.Color.white : engine.Color.black);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          mode: GameMode.versusEngine,
          playerColor: resolvedColor,
          engineLevelIndex: levelIndex,
          startFen: startFen,
        ),
      ),
    );
  }

  /// PGN yükleme: dosyadan ya da metin yapıştırarak.
  Future<void> _loadPgn(BuildContext context) async {
    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: Text(t('pgn.openFile')),
              subtitle: Text(t('pgn.openFileSub')),
              onTap: () => Navigator.pop(sheetContext, 'file'),
            ),
            ListTile(
              leading: const Icon(Icons.content_paste_rounded),
              title: Text(t('pgn.pasteText')),
              subtitle: Text(t('pgn.pasteTextSub')),
              onTap: () => Navigator.pop(sheetContext, 'paste'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return;

    if (source == 'file') {
      await _openPgnFile(context);
    } else {
      await _pastePgn(context);
    }
  }

  Future<void> _openPgnFile(BuildContext context) async {
    final PickedPgn? picked;
    try {
      picked = await PgnImportService.pickFile();
    } catch (error) {
      // Dosya uygun değil: türü, boyutu ya da içeriği.
      if (context.mounted) {
        AppDialogs.snack(context, pickFailureMessage(error));
      }
      return;
    }
    if (!context.mounted) return;
    // İptal sessizdir. Eskiden pencereyi kapatan herkes "dosya
    // okunamadı" hatası görüyordu.
    if (picked == null) return;
    await _handlePgnText(context, picked.content, picked.suggestedListName);
  }

  /// Metni çözümler; tek oyunsa doğrudan açar, çoklu ise içe aktarma
  /// ekranını gösterir.
  Future<void> _handlePgnText(
    BuildContext context,
    String text,
    String suggestedName,
  ) async {
    var variants = 0;
    final games = await AppDialogs.runWithProgress<List<PgnGame>>(
      context,
      message: t('pgn.reading'),
      task: (report) => PgnParser.parseAllAsync(
        text,
        onProgress: (done, total) => report(total == 0 ? 0 : done / total),
        onSkippedVariants: (count) => variants = count,
      ),
    );
    if (!context.mounted) return;

    if (variants > 0) {
      AppDialogs.snack(context, t('pgn.variantSkipped', {'count': variants}));
    }
    if (games.isEmpty) {
      if (variants == 0) AppDialogs.snack(context, t('pgn.noGames'));
      return;
    }
    if (games.length == 1) {
      final game = games.first;
      Navigator.push(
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
            initialWarning: game.warningText,
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PgnImportScreen(games: games, suggestedName: suggestedName),
      ),
    );
  }

  Future<void> _pastePgn(BuildContext context) async {
    String initial = '';
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    if (clipboard?.text != null && clipboard!.text!.contains('.')) {
      initial = clipboard.text!;
    }
    if (!context.mounted) return;

    final pgn = await showDialog<String>(
      context: context,
      builder: (_) => _PgnPasteDialog(initialText: initial),
    );

    if (pgn == null || !context.mounted) return;
    if (pgn.isEmpty) {
      AppDialogs.snack(context, t('home.pgnEmpty'));
      return;
    }
    await _handlePgnText(context, pgn, 'PGN');
  }
}

/// PGN metni yapıştırma penceresi.
///
/// Metin kutusunun denetleyicisi pencerenin kendi State'inde. Eskiden
/// `_pastePgn` içinde kurulup `finally`'de atılıyordu: `showDialog`
/// pencere kapanmaya başlar başlamaz dönüyor, pencere ise kapanma
/// animasyonu boyunca hâlâ çiziliyor ve atılmış denetleyiciye dokunuyordu
/// (hata ayıklama derlemesinde "TextEditingController was used after
/// being disposed"; masaüstünde, kutu odaktayken). 10.4.0'daki açılış
/// formunun çözümü: State'in `dispose`'u pencere gerçekten gidince çalışır.
class _PgnPasteDialog extends StatefulWidget {
  final String initialText;

  const _PgnPasteDialog({required this.initialText});

  @override
  State<_PgnPasteDialog> createState() => _PgnPasteDialogState();
}

class _PgnPasteDialogState extends State<_PgnPasteDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(t('home.loadPgn')),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _controller,
          maxLines: 10,
          minLines: 6,
          style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace'),
          decoration: InputDecoration(hintText: t('home.pgnHint')),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('common.cancel')),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(t('common.open')),
        ),
      ],
    );
  }
}
