import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../appearance.dart';

void openSettings(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AppearanceScreen()));
}

class AppearanceSettingsButton extends StatelessWidget {
  const AppearanceSettingsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Settings',
    icon: const Icon(Icons.settings_outlined),
    onPressed: () => openSettings(context),
  );
}

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final options = context.watch<AppearanceCubit>().state;
    final scheme = Theme.of(context).colorScheme;
    Future<void> apply(Appearance next) async {
      final saved = await context.read<AppearanceCubit>().update(next);
      if (!saved && context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Applied for now. Could not save settings.')));
      }
    }

    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.primary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      ),
    );

    final scale = options.size;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          section('Theme', [
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final item in const [
                (ThemeMode.system, 'System', Icons.brightness_auto_outlined),
                (ThemeMode.light, 'Light', Icons.light_mode_outlined),
                (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
              ])
                ChoiceChip(
                  avatar: Icon(item.$3, size: 18),
                  label: Text(item.$2),
                  showCheckmark: false,
                  selected: options.mode == item.$1,
                  onSelected: (_) => apply(options.change(mode: item.$1)),
                ),
            ]),
          ]),
          section('Color scheme', [
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final palette in Palette.values)
                ChoiceChip(
                  selected: options.palette == palette,
                  showCheckmark: false,
                  avatar: CircleAvatar(
                    backgroundColor: palette.seed ?? options.accent ?? Palette.ocean.seed,
                    child: options.palette == palette
                        ? const Icon(Icons.check, color: Colors.white, size: 15) : null,
                  ),
                  label: Text(palette.label),
                  onSelected: (_) => apply(options.change(palette: palette)),
                ),
            ]),
            if (options.palette == Palette.system && options.accent == null)
              const Padding(padding: EdgeInsets.only(top: 8),
                child: Text('System colors are unavailable on this device. Using Ocean Teal.')),
          ]),
          section('Text and layout', [
            Text('Font size  ·  $scale%', style: const TextStyle(fontWeight: FontWeight.w600)),
            Row(children: [
              IconButton(tooltip: 'Smaller text', icon: const Icon(Icons.text_decrease),
                onPressed: scale <= 85 ? null : () => apply(options.change(size: scale - 5))),
              Expanded(child: Slider(
                min: 85, max: 140, divisions: 11, value: scale.toDouble(), label: '$scale%',
                onChanged: (value) => apply(options.change(size: value.round())),
              )),
              IconButton(tooltip: 'Larger text', icon: const Icon(Icons.text_increase),
                onPressed: scale >= 140 ? null : () => apply(options.change(size: scale + 5))),
            ]),
            DecoratedBox(
              decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Padding(padding: const EdgeInsets.all(12), child: Text(
                'Class 8  ·  PSP / UDISE+\nAdmission: 01/04/2026',
                style: TextStyle(fontSize: 12, height: 1.5, color: scheme.onPrimaryContainer),
              )),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero, title: const Text('Bold text'),
              value: options.bold, onChanged: (v) => apply(options.change(bold: v)),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero, title: const Text('Compact layout'),
              subtitle: const Text('Reduce spacing between student fields and controls'),
              value: options.compact, onChanged: (v) => apply(options.change(compact: v)),
            ),
          ]),
          OutlinedButton.icon(
            onPressed: () => apply(Appearance(accent: options.accent)),
            icon: const Icon(Icons.restore), label: const Text('Reset appearance'),
          ),
        ]),
      ))),
    );
  }
}
