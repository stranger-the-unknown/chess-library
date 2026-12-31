import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../widgets/responsive.dart';

import '../l10n/app_strings.dart';
import '../models/chess_engine.dart' as engine;
import '../services/backup_service.dart';
import '../services/android_sound.dart';
import '../services/linux_sound.dart';
import '../services/sound_service.dart';
import '../services/settings_service.dart';
import '../services/file_pick.dart';
import '../services/text_file_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_logo.dart';
import '../widgets/look_picker.dart';
import '../widgets/tone_picker.dart';
import '../widgets/picker_panel.dart';
import '../widgets/piece_widget.dart';
import '../widgets/cursors.dart';
import '../widgets/board_background.dart';
import '../widgets/cinematic_board.dart' show TileFinish, BoardPlinth, BoardCamera;

/// Görünüm ve davranış ayarları.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SettingsService _settings = SettingsService.instance;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(t('nav.settings'))),
      body: SafeArea(top:false,child:AnimatedBuilder(
        animation: _settings,
        builder: (context, _) => ContentInset(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          builder: (context, padding) => ListView(
            padding: padding,
            children: [
              _section(t('settings.appearance')),
              _card([
                ListTile(
                  leading: const Icon(Icons.brightness_6_rounded),
                  title: Text(t('settings.theme')),
                  subtitle: Text(t(_settings.tone.label)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    final tone = await chooseTone(
                        context, _settings.tone, _settings.appLook);
                    if (tone != null) _settings.tone = tone;
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                // Renkler ve uygulamanın simgesi birlikte değişiyor.
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: Text(t('settings.look')),
                  subtitle: Text(t('look.${_settings.appLook.id}')),
                  trailing: AppLogo(look: _settings.appLook, size: 36),
                  onTap: _pickLook,
                ),
              ]),
              const SizedBox(height: 8),
              _card([
                ListTile(
                  leading: const Icon(Icons.language_rounded),
                  title: Text(t('settings.language')),
                  subtitle: Text(switch (_settings.language) {
                    AppLanguage.turkish => t('settings.languageTurkish'),
                    AppLanguage.english => t('settings.languageEnglish'),
                    AppLanguage.system => t('settings.languageSystem'),
                  }),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _pickLanguage,
                ),
              ]),
              const SizedBox(height: 8),
              _card([
                ListTile(
                  leading: const Icon(Icons.grid_view_rounded),
                  title: Text(t('settings.boardTheme')),
                  subtitle: Text(BoardAssets.label(_settings.boardTheme)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _pickBoard,
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.extension_rounded),
                  title: Text(t('settings.pieceSet')),
                  subtitle: Text(BoardAssets.label(_settings.pieceSet)),
                  trailing: SizedBox(
                    width: 76,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        PieceWidget(
                          piece: const engine.Piece(
                            engine.PieceType.knight,
                            engine.Color.white,
                          ),
                          size: 26,
                        ),
                        PieceWidget(
                          piece: const engine.Piece(
                            engine.PieceType.queen,
                            engine.Color.black,
                          ),
                          size: 26,
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                  onTap: _pickPieceSet,
                ),
              ]),
              const SizedBox(height: 8),
              _card([
                // Tahta boyutu yalnızca masaüstünde ve yan yerleşimin
                // gerçekten sığdığı pencerede soruluyor.
                //
                // Telefonda ve tablette sorulmuyor: pencere yeniden
                // boyutlandırılamadığı için "sığanın tamamı"ndan başka
                // doğru cevap yok. "Hamle yerleşimi" seçeneği de tamamen
                // kaldırıldı; geniş pencerede hamleler her zaman yanda.
                if (Layout.isDesktop && Layout.isTwoColumn(context))
                  ListTile(
                    leading: const Icon(Icons.crop_square_rounded),
                    title: Text(t('settings.boardSize')),
                    subtitle: Text(t('settings.boardSizeSub')),
                    trailing: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: 0,
                          label: Text(t('settings.boardSizeSmall')),
                        ),
                        ButtonSegment(
                          value: 1,
                          label: Text(t('settings.boardSizeMedium')),
                        ),
                        ButtonSegment(
                          value: 2,
                          label: Text(t('settings.boardSizeLarge')),
                        ),
                      ],
                      selected: {_settings.boardSize},
                      onSelectionChanged: (value) =>
                          _settings.boardSize = value.first,
                    ),
                  ),
                SwitchListTile(
                  secondary: const Icon(Icons.view_in_ar_rounded),
                  title: Text(t('studio.3d')),
                  subtitle: Text(t('studio.3dSub')),
                  value: _settings.cinematic,
                  onChanged: (value) => _settings.cinematic = value,
                ),
                if (_settings.cinematic)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('studio.camera'), style: Theme.of(context).textTheme.titleSmall),
                      Wrap(spacing: 8, children: [
                        for (final angle in BoardAngle.values)
                          ChoiceChip(
                            label: Text(angle.label),
                            selected: _settings.boardAngle == angle,
                            onSelected: (_) => _settings.boardAngle = angle,
                          ),
                      ]),
                      const SizedBox(height: 8),
                      Text(t('studio.boardModel'), style: Theme.of(context).textTheme.titleSmall),
                      Wrap(spacing: 8, children: [
                        for (final model in BoardModel.values)
                          ChoiceChip(
                            avatar: ClipOval(child: SizedBox.square(
                              dimension: 22,
                              child: Stack(fit: StackFit.expand, children: [
                                BoardBackground(board: model == BoardModel.gallery
                                    ? _settings.galleryBoard
                                    : model.surface ?? _settings.boardTheme),
                                if (model != BoardModel.current)
                                  CustomPaint(painter: TileFinish(model)),
                              ]),
                            )),
                            label: Text(switch (model) {
                              BoardModel.current => t('studio.current'),
                              BoardModel.walnut => t('studio.walnut'),
                              BoardModel.palace => t('studio.palace'),
                              BoardModel.obsidian => t('studio.obsidian'),
                              BoardModel.gallery => _settings.boardModel == model
                                  ? '${t('studio.gallery')} · ${BoardAssets.label(_settings.galleryBoard)}'
                                  : t('studio.gallery'),
                            }),
                            selected: _settings.boardModel == model,
                            onSelected: (_) {
                              if (model == BoardModel.gallery) {
                                _pickBoard(gallery: true);
                              } else {
                                _settings.boardModel = model;
                              }
                            },
                          ),
                      ]),
                    ]),
                  ),
                if (_settings.cinematic)
                  SwitchListTile(
                    secondary: const Icon(Icons.shield_rounded),
                    title: Text(t('studio.soldiers')),
                    subtitle: Text(t('studio.soldiersSub')),
                    value: _settings.soldiers,
                    onChanged: (value) => _settings.soldiers = value,
                  ),
                if (_settings.cinematic && _settings.soldiers)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Wrap(spacing: 8, children: [
                      for (final army in ArmySet.values)
                        ChoiceChip(
                          label: Text(switch (army) {
                            ArmySet.citadel => t('studio.citadel'),
                            ArmySet.ivory => t('studio.ivory'),
                            ArmySet.fantasy => t('studio.fantasy'),
                            ArmySet.modern => t('studio.modern'),
                            ArmySet.miniature => t('studio.miniature'),
                          }),
                          selected: _settings.army == army,
                          onSelected: (_) => _settings.army = army,
                        ),
                    ]),
                  ),
                if (_settings.cinematic)
                  SwitchListTile(
                    secondary: const Icon(Icons.auto_awesome_rounded),
                    title: Text(t('studio.duels')),
                    subtitle: Text(t('studio.duelsSub')),
                    value: _settings.duels,
                    onChanged: _settings.animateMoves
                        ? (value) => _settings.duels = value
                        : null,
                  ),
                SwitchListTile(
                  secondary: const Icon(Icons.tag_rounded),
                  title: Text(t('settings.coordinates')),
                  subtitle: Text(t('settings.coordinatesSub')),
                  value: _settings.showCoordinates,
                  onChanged: (value) => _settings.showCoordinates = value,
                ),
                if (_settings.cinematic && _settings.showCoordinates)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('studio.style'), style: Theme.of(context).textTheme.titleSmall),
                      Wrap(spacing: 8, children: [
                        for (final style in CoordinateStyle.values)
                          ChoiceChip(
                            label: Text(style.label),
                            selected: _settings.coordinateStyle == style,
                            onSelected: (_) => _settings.coordinateStyle = style,
                          ),
                      ]),
                    ]),
                  ),
                SwitchListTile(
                  secondary: const Icon(Icons.north_east_rounded),
                  title: Text(t('settings.engineArrows')),
                  subtitle: Text(t('settings.engineArrowsSub')),
                  value: _settings.showEngineArrows,
                  onChanged: (value) => _settings.showEngineArrows = value,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.radio_button_checked_rounded),
                  title: Text(t('settings.legalMoves')),
                  value: _settings.showLegalMoves,
                  onChanged: (value) => _settings.showLegalMoves = value,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.highlight_rounded),
                  title: Text(t('settings.lastMove')),
                  value: _settings.highlightLastMove,
                  onChanged: (value) => _settings.highlightLastMove = value,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.touch_app_outlined),
                  title: Text(t('studio.selection')),
                  value: _settings.highlightSelected,
                  onChanged: (value) => _settings.highlightSelected = value,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.center_focus_strong_rounded),
                  title: Text(t('studio.target')),
                  value: _settings.highlightTarget,
                  onChanged: (value) => _settings.highlightTarget = value,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.animation_rounded),
                  title: Text(t('settings.animations')),
                  value: _settings.animateMoves,
                  onChanged: (value) => _settings.animateMoves = value,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.today_rounded),
                  title: Text(t('settings.dailyCount')),
                  subtitle: Text(t('settings.dailyCountSub')),
                  value: _settings.showDailyCount,
                  onChanged: (value) => _settings.showDailyCount = value,
                ),
                SwitchListTile(
                  key: const Key('resultAtEnd'),
                  secondary: const Icon(Icons.emoji_events_outlined),
                  title: Text(t('settings.resultAtEnd')),
                  subtitle: Text(t('settings.resultAtEndSub')),
                  value: _settings.resultAtEnd,
                  onChanged: (value) => _settings.resultAtEnd = value,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.help_outline_rounded),
                  title: Text(t('settings.confirmations')),
                  subtitle: Text(t('settings.confirmationsSub')),
                  value: _settings.askConfirmations,
                  onChanged: (value) => _settings.askConfirmations = value,
                ),
              ]),
              const SizedBox(height: 16),
              // "İzle"nin hızı; açılışlar ve oyun listeleri ayrı ayrı.
              _section(t('settings.watchSection')),
              _card([
                _watchSpeedTile(
                  key: const Key('watchSpeed-openings'),
                  icon: Icons.menu_book_outlined,
                  title: t('settings.watchOpenings'),
                  value: _settings.openingWatchSpeed,
                  onChanged: (value) => _settings.openingWatchSpeed = value,
                ),
                const Divider(indent: 56),
                _watchSpeedTile(
                  key: const Key('watchSpeed-games'),
                  icon: Icons.library_books_outlined,
                  title: t('settings.watchGames'),
                  value: _settings.gameWatchSpeed,
                  onChanged: (value) => _settings.gameWatchSpeed = value,
                ),
              ]),
              const SizedBox(height: 16),
              // Motorun kendiliğinden açıldığı iki yer; ikisi de
              // varsayılan açık (10.8.0'daki davranış).
              _section(t('settings.engineSection')),
              _card([
                SwitchListTile(
                  key: const Key('resumeEngineAfterWatch'),
                  secondary: const Icon(Icons.replay_rounded),
                  title: Text(t('settings.resumeEngineAfterWatch')),
                  subtitle: Text(t('settings.resumeEngineAfterWatchSub')),
                  value: _settings.resumeEngineAfterWatch,
                  onChanged: (value) =>
                      _settings.resumeEngineAfterWatch = value,
                ),
                const Divider(indent: 56),
                SwitchListTile(
                  key: const Key('exploreStartsEngine'),
                  secondary: const Icon(Icons.alt_route_rounded),
                  title: Text(t('settings.exploreStartsEngine')),
                  subtitle: Text(t('settings.exploreStartsEngineSub')),
                  value: _settings.exploreStartsEngine,
                  onChanged: (value) => _settings.exploreStartsEngine = value,
                ),
              ]),
              const SizedBox(height: 16),
              _section(
                t(
                  SettingsService.vibrationSupported
                      ? 'settings.soundVibrationSection'
                      : 'settings.soundSection',
                ),
              ),
              _card([
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_rounded),
                  title: Text(t('settings.sound')),
                  // Açıklama yalnızca titreşimin olduğu yerde anlamlı.
                  // Linux'ta ses çalacak komut bulunamadıysa bu yazıyor:
                  // anahtar açıkken sessizlik bir hata gibi görünmesin.
                  subtitle: SoundService.useSystemPlayer &&
                          LinuxSound.instance.unavailable
                      ? Text(
                          t('settings.soundPlayerMissing', {
                            'players': LinuxSound.players.join(', '),
                          }),
                          style: TextStyle(color: scheme.error),
                        )
                      // Android'de yüklenemeyen ses sessizce geçmesin.
                      : SoundService.useSoundPool &&
                              AndroidSound.instance.unavailable
                          ? Text(
                              t('settings.soundLoadFailed', {
                                'error': AndroidSound.instance.failure,
                              }),
                              style: TextStyle(color: scheme.error),
                            )
                          : SettingsService.vibrationSupported
                              ? Text(t('settings.soundSub'))
                              : null,
                  value: _settings.soundEnabled,
                  onChanged: (value) => _settings.soundEnabled = value,
                ),
                if (SoundService.useSoundPool) ...[
                  const Divider(indent: 56),
                  ListTile(
                    leading: const Icon(Icons.graphic_eq_rounded),
                    title: Text(t('settings.soundBalance')),
                    subtitle: DropdownButton<int>(
                      isExpanded: true,
                      value: _settings.soundBalance,
                      items: [
                        for (final (index, label) in const [
                          'settings.soundAuto',
                          'settings.soundBalanced',
                          'settings.soundOriginal',
                        ].indexed)
                          DropdownMenuItem(value: index, child: Text(t(label))),
                      ],
                      onChanged: !_settings.soundEnabled ? null : (value) {
                        if (value != null) _settings.soundBalance = value;
                      },
                    ),
                  ),
                ],
                if (SettingsService.vibrationSupported) ...[
                  const Divider(indent: 56),
                  SwitchListTile(
                    secondary: const Icon(Icons.vibration_rounded),
                    title: Text(t('settings.vibration')),
                    value: _settings.vibrationEnabled,
                    // Ses kapalıyken anahtar sönük: titreşim zaten
                    // kapandı ve oradan açılamaz.
                    onChanged: _settings.soundEnabled
                        ? (value) => _settings.vibrationEnabled = value
                        : null,
                  ),
                ],
              ]),
              const SizedBox(height: 16),
              _section(t('backup.section')),
              _card([
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: Text(t('backup.export')),
                  subtitle: Text(t('backup.exportHint')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _exportBackup,
                ),
                ListTile(
                  leading: const Icon(Icons.settings_backup_restore_rounded),
                  title: Text(t('backup.import')),
                  subtitle: Text(t('backup.importHint')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _importBackup,
                ),
                // Geri dönüşü olmayan tek işlem; rengiyle de belli olsun.
                ListTile(
                  leading: Icon(
                    Icons.delete_forever_outlined,
                    color: scheme.error,
                  ),
                  title: Text(
                    t('backup.wipe'),
                    style: TextStyle(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(t('backup.wipeHint')),
                  onTap: _wipeAll,
                ),
              ]),
              const SizedBox(height: 16),
              _section(t('settings.about')),
              _card([
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: Text(t('app.title')),
                  subtitle: Text(
                    t('settings.aboutText', {'version': appVersionName}),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.balance_rounded),
                  title: Text(t('settings.license')),
                  subtitle: Text(
                    t('settings.licenseText'),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ]),
            ],
          ),
        ),
      )),
    );
  }

  /// Görünüm seçimi. Uygulamanın renkleri hemen değişir; simgeyi
  /// uygulamanın kökü ayarı izleyerek değiştirir (bkz. main.dart).
  Future<void> _pickLook() async {
    final look = await showLookPicker(context, _settings.appLook);
    if (look != null) _settings.appLook = look;
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Text(
        Strings.upper(title),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// İzleme hızı satırı: başlık ve açılır listede beş hız.
  ///
  /// 10.7.0'da üç parçalı düğmeydi; beş seçenek telefonda yan yana
  /// sığmıyor.
  Widget _watchSpeedTile({
    required Key key,
    required IconData icon,
    required String title,
    required WatchSpeed value,
    required ValueChanged<WatchSpeed> onChanged,
  }) {
    return ListTile(
      key: key,
      leading: Icon(icon),
      title: Text(title),
      trailing: DropdownButtonHideUnderline(
        child: DropdownButton<WatchSpeed>(
          value: value,
          borderRadius: BorderRadius.circular(12),
          items: [
            for (final speed in WatchSpeed.ordered)
              DropdownMenuItem(value: speed, child: Text(speed.label)),
          ],
          onChanged: (speed) {
            if (speed != null) onChanged(speed);
          },
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    // Renk `Material` üzerinden veriliyor: boyalı bir `Container`
    // kullanıldığında içindeki satırların dokunma dalgası zeminin
    // altında kalıp görünmüyordu.
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  // ------------------------------------------------------------ yedekleme

  Future<void> _wipeAll() async {
    final confirmed = await AppDialogs.confirm(
      context,
      title: t('backup.wipe'),
      message: t('backup.wipeMessage'),
      confirmLabel: t('backup.wipeConfirm'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final count = await BackupService.instance.wipeAll();
    if (!mounted) return;
    setState(() {});
    AppDialogs.snack(context, t('backup.wiped', {'count': count}));
  }

  Future<void> _exportBackup() async {
    final text = await AppDialogs.runWithProgress<String>(
      context,
      message: t('backup.preparing'),
      task: (report) => BackupService.instance.exportAll(onProgress: report),
    );
    if (!mounted) return;

    final String? path;
    try {
      path = await TextFileService.save(
        'chess-library-${_stamp()}',
        text,
        extension: 'json',
      );
    } catch (_) {
      // Eskiden burada "içerik panoya kopyalandı" yazıyordu; böyle bir
      // kopyalama yok. (Açılış ve bulmaca dışa aktarmasında gerçekten
      // panoya düşülüyor, orası doğru.)
      if (mounted) AppDialogs.snack(context, t('backup.exportFailed'));
      return;
    }
    if (!mounted) return;
    // Kaydetme penceresini kapatmak iptaldir; sessiz geçilir.
    if (path == null) return;
    AppDialogs.snack(context, t('backup.exported'));
  }

  Future<void> _importBackup() async {
    final PickedText? picked;
    try {
      // Backups include multiple books and serialized game collections.
      picked = await TextFileService.pick(maxBytes: 128 * 1024 * 1024);
    } catch (error) {
      if (mounted) AppDialogs.snack(context, pickFailureMessage(error));
      return;
    }
    if (!mounted || picked == null) return;
    final content = picked.content;

    final BackupSummary summary;
    final Map<String, Object?> data;
    try {
      final read = await AppDialogs.runWithProgress(
        context,
        message: t('backup.reading'),
        task: (report) async {
          report(0.3);
          return BackupService.instance.read(content);
        },
      );
      summary = read.$1;
      data = read.$2;
    } catch (error) {
      if (mounted) AppDialogs.snack(context, BackupService.messageFor(error));
      return;
    }
    if (!mounted) return;

    final mode = await _askImportMode(summary);
    if (mode == null || !mounted) return;

    if (mode == ImportMode.replace) {
      final confirmed = await AppDialogs.confirm(
        context,
        title: t('backup.import'),
        message: t('backup.replaceWarning'),
        confirmLabel: t('backup.replace'),
        destructive: true,
      );
      if (!confirmed || !mounted) return;
    }

    try {
      await AppDialogs.runWithProgress<void>(
        context,
        message: t('backup.applying'),
        task: (report) =>
            BackupService.instance.apply(data, mode: mode, onProgress: report),
      );
    } catch (error) {
      if (mounted) {
        AppDialogs.snack(
          context,
          '${BackupService.messageFor(error)} ${t('backup.nothingChanged')}',
        );
      }
      return;
    }
    if (mounted) AppDialogs.snack(context, t('backup.imported'));
  }

  /// Yedeğin içeriğini gösterip yükleme biçimini sorar.
  ///
  /// Sayılar önce gösterilir: kullanıcı yanlış dosyayı seçtiyse veriyi
  /// silmeden önce fark eder.
  Future<ImportMode?> _askImportMode(BackupSummary summary) {
    final scheme = Theme.of(context).colorScheme;
    final date = summary.exportedAt;
    return showDialog<ImportMode>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('backup.contents')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('backup.takenAt', {
                'version': summary.appVersion,
                'platform': summary.platform,
                'date': date == null
                    ? '-'
                    : '${date.day}.${date.month}.${date.year}',
              }),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Text(t('backup.countPlaylists', {
              'count': summary.playlists,
              'games': summary.games,
            })),
            Text(t('backup.countCollections', {
              'count': summary.puzzleCollections,
              'puzzles': summary.puzzles,
            })),
            Text(t('backup.countOpenings', {'count': summary.openings})),
            if (summary.hasSettings)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  t('backup.withSettings'),
                  style:
                      TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                ),
              ),
            const Divider(height: 24),
            Text(
              t('backup.modeQuestion'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _modeTile(
              dialogContext,
              icon: Icons.merge_rounded,
              title: t('backup.merge'),
              subtitle: t('backup.mergeHint'),
              mode: ImportMode.merge,
            ),
            _modeTile(
              dialogContext,
              icon: Icons.swap_horiz_rounded,
              title: t('backup.replace'),
              subtitle: t('backup.replaceHint'),
              mode: ImportMode.replace,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('common.cancel')),
          ),
        ],
      ),
    );
  }

  Widget _modeTile(
    BuildContext dialogContext, {
    required IconData icon,
    required String title,
    required String subtitle,
    required ImportMode mode,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      onTap: () => Navigator.pop(dialogContext, mode),
    );
  }

  /// Dosya adına giren `yyyy-aa-gg` damgası.
  String _stamp() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  // -------------------------------------------------------------------------

  Future<void> _pickLanguage() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              for (final entry in const [
                (AppLanguage.system, 'settings.languageSystem'),
                (AppLanguage.turkish, 'settings.languageTurkish'),
                (AppLanguage.english, 'settings.languageEnglish'),
              ])
                ListTile(
                  leading: Icon(
                    _settings.language == entry.$1
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: _settings.language == entry.$1
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  title: Text(t(entry.$2)),
                  onTap: () {
                    _settings.language = entry.$1;
                    // Sekmeler yeniden kurulsun.
                    //
                    // Ana kabugun sayfalari `const`: Flutter ayni widget
                    // ornegini gorunce o alt agaci hic yeniden kurmuyor
                    // ve Oyna / Bulmacalar / Acilislar / Listeler eski
                    // dilde kaliyordu. Bu sayac zaten "verileri sifirla"
                    // ve "yedekten donme" icin ayni isi yapiyor.
                    dataVersion.value++;
                    setSheetState(() {});
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _pickBoard({bool gallery = false}) async {
    await showPickerPanel(
      context,
      title: t(gallery ? 'studio.gallery' : 'settings.boardTheme'),
      builder: (context, controller, padding) => LayoutBuilder(
        builder: (context, constraints) {
          const maxExtent = 170.0;
          const spacing = 12.0;
          // Kare tahta + etiket + palet. Expanded yok: palet eklendiğinde
          // tahta dikdörtgene uzamasın.
          final extraHeight = gallery ? 28.0 : 48.0;
          final inner = math.max(
            1.0,
            constraints.maxWidth - padding.horizontal,
          );
          final count = math.max(1, (inner / maxExtent).ceil());
          final cellW = (inner - spacing * (count - 1)) / count;
          final ratio = cellW / (cellW + extraHeight);
          return StatefulBuilder(
            builder: (context, setSheetState) => GridView.builder(
              controller: controller,
              // Telefonun gezinme çubuğu listenin son satırının üstüne
              // biniyordu; alt pay panelden geliyor ki son tahta da
              // tıklanabilsin.
              padding: padding,
              // Sütun sayısı genişlikten çıkıyor: telefonda üç, geniş
              // panelde beş altı tahta yan yana geliyor.
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: maxExtent,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                childAspectRatio: ratio,
              ),
              itemCount: BoardAssets.boards.length,
              itemBuilder: (context, index) {
                final name = BoardAssets.boards[index];
                final selected = gallery
                    ? _settings.boardModel == BoardModel.gallery &&
                        name == _settings.galleryBoard
                    : name == _settings.boardTheme;
                // Kendi Material'ı olmadan InkWell, mürekkebi kaydırma
                // alanının dışındaki üst Material'a çiziyor; panelin
                // kenarında yarısı görünen bir tahtaya dokununca vurgu
                // listenin dışına taşıyordu.
                return Material(
                  type: MaterialType.transparency,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    mouseCursor: kClickable,
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      if (gallery) {
                        _settings.selectGalleryBoard(name);
                        Navigator.pop(context);
                        return;
                      }
                      _settings.boardTheme = name;
                      setSheetState(() {});
                    },
                    child: Column(
                      children: [
                        AspectRatio(
                          aspectRatio: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: gallery
                                ? LayoutBuilder(builder: (_, box) {
                                    return CustomPaint(
                                      painter: BoardPlinth(BoardModel.gallery,
                                          surface: name, flipped: false,
                                          angle: _settings.boardAngle,
                                          style: _settings.coordinateStyle,
                                          coordinates: _settings.showCoordinates),
                                      child: BoardCamera(box.maxWidth, _settings.boardAngle).surface(
                                        CustomPaint(
                                          foregroundPainter: const TileFinish(BoardModel.gallery),
                                          child: BoardBackground(board: name),
                                        ),
                                      ),
                                    );
                                  })
                                : BoardBackground(board: name, fit: BoxFit.cover),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          BoardAssets.label(name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        if (!gallery) ...[
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 18,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (final color
                                    in _settings.accentPalette) ...[
                                  GestureDetector(
                                    onTap: () {
                                      _settings.setBoardAccent(name, color);
                                      setSheetState(() {});
                                    },
                                    child: Container(
                                      width: 14,
                                      height: 14,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Color(color),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color:
                                              _settings.accentColorFor(name) ==
                                                      color
                                                  ? Theme.of(
                                                      context,
                                                    ).colorScheme.onSurface
                                                  : Colors.black26,
                                          width:
                                              _settings.accentColorFor(name) ==
                                                      color
                                                  ? 2
                                                  : 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _pickPieceSet() async {
    await showPickerPanel(
      context,
      title: t('settings.pieceSet'),
      builder: (context, controller, padding) => StatefulBuilder(
        builder: (context, setSheetState) => GridView.builder(
          controller: controller,
          padding: padding,
          // Telefonda tek sütun, geniş panelde iki: satırlar okunaklı
          // kalıyor, panel de boş durmuyor.
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 430,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 58,
          ),
          itemCount: BoardAssets.pieceSets.length,
          itemBuilder: (context, index) {
            final name = BoardAssets.pieceSets[index];
            final selected = name == _settings.pieceSet;
            final scheme = Theme.of(context).colorScheme;
            return Material(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.16)
                  : scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                mouseCursor: kClickable,
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  _settings.pieceSet = name;
                  setSheetState(() {});
                },
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          BoardAssets.label(name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      // Örnek taşlar küçük bir kare şeridi üzerinde
                      // gösterilir: hem beyaz hem siyah taş, uygulama
                      // teması ne olursa olsun okunur kalır.
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (i, code) in const [
                              'wk',
                              'wq',
                              'bn',
                              'bp',
                            ].indexed)
                              Container(
                                width: 30,
                                height: 30,
                                color: Color(
                                  i.isEven
                                      ? BoardAssets.squareColors(
                                          _settings.boardTheme,
                                        ).$1
                                      : BoardAssets.squareColors(
                                          _settings.boardTheme,
                                        ).$2,
                                ),
                                child: SvgPicture.asset(
                                  BoardAssets.piecePath(name, code),
                                  width: 30,
                                  height: 30,
                                  placeholderBuilder: (context) =>
                                      const SizedBox(width: 30, height: 30),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (selected)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Icon(
                            Icons.check_circle_rounded,
                            color: scheme.primary,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}
