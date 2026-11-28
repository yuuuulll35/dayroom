import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dayroom/care.dart';
import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/persona.dart';
import 'package:dayroom/persona_yo.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/tags.dart';
import 'package:dayroom/weather.dart';
import 'package:flutter_test/flutter_test.dart';

final _banmalEnd = RegExp(r'(어|야|자|지|해|냐|줘|마|라|네|군|까)[.!?~…]*$');
final _politeEnd = RegExp(r'(요|다|죠|까|세요|니다|ㅋㅋ)[.!?~…🎉 ]*$');

bool soundsBanmal(String line) {
  for (final part in line.split(RegExp(r'(?<=[.!?])\s+'))) {
    final t = part.trim();
    if (t.isEmpty || const {'드디어!', '…심심함 감지.', '헤헤', '냠냠'}.contains(t)) continue;
    if (RegExp(r"^'.*'$").hasMatch(t)) continue;
    if (_banmalEnd.hasMatch(t) && !_politeEnd.hasMatch(t)) return true;
  }
  return false;
}

Set<String> templates(List<Persona> voices) => {
  for (final p in voices) ...[
    for (final l in p.greet.values) ...l,
    ...p.hungry,
    ...p.bored,
    ...p.lonely,
    ...p.happy,
    ...p.checkIn.where((l) => !l.contains('{')),
    for (final w in (p.weather ?? personaWeather[p.type] ?? const {}).values) ...w,
  ],
};

