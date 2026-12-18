import 'package:flutter/material.dart';

import 'data/repository.dart';
import 'models.dart';
import 'preferences.dart';
import 'song.dart';

export 'preferences.dart' show SongSort;

/// Kiedy piosenkę (po tytule) ostatnio dodano do którejś z [setlists].
/// [titles]: id piosenki -> tytuł, dla śpiewników, z których są setlisty.
Map<String, DateTime> setlistTimes(
  Iterable<Playlist> setlists,
  Map<String, String> titles,
) {
  final times = <String, DateTime>{};
  for (final setlist in setlists) {
    for (final id in setlist.songIds) {
      final title = titles[id];
      final time = setlist.addedTime(id);
      if (title == null || time == null) continue;
      final key = Repository.titleKey(title);
      final current = times[key];
      if (current == null || time.isAfter(current)) times[key] = time;
    }
  }
  return times;
}

/// Sortuje [items] według [sort]. Lista wejściowa ma być alfabetyczna -
/// piosenki bez daty (nigdy nie oglądane / w żadnej setliście) zostają
/// na końcu w kolejności alfabetycznej.
List<T> sortSongs<T>(
  List<T> items,
  SongSort sort, {
  required Song Function(T) songOf,
  Map<String, DateTime> setlistTimes = const {},
  Map<String, int>? views,
}) {
  if (sort == SongSort.abc) return items;
  final viewed = views ?? songViews.value;
  int? timeOf(T item) {
    final key = Repository.titleKey(songOf(item).title);
    return switch (sort) {
      SongSort.abc => null,
      SongSort.lastViewed => viewed[key],
      SongSort.lastInSetlist => setlistTimes[key]?.millisecondsSinceEpoch,
    };
  }

  final indexed = [
    for (var i = 0; i < items.length; i++) (i, timeOf(items[i]), items[i]),
  ];
  indexed.sort((a, b) {
    final (ai, at, _) = a;
    final (bi, bt, _) = b;
    if (at != null && bt != null && at != bt) return bt.compareTo(at);
    if (at != null && bt == null) return -1;
    if (at == null && bt != null) return 1;
    return ai.compareTo(bi);
  });
  return [for (final (_, _, item) in indexed) item];
}

/// Przycisk "↕ A–Z" nad listą piosenek - wybór sortowania (zapamiętywany).
class SongSortButton extends StatelessWidget {
  const SongSortButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<SongSort>(
      valueListenable: songSort,
      builder: (context, current, _) => PopupMenuButton<SongSort>(
        tooltip: 'Sortowanie',
        initialValue: current,
        onSelected: setSongSort,
        itemBuilder: (_) => [
          for (final sort in SongSort.values)
            CheckedPopupMenuItem(
              value: sort,
              checked: sort == current,
              child: Text(sort.label),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swap_vert, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 4),
              Text(
                current.short,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
