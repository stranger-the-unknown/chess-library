import 'game_filter.dart';

enum GameStatusFilter { all, unread, read, favorites }

/// A list's explicit filters. Free text search and reverse sorting are
/// temporary, so they never hide games after the list is reopened.
class PlaylistFilters {
  const PlaylistFilters({
    this.games = GameFilter.none,
    this.status = GameStatusFilter.all,
    this.range,
  });

  final GameFilter games;
  final GameStatusFilter status;
  final (int, int)? range;

  bool get isEmpty =>
      !games.isActive && status == GameStatusFilter.all && range == null;

  Map<String, Object> toJson() => {
        if (games.isActive) ...{
          'white': games.white,
          'black': games.black,
          'result': games.result.name,
          if (games.result == ResultFilter.playerWins) 'winner': games.winner,
          'ignoreColor': games.ignoreColor,
          if (games.year != null) 'year': games.year!,
          if (games.endYear != null) 'endYear': games.endYear!,
        },
        if (status != GameStatusFilter.all) 'status': status.name,
        if (range case (final start, final end)) 'range': [start, end],
      };

  factory PlaylistFilters.fromJson(Object? value) {
    if (value is! Map) return const PlaylistFilters();
    String field(String name) => switch (value[name]) {
          String text => text,
          _ => '',
        };
    return PlaylistFilters(
      games: GameFilter(
        white: field('white'),
        black: field('black'),
        winner: field('winner'),
        result: ResultFilter.values.asNameMap()[field('result')] ??
            ResultFilter.any,
        ignoreColor: value['ignoreColor'] == true,
        endYear: switch (value['endYear']) {
          int year when year >= 1000 && year <= 2099 => year,
          _ => null,
        },
        year: switch (value['year']) {
          int year when year >= 1000 && year <= 2099 => year,
          _ => null,
        },
      ),
      status: GameStatusFilter.values.asNameMap()[field('status')] ??
          GameStatusFilter.all,
      range: switch (value['range']) {
        [int start, int end] when start <= end => (start, end),
        _ => null,
      },
    );
  }
}
