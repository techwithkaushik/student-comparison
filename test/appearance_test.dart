import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_comparison/appearance.dart';
import 'package:student_comparison/screens/appearance_screen.dart';

void main() {
  testWidgets('Toolbar gear opens appearance settings directly', (tester) async {
    await tester.pumpWidget(BlocProvider(
      create: (_) => AppearanceCubit(const Appearance()),
      child: MaterialApp(home: Scaffold(
        appBar: AppBar(actions: const [AppearanceSettingsButton()]),
      )),
    ));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(AppearanceScreen), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Color scheme'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Settings'), findsOneWidget);
  });

  test('Ocean Teal defaults and system accent fallback', () {
    const defaults = Appearance();
    expect(defaults.mode, ThemeMode.system);
    expect(defaults.theme(Brightness.light).colorScheme.primary, Palette.ocean.seed);
    expect(defaults.change(palette: Palette.system).seed, defaults.seed);
    expect(Appearance.decode('{"palette":"system"}', Colors.blue).seed, Colors.blue);
    expect(Appearance.decode('bad data', null).size, 100);
    expect(defaults.change(size: 500).size, 140);
    expect(defaults.change(size: 50).size, 85);
  });

  test('Text size scales relative to the device size', () {
    const scaler = AppTextScaler(TextScaler.linear(1.2), 1.25);
    expect(scaler.scale(10), closeTo(15, .01));
  });

  testWidgets('Appearance settings persist and reset', (tester) async {
    const channel = MethodChannel('student_comparison/appearance');
    final messenger = tester.binding.defaultBinaryMessenger;
    var stored = '{}';
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'read') return stored;
      if (call.method == 'write') stored = call.arguments as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final cubit = AppearanceCubit(const Appearance());
    addTearDown(cubit.close);
    await cubit.update(const Appearance(mode: ThemeMode.dark, palette: Palette.violet,
        size: 130, bold: true, compact: false));
    expect((await Appearance.load()).encode(), cubit.state.encode());
    await tester.pumpWidget(BlocProvider.value(value: cubit,
      child: MaterialApp(theme: cubit.state.theme(Brightness.dark), home: const AppearanceScreen())));
    await tester.scrollUntilVisible(find.text('Reset appearance'), 160);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset appearance'));
    await tester.pumpAndSettle();
    expect((await Appearance.load()).encode(), const Appearance().encode());
  });
}
