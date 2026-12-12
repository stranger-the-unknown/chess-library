/// PGN uses "family, given". Preserve accents, compound names and any
/// suffixes. A name without a comma is already in display order.
String? videoTitle(String? white, String? black) {
  String name(String? raw) {
    final parts = (raw ?? '').trim().split(',').map((p) => p.trim()).toList();
    if (parts.length > 1) {
      return [parts[1], parts.first, ...parts.skip(2)]
          .where((s) => s.isNotEmpty)
          .join(' ');
    }
    return parts.first;
  }

  final a = name(white);
  final b = name(black);
  if ([a, b].any((s) => s.isEmpty || s == '?')) return null;
  return '$a - $b';
}
