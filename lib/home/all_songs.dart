import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/repository.dart';
import '../debug_log.dart';
import '../models.dart';
import '../song.dart';
import '../song_sort.dart' as sorting;

/// Piosenka na scalonej liście "Mój śpiewnik".
class SongEntry {
  SongEntry({required this.song, required this.teamId, required this.teamIds});

  final Song song;

  /// Śpiewnik, z którego pochodzi pokazywana wersja (mój albo zespołu).
  final String teamId;

  /// Zespoły, w których jest piosenka o tym tytule (bez Mojego śpiewnika).
  final List<String> teamIds;
}

/// Wszystkie piosenki z Mojego śpiewnika i ze wszystkich zespołów - bez
/// powtórek. Piosenki o tym samym tytule (np. skopiowana z Mojego śpiewnika
/// do zespołu) są pokazane raz: moja wersja, jeśli jest, a obok etykiety zespołów.
class AllSongs extends ChangeNotifier {
  AllSongs(this._repo) {
    _repo.teams.addListener(_syncTeams);
    _syncTeams();
  }

  final Repository _repo;
  final _subscriptions = <String, StreamSubscription<List<Song>>>{};
  final _songs = <String, List<Song>>{};
  final _setlistSubscriptions = <String, StreamSubscription<List<Playlist>>>{};
  final _setlists = <String, List<Playlist>>{};

  List<SongEntry> entries = const [];

  String get personalId => Repository.personalTeamId(_repo.uid);

  /// Mój śpiewnik już się wczytał (zespoły mogą jeszcze dochodzić).
  bool get loaded => _songs.containsKey(personalId);

  List<Song> get personalSongs => _songs[personalId] ?? const [];

  List<Song> songsOf(String teamId) => _songs[teamId] ?? const [];

  void _syncTeams() {
    final ids = {for (final t in _repo.teams.value) t.id};
    for (final id in ids.difference(_subscriptions.keys.toSet())) {
      _subscriptions[id] = _repo.songs(id).listen((songs) {
        _songs[id] = songs;
        _rebuild();
      }, onError: (Object e) => logFirebase('songs $id: ${describeError(e)}'));
      _setlistSubscriptions[id] = _repo.playlists(id).listen(
        (setlists) {
          _setlists[id] = setlists;
          notifyListeners();
        },
        onError: (Object e) => logFirebase('setlists $id: ${describeError(e)}'),
      );
    }
    for (final id in _subscriptions.keys.toSet().difference(ids)) {
      _subscriptions.remove(id)?.cancel();
      _setlistSubscriptions.remove(id)?.cancel();
      _songs.remove(id);
      _setlists.remove(id);
    }
    _rebuild();
  }

  void _rebuild() {
    final byTitle = <String, SongEntry>{};
    for (final song in personalSongs) {
      byTitle.putIfAbsent(
        Repository.titleKey(song.title),
        () => SongEntry(song: song, teamId: personalId, teamIds: []),
      );
    }
    final teams = [
      for (final t in _repo.teams.value)
        if (!t.personal) t,
    ];
    for (final team in teams) {
      for (final song in songsOf(team.id)) {
        final key = Repository.titleKey(song.title);
        final entry = byTitle[key];
        if (entry == null) {
          byTitle[key] = SongEntry(
            song: song,
            teamId: team.id,
            teamIds: [team.id],
          );
        } else if (!entry.teamIds.contains(team.id)) {
          entry.teamIds.add(team.id);
        }
      }
    }
    entries = byTitle.values.toList()
      ..sort((a, b) => a.song.sortKey.compareTo(b.song.sortKey));
    notifyListeners();
  }

  Team? team(String id) => _repo.team(id);

  /// Kiedy (po tytule) piosenkę ostatnio dodano do setlisty - we wszystkich
  /// śpiewnikach albo tylko w [onlyTeam].
  Map<String, DateTime> setlistTimes({String? onlyTeam}) {
    final times = <String, DateTime>{};
    for (final MapEntry(key: teamId, value: setlists) in _setlists.entries) {
      if (onlyTeam != null && teamId != onlyTeam) continue;
      final teamTimes = sorting.setlistTimes(setlists, {
        for (final s in songsOf(teamId)) s.id: s.title,
      });
      for (final MapEntry(:key, :value) in teamTimes.entries) {
        final current = times[key];
        if (current == null || value.isAfter(current)) times[key] = value;
      }
    }
    return times;
  }

  @override
  void dispose() {
    _repo.teams.removeListener(_syncTeams);
    for (final s in [
      ..._subscriptions.values,
      ..._setlistSubscriptions.values,
    ]) {
      s.cancel();
    }
    super.dispose();
  }
}
