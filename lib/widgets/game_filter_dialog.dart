import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/game_filter.dart';

/// Oyun listesi filtresini soran pencere.
///
/// Filtre şeridinde değil üç nokta menüsünde duruyor: şeritteki dört
/// düğme birbirini dışlayan tek bir seçim (hepsi/okunmuş/okunmamış/
/// favori), buradaki ise birlikte çalışan alanlar ve çoğu yazıyla
/// dolduruluyor. Aynı şeride sıkıştırınca ikisi de bozulurdu.
class GameFilterDialog extends StatefulWidget {
  final GameFilter filter;
  final bool beforeImport;

  const GameFilterDialog(
      {super.key, required this.filter, this.beforeImport = false});

  @override
  State<GameFilterDialog> createState() => _GameFilterDialogState();
}

class _GameFilterDialogState extends State<GameFilterDialog> {
  late final TextEditingController _white =
      TextEditingController(text: widget.filter.white);
  late final TextEditingController _black =
      TextEditingController(text: widget.filter.black);
  late final TextEditingController _winner =
      TextEditingController(text: widget.filter.winner);
  late final TextEditingController _year = TextEditingController(
    text: widget.filter.year?.toString() ?? '',
  );
  late final _endYear =
      TextEditingController(text: widget.filter.endYear?.toString() ?? '');
  bool _invalidYears = false;
  bool _missingWinner = false;
  late ResultFilter _result = widget.filter.result;
  late bool _ignoreColor = widget.filter.ignoreColor;

  @override
  void dispose() {
    _white.dispose();
    _black.dispose();
    _winner.dispose();
    _year.dispose();
    _endYear.dispose();
    super.dispose();
  }

  Widget _yearField(TextEditingController ctrl, String label) => Expanded(
        child: _field(ctrl, t(label),
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4)
            ]),
      );

  void _submit() {
    if (_result == ResultFilter.playerWins && _winner.text.trim().isEmpty) {
      setState(() => _missingWinner = true);
      return;
    }
    for (final ctrl in [_year, _endYear]) {
      if (ctrl.text.isEmpty) continue;
      final value = int.tryParse(ctrl.text);
      if (value == null || value < 1000 || value > 2099) {
        setState(() => _invalidYears = true);
        return;
      }
    }
    Navigator.pop(
      context,
      GameFilter(
        white: _white.text.trim(),
        black: _black.text.trim(),
        result: _result,
        winner: _winner.text.trim(),
        ignoreColor: _ignoreColor,
        year: int.tryParse(_year.text),
        endYear: int.tryParse(_endYear.text),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool autofocus = false,
    bool last = false,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: last ? (_) => _submit() : null,
        onChanged: (_) {
          if (_missingWinner && controller == _winner) {
            setState(() => _missingWinner = false);
          }
          if (_invalidYears && (controller == _year || controller == _endYear)) {
            setState(() => _invalidYears = false);
          }
        },
        decoration: InputDecoration(
            labelText: label,
            isDense: true,
            errorText: _missingWinner && controller == _winner
                ? t('pgn.selectWinner')
                : null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const options = <ResultFilter, String>{
      ResultFilter.any: 'puzzles.filterAll',
      ResultFilter.whiteWins: 'lists.resultWhiteWins',
      ResultFilter.draw: 'lists.resultDraw',
      ResultFilter.blackWins: 'lists.resultBlackWins',
      ResultFilter.playerWins: 'lists.resultPlayerWins',
    };

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      title: Text(t('lists.filterGames')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t(widget.beforeImport ? 'pgn.beforeFilter' : 'lists.filterHint'),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            _field(
              _white,
              _ignoreColor ? t('lists.filterPlayer') : t('lists.filterWhite'),
            ),
            _field(
              _black,
              _ignoreColor ? t('lists.filterOpponent') : t('lists.filterBlack'),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _ignoreColor,
              onChanged: (value) =>
                  setState(() => _ignoreColor = value ?? false),
              title: Text(t('lists.filterIgnoreColor')),
              subtitle: Text(
                t('lists.filterIgnoreColorHint'),
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 4),
            Text(t('lists.filterYear'),
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Row(children: [
              _yearField(_year, 'lists.yearStart'),
              const SizedBox(width: 10),
              _yearField(_endYear, 'lists.yearEnd'),
            ]),
            Text(t(_invalidYears ? 'lists.yearError' : 'lists.yearHint'),
                style: TextStyle(
                    fontSize: 12,
                    color: _invalidYears
                        ? scheme.error
                        : scheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            Text(
              t('lists.filterResult'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final entry in options.entries)
                  ChoiceChip(
                    label: Text(t(entry.value)),
                    selected: _result == entry.key,
                    onSelected: (_) => setState(() => _result = entry.key),
                  ),
              ],
            ),
            // Ad alanı yalnızca gerektiğinde: diğer seçeneklerde
            // doldurulsa bile bir anlamı olmazdı.
            if (_result == ResultFilter.playerWins) ...[
              const SizedBox(height: 12),
              _field(_winner, t('lists.filterWinner'), last: true),
            ],
          ],
        ),
      ),
      actions: [
        if (widget.filter.isActive || widget.beforeImport)
          TextButton(
            onPressed: () => Navigator.pop(context, GameFilter.none),
            child: Text(
                t(widget.beforeImport ? 'pgn.readAll' : 'lists.filterClear')),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('common.cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(t('lists.filterApply')),
        ),
      ],
    );
  }
}

/// Şeritte yazan özet: yalnızca doldurulmuş alanlar.
String gameFilterSummary(GameFilter filter) {
  final parts = <String>[];
  final a = filter.white.trim();
  final b = filter.black.trim();
  if (filter.ignoreColor) {
    if (a.isNotEmpty && b.isNotEmpty) {
      parts.add('$a – $b');
    } else if (a.isNotEmpty) {
      parts.add(a);
    } else if (b.isNotEmpty) {
      parts.add(b);
    }
  } else {
    if (a.isNotEmpty) {
      parts.add("${t('lists.filterWhite')}: $a");
    }
    if (b.isNotEmpty) {
      parts.add("${t('lists.filterBlack')}: $b");
    }
  }
  if (filter.years case (final start, final end)) {
    parts.add(start == end ? '$start' : '$start–$end');
  }
  switch (filter.result) {
    case ResultFilter.any:
      break;
    case ResultFilter.whiteWins:
      parts.add(t('lists.resultWhiteWins'));
      break;
    case ResultFilter.draw:
      parts.add(t('lists.resultDraw'));
      break;
    case ResultFilter.blackWins:
      parts.add(t('lists.resultBlackWins'));
      break;
    case ResultFilter.playerWins:
      if (filter.winner.isNotEmpty) {
        parts.add("${t('lists.filterWinner')}: ${filter.winner}");
      }
      break;
  }
  return parts.join(' · ');
}
