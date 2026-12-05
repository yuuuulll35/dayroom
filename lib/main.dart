import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'notifier.dart';
import 'platform/web_db.dart';
import 'store.dart';
import 'weather.dart';
import 'widget_sync.dart';
import 'ui/character_page.dart';
import 'ui/characters_page.dart';
import 'ui/common.dart';
import 'ui/dday_detail.dart';
import 'ui/dday_list.dart';
import 'ui/diary_page.dart';
import 'ui/todo_page.dart';
import 'ui/weather_badge.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko');
  final store = AppStore();
  await store.load();
  await store.checkIn();
  final WeatherService weather;
  if (kIsWeb) {
    const key = '${webPrefix}weather.json';
    weather = WeatherService(() => webGetText(key), (v) => webPutText(key, v), store.setForecast);
  } else {
    final cache = File('${(await store.dir).path}/weather.json');
    weather = WeatherService(
      () async => await cache.exists() ? await cache.readAsString() : null,
      cache.writeAsString,
      store.setForecast,
    );
  }
  weatherService = weather;
  await weather.loadCache();
  final notifier = Notifier(store);
  final widgets = kIsWeb ? null : WidgetSync(store);
  runApp(DayroomApp(store: store, notifier: notifier, widgets: widgets));
  WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_warmUp(store, notifier, widgets, weather)));
}

Future<void> _warmUp(AppStore store, Notifier notifier, WidgetSync? widgets, WeatherService weather) async {
  await notifier.init();
  await Future<void>.delayed(const Duration(milliseconds: 1200));
  if (!kIsWeb) {
    for (final c in store.characters) {
      final img = c.imagePath;
      if (img != null && !File(iconPathFor(img)).existsSync() && File(img).existsSync()) {
        await makeIconThumb(img);
      }
    }
  }
  await notifier.reschedule();
  await widgets?.push();
  await weather.refresh(current: store.forecast);
}

final appNavigator = GlobalKey<NavigatorState>();

void openFromWidget(AppStore store, Uri? uri) {
  final nav = appNavigator.currentState;
  if (uri == null || nav == null) return;
  final id = uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
  Widget? page;
  if (uri.host == 'room' && store.ddays.any((d) => d.id == id)) page = DdayDetailPage(ddayId: id!);
  if (uri.host == 'character' && store.characterById(id) != null) page = CharacterEditPage(characterId: id!);
  nav.popUntil((r) => r.isFirst);
  if (page != null) nav.push(MaterialPageRoute(builder: (_) => page!));
}

class DayroomApp extends StatelessWidget {
  const DayroomApp({super.key, required this.store, this.notifier, this.widgets});

  final AppStore store;
  final Notifier? notifier;
  final WidgetSync? widgets;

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
        navigatorKey: appNavigator,
        theme: appTheme(),
        home: _Lifecycle(notifier: notifier, widgets: widgets, child: const HomeShell()),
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
      backgroundColor: paper,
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
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: hairline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: -0.2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: paper,
        disabledBackgroundColor: const Color(0xFFEAE6E0),
        disabledForegroundColor: muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        minimumSize: const Size(0, 52),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: const BorderSide(color: muted, width: 1.2),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ink : Colors.transparent),
      checkColor: WidgetStateProperty.all(paper),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      surfaceTintColor: paper,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: ink,
        height: 1.4,
        letterSpacing: -0.3,
      ),
      contentTextStyle: const TextStyle(fontSize: 14, color: Color(0xFF6B655E), height: 1.55),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: paper, surfaceTintColor: paper),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: paper,
      surfaceTintColor: paper,
      cancelButtonStyle: dialogCancelStyle,
      confirmButtonStyle: dialogConfirmStyle,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: paper,
      cancelButtonStyle: dialogCancelStyle,
      confirmButtonStyle: dialogConfirmStyle,
    ),
  );
}

class _Lifecycle extends StatefulWidget {
  const _Lifecycle({required this.notifier, this.widgets, required this.child});

  final Notifier? notifier;
  final WidgetSync? widgets;
  final Widget child;

  @override
  State<_Lifecycle> createState() => _LifecycleState();
}

class _LifecycleState extends State<_Lifecycle> with WidgetsBindingObserver {
  static const _launch = MethodChannel('dayroom/launch');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final store = AppScope.of(context);
      if (widget.widgets != null) {
        _launch.setMethodCallHandler((call) async {
          if (call.method == 'open') openFromWidget(store, Uri.tryParse('${call.arguments}'));
        });
        final first = await _launch.invokeMethod<String>('take');
        if (first != null) openFromWidget(store, Uri.tryParse(first));
      }
      final n = widget.notifier;
      if (!kIsWeb && n != null && store.characters.any((c) => c.notify.enabled)) {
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
      widget.widgets?.push();
      weatherService?.refresh(current: AppScope.of(context).forecast);
    } else if (state == AppLifecycleState.paused) {
      widget.widgets?.push();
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
      body: IndexedStack(index: _tab, children: const [DdayListPage(), DiaryPage(), TodoPage(), CharactersPage()]),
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
                for (final (i, label) in const ['디데이', '일기', '할 일', '캐릭터'].indexed)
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