void main() {
  final banmalOnly = templates([...personas, ...tagVoices]).difference(templates([...personasYo, ...tagVoicesYo]));
  final politeOnly = templates([...personasYo, ...tagVoicesYo]).difference(templates([...personas, ...tagVoices]));

  test('반말 감지기가 제대로 동작한다', () {
    expect(soundsBanmal('밥 먹었어?'), isTrue);
    expect(soundsBanmal('잘 자'), isTrue);
    expect(soundsBanmal('일어났냐.'), isTrue);
    expect(soundsBanmal('밥 먹었어요?'), isFalse);
    expect(soundsBanmal('잘 먹겠습니다'), isFalse);
    expect(banmalOnly.length, greaterThan(500));
    expect(politeOnly.length, greaterThan(500));
  });

  test('모든 성격 × 날개 × 말투 × 태그 × 시간 × 날씨 × 상태 조합에서 대사가 깨지지 않는다', () {
    final rng = Random(11);
    final ddays = [
      Dday(id: 'a', title: '여행', date: DateTime(2026, 12, 20), mode: DdayMode.countdown),
      Dday(id: 'b', title: '우리', date: DateTime(2026, 3, 9)),
      Dday(id: 'c', title: '오늘', date: DateTime(2026, 11, 28), mode: DdayMode.countdown),
    ];
    final todos = [Todo(id: 't', text: '빨래'), Todo(id: 'u', text: '설거지'), Todo(id: 'v', text: '청소')];
    final cares = [
      null,
      const CareState(10, 10),
      const CareState(10, 90),
      const CareState(90, 10),
      const CareState(95, 95),
    ];
    var n = 0;
    final bad = <String>[];
    for (var type = 0; type <= 9; type++) {
      for (final wing in [0, ...wingsOf(type)]) {
        for (var tone = 0; tone < 3; tone++) {
          for (var tag = 0; tag <= 8; tag++) {
            final c = Character(id: 'x', persona: type, wing: wing, tone: tone, tag: tag, callMe: n.isEven ? '선배' : '');
            for (final hour in [3, 7, 12, 15, 19, 23]) {
              for (final w in [null, ...WeatherKind.values]) {
                for (final care in cares) {
                  final l = generateLine(
                    character: c,
                    settings: NotifySettings(),
                    at: DateTime(2026, 11, 28, hour),
                    ddays: ddays,
                    todos: todos,
                    rng: rng,
                    care: care,
                    weather: w,
                  );
                  n++;
                  final core = l.startsWith('선배, ') ? l.substring(4) : l;
                  if (l.trim().isEmpty || l.contains('{') || l.contains('}') || core.startsWith(', ')) {
                    bad.add('빈칸/자리표시 $l');
                  }
                  if (tone == 1 && (soundsBanmal(core) || banmalOnly.contains(core))) bad.add('존댓말인데 반말: $core');
                  if (tone == 0 && politeOnly.contains(core)) bad.add('반말인데 존댓말: $core');
                }
              }
            }
          }
        }
      }
    }
    // ignore: avoid_print
    print('조합 $n개 확인');
    expect(bad.toSet().toList(), isEmpty);
  });

  test('밥·놀이 반응과 출석 인사도 모든 목소리에서 자리표시가 채워진다', () {
    final rng = Random(5);
    for (final p in [...personas, ...personasYo, ...tagVoices, ...tagVoicesYo]) {
      for (final s in [const CareState(10, 10), const CareState(50, 50), const CareState(95, 95)]) {
        for (var i = 0; i < 10; i++) {
          final f = feedReaction(s, '🍙', rng, p);
          final t = playReaction(s, '🧶', rng, p);
          expect(f.contains('{') || t.contains('{'), isFalse, reason: '${p.name} $f $t');
        }
      }
      for (final streak in [0, 1, 2, 29, 30, 365]) {
        final l = checkInLine(streak, p);
        expect(l.contains('{'), isFalse, reason: p.name);
        if (p.polite) expect(soundsBanmal(l), isFalse, reason: '${p.name}: $l');
      }
    }
  });

  test('존댓말 캐릭터의 기념일 알림은 존댓말, 반말은 반말', () {
    final dir = Directory.systemTemp.createTempSync('crit');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final tone in [0, 1, 2]) {
      final s = AppStore(dir)
        ..characters = [Character(id: 'c', tone: tone, notify: NotifySettings(enabled: false))]
        ..ddays = [
          Dday(
            id: 'd',
            title: '시험',
            date: DateTime(2026, 12, 1),
            mode: DdayMode.countdown,
            characterId: 'c',
            milestoneAlert: true,
          ),
          Dday(id: 'e', title: '만난 날', date: DateTime(2026, 3, 13), characterId: 'c', milestoneAlert: true),
        ];
      final bodies = planMilestoneNotices(s, DateTime(2026, 11, 28, 8)).map((p) => p.body).toList();
      expect(bodies, isNotEmpty);
      for (final b in bodies) {
        final core = b.replaceAll(' 🎉', '');
        expect(soundsBanmal(core), tone == 0 ? anything : isFalse, reason: '$tone $b');
        if (tone == 0) expect(core.contains('요'), isFalse, reason: b);
      }
    }
  });

  test('반존대 캐릭터의 알림 계획은 다시 계산해도 같은 대사다', () {
    final dir = Directory.systemTemp.createTempSync('crit');
    addTearDown(() => dir.deleteSync(recursive: true));
    final s = AppStore(
      dir,
    )..characters = [Character(id: 'c', tone: 2, tag: 8, persona: 6, wing: 7, notify: NotifySettings(randomPerDay: 5))];
    final now = DateTime(2026, 11, 28, 0, 1);
    final a = planNotices(s, now).map((p) => p.body).toList();
    final b = planNotices(s, now).map((p) => p.body).toList();
    expect(a, b);
    var yo = 0;
    for (final l in a) {
      if (_politeEnd.hasMatch(l)) yo++;
    }
    expect(yo, inExclusiveRange(0, a.length));
  });

  test('예전 저장 파일(말투·태그 없음)은 반말·태그 없음으로 열린다', () {
    final old = {'id': 'c', 'name': '모리', 'callMe': '자기', 'persona': 4, 'wing': 5};
    final c = Character.fromJson(jsonDecode(jsonEncode(old)));
    expect((c.tone, c.tag, c.callMe), (0, 0, '자기'));
    final rng = Random(2);
    for (var i = 0; i < 200; i++) {
      final l = generateLine(
        character: c,
        settings: NotifySettings(useDday: false, useTodo: false),
        at: DateTime(2026, 11, 28, 9),
        ddays: const [],
        todos: const [],
        rng: rng,
      );
      expect(l.startsWith('자기야'), isFalse, reason: l);
      expect(l.startsWith('자기,') || !l.startsWith('자기'), isTrue, reason: l);
    }
  });

  test('이상한 말투·태그 값은 안전하게 무시된다', () {
    for (final v in [-1, 3, 99, null, '1', 1.5, true]) {
      final c = Character.fromJson({'id': 'x', 'tone': v, 'tag': v});
      expect(c.tone, v == 1 ? 1 : 0);
    }
    final rng = Random(1);
    expect(voice(4, 0, rng, tone: 7, tag: -3).polite, isFalse);
    expect(voice(99, 99, rng, tone: 1, tag: 9).type, 9);
  });
}
