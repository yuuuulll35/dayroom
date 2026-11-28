import 'dart:io';
import 'dart:math';

import 'package:dayroom/care.dart';
import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('낮에는 시간당 배 4, 기분 3씩 줄고 밤에는 느리게 준다', () {
    final c = Character(full: 100, fun: 100, careAt: DateTime(2026, 1, 1, 10));
    final day = careAt(c, DateTime(2026, 1, 1, 15));
    expect(day.full, closeTo(80, 0.01));
    expect(day.fun, closeTo(85, 0.01));
    final c2 = Character(full: 100, fun: 100, careAt: DateTime(2026, 1, 1, 1));
    final night = careAt(c2, DateTime(2026, 1, 1, 6));
    expect(night.full, closeTo(100 - 4 * 5 * nightFactor, 0.01));
  });

  test('오래 방치해도 0 아래로 안 내려가고 섭섭해할 뿐이다', () {
    final c = Character(full: 50, fun: 50, careAt: DateTime(2026, 1, 1));
    final s = careAt(c, DateTime(2026, 3, 1));
    expect(s.full, 0);
    expect(s.fun, 0);
    expect(s.word, '섭섭해함');
    expect(careLine(s, Random(1)), isNotNull);
  });

  test('밥과 놀이로 채워지고 100을 넘지 않는다', () async {
    final tmp = Directory.systemTemp.createTempSync('care');
    final s = AppStore(tmp);
    final c = s.characters.first
      ..full = 20
      ..fun = 20
      ..careAt = DateTime(2026, 1, 1, 12);
    final now = DateTime(2026, 1, 1, 12);
    final r1 = await s.feed(c, Random(1), now);
    expect(c.full, closeTo(55, 0.01));
    expect(r1.$1, isNotEmpty);
    await s.play(c, Random(1), now);
    expect(c.fun, closeTo(53, 0.01));
    for (var i = 0; i < 10; i++) {
      await s.feed(c, Random(i), now);
    }
    expect(c.full, lessThanOrEqualTo(100));
    final full = await s.feed(c, Random(0), now);
    expect(full.$1, anyOf(contains('배불러'), contains('빵빵')));
    tmp.deleteSync(recursive: true);
  });

  test('놀아 주기·밥 주기는 바로 전과 같은 걸 연달아 고르지 않는다', () async {
    final tmp = Directory.systemTemp.createTempSync('care');
    final s = AppStore(tmp);
    final c = s.characters.first;
    String? lastToy;
    String? lastFood;
    for (var i = 0; i < 60; i++) {
      final (_, toy) = await s.play(c, Random(i));
      final (_, food) = await s.feed(c, Random(i + 100));
      expect(toy, isNot(lastToy));
      expect(food, isNot(lastFood));
      lastToy = toy;
      lastFood = food;
    }
    tmp.deleteSync(recursive: true);
  });

  test('출석은 하루 한 번, 연속 일수를 센다', () async {
    final tmp = Directory.systemTemp.createTempSync('care');
    final s = AppStore(tmp);
    expect(await s.checkIn(DateTime(2026, 1, 1, 9)), isTrue);
    expect(await s.checkIn(DateTime(2026, 1, 1, 22)), isFalse);
    await s.checkIn(DateTime(2026, 1, 2, 9));
    await s.checkIn(DateTime(2026, 1, 3, 9));
    expect(streakOf(s.attendance, DateTime(2026, 1, 3)), 3);
    expect(streakOf(s.attendance, DateTime(2026, 1, 5)), 0);
    final r = AppStore(tmp);
    await r.load();
    expect(r.attendance.length, 3);
    tmp.deleteSync(recursive: true);
  });

  test('배고프면 대사가 대부분 배고프다는 말이고, 끄면 안 나온다', () {
    final c = Character();
    final hungry = const CareState(10, 90);
    var hits = 0;
    for (var i = 0; i < 200; i++) {
      final l = generateLine(
        character: c,
        settings: NotifySettings(),
        at: DateTime(2026, 1, 1, 12),
        ddays: [],
        todos: [],
        rng: Random(i),
        care: hungry,
      );
      if (l.contains('배고') || l.contains('꼬르륵') || l.contains('먹을')) hits++;
    }
    expect(hits, greaterThan(110));
    final off = NotifySettings(useCare: false);
    for (var i = 0; i < 50; i++) {
      final l = generateLine(
        character: c,
        settings: off,
        at: DateTime(2026, 1, 1, 12),
        ddays: [],
        todos: [],
        rng: Random(i),
        care: hungry,
      );
      expect(l.contains('배고파'), isFalse);
    }
  });

  test('예약 알림은 그때 예상되는 상태를 반영한다 (며칠 뒤엔 배고프다)', () {
    final tmp = Directory.systemTemp.createTempSync('care');
    final s = AppStore(tmp);
    s.characters.first
      ..full = 100
      ..fun = 100
      ..careAt = DateTime(2026, 1, 1, 7)
      ..notify = NotifySettings(
        fixedTimes: [12 * 60],
        randomPerDay: 0,
        useGreeting: false,
        useDday: false,
        useTodo: false,
        useCustom: false,
      );
    final plan = planNotices(s, DateTime(2026, 1, 1, 7));
    expect(plan.first.body, isNot(contains('배고파')));
    expect(plan.last.body, anyOf(contains('섭섭'), contains('보고 싶'), contains('잊은'), contains('언제')));
    tmp.deleteSync(recursive: true);
  });

  test('care meter shows 0..5 hearts', () {
    expect(careHearts(0), 0);
    expect(careHearts(-3), 0);
    expect(careHearts(1), 1);
    expect(careHearts(20), 1);
    expect(careHearts(21), 2);
    expect(careHearts(80), 4);
    expect(careHearts(100), 5);
    expect(careHearts(140), 5);
  });
}
