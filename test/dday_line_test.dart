import 'dart:math';

import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> lines(List<Dday> ddays, DateTime at) {
  final rng = Random(1);
  final c = Character(id: 'c');
  final s = NotifySettings(useGreeting: false, useCare: false, useCustom: false, useWeather: false, useTodo: false);
  return [
    for (var i = 0; i < 200; i++)
      generateLine(character: c, settings: s, at: at, ddays: ddays, todos: const [], rng: rng),
  ];
}

bool aboutDday(String l, String title) => l.contains(title);

void main() {
  final now = DateTime(2026, 11, 28, 10);

  test('평범한 날에는 디데이 얘기를 하지 않는다', () {
    final ddays = [
      Dday(id: 'a', title: '우리', date: DateTime(2026, 9, 1)),
      Dday(id: 'b', title: '여행', date: DateTime(2027, 1, 20), mode: DdayMode.countdown),
      Dday(id: 'c', title: '시험', date: DateTime(2026, 10, 1), mode: DdayMode.countdown),
    ];
    final out = lines(ddays, now);
    expect(out.where((l) => aboutDday(l, '우리') || aboutDday(l, '여행') || aboutDday(l, '시험')), isEmpty);
  });

  test('기념일 당일·전날·일주일 안에는 말한다', () {
    final hundred = DateTime(2026, 8, 21);
    expect(lines([Dday(id: 'a', title: '우리', date: hundred)], now), contains('오늘 우리 100일이야! 축하해'));
    expect(lines([Dday(id: 'a', title: '우리', date: DateTime(2026, 8, 22))], now), contains('내일이 우리 100일이야!'));
    expect(lines([Dday(id: 'a', title: '우리', date: DateTime(2026, 8, 26))], now), contains('우리 100일까지 5일 남았어!'));
    expect(lines([Dday(id: 'a', title: '우리', date: DateTime(2025, 11, 28))], now), contains('오늘 우리 1주년이야! 축하해'));
  });

  test('카운트다운은 일주일 안에 들어오면 말한다', () {
    final d = Dday(id: 'b', title: '여행', date: DateTime(2026, 12, 3), mode: DdayMode.countdown);
    expect(lines([d], now), contains('여행까지 5일 남았어!'));
    expect(lines([d], DateTime(2026, 12, 2, 9)), contains('내일이 여행이야!'));
    expect(lines([d], DateTime(2026, 12, 3, 9)), contains('오늘이 바로 여행이야!'));
    expect(lines([d], DateTime(2026, 11, 25, 9)).where((l) => l.contains('여행')), isEmpty);
    expect(lines([d], DateTime(2026, 12, 4, 9)).where((l) => l.contains('여행')), isEmpty);
  });

  test('여러 디데이 중 중요한 것만 골라 말한다', () {
    final ddays = [
      for (var i = 0; i < 20; i++) Dday(id: 'x$i', title: '보통$i', date: DateTime(2026, 9, 1 + i)),
      Dday(id: 'a', title: '우리', date: DateTime(2026, 8, 21)),
    ];
    final out = lines(ddays, now);
    expect(out.where((l) => l.contains('보통')), isEmpty);
    expect(out.where((l) => l.contains('우리 100일')).length, greaterThan(50));
  });
}
