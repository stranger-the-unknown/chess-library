import 'game_filter.dart';
import 'study_book.dart';

enum ReadingSide { white, black, author }

enum ReadingRotation { portrait, landscape }

/// One shared layout combined with the current book’s perspective.
class BookView {
  const BookView(
      {this.side = ReadingSide.white,
      this.player = '',
      this.rotation,
      this.bottom = false,
      this.right = false,
      this.font = 16});

  final ReadingSide side;
  final String player;

  bool? matchedSide(BookLine chapter) => playerPerspective(
      white: chapter.white, black: chapter.black, player: player);

  bool flippedFor(BookLine chapter) =>
      matchedSide(chapter) ??
      switch (side) {
        ReadingSide.white => false,
        ReadingSide.black => true,
        ReadingSide.author => chapter.flipped,
      };
  // Null keeps the fixed phone or tablet default.
  final ReadingRotation? rotation;
  final bool bottom, right;
  final int font;

  BookView copyWith(
          {ReadingSide? side,
          String? player,
          ReadingRotation? rotation,
          bool? bottom,
          bool? right,
          int? font}) =>
      BookView(
          side: side ?? this.side,
          player: player ?? this.player,
          rotation: rotation ?? this.rotation,
          bottom: bottom ?? this.bottom,
          right: right ?? this.right,
          font: font ?? this.font);

  factory BookView.fromMap(Object? raw) {
    if (raw is! Map) return const BookView();
    final font = raw['font'];
    return BookView(
        side: ReadingSide.values.asNameMap()[raw['side']] ?? ReadingSide.white,
        player: raw['player'] is String ? (raw['player'] as String).trim() : '',
        rotation: ReadingRotation.values.asNameMap()[raw['rotation']],
        bottom: raw['bottom'] == true,
        right: raw['right'] == true,
        font: font is int ? font.clamp(14, 26) : 16);
  }

  Map<String, dynamic> get perspective => {
        'side': side.name,
        if (player.isNotEmpty) 'player': player,
      };

  Map<String, dynamic> get layout => {
        if (rotation != null) 'rotation': rotation!.name,
        'bottom': bottom,
        'right': right,
        'font': font
      };
}
