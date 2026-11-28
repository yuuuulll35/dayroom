import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dayroom/limits.dart';
import 'package:dayroom/line_import.dart';
import 'package:dayroom/models.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List fixture(String name) => File('test/fixtures/$name').readAsBytesSync();

Uint8List buildXlsx(String sheetXml, {String? shared, bool rels = true}) {
  final a = Archive();
  void add(String name, String text) {
    final b = utf8.encode(text);
    a.addFile(ArchiveFile(name, b.length, b));
  }

  add(
    'xl/workbook.xml',
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="A" sheetId="1" r:id="rId7"/></sheets></workbook>',
  );
  if (rels) {
    add(
      'xl/_rels/workbook.xml.rels',
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
          '<Relationship Id="rId7" Target="worksheets/mine.xml"/></Relationships>',
    );
  }
  add(rels ? 'xl/worksheets/mine.xml' : 'xl/worksheets/sheet1.xml', sheetXml);
  if (shared != null) add('xl/sharedStrings.xml', shared);
  return Uint8List.fromList(ZipEncoder().encode(a));
}

const ns = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"';

void expectFixture(LineImport imp) {
  expect(imp.lines['always'], ['오늘도 보고 싶었어', '비워 둔 칸도 항상', '멀리 떨어진 칸']);
  expect(imp.lines['morning'], ['좋은 아침! 일어났어?']);
  expect(imp.lines['rain'], ['우산 챙겼어?']);
  expect(imp.lines['lunch'], ['앞뒤 공백 "따옴표", 쉼표']);
  expect(imp.lines['evening'], ['123']);
  expect(imp.lines['night']!.single.length, lineMax);
  expect(imp.unknown, {'몰라요'});
  expect(imp.duplicates, 1);
  expect(imp.cut, 1);
  expect(imp.total, 8);
}

