import 'dart:io';

import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/character_page.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/line_import_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<AppStore> boot(WidgetTester tester, Character c) async {
  final tmp = Directory.systemTemp.createTempSync('flow');
  addTearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException catch (_) {}
  });
  final store = AppStore(tmp)..characters = [c];
  tester.view.physicalSize = const Size(411 * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      store: store,
      notices: null,
      child: MaterialApp(
        theme: appTheme(),
        home: CharacterEditPage(characterId: c.id),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  return store;
}

Finder importList() => find.descendant(of: find.byType(LineImportPage), matching: find.byType(Scrollable)).first;

void main() {
  setUpAll(() => initializeDateFormatting('ko'));

  testWidgets('말투와 성격 태그를 누르면 바로 저장된다', (tester) async {
    final c = Character(id: 'c', persona: 2);
    await boot(tester, c);
    await tester.scrollUntilVisible(find.text('반존대'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('반존대'));
    await tester.pump();
    expect(c.tone, 2);
    expect(find.text('존댓말과 반말을 오가요'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('츤데레'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('츤데레'));
    await tester.pump();
    expect(c.tag, 8);
    expect(find.text('퉁명스럽지만 속으론 챙겨요'), findsOneWidget);
    await tester.ensureVisible(find.text('없음').last);
    await tester.pump();
    await tester.tap(find.text('없음').last);
    await tester.pump();
    expect(c.tag, 0);
  });

  testWidgets('불러오기 → 붙여넣기 → 미리보기 → 넣기', (tester) async {
    final c = Character(id: 'c', customLines: ['안녕']);
    await boot(tester, c);
    await tester.scrollUntilVisible(find.text('불러오기'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('불러오기'));
    await tester.pumpAndSettle();
    expect(find.text('대사 한꺼번에 넣기'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '언제\t대사\n아침\t굿모닝\n비\t우산\n항상\t안녕\n월요일\t몰라');
    await tester.pump();
    await tester.ensureVisible(find.text('2개 넣기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('이미 있거나 겹친 대사 1개'), findsOneWidget);
    expect(find.textContaining('모르는 분류라서 건너뛴 줄: 월요일'), findsOneWidget);
    await tester.tap(find.text('2개 넣기'));
    await tester.pumpAndSettle();
    expect(c.timeLines['morning'], ['굿모닝']);
    expect(c.weatherLines['rain'], ['우산']);
    expect(c.customLines, ['안녕']);
    expect(find.text('대사 한꺼번에 넣기'), findsNothing);
    expect(find.textContaining('내가 쓴 대사 3'.toUpperCase()), findsOneWidget);
  });

  testWidgets('지우고 바꾸기는 한 번 더 묻는다', (tester) async {
    final c = Character(
      id: 'c',
      customLines: ['a', 'b'],
      weatherLines: {
        'snow': ['눈'],
      },
    );
    await boot(tester, c);
    await tester.scrollUntilVisible(find.text('불러오기'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('불러오기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '새 대사');
    await tester.pump();
    await tester.ensureVisible(find.text('기존 대사 지우고 바꾸기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기존 대사 지우고 바꾸기'));
    await tester.pump();
    await tester.ensureVisible(find.text('1개 넣기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1개 넣기'));
    await tester.pumpAndSettle();
    expect(find.text('기존 대사를 지울까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(c.customLines, ['a', 'b']);
    await tester.tap(find.text('1개 넣기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('바꾸기'));
    await tester.pumpAndSettle();
    expect(c.customLines, ['새 대사']);
    expect(c.weatherLines, isEmpty);
  });
}
