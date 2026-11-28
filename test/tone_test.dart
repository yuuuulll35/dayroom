import 'dart:math';

import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/persona.dart';
import 'package:dayroom/persona_yo.dart';
import 'package:dayroom/tags.dart';
import 'package:dayroom/weather.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> allLines(Persona p) => [
  for (final l in p.greet.values) ...l,
  ...p.hungry,
  ...p.bored,
  ...p.lonely,
  ...p.happy,
  ...p.fedHungry,
  ...p.fed,
  ...p.full,
  ...p.playBored,
  ...p.played,
  ...p.tired,
  ...p.checkIn,
  ...p.todo,
];

void checkVoice(Persona p, {required bool polite, required bool weather}) {
  expect(p.polite, polite, reason: p.name);
  for (final slot in slotKeys) {
    expect(p.greet[slot], isNotEmpty, reason: '${p.name} $slot');
  }
  for (final l in [p.hungry, p.bored, p.lonely, p.happy, p.fedHungry, p.fed, p.full, p.playBored, p.played, p.tired]) {
    expect(l, isNotEmpty, reason: p.name);
  }
  expect(p.checkIn.length, 3, reason: p.name);
  expect(p.checkIn[0], isNot(contains('{n}')));
  expect(p.checkIn[1], contains('{n}'));
  expect(p.checkIn[2], contains('{n}'));
  expect(p.todo.every((t) => t.contains('{todo}')), isTrue, reason: p.name);
  expect(p.fedHungry.every((t) => t.contains('{food}')), isTrue, reason: p.name);
  expect(p.playBored.every((t) => t.contains('{toy}')), isTrue, reason: p.name);
  if (weather) {
    for (final k in weatherKeys) {
      expect(weatherLinesOf(p, k), hasLength(2), reason: '${p.name} $k');
    }
  }
}

void main() {
  test('존댓말 애니어그램은 반말과 같은 순서와 이름이다', () {
    expect(personasYo.length, personas.length);
    for (var i = 0; i < personas.length; i++) {
      expect(personasYo[i].type, i);
      expect(personasYo[i].name, personas[i].name);
      checkVoice(personasYo[i], polite: true, weather: true);
    }
  });

  test('성격 태그 8개가 반말과 존댓말 모두 채워져 있다', () {
    expect(tagVoices.length, 8);
    expect(tagVoicesYo.length, 8);
    for (var i = 0; i < 8; i++) {
      expect(tagVoices[i].type, tagTypeBase + i + 1);
      expect(tagVoicesYo[i].type, tagVoices[i].type);
      expect(tagVoicesYo[i].name, tagVoices[i].name);
      checkVoice(tagVoices[i], polite: false, weather: true);
      checkVoice(tagVoicesYo[i], polite: true, weather: true);
      final greets = [for (final l in tagVoices[i].greet.values) ...l];
      expect(greets.length, greaterThanOrEqualTo(15), reason: tagVoices[i].name);
    }
  });

  test('존댓말 대사에는 반말 어미가 섞이지 않는다', () {
    final banmalEnd = RegExp(r'(어|야|자|지|해|냐|줘|마|라|다|네)[.!?~…]*$');
    final ok = RegExp(r'(요|다|죠|까|세요|니다|ㅋㅋ|\})[.!?~…]*$');
    final bad = <String>[];
    for (final p in [...personasYo, ...tagVoicesYo]) {
      for (final l in [...allLines(p), for (final w in p.weather!.values) ...w]) {
        for (final part in l.split(RegExp(r'(?<=[.!?])\s+'))) {
          final t = part.trim();
          if (const {'드디어!', '…심심함 감지.'}.contains(t)) continue;
          if (banmalEnd.hasMatch(t) && !ok.hasMatch(t)) bad.add('${p.name}: $l');
        }
      }
    }
    expect(bad, isEmpty);
  });

  test('말투에 맞는 목소리가 나온다', () {
    final rng = Random(1);
    for (var i = 0; i < 200; i++) {
      expect(voice(3, 0, rng).polite, isFalse);
      expect(voice(3, 0, rng, tone: 1).polite, isTrue);
    }
    var yo = 0;
    for (var i = 0; i < 1000; i++) {
      if (voice(3, 0, rng, tone: 2).polite) yo++;
    }
    expect(yo, inInclusiveRange(400, 600));
  });

  test('성격 태그는 40% 정도 섞이고 같은 말투를 따른다', () {
    final rng = Random(7);
    var tag = 0;
    for (var i = 0; i < 2000; i++) {
      final v = voice(5, 0, rng, tone: 1, tag: 2);
      expect(v.polite, isTrue);
      if (v.type == 12) {
        tag++;
      } else {
        expect(v.type, 5);
      }
    }
    expect(tag, inInclusiveRange(700, 900));
    expect(voice(5, 0, rng, tag: 99).type, 5);
  });

  test('말투와 태그가 저장되고 잘못된 값은 버린다', () {
    final c = Character(id: 'x', tone: 2, tag: 8);
    final back = Character.fromJson(c.toJson());
    expect((back.tone, back.tag), (2, 8));
    expect(Character.fromJson({'id': 'x', 'tone': 9, 'tag': 0}).tone, 0);
    expect(Character.fromJson({'id': 'x', 'tag': 9}).tag, 0);
    expect(Character.fromJson({'id': 'x', 'tag': '3'}).tag, 0);
  });

  test('존댓말 캐릭터는 디데이와 할 일도 존댓말로 말한다', () {
    final c = Character(id: 'c', tone: 1, callMe: '선배');
    final rng = Random(3);
    for (var i = 0; i < 300; i++) {
      final l = generateLine(
        character: c,
        settings: NotifySettings(
          useGreeting: false,
          useCare: false,
          useCustom: false,
          useWeather: false,
          useTodo: false,
        ),
        at: DateTime(2026, 11, 28, 9),
        ddays: [Dday(id: 'd', title: '여행', date: DateTime(2026, 12, 20), mode: DdayMode.countdown)],
        todos: const [],
        rng: rng,
      );
      expect(l, endsWith('남았어요'));
      expect(l.startsWith('선배, ') || l.startsWith('여행'), isTrue, reason: l);
    }
  });
}
