import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'data/repository.dart';
import 'import/add_songs.dart';
import 'messages.dart';
import 'models.dart';
import 'preferences.dart';
import 'song.dart';
import 'song_screen.dart';
import 'song_sort.dart';
import 'widgets.dart';

/// Zakładka "Piosenki" na ekranie głównym: lista z wyszukiwarką.
class SongListScreen extends StatefulWidget {
  const SongListScreen({
    super.key,
    required this.repository,
    required this.team,
  });

  final Repository repository;
  final Team team;

  @override
  State<SongListScreen> createState() => _SongListScreenState();
}

class _SongListScreenState extends State<SongListScreen> {
  late Stream<List<Song>> _songs = widget.repository.songs(widget.team.id);
  late final _setlists = widget.repository.playlists(widget.team.id);
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  String _query = '';

  /// Tryb zaznaczania (przytrzymanie piosenki): id zaznaczonych, null = wyłączony.
  Set<String>? _selection;

  bool get _canEdit => widget.team.canEdit(widget.repository.uid);

  void _toggle(Song song) {
    setState(() {
      final selection = _selection ??= {};
      if (!selection.remove(song.id)) selection.add(song.id);
    });
  }

  Future<void> _deleteSelected(List<Song> all) async {
    final songs = [
      for (final s in all)
        if (_selection!.contains(s.id)) s,
    ];
    final where = widget.team.personal
        ? 'z Mojego śpiewnika'
        : 'ze śpiewnika „${widget.team.name}”';
    final ok = await confirm(
      context,
      title: 'Usunąć ${songsCountAcc(songs.length)}?',
      message:
          '${songs.length == 1 ? 'Zniknie' : 'Znikną'} $where i z jego setlist. '
          'Ostatnie wersje zostaną w historii.',
      confirmLabel: 'Usuń',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await runWithProgress(
        context,
        title: 'Usuwanie piosenek…',
        task: (report) => widget.repository.deleteSongs(
          widget.team.id,
          songs,
          onProgress: report,
        ),
      );
      if (mounted) setState(() => _selection = null);
      showMessage('Usunięto ${songsCountAcc(songs.length)}');
    } catch (e) {
      showMessage('Nie udało się usunąć: $e');
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Song> _filter(List<Song> songs, List<Playlist> setlists) {
    final q = foldPolish(_query.trim());
    final found = q.isEmpty
        ? songs
        : songs.where((s) => s.searchKey.contains(q)).toList();
    return sortSongs(
      found,
      songSort.value,
      songOf: (s) => s,
      setlistTimes: songSort.value == SongSort.lastInSetlist
          ? setlistTimes(setlists, {for (final s in songs) s.id: s.title})
          : const {},
    );
  }

  void _retry() {
    setState(() => _songs = widget.repository.songs(widget.team.id));
  }

  void _addSongs(List<Song> current) {
    showAddSongsSheet(
      context,
      repository: widget.repository,
      team: widget.team,
      currentSongs: current,
    );
  }

  void _openSong(List<Song> songs, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SongScreen.team(
          repository: widget.repository,
          teamId: widget.team.id,
          songIds: [for (final s in songs) s.id],
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Song>>(
      stream: _songs,
      builder: (context, snapshot) {
        final hasSongs = snapshot.data?.isNotEmpty ?? false;
        final scaffold = Scaffold(
          // Klawiaturę obsługuje Scaffold ekranu głównego.
          resizeToAvoidBottomInset: false,
          // Przy pustym śpiewniku przycisk jest na środku ekranu - drugi byłby zbędny.
          floatingActionButton: hasSongs && _canEdit && _selection == null
              ? FloatingActionButton.extended(
                  heroTag: 'add-song',
                  onPressed: () => _addSongs(snapshot.data!),
                  icon: const Icon(Icons.add),
                  label: const Text('Dodaj'),
                )
              : null,
          // Sortowanie zależy od wybranej kolejności, oglądania i setlist.
          body: ListenableBuilder(
            listenable: Listenable.merge([songSort, songViews]),
            builder: (context, _) => StreamBuilder<List<Playlist>>(
              stream: _setlists,
              builder: (context, setlists) =>
                  _buildBody(snapshot, setlists.data ?? const []),
            ),
          ),
        );
        // "Wstecz" najpierw kończy zaznaczanie, a dopiero potem zamyka ekran.
        return PopScope(
          canPop: _selection == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => _selection = null);
          },
          child: scaffold,
        );
      },
    );
  }

  Widget _buildBody(
    AsyncSnapshot<List<Song>> snapshot,
    List<Playlist> setlists,
  ) {
    if (snapshot.hasError) {
      return InfoState(
        icon: Icons.cloud_off_outlined,
        error: true,
        title: _loadErrorTitle(snapshot.error!),
        text: 'Sprawdź połączenie z internetem i spróbuj ponownie.',
        details: '${snapshot.error}',
        action: FilledButton.tonalIcon(
          onPressed: _retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Spróbuj ponownie'),
        ),
      );
    }
    if (!snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.data!.isEmpty) {
      final personal = widget.team.personal;
      return InfoState(
        icon: Icons.library_music_outlined,
        title: personal
            ? 'Twój śpiewnik jest pusty'
            : 'Śpiewnik zespołu jest pusty',
        text: !_canEdit
            ? 'Piosenki dodają tu właściciel i edytorzy zespołu.'
            : personal
            ? 'Wpisz piosenkę albo zaimportuj wiele naraz z plików '
                  '(telefon, Dysk Google, .zip, jWorship).'
            : 'Zaimportuj pliki (np. z Dysku Google) albo dodaj piosenki '
                  'z Mojego śpiewnika.',
        action: _canEdit
            ? FilledButton.icon(
                onPressed: () => _addSongs(const []),
                icon: const Icon(Icons.add),
                label: const Text('Dodaj piosenki'),
              )
            : null,
      );
    }

    final songs = _filter(snapshot.data!, setlists);
    final selection = _selection;
    return Column(
      children: [
        if (selection != null)
          SelectionBar(
            count: selection.length,
            onClose: () => setState(() => _selection = null),
            onSelectAll: () =>
                setState(() => _selection = {for (final s in songs) s.id}),
            onDelete: () => _deleteSelected(snapshot.data!),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Szukaj tytułu lub tekstu',
              leading: const Icon(Icons.search),
              trailing: [
                if (_query.isNotEmpty)
                  IconButton(
                    tooltip: 'Wyczyść',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  ),
              ],
              onChanged: (value) => setState(() => _query = value),
              elevation: const WidgetStatePropertyAll(0),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  songsCount(songs.length),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SongSortButton(),
            ],
          ),
        ),
        Expanded(
          child: songs.isEmpty
              ? const InfoState(
                  icon: Icons.search_off,
                  title: 'Nic nie znaleziono',
                  text: 'Spróbuj innego słowa z tytułu lub tekstu.',
                )
              : Scrollbar(
                  controller: _scrollController,
                  interactive: true,
                  child: ListView.builder(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    // Miejsce na przycisk "Dodaj", żeby nie zasłaniał ostatniej piosenki.
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: songs.length,
                    itemBuilder: (context, i) => SongTile(
                      song: songs[i],
                      selected: selection?.contains(songs[i].id),
                      onTap: selection != null
                          ? () => _toggle(songs[i])
                          : () => _openSong(songs, i),
                      // Przytrzymanie włącza zaznaczanie wielu piosenek.
                      onLongPress: _canEdit && selection == null
                          ? () => _toggle(songs[i])
                          : null,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

String _loadErrorTitle(Object error) {
  if (error is FirebaseException && error.code == 'permission-denied') {
    return 'Brak dostępu do tego śpiewnika';
  }
  return 'Nie udało się wczytać piosenek';
}

class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.leading,
    this.trailing = const Icon(Icons.chevron_right),
    this.labels = const [],
    this.onLongPress,
    this.selected,
    this.enabled = true,
  });

  final Song song;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Tryb zaznaczania: true/false = zaznaczona lub nie, null = zwykła lista.
  final bool? selected;

  /// W trybie zaznaczania: czy tę piosenkę w ogóle można zaznaczyć.
  final bool enabled;

  /// Np. numer w setliście; zwykła lista piosenek nie ma ikon.
  final Widget? leading;
  final Widget? trailing;

  /// Etykiety pod podglądem tekstu, np. zespoły, w których jest piosenka.
  final List<Widget> labels;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selecting = selected != null;
    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      enabled: enabled,
      selected: selected ?? false,
      // Przy zaznaczaniu - kółko do odhaczenia; poza tym bez ikon.
      leading: selecting
          ? Icon(
              selected! ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected! ? colors.primary : colors.outline,
            )
          : leading,
      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: labels.isEmpty
          ? Text(
              song.author.isNotEmpty ? song.author : song.preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.author.isNotEmpty ? song.author : song.preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 4, runSpacing: 4, children: labels),
              ],
            ),
      trailing: selecting ? null : trailing,
    );
  }
}

/// Pasek trybu zaznaczania: liczba zaznaczonych, zaznacz wszystkie, usuń.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.count,
    required this.onClose,
    required this.onSelectAll,
    required this.onDelete,
    this.hint,
  });

  final int count;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;
  final VoidCallback? onDelete;

  /// Dopisek pod licznikiem, np. "usuwa tylko z Mojego śpiewnika".
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Zakończ zaznaczanie',
              icon: const Icon(Icons.close),
              onPressed: onClose,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    count == 0 ? 'Zaznacz piosenki' : 'Zaznaczono: $count',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                  if (hint != null)
                    Text(
                      hint!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Zaznacz wszystkie',
              icon: const Icon(Icons.select_all),
              onPressed: onSelectAll,
            ),
            IconButton(
              tooltip: 'Usuń zaznaczone',
              icon: const Icon(Icons.delete_outline),
              onPressed: count == 0 ? null : onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