void main() {
  group('파일 읽기', () {
    test('openpyxl로 만든 엑셀 (첫 시트만)', () {
      expectFixture(importRows(readLineFile('lines.xlsx', fixture('lines_openpyxl.xlsx'))));
    });

    test('LibreOffice로 저장한 엑셀', () {
      expectFixture(importRows(readLineFile('lines.xlsx', fixture('lines_libreoffice.xlsx'))));
    });

    test('UTF-8 CSV와 한글 윈도우 엑셀 기본 CSV(CP949)가 같게 읽힌다', () {
      expectFixture(importRows(readLineFile('a.csv', fixture('lines_utf8.csv'))));
      expectFixture(importRows(readLineFile('a.csv', fixture('lines_cp949.csv'))));
    });

    test('배포용 양식 파일은 14개가 모두 제자리로 들어간다', () {
      final imp = importRows(readLineFile('dayroom_대사_양식.xlsx', File('docs/dayroom_대사_양식.xlsx').readAsBytesSync()));
      expect(imp.total, 14);
      expect(imp.unknown, isEmpty);
      expect(imp.lines.keys.toSet(), importLabelOrder.toSet());
    });

    test('확장자가 이상해도 내용이 엑셀(zip)이면 엑셀로 읽는다', () {
      expectFixture(importRows(readLineFile('download', fixture('lines_openpyxl.xlsx'))));
    });

    test('공유 문자열·서식 있는 글·후리가나·인라인·수식 결과·빈 칸 건너뛴 열', () {
      final bytes = buildXlsx(
        '<worksheet $ns><sheetData>'
        '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c></row>'
        '<row r="2"><c r="A2" t="inlineStr"><is><t>밤</t></is></c><c r="C2" t="str"><f>A1</f><v>수식 결과</v></c></row>'
        '<row r="3"><c r="B3" t="s"><v>99</v></c></row>'
        '<row r="4"><c r="AB4" t="inlineStr"><is><t>너무 먼 칸</t></is></c></row>'
        '</sheetData></worksheet>',
        shared:
            '<sst $ns><si><t>아침</t></si>'
            '<si><r><t>굵게</t></r><r><t xml:space="preserve"> 섞인 글</t></r><rPh><t>ふりがな</t></rPh></si></sst>',
      );
      final imp = importRows(readLineFile('x.xlsx', bytes));
      expect(imp.lines['morning'], ['굵게 섞인 글']);
      expect(imp.lines['night'], ['수식 결과']);
      expect(imp.lines['always'], ['너무 먼 칸']);
    });

    test('rels가 없으면 sheet1을 찾는다', () {
      final bytes = buildXlsx(
        '<worksheet $ns><sheetData><row><c t="inlineStr"><is><t>대사만</t></is></c></row></sheetData></worksheet>',
        rels: false,
      );
      expect(importRows(readLineFile('x.xlsx', bytes)).lines['always'], ['대사만']);
    });

    test('깨진 파일은 앱이 죽지 않고 알아듣는 오류를 낸다', () {
      final junk = Uint8List.fromList(List.generate(4000, (i) => Random(i).nextInt(256)));
      expect(() => readLineFile('a.xlsx', junk), throwsA(isA<ImportError>()));
      expect(() => readLineFile('a.xls', junk), throwsA(isA<ImportError>()));
      expect(() => readLineFile('a.jpg', junk), throwsA(isA<ImportError>()));
      expect(() => readLineFile('a.hwp', utf8.encode('대사')), throwsA(isA<ImportError>()));
      expect(() => readLineFile('a.txt', Uint8List.fromList([0xFF, 0xFF, 0x00, 0x81])), throwsA(isA<ImportError>()));
      final zipNoSheet = Uint8List.fromList(ZipEncoder().encode(Archive()..addFile(ArchiveFile('a.txt', 1, [65]))));
      expect(() => readLineFile('a.xlsx', zipNoSheet), throwsA(isA<ImportError>()));
      expect(readLineFile('a.txt', Uint8List(0)), [
        [''],
      ]);
    });
  });

  group('글로 붙여넣기', () {
    test('시트에서 복사한 칸(탭 구분)', () {
      final imp = importRows(parseText('언제\t대사\r\n아침\t굿모닝\r\n\t항상 대사\r\n더위\t물 마셔\t\t\n'));
      expect(imp.lines, {
        'morning': ['굿모닝'],
        'always': ['항상 대사'],
        'hot': ['물 마셔'],
      });
    });

    test('메모: 제목 줄로 나누고, 앞에 분류를 붙여도 된다', () {
      final imp = importRows(
        parseText(
          '보고 싶어\n'
          '재밌는 사실: 문어는 심장이 셋이야\n'
          '[아침]\n'
          '일어났어?\n'
          '# 비 오는 날\n'
          '우산 챙겨\n'
          '눈: 따뜻하게 입어\n'
          '[월요일]\n'
          '이건 모르는 분류라서 빠져\n'
          '[항상]\n'
          '다시 항상\n',
        ),
      );
      expect(imp.lines['always'], ['보고 싶어', '재밌는 사실: 문어는 심장이 셋이야', '다시 항상']);
      expect(imp.lines['morning'], ['일어났어?']);
      expect(imp.lines['rain'], ['우산 챙겨']);
      expect(imp.lines['snow'], ['따뜻하게 입어']);
      expect(imp.unknown, {'월요일'});
    });

    test('쉼표가 들어간 평범한 대사는 쪼개지 않는다', () {
      final imp = importRows(parseText('밥 먹었어, 잘했어\n오늘은, 음, 비가 와\n아침,굿모닝'));
      expect(imp.lines['always'], ['밥 먹었어, 잘했어', '오늘은, 음, 비가 와', '아침,굿모닝']);
    });

    test('분류 열이 있는 CSV는 쉼표로 나눈다', () {
      final imp = importRows(parseText('분류,대사\n아침,"좋은 아침, 일어나"\n밤,잘 자'));
      expect(imp.lines, {
        'morning': ['좋은 아침, 일어나'],
        'night': ['잘 자'],
      });
    });

    test('CSV 따옴표 안 줄바꿈과 이스케이프', () {
      final rows = parseCsv('아침,"첫 줄\n둘째 줄"\r\n밤,"""인용"" 끝"\n');
      expect(rows, [
        ['아침', '첫 줄\n둘째 줄'],
        ['밤', '"인용" 끝'],
      ]);
      expect(importRows(rows).lines['morning'], ['첫 줄 둘째 줄']);
    });

    test('BOM, 빈 줄, 공백만 있는 줄', () {
      final imp = importRows(parseText('﻿\n   \n  하나  \n\n\n둘'));
      expect(imp.lines['always'], ['하나', '둘']);
    });
  });

  group('적용', () {
    test('이미 있는 대사는 빼고, 500개 한도를 넘으면 자른다', () {
      final c = Character(
        customLines: ['안녕'],
        timeLines: {
          'morning': [for (var i = 0; i < 9; i++) 'm$i'],
        },
      );
      final rows = [
        ['항상', '안녕'],
        ['아침', 'm0'],
        ['밤', '안녕'],
        for (var i = 0; i < 600; i++) ['항상', '새 대사 $i'],
      ];
      final imp = importRows(rows, existing: c);
      expect(imp.duplicates, 2);
      expect(imp.lines['night'], ['안녕']);
      expect(imp.total, linesMaxCount - 10);
      expect(imp.overflow, 600 - (linesMaxCount - 11));
      applyImport(c, imp);
      expect(lineCountOf(c), linesMaxCount);
      final back = Character.fromJson(jsonDecode(jsonEncode(c.toJson())));
      expect(lineCountOf(back), linesMaxCount);
    });

    test('바꾸기는 기존 대사를 지우고 기존과 겹쳐도 넣는다', () {
      final c = Character(
        customLines: ['안녕'],
        weatherLines: {
          'rain': ['비'],
        },
      );
      final imp = importRows(
        [
          ['항상', '안녕'],
        ],
        existing: c,
        replace: true,
      );
      expect(imp.duplicates, 0);
      applyImport(c, imp, replace: true);
      expect(c.customLines, ['안녕']);
      expect(c.weatherLines, isEmpty);
    });

    test('내보낸 표를 다시 넣으면 그대로 돌아온다', () {
      final c = Character(
        customLines: ['a', 'b'],
        timeLines: {
          'night': ['잘 자'],
          'lunch': ['밥'],
        },
        weatherLines: {
          'cold': ['추워'],
          'clear': ['맑다'],
        },
      );
      final d = Character();
      applyImport(d, importRows(parseText(exportLines(c))));
      expect(d.customLines, c.customLines);
      expect(d.timeLines, c.timeLines);
      expect(d.weatherLines, c.weatherLines);
    });

    test('넣은 대사가 실제 알림 시간대·날씨에 쓰인다', () {
      final c = Character();
      applyImport(c, importRows(parseText(importSample)));
      expect(c.timeLines.keys.toSet(), slotKeys.toSet());
      expect(c.weatherLines.keys.toSet(), {'rain', 'snow'});
      expect(c.customLines, hasLength(2));
    });

    test('2만 줄도 금방 끝난다', () {
      final big = StringBuffer();
      for (var i = 0; i < 20000; i++) {
        big.write('${['아침', '밤', '비', ''][i % 4]}\t대사 $i\n');
      }
      final sw = Stopwatch()..start();
      final imp = importRows(parseText(big.toString()));
      expect(imp.total, linesMaxCount);
      expect(sw.elapsedMilliseconds, lessThan(1500));
    });

    test('모든 분류 이름이 서로 다른 키로 간다', () {
      for (final k in importLabelOrder) {
        expect(labelKey(labelName(k)), k, reason: k);
      }
    });
  });
}
