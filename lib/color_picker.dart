import 'package:flutter/material.dart';

import 'data/repository.dart';
import 'messages.dart';

/// Paleta kolorów kafelków - nasycone, dobrze wyglądają pod białym tekstem
/// i w gradientach (także w ciemnym motywie).
const tilePalette = <Color>[
  Color(0xFF1E88E5), // niebieski
  Color(0xFF3949AB), // indygo
  Color(0xFF5E35B1), // fiolet
  Color(0xFF8E24AA), // purpura
  Color(0xFFD81B60), // róż
  Color(0xFFE53935), // czerwony
  Color(0xFFF4511E), // pomarańcz
  Color(0xFFFFB300), // bursztyn
  Color(0xFF43A047), // zielony
  Color(0xFF00897B), // morski
  Color(0xFF00ACC1), // turkus
  Color(0xFF6D4C41), // brąz
  Color(0xFF546E7A), // grafit
  Color(0xFF212121), // prawie czarny
];

/// Tło kafelka z wybranych kolorów: 1 kolor = jednolity, 2 = gradient.
Decoration? tileDecoration(List<Color> colors, {double radius = 12}) {
  if (colors.isEmpty) return null;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    color: colors.length == 1 ? colors.first : null,
    gradient: colors.length > 1
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          )
        : null,
  );
}

/// Kolor tekstu na tle z [colors]: biały na ciemnym, czarny na jasnym.
Color tileForeground(List<Color> colors) {
  final luminance =
      colors.map((c) => c.computeLuminance()).reduce((a, b) => a + b) /
      colors.length;
  return luminance > 0.5 ? Colors.black87 : Colors.white;
}

/// Okno wyboru koloru kafelka. Zwraca [] (domyślny), [kolor] albo
/// [kolor1, kolor2] (gradient); null - anulowano.
Future<List<Color>?> showTileColorPicker(
  BuildContext context, {
  required String title,
  required IconData icon,
  required List<Color> initial,
}) {
  return showDialog<List<Color>>(
    context: context,
    builder: (_) =>
        _ColorPickerDialog(title: title, icon: icon, initial: initial),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({
    required this.title,
    required this.icon,
    required this.initial,
  });

  final String title;
  final IconData icon;
  final List<Color> initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late bool _gradient = widget.initial.length > 1;
  late Color _first = widget.initial.isNotEmpty
      ? widget.initial.first
      : tilePalette[2];
  late Color _second = widget.initial.length > 1
      ? widget.initial[1]
      : tilePalette[4];

  /// Które pole gradientu zmienia kliknięcie w paletę (0 = "Od", 1 = "Do").
  var _slot = 0;

  List<Color> get _colors => _gradient ? [_first, _second] : [_first];

  void _pick(Color color) {
    setState(() {
      if (!_gradient || _slot == 0) {
        _first = color;
        // Po wybraniu pierwszego koloru gradientu przechodzimy do drugiego.
        if (_gradient) _slot = 1;
      } else {
        _second = color;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = _colors;
    final foreground = tileForeground(colors);
    final selected = _gradient && _slot == 1 ? _second : _first;

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Podgląd kafelka.
            Container(
              height: 88,
              padding: const EdgeInsets.all(14),
              decoration: tileDecoration(colors),
              child: Row(
                children: [
                  Icon(widget.icon, color: foreground, size: 32),
                  const SizedBox(width: 12),
                  Text(
                    'Podgląd',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Jeden kolor')),
                ButtonSegment(value: true, label: Text('Gradient')),
              ],
              selected: {_gradient},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() {
                _gradient = s.first;
                _slot = 0;
              }),
            ),
            if (_gradient) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final (i, label, color) in [
                    (0, 'Od', _first),
                    (1, 'Do', _second),
                  ])
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: i == 0 ? 8 : 0),
                        child: ChoiceChip(
                          selected: _slot == i,
                          showCheckmark: false,
                          avatar: CircleAvatar(backgroundColor: color),
                          label: Text(label),
                          onSelected: (_) => setState(() => _slot = i),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final color in tilePalette)
                  Semantics(
                    button: true,
                    selected: color == selected,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _pick(color),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: color == selected
                                ? theme.colorScheme.onSurface
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: color == selected
                            ? Icon(
                                Icons.check,
                                size: 20,
                                color: tileForeground([color]),
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, <Color>[]),
          child: const Text('Domyślny'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anuluj'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, colors),
          child: const Text('Zapisz'),
        ),
      ],
    );
  }
}

/// Przycisk w nagłówku "Mój śpiewnik" / "Moje setlisty": kółko w kolorze
/// kafelka na ekranie startowym; dotknięcie otwiera wybór koloru.
class TileColorButton extends StatefulWidget {
  const TileColorButton({
    super.key,
    required this.repository,
    required this.tile,
    required this.title,
    required this.icon,
  });

  final Repository repository;

  /// "songbook" albo "setlists".
  final String tile;
  final String title;
  final IconData icon;

  @override
  State<TileColorButton> createState() => _TileColorButtonState();
}

class _TileColorButtonState extends State<TileColorButton> {
  late final _colors = widget.repository.tileColors();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, List<Color>>>(
      stream: _colors,
      builder: (context, snapshot) {
        final current = snapshot.data?[widget.tile] ?? const <Color>[];
        return IconButton(
          tooltip: 'Kolor kafelka',
          icon: current.isEmpty
              ? const Icon(Icons.palette_outlined)
              : Container(
                  width: 24,
                  height: 24,
                  decoration: tileDecoration(current, radius: 12),
                ),
          onPressed: () async {
            final colors = await showTileColorPicker(
              context,
              title: widget.title,
              icon: widget.icon,
              initial: current,
            );
            if (colors == null) return;
            widget.repository
                .setTileColors(widget.tile, colors)
                .catchError((Object e) => showMessage('Nie udało się: $e'));
          },
        );
      },
    );
  }
}
