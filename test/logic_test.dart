import 'dart:io';
import 'dart:math';

import 'package:dayroom/dday_math.dart';
import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('캐릭터를 누르면 호칭만 다른 같은 대사나 최근 대사는 건너뛴다', () {
    final c = Character(callMe: '자기');
    final seq = ['안녕', '자기, 안녕', '밥 먹었어?', '잘 자'];
    var i = 0;
    String roll() => seq[i++ % seq.length];
    expect(nextTalkLine(roll, c, '안녕', []), '밥 먹었어?');
    i = 0;
    expect(nextTalkLine(roll, c, '안녕', ['밥 먹었어?']), '잘 자');
    expect(nextTalkLine(() => '안녕', c, '안녕', []), '안녕');
  });

  group('timeline & 기념일 알림', () {
    test('지난 기념일 2개, 앞으로 올 기념일이 순서대로', () {
      final d = Dday(id: 'a', title: 't', date: DateTime(2026, 6, 25));
      final tl = timelineOf(d, DateTime(2026, 11, 28));
      expect(tl.past.map((m) => m.label), ['시작', '100일']);
      expect(tl.future.first.label, '200일');
      expect(tl.future.map((m) => m.label).take(4), ['200일', '300일', '1주년', '400일']);
    });

    test('기념일 당일 9시와 전날 21시에 그 방 캐릭터가 알린다', () {
      final tmp = Directory.systemTemp.createTempSync('dayroom');
      final s = AppStore(tmp);
      s.characters = [Character(id: 'c', name: '하루', notify: NotifySettings(enabled: false))];
      s.ddays = [Dday(id: 'd', title: '데뷔', date: DateTime(2026, 8, 24), characterId: 'c')];
      final plan = planNotices(s, DateTime(2026, 11, 28, 12));
      final bodies = plan.map((p) => '${p.at.month}/${p.at.day} ${p.at.hour} ${p.character.name} ${p.body}').toList();
      expect(bodies, contains('12/1 9 하루 오늘 데뷔 100일이야! 축하해 🎉'));
      expect(bodies, contains('11/30 21 하루 내일은 데뷔 100일이야'));
      s.ddays.first.milestoneAlert = false;
      expect(planNotices(s, DateTime(2026, 11, 28, 12)), isEmpty);
      tmp.deleteSync(recursive: true);
    });

    test('꾸미기 설정이 저장되고 다시 불러와진다', () {
      final d = Dday(
        id: 'a',
        title: 't',
        date: DateTime(2026),
        style: DdayStyle(
          layout: FaceLayout.center,
          overlayOpacity: 0.6,
          blur: false,
          font: FaceFont.serif,
          fontColor: 0xFFFFFFFF,
          fontScale: 1.2,
        ),
      );
      final r = Dday.fromJson(d.toJson()).style;
      expect(
        [r.layout, r.overlayOpacity, r.blur, r.font, r.fontColor, r.fontScale],
        [FaceLayout.center, 0.6, false, FaceFont.serif, 0xFFFFFFFF, 1.2],
      );
    });
  });

  group('dday_math', () {
    test('since: 시작일이 1일', () {
      final d = Dday(id: 'a', title: 't', date: DateTime(2026, 1, 1));
      expect(ddayLabel(d, DateTime(2026, 1, 1)), '1일');
      expect(ddayLabel(d, DateTime(2026, 4, 10)), '100일');
    });

    test('countdown: D-N / D-Day / D+N', () {
      final d = Dday(id: 'a', title: 't', date: DateTime(2026, 12, 25), mode: DdayMode.countdown);
      expect(ddayLabel(d, DateTime(2026, 12, 20)), 'D-5');
      expect(ddayLabel(d, DateTime(2026, 12, 25)), 'D-Day');
      expect(ddayLabel(d, DateTime(2026, 12, 27)), 'D+2');
    });

    test('100일 당일은 다가오는 날에 오늘(0)로 나온다', () {
      final d = Dday(id: 'a', title: 't', date: DateTime(2026, 1, 1));
      final m = upcomingMilestones(d, DateTime(2026, 4, 10), count: 1).first;
      expect(m.label, '100일');
      expect(m.daysLeft, 0);
    });

    test('주년이 100일 단위 사이에 정렬된다', () {
      final d = Dday(id: 'a', title: 't', date: DateTime(2025, 1, 1));
      final ms = upcomingMilestones(d, DateTime(2025, 12, 20), count: 3);
      expect(ms.map((m) => m.label), ['1주년', '400일', '500일']);
    });
  });

  group('lines', () {
    test('부르는 이름은 입력한 그대로 붙는다', () {
      expect(withCall('민지야', '안녕'), '민지야, 안녕');
      expect(withCall('선배', '안녕'), '선배, 안녕');
      expect(withCall('', '안녕'), '안녕');
      expect(isWord('모리', true), '모리예요');
      expect(isWord('100일', false), '100일이야');
      expect(withSubject('모리'), '모리가');
      expect(withSubject('곰돌'), '곰돌이');
    });

    test('랜덤 시각은 범위 안, 정렬, 개수 일치', () {
      final r = randomMinutes(4, 600, 1320, Random(1));
      expect(r.length, 4);
      expect(r, [...r]..sort());
      expect(r.every((m) => m >= 600 && m < 1320), isTrue);
    });

    test('대사만 켜면 내가 쓴 대사에서 나온다', () {
      final c = Character(customLines: ['보고 싶었어']);
      final s = NotifySettings(useGreeting: false, useDday: false, useTodo: false);
      final l = generateLine(
        character: c,
        settings: s,
        at: DateTime(2026, 1, 1, 9),
        ddays: [],
        todos: [],
        rng: Random(3),
      );
      expect(l, '보고 싶었어');
    });

    test('할 일만 켜면 남은 할 일을 언급한다', () {
      final s = NotifySettings(useGreeting: false, useDday: false, useCustom: false);
      final l = generateLine(
        character: Character(),
        settings: s,
        at: DateTime(2026, 1, 1, 9),
        ddays: [],
        todos: [
          Todo(id: '1', text: '빨래'),
          Todo(id: '2', text: '끝난 일', done: true),
        ],
        rng: Random(0),
      );
      expect(l, contains('빨래'));
    });
  });

  group('planNotices', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('dayroom'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('고정 시간이 14일치, 지난 시각은 빠진다', () {
      final s = AppStore(tmp);
      s.characters.first.notify = NotifySettings(fixedTimes: [8 * 60, 23 * 60], randomPerDay: 0);
      final plan = planNotices(s, DateTime(2026, 1, 1, 12));
      expect(plan.length, 2 * scheduleDays - 1);
      expect(plan.every((p) => p.at.isAfter(DateTime(2026, 1, 1, 12))), isTrue);
      expect(plan.map((p) => p.id).toSet().length, plan.length);
    });

    test('같은 날 다시 계산해도 랜덤 시각이 그대로다', () {
      final s = AppStore(tmp);
      final a = planNotices(s, DateTime(2026, 1, 1, 0, 1)).map((p) => p.at).toList();
      final b = planNotices(s, DateTime(2026, 1, 1, 0, 1)).map((p) => p.at).toList();
      expect(a, b);
    });

    test('끄면 아무것도 예약하지 않는다', () {
      final s = AppStore(tmp);
      s.characters.first.notify.enabled = false;
      expect(planNotices(s, DateTime(2026, 1, 1)), isEmpty);
    });

    test('여러 캐릭터가 각자 알림을 보내고 id가 겹치지 않는다', () {
      final s = AppStore(tmp);
      s.characters = [
        Character(
          id: 'a',
          name: '모리',
          notify: NotifySettings(fixedTimes: [9 * 60], randomPerDay: 0),
        ),
        Character(
          id: 'b',
          name: '하루',
          notify: NotifySettings(fixedTimes: [9 * 60, 21 * 60], randomPerDay: 1),
        ),
        Character(id: 'c', name: '쉬는애', notify: NotifySettings(enabled: false)),
      ];
      final plan = planNotices(s, DateTime(2026, 1, 1, 0, 1));
      final byChar = <String, int>{};
      for (final p in plan) {
        byChar[p.character.id] = (byChar[p.character.id] ?? 0) + 1;
      }
      expect(byChar['a'], scheduleDays);
      expect(byChar['b'], 3 * scheduleDays);
      expect(byChar.containsKey('c'), isFalse);
      expect(plan.map((p) => p.id).toSet().length, plan.length);
    });

    test('캐릭터는 자기 방 디데이 이야기를 한다', () {
      final s = AppStore(tmp);
      final c = Character(
        id: 'a',
        notify: NotifySettings(useGreeting: false, useTodo: false, useCustom: false, useCare: false),
      );
      s.characters = [c];
      s.ddays = [
        Dday(id: 'd1', title: '데뷔', date: DateTime(2020, 1, 1), characterId: 'a'),
        Dday(id: 'd2', title: '남의방', date: DateTime(2020, 1, 1)),
      ];
      for (var i = 0; i < 20; i++) {
        expect(lineFor(s, c, DateTime(2026, 1, 1, 9), Random(i)), contains('데뷔'));
      }
    });
  });

  test('저장 후 다시 불러오면 그대로다', () async {
    final tmp = Directory.systemTemp.createTempSync('dayroom');
    final s = AppStore(tmp);
    final c = await s.createCharacter(name: '하루');
    await s.setMain(c.id);
    await s.upsertDday(Dday(id: 'd1', title: '데뷔', date: DateTime(2020, 5, 1), characterId: c.id));
    await s.addTodo('앨범 사기');
    c.customLines.add('안녕');
    await s.save();
    final r = AppStore(tmp);
    await r.load();
    expect(r.ddays.single.characterId, c.id);
    expect(r.todos.single.text, '앨범 사기');
    expect(r.mainCharacter!.name, '하루');
    expect(r.characterById(c.id)!.customLines, ['안녕']);
    tmp.deleteSync(recursive: true);
  });

  test('예전 단일 캐릭터 저장본을 불러온다', () async {
    final tmp = Directory.systemTemp.createTempSync('dayroom');
    File('${tmp.path}/dayroom.json')
        .writeAsStringSync('{"ddays":[],"character":{"name":"모리","emoji":"🐥"},"notify":{"enabled":false}}');
    final r = AppStore(tmp);
    await r.load();
    expect(r.characters.single.name, '모리');
    expect(r.characters.single.notify.enabled, isFalse);
    tmp.deleteSync(recursive: true);
  });

  test('배경 사진을 바꾸면 예전 파일은 지워지고, 위치값은 저장된다', () async {
    final tmp = Directory.systemTemp.createTempSync('dayroom');
    final s = AppStore(tmp);
    final a = File('${tmp.path}/a.jpg')..writeAsStringSync('a');
    final b = File('${tmp.path}/b.jpg')..writeAsStringSync('b');
    await s.upsertDday(Dday(id: 'd1', title: 't', date: DateTime(2020), photoPath: a.path, photoFocusY: -0.4));
    await s.upsertDday(Dday(id: 'd1', title: 't', date: DateTime(2020), photoPath: b.path, photoFocusY: 0.3));
    expect(a.existsSync(), isFalse);
    final r = AppStore(tmp);
    await r.load();
    expect(r.ddays.single.photoPath, b.path);
    expect(r.ddays.single.photoFocusY, 0.3);
    await r.deleteDday('d1');
    expect(b.existsSync(), isFalse);
    tmp.deleteSync(recursive: true);
  });

  test('캐릭터를 지우면 살던 방은 빈 방이 된다', () async {
    final tmp = Directory.systemTemp.createTempSync('dayroom');
    final s = AppStore(tmp);
    final c = await s.createCharacter(name: '하루');
    await s.upsertDday(Dday(id: 'd1', title: '데뷔', date: DateTime(2020, 5, 1), characterId: c.id));
    await s.deleteCharacter(c.id);
    expect(s.ddays.single.characterId, isNull);
    tmp.deleteSync(recursive: true);
  });
}
