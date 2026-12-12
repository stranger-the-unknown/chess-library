import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_look.dart';
import '../theme/app_theme.dart';
import '../theme/surface_tone.dart';

Future<SurfaceTone?> chooseTone(
    BuildContext context, SurfaceTone current, AppLook look) {
  return showModalBottomSheet<SurfaceTone>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 540),
    builder: (context) => SafeArea(
        child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('settings.theme'),
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final tone in SurfaceTone.values)
          Builder(builder: (context) {
            final brightness = tone == SurfaceTone.system
                ? MediaQuery.platformBrightnessOf(context)
                : tone.mode == ThemeMode.dark
                    ? Brightness.dark
                    : Brightness.light;
            final s = AppTheme.surfaceScheme(look, brightness, tone);
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: s.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                      color: tone == current ? s.primary : s.outlineVariant,
                      width: tone == current ? 2 : 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: ValueKey('tone-${tone.name}'),
                  selected: tone == current,
                  leading: Icon(
                      tone == SurfaceTone.system
                          ? Icons.smartphone_rounded
                          : Icons.palette_outlined,
                      color: s.primary),
                  title: Text(t(tone.label),
                      style: TextStyle(
                          color: s.onSurface, fontWeight: FontWeight.w600)),
                  trailing: tone == current
                      ? Icon(Icons.check_circle, color: s.primary)
                      : Container(
                          width: 38,
                          height: 26,
                          decoration: BoxDecoration(
                              color: s.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8)),
                          child: Center(
                              child: Text('Aa',
                                  style:
                                      TextStyle(color: s.onSurfaceVariant)))),
                  onTap: () => Navigator.pop(context, tone),
                ),
              ),
            );
          }),
      ]),
    )),
  );
}
