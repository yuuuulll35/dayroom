import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dayroom/limits.dart';
import 'package:dayroom/line_import.dart';
import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/notifier.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/widget_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stress_test.dart' show bigStore;

Character fullChar(String id, {int tone = 0, int tag = 0}) {
  final c = Character(id: id, name: '가득', tone: tone, tag: tag, callMe: '자기');
  final rows = [
    for (var i = 0; i < linesMaxCount + 50; i++) [importLabelOrder[i % importLabelOrder.length], '대사 $id $i ${'가' * (i % 90)}'],
  ];
  applyImport(c, importRows(rows, existing: c));
  return c;
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('dayroom_recheck'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException catch (_) {}
  });

  test('디데이 대사 캐시를 써도 안 쓸 때와 같은 대사가 나온다', () {
    final s = bigStore(tmp, ddays: 120, diary: 0, todos: 30, chars: 6);
    final cache = <Object, List<String>>{};
    for (var day = 0; day < 30; day++) {
      for (final c in s.characters) {
        final at = DateTime(2026, 11, 28 + day, 9 + day % 12);
        final rooms = s.roomsOf(c.id);
        String run(Map<Object, List<String>>? cc) => generateLine(
          character: c,
          settings: c.notify,
          at: at,
          ddays: rooms,
          todos: s.todos,
          rng: Random(day * 97 + c.id.hashCode),
          ddayCache: cc,
        );
        expect(run(cache), run(null));
      }
    }
  });

  test('말투·태그를 섞어도 알림 계획이 금방 끝난다', () {
    final s = bigStore(tmp);
    for (final (i, c) in s.characters.indexed) {
      c.tone = i % 3;
      c.tag = i % 9;
    }
    final sw = Stopwatch()..start();
    final plan = planNotices(s, DateTime(2026, 11, 28, 0, 1));
    expect(plan.length, maxScheduled);
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });

  test('대사 500개 꽉 찬 캐릭터 30명: 저장·불러오기·위젯·알림 모두 정상', () async {
    final s = AppStore(tmp);
    s.characters = [for (var i = 0; i < 30; i++) fullChar('c$i', tone: i % 3, tag: i % 9)];
    for (final c in s.characters) {
      expect(lineCountOf(c), linesMaxCount);
    }
    final sw = Stopwatch()..start();
    await s.save();
    final r = AppStore(tmp);
    await r.load();
    expect(sw.elapsedMilliseconds, lessThan(3000));
    expect(r.characters.length, 30);
    for (var i = 0; i < 30; i++) {
      expect(lineCountOf(r.characters[i]), linesMaxCount);
      expect(r.characters[i].tone, i % 3);
    }
    final payload = widgetPayload(r, DateTime(2026, 11, 29, 9));
    final bytes = payload.values.fold<int>(0, (a, v) => a + utf8.encode(v).length);
    expect(bytes, lessThan(512 * 1024));
    sw.reset();
    final plan = planNotices(r, DateTime(2026, 11, 29, 0, 1));
    expect(plan.length, lessThanOrEqualTo(maxScheduled));
    expect(plan.every((p) => p.body.trim().isNotEmpty), isTrue);
    expect(sw.elapsedMilliseconds, lessThan(1500));
  });

  test('한도가 찼으면 더 넣지 않고, 바꾸기는 한도 안에서 새로 채운다', () {
    final c = fullChar('x');
    final more = importRows([
      ['항상', '새 대사'],
    ], existing: c);
    expect(more.total, 0);
    expect(more.overflow, 1);
    final swap = importRows([
      for (var i = 0; i < 700; i++) ['밤', '바꿀 대사 $i'],
    ], existing: c, replace: true);
    expect(swap.total, linesMaxCount);
    applyImport(c, swap, replace: true);
    expect(lineCountOf(c), linesMaxCount);
    expect(c.customLines, isEmpty);
    expect(c.timeLines['night']!.length, linesMaxCount);
  });

  test('압축을 풀면 엄청 커지는 엑셀은 열기 전에 거절한다', () {
    final a = Archive()..add(ArchiveFile.bytes('xl/worksheets/sheet1.xml', Uint8List(40 * 1024 * 1024)));
    final zipped = Uint8List.fromList(ZipEncoder().encode(a));
    expect(zipped.length, lessThan(5 * 1024 * 1024));
    expect(() => readLineFile('bomb.xlsx', zipped), throwsA(isA<ImportError>()));
  });

  test('아무 바이트나 넣어도 ImportError 말고는 터지지 않는다', () {
    final rng = Random(7);
    for (var i = 0; i < 400; i++) {
      final len = rng.nextInt(3000);
      final b = Uint8List.fromList([for (var k = 0; k < len; k++) rng.nextInt(256)]);
      if (i % 4 == 0 && len > 4) {
        b[0] = 0x50;
        b[1] = 0x4B;
        b[2] = 3;
        b[3] = 4;
      }
      for (final name in ['a.xlsx', 'a.csv', 'a.txt', 'a', 'a.tsv']) {
        try {
          final rows = readLineFile(name, b);
          importRows(rows);
        } on ImportError catch (_) {}
      }
    }
  });

  test('이상한 행: 아주 긴 칸, 열 100개, 빈 분류, 제목줄만', () {
    final imp = importRows([
      ['언제', '대사'],
      ['아침', 'ㅋ' * 100000],
      ['저녁', for (var i = 0; i < 100; i++) '칸$i'],
      ['', '분류 비움'],
      ['[모름]'],
      ['모름에 들어갈 뻔한 줄'],
      ['[비]'],
      ['비 오는 날 대사'],
    ]);
    expect(imp.lines['morning']!.single.length, lineMax);
    expect(imp.cut, greaterThanOrEqualTo(2));
    expect(imp.lines['evening']!.single.length, lessThanOrEqualTo(lineMax));
    expect(imp.lines['always'], ['분류 비움']);
    expect(imp.unknown, contains('모름'));
    expect(imp.lines['rain'], ['비 오는 날 대사']);
    expect(imp.total, 4);
  });

  test('저장 파일에 대사가 한도보다 많아도 불러올 때 목록마다 잘린다', () async {
    File('${tmp.path}/dayroom.json').writeAsStringSync(
      jsonEncode({
        'characters': [
          {
            'id': 'main',
            'name': '많음',
            'tone': 99,
            'tag': -3,
            'customLines': [for (var i = 0; i < 2000; i++) '줄 $i'],
            'timeLines': {
              'morning': [for (var i = 0; i < 900; i++) '아침 $i'],
              'bogus': ['x'],
            },
          },
        ],
      }),
    );
    final s = AppStore(tmp);
    await s.load();
    final c = s.characters.single;
    expect(c.customLines.length, linesMaxCount);
    expect(c.timeLines.keys, ['morning']);
    expect(c.tone, 0);
    expect(c.tag, 0);
  });
}
