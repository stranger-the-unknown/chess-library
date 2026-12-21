import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/engine/engine_service.dart';

/// A session-only level picker. No writes to the new-game preferences.
class EngineStrengthSheet extends StatelessWidget {
  const EngineStrengthSheet({super.key, required this.current});
  final EngineLevel current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('game.changeStrength'), style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(t('game.onlyThis'),
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              for (final level
                  in EngineLevel.all.reversed.where((l) => !l.isMaia))
                ListTile(
                  key: ValueKey('strength-${level.index}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  selected: current == level,
                  selectedTileColor: theme.colorScheme.secondaryContainer,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  leading: Icon(current == level
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined),
                  title: Text('Stockfish · ${level.name}'),
                  subtitle: Text(level.isFullStrength
                      ? t('game.maximum')
                      : level.description),
                  onTap: () => Navigator.pop(context, level),
                ),
              const Divider(height: 24),
              Text('Maia', style: theme.textTheme.titleMedium),
              Wrap(spacing: 8, children: [
                for (final level in EngineLevel.all.where((l) => l.isMaia))
                  ChoiceChip(
                      key: ValueKey('strength-${level.index}'),
                      label: Text(level.name),
                      selected: current == level,
                      onSelected: (_) => Navigator.pop(context, level)),
              ]),
            ]),
      ),
    );
  }
}
