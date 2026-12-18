import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ustawienia zapamiętywane na tym urządzeniu: motyw i rozmiar tekstu piosenek.
/// (Na telefonie i tablecie można mieć inny rozmiar - dlatego nie w koncie.)

/// Jasny / ciemny / jak w systemie.
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

/// Rozmiar tekstu piosenki (przyciski A− / A+).
final lyricsFontSize = ValueNotifier<double>(20);
const minLyricsFontSize = 14.0;
const maxLyricsFontSize = 40.0;

const _themeKey = 'themeMode';
const _fontSizeKey = 'lyricsFontSize';
const _songSortKey = 'songSort';
const _songViewsKey = 'songViews';

/// Wybrane sortowanie list piosenek.
final songSort = ValueNotifier<SongSort>(SongSort.abc);

/// Kiedy ostatnio oglądano piosenkę na tym urządzeniu:
/// klucz tytułu (Repository.titleKey) -> milisekundy.
final songViews = ValueNotifier<Map<String, int>>(const {});
const _maxSongViews = 1000;

Future<void> loadPreferences() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    themeMode.value = ThemeMode.values.firstWhere(
      (m) => m.name == prefs.getString(_themeKey),
      orElse: () => ThemeMode.system,
    );
    lyricsFontSize.value = (prefs.getDouble(_fontSizeKey) ?? 20).clamp(
      minLyricsFontSize,
      maxLyricsFontSize,
    );
    songSort.value = SongSort.values.firstWhere(
      (s) => s.name == prefs.getString(_songSortKey),
      orElse: () => SongSort.abc,
    );
    final views = prefs.getString(_songViewsKey);
    if (views != null) {
      songViews.value = {
        for (final MapEntry(:key, :value)
            in (jsonDecode(views) as Map<String, dynamic>).entries)
          if (value is int) key: value,
      };
    }
  } catch (_) {
    // Brak dostępu do pamięci urządzenia - zostają wartości domyślne.
  }
}

Future<void> setThemeMode(ThemeMode mode) async {
  themeMode.value = mode;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, mode.name);
  } catch (_) {}
}

Future<void> changeLyricsFontSize(double delta) async {
  final size = (lyricsFontSize.value + delta).clamp(
    minLyricsFontSize,
    maxLyricsFontSize,
  );
  lyricsFontSize.value = size;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontSizeKey, size);
  } catch (_) {}
}

Future<void> setSongSort(SongSort sort) async {
  songSort.value = sort;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_songSortKey, sort.name);
  } catch (_) {}
}

/// Zapamiętuje, że piosenka o kluczu tytułu [titleKey] była właśnie oglądana.
Future<void> recordSongView(String titleKey, {DateTime? now}) async {
  final views = {
    ...songViews.value,
    titleKey: (now ?? DateTime.now()).millisecondsSinceEpoch,
  };
  // Tylko najnowsze wpisy - żeby pamięć nie rosła bez końca.
  if (views.length > _maxSongViews) {
    final oldest = views.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    for (final e in oldest.take(views.length - _maxSongViews)) {
      views.remove(e.key);
    }
  }
  songViews.value = views;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_songViewsKey, jsonEncode(views));
  } catch (_) {}
}

/// Kolejność piosenek na listach.
enum SongSort {
  abc('A–Z', 'Alfabetycznie', Icons.sort_by_alpha),
  lastViewed('Ostatnio oglądane', 'Ostatnio oglądane', Icons.history),
  lastInSetlist(
    'Ostatnio w setliście',
    'Ostatnio dodane do setlisty',
    Icons.queue_music,
  );

  const SongSort(this.short, this.label, this.icon);

  final String short;
  final String label;
  final IconData icon;
}

String themeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.system => 'Jak w systemie',
  ThemeMode.light => 'Jasny',
  ThemeMode.dark => 'Ciemny',
};

IconData themeModeIcon(ThemeMode mode) => switch (mode) {
  ThemeMode.system => Icons.brightness_auto_outlined,
  ThemeMode.light => Icons.light_mode_outlined,
  ThemeMode.dark => Icons.dark_mode_outlined,
};
