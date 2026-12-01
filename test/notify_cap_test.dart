import 'dart:io';

import 'package:dayroom/limits.dart';
import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/characters_page.dart';
import 'package:dayroom/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('cap'));
  tearDown(() => tmp.deleteSync(recursive: true));

  AppStore many(int n, {bool on = true}) => AppStore(tmp)
    ..characters = [
      for (var i = 0; i < n; i++)
        Character(
          id: 'c$i',
          name: '캐릭$i',
          notify: NotifySettings(enabled: on, randomPerDay: 1),
        ),
    ];

  test('알림 켠 캐릭터가 한도만큼이면 새 캐릭터는 알림이 꺼진 채로 만들어진다', () async {
    final s = many(notifyMaxCount);
    expect(s.canEnableNotify, isFalse);
    final c = await s.createCharacter(name: '여섯');
    expect(c.notify.enabled, isFalse);
    final t = await (many(notifyMaxCount - 1)).createCharacter(name: '마지막');
    expect(t.notify.enabled, isTrue);
  });

  test('예전 저장 파일에 알림 켠 캐릭터가 한도보다 많으면 대표 캐릭터를 먼저 남기고 나머지는 끈다', () async {
    final s = many(8)..mainCharacterId = 'c7';
    await s.save();
    final back = AppStore(tmp);
    await back.load();
    final on = back.characters.where((c) => c.notify.enabled).map((c) => c.id).toList();
    expect(on.length, notifyMaxCount);
    expect(on, contains('c7'));
    expect(on, containsAll([for (var i = 0; i < notifyMaxCount - 1; i++) 'c$i']));
  });

  test('알림 계획도 한도까지만 잡는다', () {
    final s = many(9)..mainCharacterId = 'c8';
    final plan = planNotices(s, DateTime(2026, 12, 1, 0, 1));
    final who = plan.map((p) => p.character.id).toSet();
    expect(who.length, notifyMaxCount);
    expect(who, contains('c8'));
  });

  testWidgets('한도를 넘겨 알림을 켜려 하면 막고 안내한다', (tester) async {
    final s = many(notifyMaxCount + 1, on: false);
    for (final c in s.characters.take(notifyMaxCount)) {
      c.notify.enabled = true;
    }
    tester.view.physicalSize = const Size(411 * 3, 1200 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        store: s,
        notices: null,
        child: MaterialApp(theme: appTheme(), home: const CharactersPage()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('알림 $notifyMaxCount/$notifyMaxCount · ★ 대표'), findsOneWidget);
    await tester.tap(find.byType(Switch).last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.characters.last.notify.enabled, isFalse);
    expect(find.text(notifyFullText), findsOneWidget);
  });
}
