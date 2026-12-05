import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dayroom/diary_lines.dart';
import 'package:dayroom/diary_reply.dart';
import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/persona.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/dday_detail.dart';
import 'package:dayroom/ui/diary_form.dart';
import 'package:dayroom/ui/diary_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'critical_test.dart' show soundsBanmal;

void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('dcheck'));
  tearDown(() => tmp.deleteSync(recursive: true));

  group('치명적 문제', () {
    test('모든 성격·날개·태그·말투·감정 조합에서 답장이 비지 않고 자리표시가 남지 않으며 존댓말이 지켜진다', () {
      final rng = Random(4);
      final now = DateTime(2026, 12, 5, 21);
      var n = 0;
      final bad = <String>[];
      for (var type = 0; type <= 9; type++) {
        for (final wing in [0, ...wingsOf(type)]) {
          for (var tone = 0; tone < 3; tone++) {
            for (var tag = 0; tag <= 8; tag++) {
              final s = AppStore(tmp)
                ..characters = [Character(id: 'c', name: '모리', persona: type, wing: wing, tone: tone, tag: tag)]
                ..mainCharacterId = 'c'
                ..ddays = [
                  Dday(id: 'a', title: '우리', date: DateTime(2026, 8, 28)),
                  Dday(id: 'p', title: '파티', date: DateTime(2026, 12, 8), mode: DdayMode.countdown),
                ];
              for (final moods in [
                <String>[],
                ...diaryMoods.map((m) => [m.key]),
                ['happy', 'sad'],
              ]) {
                for (final links in [
                  <String>[],
                  ['a'],
                  ['p'],
                ]) {
                  final r = makeDiaryReply(
                    s,
                    DiaryEntry(id: 'x', date: DateTime(2026, 12, 5), text: '', moods: moods, ddayIds: links),
                    now,
                    rng,
                  );
                  n++;
                  if (r == null) {
                    bad.add('답 없음 $type/$wing/$tone/$tag');
                    continue;
                  }
                  if (r.text.trim().isEmpty || r.text.contains('{') || r.text.contains('}')) bad.add('깨짐 ${r.text}');
                  if (tone == 1 && soundsBanmal(r.text)) bad.add('존댓말인데 반말 $type/$tag: ${r.text}');
                }
              }
            }
          }
        }
      }
      // ignore: avoid_print
      print('답장 조합 $n개 확인');
      expect(bad.toSet().toList(), isEmpty);
    });

    test('지워진 디데이에 연결된 예전 기록은 불러올 때 연결이 정리된다', () async {
      File('${tmp.path}/dayroom.json').writeAsStringSync(
        jsonEncode({
          'ddays': [
            {'id': 'a', 'title': '우리', 'date': '2026-01-01T00:00:00.000'},
          ],
          'diary': [
            {'id': 'e', 'ddayId': 'gone', 'date': '2026-02-01T00:00:00.000', 'text': '옛 기록'},
            {
              'id': 'f',
              'ddayIds': ['a', 'gone'],
              'date': '2026-02-02T00:00:00.000',
              'text': '둘',
            },
          ],
        }),
      );
      final s = AppStore(tmp);
      await s.load();
      expect(s.diary.length, 2);
      expect(s.diary.firstWhere((e) => e.id == 'e').ddayIds, isEmpty);
      expect(s.diary.firstWhere((e) => e.id == 'f').ddayIds, ['a']);
    });

    test('캐릭터가 하나도 없으면 답장 없이 저장된다', () {
      final s = AppStore(tmp)..characters = [];
      expect(
        makeDiaryReply(
          s,
          DiaryEntry(id: 'x', date: DateTime(2026), text: '', moods: ['sad']),
          DateTime(2026),
          Random(1),
        ),
        isNull,
      );
    });

    test('대표 캐릭터가 지워졌으면 남은 첫 캐릭터가 답한다', () {
      final s = AppStore(tmp)
        ..characters = [Character(id: 'b', name: '둘째')]
        ..mainCharacterId = 'gone';
      expect(diaryResponder(s, [])!.id, 'b');
    });

    test('답장은 저장 당시 이름과 이모지를 남겨서, 캐릭터를 지워도 그대로 보인다', () async {
      final s = AppStore(tmp)
        ..characters = [Character(id: 'c', name: '모리', emoji: '🐥'), Character(id: 'd', name: '둘')]
        ..mainCharacterId = 'c';
      final e = DiaryEntry(id: 'x', date: DateTime(2026, 12, 1), text: 't', moods: ['happy']);
      e.reply = makeDiaryReply(s, e, DateTime(2026, 12, 1), Random(1));
      await s.upsertDiary(e);
      await s.deleteCharacter('c');
      final back = AppStore(tmp);
      await back.load();
      expect(back.diary.single.reply!.name, '모리');
      expect(back.diary.single.reply!.emoji, '🐥');
    });
  });

  group('유효성', () {
    test('저장 파일의 이상한 값: 날짜 없음, 답장 이름·이모지 이상, 지나치게 긴 답장', () {
      final e = DiaryEntry.fromJson({
        'id': 'x',
        'text': 'a',
        'reply': {'characterId': 'c', 'name': '', 'emoji': 'ㅋ', 'text': '가' * 500},
      });
      expect(e.reply!.name, '캐릭터');
      expect(e.reply!.emoji, '🐥');
      expect(e.reply!.text.length, lessThanOrEqualTo(160));
      expect(() => DiaryEntry.fromJson({'text': 'a'}), throwsFormatException);
    });

    Future<AppStore> pump(WidgetTester tester, Widget home, {AppStore? store}) async {
      final s = store ?? (AppStore(tmp)..ddays = [Dday(id: 'a', title: '우리', date: DateTime(2026, 1, 1))]);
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

    TextButton saveButton(WidgetTester tester) =>
        tester.widget<TextButton>(find.ancestor(of: find.text('저장'), matching: find.byType(TextButton)));

    testWidgets('글 없이 기분만 골라도 저장할 수 있다', (tester) async {
      await pump(tester, const DiaryForm());
      expect(saveButton(tester).onPressed, isNull);
      await tester.ensureVisible(find.text('평온'));
      await tester.tap(find.text('평온'));
      await tester.pump();
      expect(saveButton(tester).onPressed, isNotNull);
      await tester.ensureVisible(find.text('평온'));
      await tester.tap(find.text('평온'));
      await tester.pump();
      expect(saveButton(tester).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('기분·연결만 바꾸고 나가려 하면 작성 중이라고 묻는다', (tester) async {
      await pump(
        tester,
        Builder(
          builder: (c) => Scaffold(
            body: TextButton(onPressed: () => openDiaryForm(c), child: const Text('열기')),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('❤️ 우리'));
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('작성 중인 내용이 있어요'), findsOneWidget);
    });

    testWidgets('일기를 고칠 때 기분을 안 바꾸면 답장이 그대로, 바꾸면 새로 달린다', (tester) async {
      final s = AppStore(tmp)
        ..characters = [Character(id: 'c', name: '모리')]
        ..mainCharacterId = 'c'
        ..diary = [
          DiaryEntry(
            id: 'e',
            date: DateTime(2026, 12, 1),
            text: '원래',
            moods: ['happy'],
            reply: const DiaryReply(characterId: 'c', name: '모리', emoji: '🐥', text: '원래 답장'),
          ),
        ];
      await pump(tester, DiaryForm(editing: s.diary.single), store: s);
      await tester.enterText(find.byType(TextField), '고친 글');
      await tester.tap(find.text('저장'));
      await tester.pump();
      expect(s.diary.single.text, '고친 글');
      expect(s.diary.single.reply!.text, '원래 답장');
      await pump(
        tester,
        DiaryForm(key: const ValueKey('again'), editing: s.diary.single),
        store: s,
      );
      await tester.ensureVisible(find.text('슬픔'));
      await tester.tap(find.text('슬픔'));
      await tester.tap(find.text('저장'));
      await tester.pump();
      expect(s.diary.single.moods, ['happy', 'sad']);
      expect(s.diary.single.reply!.text, isNot('원래 답장'));
    });
  });

  group('부하', () {
    AppStore big(int n) {
      final rng = Random(7);
      return AppStore(tmp)
        ..characters = [Character(id: 'c', name: '모리')]
        ..mainCharacterId = 'c'
        ..ddays = [
          for (var i = 0; i < 50; i++) Dday(id: 'd$i', title: '디데이 $i', date: DateTime(2020 + i % 7, 1 + i % 12, 1)),
        ]
        ..diary = [
          for (var i = 0; i < n; i++)
            DiaryEntry(
              id: 'e$i',
              date: DateTime(2020, 1, 1 + rng.nextInt(2500)),
              text: '기록 ' * 50,
              ddayIds: [for (var k = 0; k < rng.nextInt(4); k++) 'd${rng.nextInt(50)}'],
              moods: rng.nextBool() ? [diaryMoods[rng.nextInt(10)].key] : [],
              reply: const DiaryReply(characterId: 'c', name: '모리', emoji: '🐥', text: '오늘 얘기 들려줘서 고마워'),
            ),
        ];
    }

    test('일기 3,000개 저장·불러오기와 정렬이 빠르고 내용이 그대로다', () async {
      final s = big(3000);
      final sw = Stopwatch()..start();
      await s.save();
      final back = AppStore(tmp);
      await back.load();
      final io = sw.elapsedMilliseconds;
      sw.reset();
      for (var i = 0; i < 20; i++) {
        back.sortedDiary;
        back.diaryFor('d${i % 50}');
      }
      final sort = sw.elapsedMilliseconds;
      // ignore: avoid_print
      print('저장·불러오기 ${io}ms, 정렬 20번 ${sort}ms');
      expect(back.diary.length, 3000);
      expect(
        jsonEncode(back.diary.map((e) => e.toJson()).toList()),
        jsonEncode(s.diary.map((e) => e.toJson()).toList()),
      );
      expect(io, lessThan(3000));
      expect(sort, lessThan(1000));
    });

    test('일기 3,000개일 때 답장 1,000번 만들기가 빠르다', () {
      final s = big(3000);
      final rng = Random(2);
      final sw = Stopwatch()..start();
      for (var i = 0; i < 1000; i++) {
        makeDiaryReply(s, DiaryEntry(id: 'n$i', date: DateTime(2026, 12, 5), text: ''), DateTime(2026, 12, 5, 21), rng);
      }
      // ignore: avoid_print
      print('답장 1,000번 ${sw.elapsedMilliseconds}ms');
      expect(sw.elapsedMilliseconds, lessThan(3000));
    });

    testWidgets('일기 3,000개여도 일기 탭이 보이는 만큼만 그린다', (tester) async {
      final s = big(3000);
      tester.view.physicalSize = const Size(411 * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final sw = Stopwatch()..start();
      await tester.pumpWidget(
        AppScope(
          store: s,
          notices: null,
          child: MaterialApp(theme: appTheme(), home: const DiaryPage()),
        ),
      );
      await tester.pump();
      // ignore: avoid_print
      print('일기 탭 첫 화면 ${sw.elapsedMilliseconds}ms, 그린 일기 ${find.byType(DiaryTile).evaluate().length}');
      expect(find.byType(DiaryTile).evaluate().length, lessThan(60));
      await tester.fling(find.byType(Scrollable).first, const Offset(0, -20000), 5000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('글이 길어져도 사진 칸은 제자리에 있고 글 칸 안에서 스크롤된다', (tester) async {
    final s = AppStore(tmp);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        store: s,
        notices: null,
        child: MaterialApp(theme: appTheme(), home: const DiaryForm()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final before = tester.getTopLeft(find.text('사진 0 / 20')).dy;
    final box = tester.getSize(find.byType(TextField)).height;
    await tester.enterText(find.byType(TextField), List.filled(60, '긴 줄입니다').join('\n'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(find.text('사진 0 / 20')).dy, before);
    expect(tester.getSize(find.byType(TextField)).height, box);
    final scroll = tester.widget<TextField>(find.byType(TextField)).scrollController!;
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    expect(find.byType(RawScrollbar), findsOneWidget);
  });
}
