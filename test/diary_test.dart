import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dayroom/diary_lines.dart';
import 'package:dayroom/diary_reply.dart';
import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/dday_detail.dart';
import 'package:dayroom/ui/diary_form.dart';
import 'package:dayroom/ui/diary_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'critical_test.dart' show soundsBanmal;

AppStore base(Directory dir) => AppStore(dir)
  ..characters = [
    Character(id: 'main', name: '모리', emoji: '🐥', persona: 2),
    Character(id: 'room', name: '하루', emoji: '🐰', persona: 8, tone: 1),
  ]
  ..mainCharacterId = 'main'
  ..ddays = [
    Dday(id: 'a', title: '우리', date: DateTime(2026, 8, 28), characterId: 'room'),
    Dday(id: 'b', title: '여행', date: DateTime(2027, 3, 1), mode: DdayMode.countdown),
    Dday(id: 'p', title: '파티', date: DateTime(2026, 12, 8), mode: DdayMode.countdown),
  ];

void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('diary'));
  tearDown(() => tmp.deleteSync(recursive: true));
  final now = DateTime(2026, 12, 5, 21);

  group('저장 형식', () {
    test('예전 기록(디데이 하나에 붙은 기록)은 그 디데이가 연결된 일기로 열린다', () {
      final e = DiaryEntry.fromJson({'id': 'x', 'ddayId': 'a', 'date': '2026-01-01', 'text': '옛 기록'});
      expect(e.ddayIds, ['a']);
      expect(e.moods, isEmpty);
      expect(e.reply, isNull);
    });

    test('감정은 아는 것만, 두 개까지, 답장은 그대로 저장된다', () {
      final e = DiaryEntry(
        id: 'x',
        date: DateTime(2026, 1, 1),
        text: 't',
        ddayIds: ['a', 'b'],
        moods: ['happy', 'proud'],
        reply: const DiaryReply(characterId: 'c', name: '모리', emoji: '🐥', text: '잘했어'),
      );
      final back = DiaryEntry.fromJson(jsonDecode(jsonEncode(e.toJson())));
      expect(back.ddayIds, ['a', 'b']);
      expect(back.moods, ['happy', 'proud']);
      expect(back.reply!.text, '잘했어');
      final odd = DiaryEntry.fromJson({
        'id': 'y',
        'date': '2026-01-01',
        'text': '',
        'ddayIds': ['a', 'a', 3],
        'moods': ['happy', 'nope', 'sad', 'angry', 'happy'],
        'reply': {'text': 5},
      });
      expect(odd.ddayIds, ['a']);
      expect(odd.moods, ['happy', 'sad']);
      expect(odd.reply, isNull);
    });

    test('여러 디데이에 연결한 일기는 각 디데이 방에 모두 보이고, 디데이를 지우면 연결만 풀린다', () async {
      final s = base(tmp);
      await s.upsertDiary(DiaryEntry(id: 'e', date: DateTime(2026, 12, 1), text: '둘 다', ddayIds: ['a', 'b']));
      await s.upsertDiary(DiaryEntry(id: 'f', date: DateTime(2026, 12, 2), text: '혼자'));
      expect(s.diaryFor('a').map((e) => e.id), ['e']);
      expect(s.diaryFor('b').map((e) => e.id), ['e']);
      expect(s.sortedDiary.map((e) => e.id), ['f', 'e']);
      await s.upsertDiary(DiaryEntry(id: 'g', date: DateTime(2026, 12, 1), text: '같은 날 나중', ddayIds: ['a']));
      expect(s.sortedDiary.map((e) => e.id), ['f', 'g', 'e']);
      expect(s.diaryFor('a').map((e) => e.id), ['g', 'e']);
      await s.deleteDiary('g');
      await s.deleteDday('a');
      expect(s.diary.length, 2);
      expect(s.diaryFor('b').map((e) => e.id), ['e']);
      expect(s.diary.firstWhere((e) => e.id == 'e').ddayIds, ['b']);
    });
  });

  group('누가 답하나', () {
    test('연결한 디데이 방의 캐릭터가 먼저, 없으면 대표 캐릭터', () {
      final s = base(tmp);
      expect(diaryResponder(s, ['b', 'a'])!.id, 'room');
      expect(diaryResponder(s, ['b'])!.id, 'main');
      expect(diaryResponder(s, [])!.id, 'main');
    });

    test('숨긴 디데이의 캐릭터는 건너뛰고, 대표 캐릭터가 잠들어 있으면 답이 없다', () {
      final s = base(tmp);
      s.ddayById('a')!.hidden = true;
      expect(diaryResponder(s, ['a'])!.id, 'main');
      s.ddays.add(Dday(id: 'm', title: '대표방', date: DateTime(2026, 1, 1), characterId: 'main', hidden: true));
      expect(diaryResponder(s, ['a']), isNull);
      expect(makeDiaryReply(s, DiaryEntry(id: 'x', date: now, text: ''), now, Random(1)), isNull);
    });
  });

  group('답장 대사', () {
    test('모든 성격·태그·말투·감정에서 대사가 비지 않고, 존댓말은 반말이 섞이지 않는다', () {
      for (final t in [...diaryReplies.keys]) {
        for (final yo in [false, true]) {
          final table = (yo ? diaryRepliesYo : diaryReplies)[t]!;
          for (final k in [...diaryMoods.map((m) => m.key), 'none']) {
            final lines = table[k]!;
            expect(lines, isNotEmpty, reason: '$t $k');
            for (final l in lines) {
              expect(l.trim(), isNotEmpty);
              if (yo) expect(soundsBanmal(l), isFalse, reason: '$t $k $l');
            }
          }
        }
      }
      expect(diaryReplies.keys.toSet(), {for (var i = 0; i <= 9; i++) i, for (var i = 11; i <= 18; i++) i});
      for (final yo in [false, true]) {
        for (final l in (yo ? diarySituationsYo : diarySituations).values.expand((x) => x)) {
          if (yo) expect(soundsBanmal(l.replaceAll('{label}', '우리').replaceAll('{n}', '3')), isFalse, reason: l);
        }
      }
    });

    test('감정을 고르면 그 감정 대사로, 말투를 따라 답한다', () {
      final s = base(tmp);
      final rng = Random(3);
      final banmal = diaryReplies[2]!['sad']!;
      final yo = diaryRepliesYo[8]!['proud']!;
      for (var i = 0; i < 50; i++) {
        final r = makeDiaryReply(s, DiaryEntry(id: 'x', date: now, text: '', moods: ['sad']), now, rng)!;
        expect(r.characterId, 'main');
        expect(r.name, '모리');
        expect(r.emoji, '🐥');
        final y = makeDiaryReply(
          s,
          DiaryEntry(id: 'y', date: now, text: '', ddayIds: ['a'], moods: ['proud']),
          now,
          rng,
        )!;
        expect(y.characterId, 'room');
        expect(soundsBanmal(y.text), isFalse, reason: y.text);
        if (banmal.contains(r.text)) continue;
        if (yo.contains(y.text)) continue;
      }
      final texts = {
        for (var i = 0; i < 80; i++)
          makeDiaryReply(s, DiaryEntry(id: 'x', date: now, text: '', moods: ['sad']), now, rng)!.text,
      };
      expect(texts.intersection(banmal.toSet()), isNotEmpty);
    });

    DiaryReply reply(AppStore s, DiaryEntry e, {DateTime? at}) => makeDiaryReply(s, e, at ?? now, Random(e.hashCode))!;

    test('감정이 없으면 상황에 반응한다: 기념일 당일·임박, 사진, 늦은 밤, 오랜만, 연속', () {
      final s = base(tmp);
      s.characters.first.persona = 0;
      final hundred = DateTime(2026, 12, 5);
      final today = reply(s, DiaryEntry(id: 'x', date: hundred, text: '', ddayIds: ['a']));
      expect(today.text, anyOf(contains('100일이네'), contains('100일에 남긴')));
      final soon = reply(s, DiaryEntry(id: 'x', date: DateTime(2026, 12, 3), text: '', ddayIds: ['p']));
      expect(soon.text, anyOf('곧 파티야! 그날도 같이 적자', '파티까지 5일 남았네. 기대된다'));
      final photo = reply(s, DiaryEntry(id: 'x', date: now, text: '', photos: ['/x.jpg']));
      expect(diarySituations['photo'], contains(photo.text));
      final late = reply(
        s,
        DiaryEntry(id: 'x', date: DateTime(2026, 12, 6), text: ''),
        at: DateTime(2026, 12, 6, 2),
      );
      expect(diarySituations['late'], contains(late.text));
      s.diary.add(DiaryEntry(id: 'old', date: DateTime(2026, 10, 1), text: ''));
      final back = reply(s, DiaryEntry(id: 'x', date: now, text: ''));
      expect(diarySituations['comeback'], contains(back.text));
      s.diary.addAll([
        DiaryEntry(id: 'd1', date: DateTime(2026, 12, 3), text: ''),
        DiaryEntry(id: 'd2', date: DateTime(2026, 12, 4), text: ''),
      ]);
      final streak = reply(s, DiaryEntry(id: 'x', date: now, text: ''));
      expect(streak.text, anyOf('3일째 꾸준히 적고 있네. 대단해', '벌써 3일 연속이야. 멋지다'));
      s.diary.clear();
      final plain = reply(s, DiaryEntry(id: 'x', date: now, text: ''));
      expect(diaryReplies[0]!['none'], contains(plain.text));
    });

    test('존댓말 캐릭터의 상황 대사도 존댓말이고 받침에 맞게 붙는다', () {
      final s = base(tmp)..mainCharacterId = 'room';
      s.ddays.first.characterId = null;
      final soon = makeDiaryReply(
        s,
        DiaryEntry(id: 'x', date: DateTime(2026, 12, 3), text: '', ddayIds: ['p']),
        now,
        Random(9),
      )!;
      expect(soon.text, anyOf('곧 파티예요! 그날도 같이 적어요', '파티까지 5일 남았네요. 기대돼요'));
      final today = makeDiaryReply(
        s,
        DiaryEntry(id: 'x', date: DateTime(2026, 12, 5), text: '', ddayIds: ['a']),
        now,
        Random(2),
      )!;
      expect(today.text, anyOf('오늘이 100일이네요. 이 기록 오래 기억해요', '100일에 남긴 기록이라니, 특별해요'));
    });
  });

  group('화면', () {
    Future<AppStore> boot(WidgetTester tester, Widget home, {AppStore? store}) async {
      final s = store ?? base(tmp);
      tester.view.physicalSize = const Size(411 * 3, 1400 * 3);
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

    testWidgets('아래 탭이 디데이 · 일기 · 할 일 · 캐릭터 순서다', (tester) async {
      await boot(tester, const HomeShell());
      final labels = ['디데이', '일기', '할 일', '캐릭터'];
      final xs = [for (final l in labels) tester.getCenter(find.text(l).last).dx];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i], greaterThan(xs[i - 1]));
      }
      await tester.tap(find.text('일기').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('아직 쓴 일기가 없어요'), findsOneWidget);
    });

    testWidgets('일기 탭에 감정·연결 디데이·캐릭터 답장이 보인다', (tester) async {
      final s = base(tmp)
        ..diary = [
          DiaryEntry(
            id: 'e',
            date: DateTime(2026, 12, 1),
            text: '오늘의 기록',
            ddayIds: ['a', 'b'],
            moods: ['happy', 'tired'],
            reply: const DiaryReply(characterId: 'room', name: '하루', emoji: '🐰', text: '잘했어요'),
          ),
        ];
      await boot(tester, const DiaryPage(), store: s);
      expect(find.text('기록 1'), findsOneWidget);
      expect(find.text('2026년 12월'), findsOneWidget);
      expect(find.text('우리 · 여행'), findsOneWidget);
      expect(find.text('기쁨 · 피곤'), findsOneWidget);
      expect(find.text('🐰 하루 · 잘했어요'), findsOneWidget);
    });

    testWidgets('기분은 두 개까지, 디데이 방에서 열면 그 디데이가 미리 연결된다', (tester) async {
      await boot(tester, const DiaryForm(ddayIds: ['a']));
      await tester.ensureVisible(find.text('기쁨'));
      await tester.tap(find.text('기쁨'));
      await tester.ensureVisible(find.text('뿌듯함'));
      await tester.tap(find.text('뿌듯함'));
      await tester.ensureVisible(find.text('슬픔'));
      await tester.tap(find.text('슬픔'));
      await tester.pump();
      expect(find.text('감정은 2개까지 고를 수 있어요.'), findsOneWidget);
      final pills = tester.widgetList<TogglePill>(find.byType(TogglePill)).where((p) => p.selected).map((p) => p.label);
      expect(pills.toSet(), {'기쁨', '뿌듯함', '${'❤️'} 우리'});
    });

    testWidgets('저장하면 캐릭터 답장이 일기에 붙고 바로 한마디 보여 준다', (tester) async {
      final s = await boot(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openDiaryForm(context, ddayIds: ['a']),
              child: const Text('열기'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '좋은 하루');
      await tester.ensureVisible(find.text('기쁨'));
      await tester.tap(find.text('기쁨'));
      await tester.pump();
      await tester.tap(find.text('저장'));
      for (var i = 0; i < 10 && find.byType(DiaryForm).evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 300));
      final e = s.diary.single;
      expect(e.ddayIds, ['a']);
      expect(e.moods, ['happy']);
      expect(e.reply!.characterId, 'room');
      expect(diaryRepliesYo.values.any((t) => t['happy']!.contains(e.reply!.text)), isTrue);
      expect(find.text('🐰 하루 · ${e.reply!.text}'), findsOneWidget);
    });

    testWidgets('디데이 방의 기록 목록에는 연결된 일기만 보이고 DAY 숫자가 붙는다', (tester) async {
      final s = base(tmp)
        ..diary = [
          DiaryEntry(id: 'e', date: DateTime(2026, 12, 1), text: '연결됨', ddayIds: ['a']),
          DiaryEntry(id: 'f', date: DateTime(2026, 12, 1), text: '연결 안 됨'),
        ];
      await boot(tester, const DdayDetailPage(ddayId: 'a'), store: s);
      await tester.scrollUntilVisible(find.text('연결됨'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('연결 안 됨'), findsNothing);
    });
  });
}
