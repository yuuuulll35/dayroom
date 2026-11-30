import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dayroom/care.dart';
import 'package:dayroom/lines.dart';
import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/dday_detail.dart';
import 'package:dayroom/ui/dday_form.dart';
import 'package:dayroom/ui/dday_list.dart';
import 'package:dayroom/widget_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

AppStore store(Directory dir) => AppStore(dir)
  ..characters = [Character(id: 'c', name: '모리')]
  ..mainCharacterId = 'c'
  ..ddays = [
    Dday(id: 'a', title: '깨어있음', date: DateTime(2026, 8, 22), characterId: 'c'),
    Dday(id: 'z', title: '숨긴날', date: DateTime(2026, 8, 21), characterId: 'c', hidden: true),
  ];

void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('hidden'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('숨김 상태가 저장되고, 예전 파일은 보이는 상태로 열린다', () {
    final d = Dday(id: 'x', title: 't', date: DateTime(2026, 1, 1), hidden: true);
    expect(Dday.fromJson(jsonDecode(jsonEncode(d.toJson()))).hidden, isTrue);
    expect(Dday.fromJson({'id': 'x', 'title': 't', 'date': '2026-01-01'}).hidden, isFalse);
    expect(Dday.fromJson({'id': 'x', 'title': 't', 'date': '2026-01-01', 'hidden': 'yes'}).hidden, isFalse);
  });

  test('숨긴 디데이는 목록·기념일 알림·캐릭터 대사·위젯 대사에서 빠진다', () {
    final s = store(tmp);
    final now = DateTime(2026, 11, 28, 8);
    expect(s.listedDdays.map((d) => d.id), ['a']);
    expect(s.hiddenDdays.map((d) => d.id), ['z']);
    expect(s.roomsOf('c').map((d) => d.id), ['a']);
    expect(talkRoomsOf(s, s.characters.first).map((d) => d.id), ['a']);
    final notices = planMilestoneNotices(s, now);
    expect(notices.where((n) => n.body.contains('숨긴날')), isEmpty);
    expect(notices.where((n) => n.body.contains('깨어있음')), isNotEmpty);
    final plan = planNotices(s, now);
    expect(plan.where((n) => n.body.contains('숨긴날')), isEmpty);
    final w = widgetLines(s, s.characters.first, now);
    expect(w.values.expand((l) => l).where((l) => l.contains('숨긴날')), isEmpty);
    final rng = Random(1);
    for (var i = 0; i < 300; i++) {
      expect(lineFor(s, s.characters.first, DateTime(2026, 11, 28, 12), rng).contains('숨긴날'), isFalse);
    }
  });

  test('홈 화면 위젯에는 숨긴 디데이도 고를 수 있게 남는다', () {
    final s = store(tmp);
    final payload = widgetPayload(s, DateTime(2026, 11, 28));
    expect(payload.values.join(), contains('숨긴날'));
  });

  test('모두 숨기면 캐릭터는 디데이 얘기를 하지 않는다', () {
    final s = store(tmp);
    for (final d in s.ddays) {
      d.hidden = true;
    }
    expect(talkRoomsOf(s, s.characters.first), isEmpty);
    expect(planMilestoneNotices(s, DateTime(2026, 11, 28, 8)), isEmpty);
  });

  Future<AppStore> boot(WidgetTester tester, Widget home) async {
    final s = store(tmp);
    tester.view.physicalSize = const Size(411 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        store: s,
        notices: null,
        child: MaterialApp(theme: appTheme(), home: home),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    return s;
  }

  testWidgets('메인 목록에는 안 보이고, 맨 아래 한 줄로 들어갈 수 있다', (tester) async {
    await boot(tester, const DdayListPage());
    expect(find.text('깨어있음'), findsOneWidget);
    expect(find.text('숨긴날'), findsNothing);
    await tester.scrollUntilVisible(find.text('숨긴 디데이 1개'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('숨긴 디데이 1개'));
    await tester.pumpAndSettle();
    expect(find.text('숨긴날'), findsOneWidget);
  });

  testWidgets('숨긴 디데이 방에는 캐릭터가 없고 다시 보이기 버튼이 있다', (tester) async {
    final s = await boot(tester, const DdayDetailPage(ddayId: 'z'));
    expect(find.text('숨겨 둔 디데이예요. 날짜만 세고 있어요'), findsOneWidget);
    expect(find.byTooltip('기념일 알림 켜짐'), findsNothing);
    await tester.tap(find.text('다시 보이기'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.ddayById('z')!.hidden, isFalse);
    expect(find.text('다시 보이기'), findsNothing);
  });

  test('사는 방이 전부 숨겨졌을 때만 캐릭터가 잠든다', () async {
    final s = store(tmp);
    final c = s.characters.first;
    s.characters.add(Character(id: 'free', name: '방없음'));
    expect(s.isAsleep(c), isFalse);
    expect(s.isAsleep(s.characters.last), isFalse);
    await s.setDdayHidden(s.ddayById('a')!, true);
    expect(s.isAsleep(c), isTrue);
    expect(s.isAsleep(s.characters.last), isFalse);
    final plan = planNotices(s, DateTime(2026, 11, 28, 0, 1));
    expect(plan.where((n) => n.character.id == 'c'), isEmpty);
    expect(widgetLines(s, c, DateTime(2026, 11, 28)).values.expand((l) => l).toSet(), {asleepLine});
    await s.setDdayHidden(s.ddayById('z')!, false);
    expect(s.isAsleep(c), isFalse);
    expect(planNotices(s, DateTime(2026, 11, 28, 0, 1)).where((n) => n.character.id == 'c'), isNotEmpty);
  });

  test('자는 동안 배고픔·심심함이 멈추고, 깨어나면 그때부터 다시 줄어든다', () async {
    final s = store(tmp);
    final c = s.characters.first;
    final t0 = DateTime.now().subtract(const Duration(hours: 1));
    c
      ..full = 80
      ..fun = 70
      ..careAt = t0;
    await s.setDdayHidden(s.ddayById('a')!, true);
    final frozen = careAt(c, DateTime.now());
    expect(c.careAt, isNull);
    final later = careAt(c, DateTime.now().add(const Duration(days: 3)));
    expect((later.full, later.fun), (frozen.full, frozen.fun));
    await s.setDdayHidden(s.ddayById('a')!, false);
    expect(c.careAt, isNotNull);
    final now = careAt(c, DateTime.now());
    expect(now.full, closeTo(frozen.full, 0.5));
    expect(careAt(c, DateTime.now().add(const Duration(hours: 5))).full, lessThan(frozen.full));
  });

  test('방을 지워서 숨긴 방만 남아도 잠들고, 숨긴 방을 지우면 깨어난다', () async {
    final s = store(tmp);
    final c = s.characters.first;
    await s.deleteDday('a');
    expect(s.isAsleep(c), isTrue);
    await s.deleteDday('z');
    expect(s.isAsleep(c), isFalse);
    expect(c.careAt, isNotNull);
  });

  Future<AppStore> form(WidgetTester tester, String id, {void Function(AppStore)? setup}) async {
    final s = store(tmp);
    setup?.call(s);
    tester.view.physicalSize = const Size(411 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        store: s,
        notices: null,
        child: MaterialApp(
          theme: appTheme(),
          home: Scaffold(body: DdayForm(editing: s.ddayById(id))),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(find.text('목록에서 숨기기'), 200, scrollable: find.byType(Scrollable).first);
    final sw = find.descendant(
      of: find.ancestor(of: find.text('목록에서 숨기기'), matching: find.byType(Row)).first,
      matching: find.byType(Switch),
    );
    await tester.tap(sw);
    await tester.pump();
    await tester.ensureVisible(find.text('저장'));
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    return s;
  }

  testWidgets('스위치 아래 설명이 없고, 숨길 때 확인 창이 뜬다 (마지막 방이면 캐릭터도 잠든다고 안내)', (tester) async {
    final s = await form(tester, 'a');
    expect(find.text('목록에서 숨길까요?'), findsOneWidget);
    expect(find.textContaining('이 방에 사는 모리도 잠들어서'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(s.ddayById('a')!.hidden, isFalse);
  });

  testWidgets('다른 방에도 사는 캐릭터는 계속 깨어 있다고 안내', (tester) async {
    await form(
      tester,
      'a',
      setup: (s) => s.ddays.add(Dday(id: 'b', title: '또다른방', date: DateTime(2026, 1, 1), characterId: 'c')),
    );
    expect(find.textContaining('모리는 다른 방에도 살고 있어서 계속 깨어 있어요'), findsOneWidget);
    expect(find.textContaining('잠들어서'), findsNothing);
  });

  testWidgets('캐릭터 없는 디데이는 캐릭터 안내 없이 확인 창만', (tester) async {
    await form(
      tester,
      'n',
      setup: (s) => s.ddays.add(Dday(id: 'n', title: '혼자', date: DateTime(2026, 1, 1))),
    );
    expect(find.text('목록에서 숨길까요?'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('모리')), findsNothing);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('잠들어서')), findsNothing);
  });

  testWidgets('자는 캐릭터는 메인 화면에서 쿨쿨… 하고 눌러도 말하지 않는다', (tester) async {
    final s = await boot(tester, const DdayListPage());
    await tester.runAsync(() => s.setDdayHidden(s.ddayById('a')!, true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(asleepLine), findsOneWidget);
    expect(find.textContaining('자는 중'), findsOneWidget);
    await tester.tap(find.text(asleepLine));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(asleepLine), findsOneWidget);
  });

  testWidgets('확인 창은 처음 한 번만: 숨기기를 누르면 기억하고 다음부터는 바로 숨긴다', (tester) async {
    final s = await form(tester, 'a');
    expect(find.text('목록에서 숨길까요?'), findsOneWidget);
    await tester.tap(find.text('숨기기'));
    await tester.pumpAndSettle();
    expect(s.hideNoticeSeen, isTrue);
    expect(s.ddayById('a')!.hidden, isTrue);
  });

  testWidgets('이미 확인 창을 본 적 있으면 창 없이 바로 숨긴다', (tester) async {
    final s = await form(tester, 'a', setup: (s) => s.hideNoticeSeen = true);
    expect(find.text('목록에서 숨길까요?'), findsNothing);
    expect(s.ddayById('a')!.hidden, isTrue);
  });

  test('확인 창을 본 기록은 저장되고, 예전 파일은 본 적 없는 상태로 열린다', () async {
    final s = store(tmp)..hideNoticeSeen = true;
    await s.save();
    final back = AppStore(tmp);
    await back.load();
    expect(back.hideNoticeSeen, isTrue);
    final dir2 = Directory.systemTemp.createTempSync('hidden2');
    addTearDown(() => dir2.deleteSync(recursive: true));
    final fresh = AppStore(dir2);
    await fresh.load();
    expect(fresh.hideNoticeSeen, isFalse);
  });
}
