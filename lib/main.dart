import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'notifier.dart';
import 'store.dart';
import 'ui/characters_page.dart';
import 'ui/common.dart';
import 'ui/dday_list.dart';
import 'ui/todo_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko');
  final store = AppStore();
  await store.load();
  await store.checkIn();
  for (final c in store.characters) {
    final img = c.imagePath;
    if (img != null && !File(iconPathFor(img)).existsSync() && File(img).existsSync()) {
      await makeIconThumb(img);
    }
  }
  final notifier = Notifier(store);
  await notifier.init();
  notifier.reschedule();
  runApp(DayroomApp(store: store, notifier: notifier));
}

class DayroomApp extends StatelessWidget {
  const DayroomApp({super.key, required this.store, this.notifier});

  final AppStore store;
  final Notifier? notifier;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      store: store,
      notices: notifier,
      child: MaterialApp(
        title: 'dayroom',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ko'),
        supportedLocales: const [Locale('ko'), Locale('en')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        theme: appTheme(),
        home: _Lifecycle(notifier: notifier, child: const HomeShell()),
      ),
    );
  }
}

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: ink, surface: paper).copyWith(
    primary: ink,
    onPrimary: paper,
    secondary: ink,
    surface: paper,
    onSurface: ink,
    surfaceContainerHighest: const Color(0xFFECE8E2),
    outline: hairline,
    outlineVariant: hairline,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      surfaceTintColor: paper,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink, letterSpacing: -0.2),
    ),
    dividerTheme: const DividerThemeData(color: hairline, thickness: 0.8, space: 1),
    inputDecorationTheme: const InputDecorationTheme(
      border: UnderlineInputBorder(borderSide: BorderSide(color: hairline)),
      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: hairline)),
      focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: ink)),
      hintStyle: TextStyle(color: muted),
      labelStyle: TextStyle(color: muted),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? paper : muted),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? ink : const Color(0xFFE7E3DD),
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: ink,
      side: const BorderSide(color: hairline),
      shape: const StadiumBorder(),
      labelStyle: const TextStyle(color: ink, fontSize: 13),
      secondaryLabelStyle: const TextStyle(color: paper, fontSize: 13),
      checkmarkColor: paper,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        textStyle: const TextStyle(fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: hairline),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: paper,
        disabledBackgroundColor: const Color(0xFFE7E3DD),
        shape: const StadiumBorder(),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: const BorderSide(color: muted, width: 1.2),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ink : Colors.transparent),
      checkColor: WidgetStateProperty.all(paper),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: paper, surfaceTintColor: paper),
    datePickerTheme: const DatePickerThemeData(backgroundColor: surface, surfaceTintColor: surface),
    timePickerTheme: const TimePickerThemeData(backgroundColor: surface),
  );
}

class _Lifecycle extends StatefulWidget {
  const _Lifecycle({required this.notifier, required this.child});

  final Notifier? notifier;
  final Widget child;

  @override
  State<_Lifecycle> createState() => _LifecycleState();
}

class _LifecycleState extends State<_Lifecycle> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final n = widget.notifier;
      if (n != null && AppScope.of(context).characters.any((c) => c.notify.enabled)) {
        await n.requestPermission();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppScope.of(context).checkIn();
      widget.notifier?.reschedule();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [DdayListPage(), TodoPage(), CharactersPage()]),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: paper,
          border: Border(top: BorderSide(color: hairline, width: 0.8)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                for (final (i, label) in const ['디데이', '할 일', '캐릭터'].indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: _tab == i,
                      label: '$label 탭',
                      child: InkWell(
                        onTap: () => setState(() => _tab = i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 180),
                              style: TextStyle(
                                fontSize: 14,
                                letterSpacing: -0.2,
                                color: _tab == i ? ink : muted,
                                fontWeight: _tab == i ? FontWeight.w600 : FontWeight.w400,
                              ),
                              child: Text(label),
                            ),
                            const SizedBox(height: 6),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _tab == i ? ink : Colors.transparent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
