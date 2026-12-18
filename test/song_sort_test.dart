import 'package:flutter_test/flutter_test.dart';

import 'package:song_viewer/models.dart';
import 'package:song_viewer/song.dart';
import 'package:song_viewer/song_sort.dart';

void main() {
  Song song(String id, String title) =>
      Song(id: id, title: title, author: '', lyrics: '');

  // Wejście jest alfabetyczne - tak jak przychodzi ze śpiewnika.
  final songs = [
    song('1', 'Abba'),
    song('2', 'Barka'),
    song('3', 'Cicha noc'),
    song('4', 'Dzień'),
  ];
  List<String> titles(List<Song> list) => [for (final s in list) s.title];

  test('A–Z: kolejność bez zmian', () {
    expect(titles(sortSongs(songs, SongSort.abc, songOf: (s) => s)), [
      'Abba',
      'Barka',
      'Cicha noc',
      'Dzień',
    ]);
  });

  test('ostatnio oglądane na górze, nieoglądane alfabetycznie na końcu', () {
    final sorted = sortSongs(
      songs,
      SongSort.lastViewed,
      songOf: (s) => s,
      views: {'cichanoc': 300, 'barka': 100},
    );
    expect(titles(sorted), ['Cicha noc', 'Barka', 'Abba', 'Dzień']);
  });

  test('ostatnio dodane do setlisty (po tytule, najnowsze dodanie)', () {
    final old = Playlist(
      id: 'p1',
      name: 'Stara',
      songIds: ['1', '4'],
      createdAt: DateTime(2026, 1, 1),
    );
    final recent = Playlist(
      id: 'p2',
      name: 'Nowa',
      songIds: ['4', '2'],
      createdAt: DateTime(2026, 3, 1),
      addedAt: {'2': DateTime(2026, 5, 1)},
    );
    final times = setlistTimes(
      [old, recent],
      {for (final s in songs) s.id: s.title},
    );
    expect(times['barka'], DateTime(2026, 5, 1));
    expect(times['dzien'], DateTime(2026, 3, 1));
    expect(times['abba'], DateTime(2026, 1, 1));

    final sorted = sortSongs(
      songs,
      SongSort.lastInSetlist,
      songOf: (s) => s,
      setlistTimes: times,
    );
    expect(titles(sorted), ['Barka', 'Dzień', 'Abba', 'Cicha noc']);
  });
}
