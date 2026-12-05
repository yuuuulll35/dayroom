import 'dart:io';
import 'dart:math';

import 'package:dayroom/dday_math.dart';
import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/store.dart';
import 'package:flutter_test/flutter_test.dart';

AppStore bigStore(Directory dir, {int ddays = 300, int diary = 3000, int todos = 1000, int chars = 30}) {
  final s = AppStore(dir);
  final rng = Random(42);
  s.characters = [
    for (var i = 0; i < chars; i++)
      Character(
        id: 'c$i',
        name: '캐릭터$i',
        callMe: i.isEven ? '자기' : '',
        customLines: [for (var k = 0; k < 20; k++) '대사 $i-$k'],
        notify: NotifySettings(fixedTimes: [480, 720, 1380], randomPerDay: 5),
      ),
  ];
  s.ddays = [
    for (var i = 0; i < ddays; i++)
      Dday(
        id: 'd$i',
        title: '디데이 $i',
        date: DateTime(1990 + rng.nextInt(40), 1 + rng.nextInt(12), 1 + rng.nextInt(28)),
        mode: i % 3 == 0 ? DdayMode.countdown : DdayMode.since,
        characterId: 'c${i % chars}',
        photoPath: i.isEven ? '/nope/$i.jpg' : null,
      ),
  ];
  s.diary = [
    for (var i = 0; i < diary; i++)
      DiaryEntry(id: 'e$i', ddayIds: ['d${i % ddays}'], date: DateTime(2026, 1, 1 + i % 300), text: '기록 ' * 40),
  ];
  s.todos = [for (var i = 0; i < todos; i++) Todo(id: 't$i', text: '할 일 $i', done: i.isOdd)];
  return s;
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('dayroom_stress'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('대량 데이터 저장/불러오기 시간과 무결성', () async {
    final s = bigStore(tmp);
    final sw = Stopwatch()..start();
    await s.save();
    final saveMs = sw.elapsedMilliseconds;
    sw.reset();
    final r = AppStore(tmp);
    await r.load();
    final loadMs = sw.elapsedMilliseconds;
    final size = File('${tmp.path}/dayroom.json').lengthSync();
    // ignore: avoid_print
    print('save ${saveMs}ms, load ${loadMs}ms, file ${(size / 1024).round()}KB');
    expect(r.ddays.length, 300);
    expect(r.diary.length, 3000);
    expect(r.todos.length, 1000);
    expect(r.characters.length, 30);
    expect(saveMs, lessThan(1500));
    expect(loadMs, lessThan(1500));
  });

  test('알림 예약은 한도(200) 안이고 id가 겹치지 않으며 빨리 계산된다', () {
    final s = bigStore(tmp);
    final sw = Stopwatch()..start();
    final plan = planNotices(s, DateTime(2026, 11, 28, 0, 1));
    // ignore: avoid_print
    print('plan ${plan.length} in ${sw.elapsedMilliseconds}ms');
    expect(plan.length, lessThanOrEqualTo(maxScheduled));
    expect(plan.map((p) => p.id).toSet().length, plan.length);
    expect(plan.every((p) => p.id > 0 && p.id < 0x7FFFFFFF), isTrue);
    expect(sw.elapsedMilliseconds, lessThan(1000));
    for (var i = 1; i < plan.length; i++) {
      expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
    }
  });

  test('저장을 동시에 100번 호출해도 깨지지 않는다', () async {
    final s = bigStore(tmp, ddays: 50, diary: 200, todos: 50, chars: 3);
    await Future.wait([for (var i = 0; i < 100; i++) s.addTodo('동시 $i')]);
    final r = AppStore(tmp);
    await r.load();
    expect(r.todos.length, 150);
  });

  test('깨진 저장 파일이어도 앱이 죽지 않고 빈 상태로 시작한다', () async {
    File('${tmp.path}/dayroom.json').writeAsStringSync('{"ddays": [ {"id": 1, ');
    final r = AppStore(tmp);
    await r.load();
    expect(r.loaded, isTrue);
    expect(r.ddays, isEmpty);
  });

  test('필드가 빠지거나 타입이 이상한 항목은 건너뛰고 나머지는 살린다', () async {
    File('${tmp.path}/dayroom.json').writeAsStringSync(
      '{"ddays":[{"id":"ok","title":"정상","date":"2020-01-01T00:00:00.000"},{"id":"bad","title":null,"date":"이상한날짜"}],'
      '"todos":[{"id":"t","text":"할 일"},{"id":5}],"characters":"oops"}',
    );
    final r = AppStore(tmp);
    await r.load();
    expect(r.ddays.map((d) => d.id), ['ok']);
    expect(r.todos.map((t) => t.id), ['t']);
    expect(r.characters, isNotEmpty);
  });

  test('빠른 기념일 계산이 전체 타임라인 계산과 결과가 같다', () {
    final rng = Random(7);
    for (var i = 0; i < 400; i++) {
      final d = Dday(
        id: '$i',
        title: 't',
        date: DateTime(1990 + rng.nextInt(40), 1 + rng.nextInt(12), 1 + rng.nextInt(28)),
        mode: i % 4 == 0 ? DdayMode.countdown : DdayMode.since,
      );
      final today = DateTime(2026, 1 + rng.nextInt(12), 1 + rng.nextInt(28));
      final slow = timelineOf(
        d,
        today,
        past: 0,
        future: 40,
      ).future.where((m) => m.daysLeft < 15 && m.label != '시작').map((m) => '${m.label}@${m.daysLeft}').toList();
      final fast = milestonesWithin(d, today, 15).map((m) => '${m.label}@${m.daysLeft}').toList();
      expect(fast, slow, reason: '${d.date} / $today');
    }
  });

  group('날짜 극단값', () {
    test('1900년, 2200년, 윤년 2/29 기념일', () {
      final old = Dday(id: 'a', title: 't', date: DateTime(1900, 1, 1));
      final far = Dday(id: 'b', title: 't', date: DateTime(2200, 1, 1), mode: DdayMode.countdown);
      final leap = Dday(id: 'c', title: 't', date: DateTime(2024, 2, 29));
      final today = DateTime(2026, 11, 28);
      expect(ddayLabel(old, today), '${daysBetween(old.date, today) + 1}일');
      expect(ddayLabel(far, today), startsWith('D-'));
      final tl = timelineOf(leap, today);
      expect(tl.future, isNotEmpty);
      final anniv = timelineOf(leap, DateTime(2027, 2, 1)).future.firstWhere((m) => m.label.endsWith('주년'));
      expect(anniv.date, DateTime(2027, 3, 1));
      expect(timelineOf(old, today).future.length, greaterThan(0));
    });

    test('미래 시작일(since)과 지난 countdown', () {
      final future = Dday(id: 'a', title: 't', date: DateTime(2027, 1, 1));
      final past = Dday(id: 'b', title: 't', date: DateTime(2020, 1, 1), mode: DdayMode.countdown);
      final today = DateTime(2026, 11, 28);
      expect(ddayLabel(future, today), 'D-34');
      expect(ddayLabel(past, today), startsWith('D+'));
      expect(timelineOf(past, today).future, isEmpty);
      expect(upcomingMilestones(future, today, count: 1).first.label, '100일');
    });

    test('모든 날짜에 대해 1년치 계산이 예외 없이 돈다', () {
      final d = Dday(id: 'a', title: 't', date: DateTime(2024, 2, 29));
      for (var i = 0; i < 1500; i++) {
        final t = DateTime(2024, 1, 1 + i);
        ddayLabel(d, t);
        timelineOf(d, t);
        upcomingMilestones(d, t);
      }
    });
  });

  group('텍스트 극단값', () {
    test('아주 긴 제목·이모지·빈 이름도 대사 생성이 된다', () {
      final rng = Random(1);
      final c = Character(name: '', callMe: '👍', customLines: ['🎉' * 200]);
      final d = Dday(id: 'a', title: '가' * 500, date: DateTime(2020));
      for (var i = 0; i < 500; i++) {
        final l = generateLine(
          character: c,
          settings: NotifySettings(),
          at: DateTime(2026, 1, 1, i % 24),
          ddays: [d],
          todos: [Todo(id: 't', text: '😀' * 100)],
          rng: rng,
        );
        expect(l, isNotEmpty);
      }
      expect(hasBatchim(''), isFalse);
      expect(withCall('A', 'b'), 'A, b');
    });

    test('랜덤 알림 10번을 10분 창에 넣어도 무한루프 없이 끝난다', () {
      final r = randomMinutes(10, 600, 610, Random(3));
      expect(r.length, lessThanOrEqualTo(10));
      expect(randomMinutes(10, 600, 600, Random(3)), isEmpty);
      expect(randomMinutes(3, 700, 600, Random(3)), isEmpty);
    });

    test('정해진 시간 30개 + 랜덤 10번이어도 하루 30개로 잘린다', () {
      final s = AppStore(tmp);
      s.characters.first.notify = NotifySettings(fixedTimes: [for (var i = 0; i < 40; i++) i * 30], randomPerDay: 10);
      final plan = planNotices(s, DateTime(2026, 1, 1, 0, 0));
      final perDay = <int, int>{};
      for (final p in plan) {
        perDay[p.at.day] = (perDay[p.at.day] ?? 0) + 1;
      }
      expect(perDay.values.every((n) => n <= 30), isTrue);
      expect(plan.map((p) => p.id).toSet().length, plan.length);
    });
  });
}
