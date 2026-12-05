import 'dart:io';

import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/character_page.dart';
import 'package:dayroom/ui/characters_page.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/dday_detail.dart';
import 'package:dayroom/ui/dday_form.dart';
import 'package:dayroom/ui/dday_list.dart';
import 'package:dayroom/ui/diary_form.dart';
import 'package:dayroom/ui/line_import_page.dart';
import 'package:dayroom/ui/persona_page.dart';
import 'package:dayroom/ui/todo_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

AppStore seeded(Directory dir) {
  final s = AppStore(dir);
  s.characters = [
    Character(id: 'c1', name: '아주아주긴이름을가진캐릭터입니다', callMe: '자기', full: 10, fun: 10, careAt: DateTime.now()),
    Character(id: 'c2', name: '하루'),
    Character(
      id: 'c3',
      name: '많은대사',
      tone: 2,
      tag: 7,
      customLines: [for (var i = 0; i < 300; i++) '아주 긴 대사가 들어가면 줄바꿈이 어떻게 되는지 보는 대사 $i'],
      timeLines: {
        for (final k in slotKeys) k: [for (var i = 0; i < 30; i++) '$k $i'],
      },
      weatherLines: {
        for (final k in weatherKeys) k: [for (var i = 0; i < 8; i++) '$k $i'],
      },
    ),
  ];
  s.mainCharacterId = 'c1';
  s.ddays = [
    for (var i = 0; i < 6; i++)
      Dday(
        id: 'd$i',
        title: i == 0 ? '정말 정말 길고 긴 디데이 제목이 들어가면 어떻게 될까요 확인해 봅시다' : '디데이 $i',
        date: DateTime(1990 + i * 7, 3, 8),
        mode: i.isOdd ? DdayMode.countdown : DdayMode.since,
        characterId: i == 0 ? 'c1' : null,
        pinned: i == 0,
        photoPath: i == 2 ? '/missing/photo.jpg' : null,
        hidden: i == 5,
        style: DdayStyle(layout: FaceLayout.values[i % 4], fontScale: 1.3),
      ),
  ];
  s.todos = [Todo(id: 't1', text: '아주 긴 할 일 ' * 8), Todo(id: 't2', text: '끝난 일', done: true)];
  s.diary = [
    DiaryEntry(id: 'e1', ddayIds: ['d0'], date: DateTime(2026, 11, 27), text: '긴 기록 ' * 60, photos: ['/missing/a.jpg']),
  ];
  return s;
}

void main() {
  setUpAll(() => initializeDateFormatting('ko'));

  final screens = <String, Widget Function()>{
    '디데이 목록': () => const DdayListPage(),
    '할 일': () => const TodoPage(),
    '캐릭터 목록': () => const CharactersPage(),
    '방 상세': () => const DdayDetailPage(ddayId: 'd0'),
    '방 상세(캐릭터 없음)': () => const DdayDetailPage(ddayId: 'd3'),
    '디데이 수정': () => Scaffold(body: DdayForm(editing: null)),
    '기록 쓰기': () => const DiaryForm(ddayIds: ['d0']),
    '캐릭터 편집': () => const CharacterEditPage(characterId: 'c1'),
    '캐릭터 편집(대사 500개)': () => const CharacterEditPage(characterId: 'c3'),
    '대사 불러오기': () => const LineImportPage(characterId: 'c3'),
    '숨긴 디데이': () => const HiddenDdaysPage(),
    '숨긴 디데이 방': () => const DdayDetailPage(ddayId: 'd5'),
    '성격 테스트': () => const PersonaQuizPage(name: '아주아주긴이름을가진캐릭터입니다'),
  };

  for (final width in [320.0, 411.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final entry in screens.entries) {
        testWidgets('${entry.key} · ${width.toInt()}dp · 글자 x$scale', (tester) async {
          final tmp = Directory.systemTemp.createTempSync('screens');
          addTearDown(() => tmp.deleteSync(recursive: true));
          final store = seeded(tmp);
          tester.view.physicalSize = Size(width * 3, 760 * 3);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            AppScope(
              store: store,
              notices: null,
              child: MediaQuery(
                data: MediaQueryData(size: Size(width, 760), textScaler: TextScaler.linear(scale)),
                child: MaterialApp(theme: appTheme(), home: entry.value()),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 300));
          final e = tester.takeException();
          if (e is FlutterError) {
            final where = RegExp(r'lib/ui/[\w_]+\.dart:\d+').allMatches(e.toStringDeep()).map((m) => m[0]).toSet();
            fail('${e.message.split('\n').first} @ $where');
          }
          expect(e, isNull);
        });
      }
    }
  }
}
