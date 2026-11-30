import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dayroom/lines.dart';
import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/dday_detail.dart';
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
    Dday(id: 'z', title: '쉬는날', date: DateTime(2026, 8, 21), characterId: 'c', sleeping: true),
  ];

void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('sleep'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('쉬는 상태가 저장되고, 예전 파일은 깨어 있는 상태로 열린다', () {
    final d = Dday(id: 'x', title: 't', date: DateTime(2026, 1, 1), sleeping: true);
    expect(Dday.fromJson(jsonDecode(jsonEncode(d.toJson()))).sleeping, isTrue);
    expect(Dday.fromJson({'id': 'x', 'title': 't', 'date': '2026-01-01'}).sleeping, isFalse);
    expect(Dday.fromJson({'id': 'x', 'title': 't', 'date': '2026-01-01', 'sleeping': 'yes'}).sleeping, isFalse);
  });

  test('쉬는 디데이는 목록·기념일 알림·캐릭터 대사·위젯 대사에서 빠진다', () {
    final s = store(tmp);
    final now = DateTime(2026, 11, 28, 8);
    expect(s.listedDdays.map((d) => d.id), ['a']);
    expect(s.sleepingDdays.map((d) => d.id), ['z']);
    expect(s.roomsOf('c').map((d) => d.id), ['a']);
    expect(talkRoomsOf(s, s.characters.first).map((d) => d.id), ['a']);
    final notices = planMilestoneNotices(s, now);
    expect(notices.where((n) => n.body.contains('쉬는날')), isEmpty);
    expect(notices.where((n) => n.body.contains('깨어있음')), isNotEmpty);
    final plan = planNotices(s, now);
    expect(plan.where((n) => n.body.contains('쉬는날')), isEmpty);
    final w = widgetLines(s, s.characters.first, now);
    expect(w.values.expand((l) => l).where((l) => l.contains('쉬는날')), isEmpty);
    final rng = Random(1);
    for (var i = 0; i < 300; i++) {
      expect(lineFor(s, s.characters.first, DateTime(2026, 11, 28, 12), rng).contains('쉬는날'), isFalse);
    }
  });

  test('홈 화면 위젯에는 쉬는 디데이도 고를 수 있게 남는다', () {
    final s = store(tmp);
    final payload = widgetPayload(s, DateTime(2026, 11, 28));
    expect(payload.values.join(), contains('쉬는날'));
  });

  test('모두 쉬면 캐릭터는 디데이 얘기를 하지 않는다', () {
    final s = store(tmp);
    for (final d in s.ddays) {
      d.sleeping = true;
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
    expect(find.text('쉬는날'), findsNothing);
    await tester.scrollUntilVisible(find.text('쉬는 디데이 1개'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('쉬는 디데이 1개'));
    await tester.pumpAndSettle();
    expect(find.text('쉬는날'), findsOneWidget);
  });

  testWidgets('쉬는 디데이 방에는 캐릭터가 없고 깨우기 버튼이 있다', (tester) async {
    final s = await boot(tester, const DdayDetailPage(ddayId: 'z'));
    expect(find.text('쉬는 중이에요. 날짜만 세고 있어요'), findsOneWidget);
    expect(find.byTooltip('기념일 알림 켜짐'), findsNothing);
    await tester.tap(find.text('깨우기'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.ddayById('z')!.sleeping, isFalse);
    expect(find.text('깨우기'), findsNothing);
  });
}
