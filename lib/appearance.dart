import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum Palette {
  ocean('Ocean Teal', Color(0xFF006560)),
  system('System', null),
  indigo('Indigo', Color(0xFF414AAA)),
  blue('Sapphire', Color(0xFF155BA6)),
  violet('Violet', Color(0xFF7441A6)),
  forest('Forest', Color(0xFF246538)),
  rose('Rose', Color(0xFF93345E));

  const Palette(this.label, this.seed);
  final String label;
  final Color? seed;
}

const _channel = MethodChannel('student_comparison/appearance');

class Appearance {
  final ThemeMode mode;
  final Palette palette;
  final int size;
  final bool bold;
  final bool compact;
  final Color? accent;

  const Appearance({this.mode = ThemeMode.system, this.palette = Palette.ocean,
      this.size = 100, this.bold = false, this.compact = true, this.accent});

  Color get seed => palette.seed ?? accent ?? Palette.ocean.seed!;

  Appearance change({ThemeMode? mode, Palette? palette, int? size, bool? bold, bool? compact}) =>
      Appearance(mode: mode ?? this.mode, palette: palette ?? this.palette,
          size: (size ?? this.size).clamp(85, 140).toInt(), bold: bold ?? this.bold,
          compact: compact ?? this.compact, accent: accent);

  String encode() => jsonEncode({
    'mode': mode.name, 'palette': palette.name, 'size': size,
    'bold': bold, 'compact': compact,
  });

  static Appearance decode(String data, Color? accent) {
    final defaults = Appearance(accent: accent);
    try {
      final json = jsonDecode(data) as Map<String, dynamic>;
      return defaults.change(
        mode: ThemeMode.values.where((v) => v.name == json['mode']).firstOrNull,
        palette: Palette.values.where((v) => v.name == json['palette']).firstOrNull,
        size: json['size'] is int ? json['size'] as int : null,
        bold: json['bold'] == true,
        compact: json['compact'] != false,
      );
    } catch (_) {
      return defaults;
    }
  }

  static Future<Color?> systemAccent() async {
    try {
      final value = await _channel.invokeMethod<int>('accent');
      return value == null ? null : Color(value.toUnsigned(32));
    } on Exception {
      return null;
    }
  }

  static Future<Appearance> load() async {
    try {
      final stored = await _channel.invokeMethod<String>('read');
      return decode(stored ?? '{}', await systemAccent());
    } on Exception {
      return const Appearance();
    }
  }

  ThemeData theme(Brightness brightness) {
    final base = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    final colors = brightness == Brightness.light
        ? base.copyWith(
            primary: seed,
            onPrimary: seed.computeLuminance() > .18 ? Colors.black : Colors.white,
          )
        : base;
    final ocean = seed == Palette.ocean.seed;
    final themed = ocean ? colors.copyWith(
      tertiary: brightness == Brightness.dark ? const Color(0xFFC8BDFF) : const Color(0xFF403488),
    ) : colors;
    return ThemeData(
      useMaterial3: true,
      colorScheme: themed,
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surfaceContainer,
        foregroundColor: colors.onSurface,
        iconTheme: IconThemeData(color: colors.primary),
        scrolledUnderElevation: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class AppearanceCubit extends Cubit<Appearance> with WidgetsBindingObserver {
  AppearanceCubit(super.initialState) {
    WidgetsBinding.instance.addObserver(this);
  }

  Future<bool> update(Appearance next) async {
    emit(next);
    try {
      await _channel.invokeMethod<void>('write', next.encode());
      return true;
    } on Exception {
      // Keep the preview usable if native preferences are unavailable.
      return false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAccent();
  }

  Future<void> _refreshAccent() async {
    final accent = await Appearance.systemAccent();
    if (!isClosed && accent != state.accent) emit(Appearance.decode(state.encode(), accent));
  }

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    return super.close();
  }
}

class AppTextScaler extends TextScaler {
  const AppTextScaler(this.system, this.factor);
  final TextScaler system;
  final double factor;
  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;
  @override
  double get textScaleFactor => scale(14) / 14;
}
