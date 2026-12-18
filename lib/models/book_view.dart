enum ReadingSide { white, black, author }

enum ReadingRotation { auto, portrait, landscape }

/// A reader preference belongs to a title, not to a particular chapter.
class BookView {
  const BookView(
      {this.side = ReadingSide.white,
      this.rotation = ReadingRotation.auto,
      this.bottom = false,
      this.right = false,
      this.font = 16});

  final ReadingSide side;
  final ReadingRotation rotation;
  final bool bottom, right;
  final int font;

  BookView copyWith(
          {ReadingSide? side,
          ReadingRotation? rotation,
          bool? bottom,
          bool? right,
          int? font}) =>
      BookView(
          side: side ?? this.side,
          rotation: rotation ?? this.rotation,
          bottom: bottom ?? this.bottom,
          right: right ?? this.right,
          font: font ?? this.font);

  factory BookView.fromMap(Object? raw) {
    if (raw is! Map) return const BookView();
    final font = raw['font'];
    return BookView(
        side: ReadingSide.values.asNameMap()[raw['side']] ?? ReadingSide.white,
        rotation: ReadingRotation.values.asNameMap()[raw['rotation']] ??
            ReadingRotation.auto,
        bottom: raw['bottom'] == true,
        right: raw['right'] == true,
        font: font is int ? font.clamp(14, 26) : 16);
  }

  Map<String, dynamic> toMap() => {
        'side': side.name,
        'rotation': rotation.name,
        'bottom': bottom,
        'right': right,
        'font': font
      };
}
