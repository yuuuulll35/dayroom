import 'dart:io';
import 'dart:typed_data';

import 'package:dayroom/limits.dart';
import 'package:dayroom/main.dart';
import 'package:dayroom/media.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/ui/common.dart';
import 'package:dayroom/ui/dday_form.dart';
import 'package:dayroom/ui/diary_form.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<(int, int)?> measureWithImagePkg(Uint8List b) async {
  final d = img.decodeImage(b);
  return d == null ? null : (d.width, d.height);
}

void main() {
  setUpAll(() => initializeDateFormatting('ko'));

  group('입력 정리', () {
    test('이모지는 하나만, 글자·숫자·공백은 거부', () {
      expect(singleEmoji('🧸'), '🧸');
      expect(singleEmoji(' 🧸🎀 '), '🧸');
      expect(singleEmoji('👨‍👩‍👧'), '👨‍👩‍👧');
      expect(singleEmoji('🇰🇷'), '🇰🇷');
      expect(singleEmoji('a'), isNull);
      expect(singleEmoji('가'), isNull);
      expect(singleEmoji('7'), isNull);
      expect(singleEmoji('   '), isNull);
      expect(singleEmoji(''), isNull);
    });

    test('공백 정리와 글자 수 자르기 (이모지·한글 기준)', () {
      expect(clean('  안녕   하세요 \n ', 20), '안녕 하세요');
      expect(clean('가' * 50, titleMax).length, titleMax);
      expect(clean('😀' * 30, 10), '😀' * 10);
    });

    test('알림 설정 불러오기 값 보정', () {
      final n = NotifySettings.fromJson({
        'fixedTimes': [-5, 480, 480, 9999, 'x', 600, ...List.generate(20, (i) => 700 + i)],
        'randomPerDay': 99,
        'randomStart': 1300,
        'randomEnd': 100,
      });
      expect(n.fixedTimes.every((m) => m >= 0 && m < 1440), isTrue);
      expect(n.fixedTimes.toSet().length, n.fixedTimes.length);
      expect(n.fixedTimes.length, lessThanOrEqualTo(fixedTimesMax));
      expect(n.randomPerDay, 10);
      expect(n.randomStart < n.randomEnd, isTrue);
    });
  });

  group('개수 제한', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('val'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('할 일: 빈칸·공백 거부, 100자 자르기, 500개 제한', () async {
      final s = AppStore(tmp);
      expect(await s.addTodo('   '), isFalse);
      expect(await s.addTodo('가' * 300), isTrue);
      expect(s.todos.single.text.length, todoMax);
      s.todos = [for (var i = 0; i < todosMaxCount; i++) Todo(id: '$i', text: 't')];
      expect(s.canAddTodo, isFalse);
      expect(await s.addTodo('하나 더'), isFalse);
      expect(s.todos.length, todosMaxCount);
    });

    test('캐릭터·디데이 개수 상한 플래그', () {
      final s = AppStore(tmp);
      s.characters = [for (var i = 0; i < charactersMaxCount; i++) Character(id: '$i')];
      s.ddays = [for (var i = 0; i < ddaysMaxCount; i++) Dday(id: '$i', title: 't', date: DateTime(2020))];
      expect(s.canAddCharacter, isFalse);
      expect(s.canAddDday, isFalse);
    });
  });

  group('사진 가져오기', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('imp'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('GIF는 원본 유지, 8MB 넘으면 거부', () async {
      final ok = File('${tmp.path}/a.gif')..writeAsBytesSync([...'GIF89a'.codeUnits, ...List.filled(1000, 1)]);
      final r = await prepareImage(ok.path, '${tmp.path}/out1', measure: measureWithImagePkg);
      expect(r.path, endsWith('.gif'));
      expect(File(r.path!).lengthSync(), ok.lengthSync());
      final big = File('${tmp.path}/b.gif')..writeAsBytesSync([...'GIF89a'.codeUnits, ...Uint8List(maxGifBytes)]);
      final r2 = await prepareImage(big.path, '${tmp.path}/out2', measure: measureWithImagePkg);
      expect(r2.problem, ImportProblem.gifTooLarge);
    });

    test('30MB 넘는 사진은 거부, 깨진 파일은 읽을 수 없음', () async {
      final huge = File('${tmp.path}/h.jpg');
      final raf = huge.openSync(mode: FileMode.write)
        ..setPositionSync(maxPhotoBytes + 10)
        ..writeByteSync(0);
      raf.closeSync();
      expect(
        (await prepareImage(huge.path, '${tmp.path}/o', measure: measureWithImagePkg)).problem,
        ImportProblem.tooLarge,
      );
      final junk = File('${tmp.path}/j.jpg')..writeAsBytesSync(List.filled(100, 7));
      expect(
        (await prepareImage(junk.path, '${tmp.path}/o2', measure: measureWithImagePkg)).problem,
        ImportProblem.unreadable,
      );
      expect((await prepareImage('${tmp.path}/none.jpg', '${tmp.path}/o3')).problem, ImportProblem.unreadable);
    });

    test('작은 사진은 그대로, 큰 사진은 긴 변 2048로 줄여 JPEG', () async {
      final small = File('${tmp.path}/s.jpg')..writeAsBytesSync(img.encodeJpg(img.Image(width: 800, height: 600)));
      final r1 = await prepareImage(small.path, '${tmp.path}/o1', measure: measureWithImagePkg);
      expect(File(r1.path!).readAsBytesSync(), small.readAsBytesSync());

      final bigImg = img.Image(width: 4000, height: 3000);
      img.fill(bigImg, color: img.ColorRgb8(200, 120, 90));
      final big = File('${tmp.path}/big.jpg')..writeAsBytesSync(img.encodeJpg(bigImg, quality: 100));
      final r2 = await prepareImage(big.path, '${tmp.path}/o2', measure: measureWithImagePkg);
      expect(r2.path, endsWith('.jpg'));
      final out = img.decodeImage(File(r2.path!).readAsBytesSync())!;
      expect(out.width, maxImageSide);
      expect(out.height, 1536);

      final tall = img.Image(width: 1000, height: 5000);
      final t = File('${tmp.path}/t.png')..writeAsBytesSync(img.encodePng(tall));
      final r3 = await prepareImage(t.path, '${tmp.path}/o3', measure: measureWithImagePkg);
      final o3 = img.decodeImage(File(r3.path!).readAsBytesSync())!;
      expect(o3.height, maxImageSide);
    });

    test('투명한 큰 PNG는 투명도를 살려 PNG로', () async {
      final a = img.Image(width: 3000, height: 3000, numChannels: 4);
      img.fill(a, color: img.ColorRgba8(255, 0, 0, 0));
      img.fillCircle(a, x: 1500, y: 1500, radius: 800, color: img.ColorRgba8(240, 190, 200, 255));
      final f = File('${tmp.path}/alpha.png')..writeAsBytesSync(img.encodePng(a));
      final r = await prepareImage(f.path, '${tmp.path}/o', measure: measureWithImagePkg);
      expect(r.path, endsWith('.png'));
      final o = img.decodeImage(File(r.path!).readAsBytesSync())!;
      expect(o.width, maxImageSide);
      expect(o.getPixel(5, 5).a, 0);
    });
  });

  group('화면 동작', () {
    Future<AppStore> pumpWith(WidgetTester tester, Widget child) async {
      final tmp = Directory.systemTemp.createTempSync('ui');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final store = AppStore(tmp)..ddays = [Dday(id: 'd', title: '원래 제목', date: DateTime(2020, 1, 1), emoji: '⭐')];
      await tester.pumpWidget(
        AppScope(
          store: store,
          notices: null,
          child: MaterialApp(
            theme: appTheme(),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => child)),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets('기록 작성 중 뒤로 가면 확인을 묻고, 계속 쓰기면 남는다', (tester) async {
      await pumpWith(tester, const DiaryForm(ddayIds: ['d']));
      await tester.enterText(find.byType(TextField), '쓰는 중');
      await tester.pump();
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('작성 중인 내용이 있어요'), findsOneWidget);
      await tester.tap(find.text('계속 쓰기'));
      await tester.pumpAndSettle();
      expect(find.text('쓰는 중'), findsOneWidget);
      nav.maybePop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('아무것도 안 쓴 기록은 바로 나간다', (tester) async {
      await pumpWith(tester, const DiaryForm(ddayIds: ['d']));
      tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      await tester.pumpAndSettle();
      expect(find.text('작성 중인 내용이 있어요'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('빈 제목·공백 제목은 저장 버튼이 꺼져 있다', (tester) async {
      await pumpWith(tester, const Scaffold(body: DdayForm()));
      FilledButton save() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, '저장'));
      expect(save().onPressed, isNull);
      await tester.enterText(find.byType(TextField).first, '    ');
      await tester.pump();
      expect(save().onPressed, isNull);
      await tester.enterText(find.byType(TextField).first, '콘서트');
      await tester.pump();
      expect(save().onPressed, isNotNull);
    });

    testWidgets('수정하다 나가면 원래 디데이는 그대로', (tester) async {
      final store = await pumpWith(tester, const Scaffold(body: SizedBox()));
      final d = store.ddays.single;
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.push(
        MaterialPageRoute(
          builder: (_) => Scaffold(body: DdayForm(editing: d)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '바꾼 제목');
      await tester.pump();
      nav.maybePop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
      expect(store.ddays.single.title, '원래 제목');
      expect(store.ddays.single.style.layout, FaceLayout.split);
    });

    testWidgets('이모지 입력 창: 글자 거부 → 지우고 취소 → 저장해도 오류 없음', (tester) async {
      final store = await pumpWith(tester, const Scaffold(body: DdayForm()));
      await tester.enterText(find.byType(TextField).first, '새 방');
      await tester.pump();
      await tester.tap(find.text('꾸미기'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byIcon(Icons.edit).last);
      await tester.tap(find.byIcon(Icons.edit).last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'ab');
      await tester.tap(find.text('확인'));
      await tester.pump();
      expect(find.text('이모지 하나를 넣어 주세요'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '');
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(FilledButton, '저장'));
      await tester.tap(find.widgetWithText(FilledButton, '저장'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(store.ddays.map((d) => d.title), contains('새 방'));
    });

    testWidgets('새 디데이 화면은 항상 빈 상태로 열린다', (tester) async {
      await pumpWith(tester, const Scaffold(body: DdayForm()));
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller!.text, isEmpty);
    });
  });
}
