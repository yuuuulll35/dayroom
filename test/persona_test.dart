import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:dayroom/care.dart';
import 'package:dayroom/lines.dart';
import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/persona.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/persona_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every persona has every line set filled', () {
    expect(personas.length, 10);
    for (final p in personas) {
      expect(p.type, personas.indexOf(p));
      for (final slot in ['morning', 'lunch', 'afternoon', 'evening', 'night']) {
        expect(p.greet[slot], isNotEmpty, reason: '${p.name} $slot');
      }
      for (final l in [
        p.hungry,
        p.bored,
        p.lonely,
        p.happy,
        p.fedHungry,
        p.fed,
        p.full,
        p.playBored,
        p.played,
        p.tired,
        p.todo,
      ]) {
        expect(l, isNotEmpty, reason: p.name);
      }
      expect(p.checkIn.length, 3);
      expect(p.checkIn[1], contains('{n}'));
      expect(p.checkIn[2], contains('{n}'));
      expect(p.todo.every((t) => t.contains('{todo}')), isTrue, reason: p.name);
    }
  });

  test('quiz has 12 questions and each type appears 4 times', () {
    expect(personaQuiz.length, 12);
    final count = List.filled(10, 0);
    for (final q in personaQuiz) {
      expect(q.options.length, 3);
      expect(q.options.map((o) => o.type).toSet().length, 3);
      for (final o in q.options) {
        count[o.type]++;
      }
    }
    expect(count.sublist(1), everyElement(4));
  });

  test('quiz result picks the most chosen type, ties go to the latest answer', () {
    expect(quizResult([]), 0);
    expect(quizResult([7, 7, 2, 7, 9]), 7);
    expect(quizResult([2, 5]), 5);
    expect(quizResult([5, 2]), 2);
    for (var t = 1; t <= 9; t++) {
      final picks = [for (final q in personaQuiz) (q.options.any((o) => o.type == t) ? t : q.options.first.type)];
      expect(quizResult(picks), t);
    }
  });

  test('wings are the two neighbours and invalid wings are dropped', () {
    expect(wingsOf(0), isEmpty);
    expect(wingsOf(1), [9, 2]);
    expect(wingsOf(4), [3, 5]);
    expect(wingsOf(9), [8, 1]);
    expect(validWing(4, 5), 5);
    expect(validWing(4, 7), 0);
    expect(validWing(0, 1), 0);
    expect(personaLabel(0, 3), '기본');
    expect(personaLabel(4, 0), '4번 · 낭만가');
    expect(personaLabel(4, 5), '4w5 · 낭만가');
    expect(personaLabel(4, 8), '4번 · 낭만가');
    final c = Character(id: 'x', persona: 9, wing: 1);
    final back = Character.fromJson(c.toJson());
    expect((back.persona, back.wing), (9, 1));
    expect(Character.fromJson({'id': 'x', 'persona': 4, 'wing': 7}).wing, 0);
    expect(Character.fromJson({'id': 'x', 'persona': 4}).wing, 0);
    expect(Character.fromJson({'id': 'x', 'wing': 3}).wing, 0);
  });

  test('quiz wing is the stronger neighbour, ties go to the latest', () {
    expect(quizWing([4, 4, 5, 3, 5], 4), 5);
    expect(quizWing([4, 3, 4, 3, 5], 4), 3);
    expect(quizWing([4, 5, 3], 4), 3);
    expect(quizWing([4, 3, 5], 4), 5);
    expect(quizWing([4, 4, 7], 4), 0);
    expect(quizWing([1, 9, 2, 9], 1), 9);
    expect(quizWing([1, 2], 0), 0);
  });

  test('wing voice is mixed in about 30% of the time', () {
    final rng = Random(11);
    var wingHits = 0;
    for (var i = 0; i < 5000; i++) {
      final v = voice(4, 5, rng);
      expect(v.type, anyOf(4, 5));
      if (v.type == 5) wingHits++;
    }
    expect(wingHits / 5000, closeTo(0.3, 0.03));
    for (var i = 0; i < 200; i++) {
      expect(voice(4, 0, rng).type, 4);
      expect(voice(4, 8, rng).type, 4);
      expect(voice(0, 1, rng).type, 0);
    }
  });

  test('notifications from a winged character use both voices', () {
    final c = Character(id: 'c', persona: 4, wing: 5);
    final main = personas[4].greet.values.expand((g) => g).toSet();
    final wing = personas[5].greet.values.expand((g) => g).toSet();
    final seen = <int>{};
    for (var i = 0; i < 300; i++) {
      final l = generateLine(
        character: c,
        settings: NotifySettings(useDday: false, useCustom: false, useCare: false, useTodo: false),
        at: DateTime(2026, 11, 28, 8 + i % 14),
        ddays: const [],
        todos: const [],
        rng: Random(i),
      );
      if (main.contains(l)) {
        seen.add(4);
      } else if (wing.contains(l)) {
        seen.add(5);
      } else {
        fail('unexpected line: $l');
      }
    }
    expect(seen, {4, 5});
  });
  test('persona is saved, loaded and sanitized', () {
    final c = Character(id: 'x', persona: 7);
    expect(Character.fromJson(c.toJson()).persona, 7);
    expect(Character.fromJson({'id': 'x'}).persona, 0);
    expect(Character.fromJson({'id': 'x', 'persona': 42}).persona, 9);
    expect(Character.fromJson({'id': 'x', 'persona': -3}).persona, 0);
    expect(Character.fromJson({'id': 'x', 'persona': '3'}).persona, 0);
    expect(personaOf(99).type, 9);
  });

  test('care reactions follow the persona and leave no placeholders', () {
    final rng = Random(4);
    const hungry = CareState(10, 50);
    const bored = CareState(50, 10);
    const stuffed = CareState(95, 95);
    for (final p in personas) {
      for (var i = 0; i < 30; i++) {
        final lines = [
          feedReaction(hungry, '🍓', rng, p),
          feedReaction(stuffed, '🍓', rng, p),
          playReaction(bored, '🎈', rng, p),
          playReaction(stuffed, '🎈', rng, p),
          careLine(hungry, rng, p)!,
          careLine(bored, rng, p)!,
          careLine(const CareState(10, 10), rng, p)!,
          checkInLine(1, p),
          checkInLine(12, p),
          checkInLine(40, p),
        ];
        for (final l in lines) {
          expect(l, isNot(contains('{')), reason: '${p.name}: $l');
        }
        expect(p.fedHungry.map((t) => fill(t, food: '🍓')), contains(lines[0]));
        expect(p.lonely, contains(lines[6]));
      }
      expect(checkInLine(12, p), contains('12'));
    }
  });

  test('notification lines use the persona greeting and todo voice', () {
    final todos = [Todo(id: 't', text: '앨범 예약')];
    for (final p in personas) {
      final c = Character(id: 'c', persona: p.type);
      final allowed = {for (final g in p.greet.values) ...g, for (final t in p.todo) fill(t, todo: '앨범 예약')};
      for (var i = 0; i < 200; i++) {
        final l = generateLine(
          character: c,
          settings: NotifySettings(useDday: false, useCustom: false, useCare: false),
          at: DateTime(2026, 11, 28, 8 + i % 14),
          ddays: const [],
          todos: todos,
          rng: Random(i),
        );
        expect(allowed, contains(l), reason: '${p.name}: $l');
      }
    }
  });

  test('personas sound different from each other', () {
    expect(personas.map((p) => p.greet['morning']!.first).toSet().length, personas.length);
    expect(personas.map((p) => p.fedHungry.first).toSet().length, personas.length);
  });

  testWidgets('quiz walks through to a result and returns the type', (tester) async {
    (int, int)? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Builder(
          builder: (context) =>
              TextButton(onPressed: () async => result = await openPersonaQuiz(context, '모리'), child: const Text('go')),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 12'), findsOneWidget);
    expect(find.text('모리라면'), findsOneWidget);
    for (final q in personaQuiz) {
      final o =
          q.options.where((o) => o.type == 7).firstOrNull ??
          q.options.where((o) => o.type == 8).firstOrNull ??
          q.options.first;
      await tester.tap(find.text(o.text));
      await tester.pumpAndSettle();
    }
    expect(find.text('7w8 · 열정가'), findsOneWidget);
    expect(find.text(wingNote(8)), findsOneWidget);
    await tester.tap(find.text('이 성격으로 정하기'));
    await tester.pumpAndSettle();
    expect(result, (7, 8));
  });

  testWidgets('quiz back goes to the previous question, not out', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: const PersonaQuizPage(name: '하루'),
      ),
    );
    await tester.tap(find.text(personaQuiz[0].options.first.text));
    await tester.pumpAndSettle();
    expect(find.text('2 / 12'), findsOneWidget);
    await tester.tap(find.text('이전 문항'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 12'), findsOneWidget);
    expect(find.text('하루라면'), findsOneWidget);
  });

  testWidgets('persona picker returns the tapped type', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('persona');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final store = AppStore(tmp)..characters = [Character(id: 'c1', name: '모리')];
    final picked = Completer<int?>();
    await tester.pumpWidget(
      AppScope(
        store: store,
        notices: null,
        child: MaterialApp(
          theme: appTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked.complete(await showPersonaPicker(context, 0)),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('도전자'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('도전자'));
    await tester.pumpAndSettle();
    expect(await picked.future, 8);
  });
}
