import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/settings_service.dart';

/// Reuse the host screen's live board and move handlers. Only the surrounding
/// layout changes, so leaving focus mode never pops a game or creates a copy.
class FullscreenBoard extends StatelessWidget {
  const FullscreenBoard({
    super.key,
    required this.board,
    required this.onExit,
    this.previous,
    this.next,
    this.play,
    this.playing = false,
    this.extra,
  });

  final Widget board;
  final VoidCallback onExit;
  final VoidCallback? previous, next, play;
  final bool playing;
  final Widget? extra;

  static PopupMenuItem<String> menuItem() => PopupMenuItem(
        value: 'fullscreen',
        child: Row(children: [
          const Icon(Icons.fullscreen_rounded),
          const SizedBox(width: 12),
          Flexible(child: Text(t('studio.full'))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final settings = SettingsService.instance;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) onExit();
      },
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final landscape = box.maxWidth > box.maxHeight;
            final axis = landscape ? Axis.horizontal : Axis.vertical;
            final controls = [
              if (settings.cinematic)
                PopupMenuButton<BoardAngle>(
                  tooltip: t('studio.camera'),
                  icon: const Icon(Icons.view_in_ar_rounded),
                  onSelected: (angle) => settings.boardAngle = angle,
                  itemBuilder: (context) => [
                    for (final angle in BoardAngle.values)
                      CheckedPopupMenuItem(
                        value: angle,
                        checked: settings.boardAngle == angle,
                        child: Text(angle.label),
                      ),
                  ],
                ),
              if (previous != null || next != null || play != null) ...[
                IconButton(
                  tooltip: t('common.previous'),
                  onPressed: previous,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                if (play != null)
                  IconButton(
                    tooltip: t(playing ? 'common.pause' : 'common.play'),
                    onPressed: play,
                    icon: Icon(playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded),
                  ),
                IconButton(
                  tooltip: t('game.forward'),
                  onPressed: next,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
              if (extra != null) extra!,
              IconButton(
                tooltip: t('studio.leave'),
                onPressed: onExit,
                icon: const Icon(Icons.fullscreen_exit_rounded),
              ),
            ];
            return Flex(direction: axis, children: [
              board,
              Padding(
                padding: const EdgeInsets.all(4),
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(28),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Flex(
                      direction: landscape ? Axis.vertical : Axis.horizontal,
                      mainAxisSize: MainAxisSize.min,
                      children: controls,
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}
