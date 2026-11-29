import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cp949_codec/cp949_codec.dart';
import 'package:xml/xml.dart';

import 'limits.dart';
import 'models.dart';
import 'weather.dart';

const _labelAliases = <String, String>{
  '': 'always',
  '항상': 'always',
  '기본': 'always',
  '전체': 'always',
  '언제나': 'always',
  '아무때나': 'always',
  'always': 'always',
  '아침': 'morning',
  'morning': 'morning',
  '점심': 'lunch',
  'lunch': 'lunch',
  '오후': 'afternoon',
  'afternoon': 'afternoon',
  '저녁': 'evening',
  'evening': 'evening',
  '밤': 'night',
  '새벽': 'night',
  'night': 'night',
  '맑음': 'clear',
  '맑은날': 'clear',
  'clear': 'clear',
  '흐림': 'cloudy',
  '흐린날': 'cloudy',
  'cloudy': 'cloudy',
  '비': 'rain',
  '비오는날': 'rain',
  'rain': 'rain',
  '눈': 'snow',
  '눈오는날': 'snow',
  'snow': 'snow',
  '더위': 'hot',
  '더움': 'hot',
  '더운날': 'hot',
  '폭염': 'hot',
  'hot': 'hot',
  '추위': 'cold',
  '추움': 'cold',
  '추운날': 'cold',
  '한파': 'cold',
  'cold': 'cold',
};

const _headerWords = {'언제', '분류', '종류', '카테고리', '상황', '시간대', 'when', 'type', 'category'};

String _norm(String s) => s.replaceAll(RegExp(r'[\s\[\]#()<>]'), '').toLowerCase();

String? labelKey(String raw) => _labelAliases[_norm(raw)];

String labelName(String key) => switch (key) {
  'always' => '항상',
  _ when slotNames.containsKey(key) => slotNames[key]!,
  _ => weatherNames[WeatherKind.values.byName(key)]!,
};

const importLabelOrder = ['always', ...slotKeys, ...weatherKeys];

class LineImport {
  final lines = <String, List<String>>{};
  final unknown = <String>{};
  int duplicates = 0;
  int cut = 0;
  int overflow = 0;

  int get total => lines.values.fold(0, (a, l) => a + l.length);
  bool get isEmpty => total == 0;
}

class ImportError implements Exception {
  const ImportError(this.message);
  final String message;
  @override
  String toString() => message;
}

List<List<String>> parseText(String text) {
  final t = text.startsWith('﻿') ? text.substring(1) : text;
  final rows = t.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  if (t.contains('\t')) return [for (final r in rows) r.split('\t')];
  if (_looksCsv(rows)) return parseCsv(t);
  return [
    for (final r in rows) [r],
  ];
}

bool _looksCsv(List<String> rows) {
  final filled = rows.where((r) => r.trim().isNotEmpty).toList();
  if (filled.isEmpty) return false;
  var labelled = 0;
  for (final r in filled) {
    final i = r.indexOf(',');
    if (i < 0) continue;
    final head = r.substring(0, i).replaceAll('"', '');
    if (labelKey(head) != null || _headerWords.contains(_norm(head))) labelled++;
  }
  return labelled * 2 >= filled.length;
}

List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"' && cell.isEmpty) {
      quoted = true;
    } else if (ch == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}

int _colIndex(String ref) {
  var n = 0;
  for (final c in ref.codeUnits) {
    if (c < 65 || c > 90) break;
    n = n * 26 + (c - 64);
  }
  return n - 1;
}

String _allText(XmlElement e) => e.descendants
    .whereType<XmlElement>()
    .where((x) => x.name.local == 't' && x.ancestors.whereType<XmlElement>().every((a) => a.name.local != 'rPh'))
    .map((x) => x.innerText)
    .join();

List<List<String>> readXlsx(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const ImportError('엑셀 파일을 열 수 없어요. 다른 이름으로 저장한 뒤 다시 시도해 주세요.');
  }
  if (zip.files.any((f) => f.size > 30 * 1024 * 1024)) {
    throw const ImportError('파일이 너무 커요. 5MB 이하로 넣어 주세요.');
  }
  XmlDocument? doc(String name) {
    final f = zip.findFile(name);
    if (f == null) return null;
    try {
      return XmlDocument.parse(utf8.decode(f.content, allowMalformed: true));
    } catch (_) {
      return null;
    }
  }

  final shared = [
    for (final si in doc('xl/sharedStrings.xml')?.findAllElements('si', namespaceUri: '*') ?? const <XmlElement>[])
      _allText(si),
  ];
  final sheetPath = _firstSheet(doc) ?? 'xl/worksheets/sheet1.xml';
  final sheet = doc(sheetPath);
  if (sheet == null) throw const ImportError('엑셀 안에서 시트를 찾지 못했어요.');
  final rows = <List<String>>[];
  for (final r in sheet.findAllElements('row', namespaceUri: '*')) {
    final cells = <String>[];
    for (final c in r.findElements('c', namespaceUri: '*')) {
      final ref = c.getAttribute('r');
      final idx = ref == null ? cells.length : _colIndex(ref);
      if (idx < 0 || idx > 50) continue;
      final type = c.getAttribute('t');
      final v = c.findElements('v', namespaceUri: '*').firstOrNull?.innerText ?? '';
      final text = switch (type) {
        's' => shared.elementAtOrNull(int.tryParse(v) ?? -1) ?? '',
        'inlineStr' => _allText(c),
        _ => v,
      };
      while (cells.length < idx) {
        cells.add('');
      }
      if (cells.length == idx) {
        cells.add(text);
      } else {
        cells[idx] = text;
      }
    }
    rows.add(cells);
  }
  return rows;
}

String? _firstSheet(XmlDocument? Function(String) doc) {
  final wb = doc('xl/workbook.xml');
  final rels = doc('xl/_rels/workbook.xml.rels');
  final first = wb?.findAllElements('sheet', namespaceUri: '*').firstOrNull;
  if (first == null || rels == null) return null;
  final id = first.attributes.where((a) => a.name.local == 'id').firstOrNull?.value;
  final rel = rels
      .findAllElements('Relationship', namespaceUri: '*')
      .where((r) => r.getAttribute('Id') == id)
      .firstOrNull;
  final target = rel?.getAttribute('Target');
  if (target == null) return null;
  return target.startsWith('/') ? target.substring(1) : 'xl/${target.replaceFirst(RegExp(r'^\./'), '')}';
}

List<List<String>> readLineFile(String name, Uint8List bytes) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.xls')) {
    throw const ImportError('옛날 엑셀(.xls)은 못 읽어요. .xlsx로 저장해서 넣어 주세요.');
  }
  final ext = lower.contains('.') ? lower.substring(lower.lastIndexOf('.') + 1) : '';
  if (!const {'', 'xlsx', 'csv', 'tsv', 'txt', 'text'}.contains(ext)) {
    throw const ImportError('엑셀(.xlsx), CSV, TXT 파일만 넣을 수 있어요.');
  }
  if (lower.endsWith('.xlsx') || (bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4B)) return readXlsx(bytes);
  final text = decodeText(bytes);
  if (lower.endsWith('.csv')) return parseCsv(text.startsWith('﻿') ? text.substring(1) : text);
  return parseText(text);
}

String decodeText(Uint8List bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    try {
      return cp949.decode(bytes);
    } catch (_) {
      throw const ImportError('글자가 깨져서 못 읽었어요. 엑셀이라면 .xlsx 그대로 넣어 주세요.');
    }
  }
}

final _inlineLabel = RegExp(r'^\s*([^:：|]{1,6})\s*[:：|]\s*(.+)$');
final _section = RegExp(r'^\s*(?:\[([^\]]{1,8})\]|#+\s*(.{1,8}))\s*$');

LineImport importRows(List<List<String>> rows, {Character? existing, bool replace = false}) {
  final out = LineImport();
  final seen = <String, Set<String>>{};
  var room = linesMaxCount;
  if (existing != null && !replace) {
    for (final (k, l) in _linesOf(existing)) {
      (seen[k] ??= {}).addAll(l);
      room -= l.length;
    }
  }
  var section = 'always';
  var first = true;
  for (final raw in rows) {
    final cells = [for (final c in raw) c.trim()];
    while (cells.isNotEmpty && cells.last.isEmpty) {
      cells.removeLast();
    }
    if (cells.isEmpty) continue;
    if (first) {
      first = false;
      if (_headerWords.contains(_norm(cells[0])) || (cells.length > 1 && _norm(cells[1]) == '대사')) continue;
    }
    String key;
    String text;
    if (cells.length == 1) {
      final sec = _section.firstMatch(cells[0]);
      if (sec != null) {
        final k = labelKey(sec.group(1) ?? sec.group(2) ?? '');
        if (k != null) {
          section = k;
        } else {
          out.unknown.add((sec.group(1) ?? sec.group(2) ?? '').trim());
          section = '?';
        }
        continue;
      }
      final m = _inlineLabel.firstMatch(cells[0]);
      final k = m == null ? null : labelKey(m.group(1)!);
      if (k != null) {
        key = k;
        text = m!.group(2)!;
      } else {
        key = section;
        text = cells[0];
      }
    } else {
      final k = labelKey(cells[0]);
      if (k == null) {
        out.unknown.add(cells[0]);
        continue;
      }
      key = k;
      text = cells.sublist(1).where((c) => c.isNotEmpty).join(', ');
    }
    if (key == '?') continue;
    final line = clean(text, lineMax);
    if (line.isEmpty) continue;
    if (text.trim().replaceAll(RegExp(r'\s+'), ' ') != line) out.cut++;
    final set = seen[key] ??= {};
    if (!set.add(line)) {
      out.duplicates++;
      continue;
    }
    if (room <= 0) {
      out.overflow++;
      continue;
    }
    room--;
    (out.lines[key] ??= []).add(line);
  }
  return out;
}

Iterable<(String, List<String>)> _linesOf(Character c) sync* {
  yield ('always', c.customLines);
  for (final k in slotKeys) {
    yield (k, c.timeLines[k] ?? const []);
  }
  for (final k in weatherKeys) {
    yield (k, c.weatherLines[k] ?? const []);
  }
}

int lineCountOf(Character c) => _linesOf(c).fold(0, (a, e) => a + e.$2.length);

void applyImport(Character c, LineImport imp, {bool replace = false}) {
  if (replace) {
    c.customLines = [];
    c.timeLines = {};
    c.weatherLines = {};
  }
  for (final e in imp.lines.entries) {
    if (e.key == 'always') {
      c.customLines.addAll(e.value);
    } else if (slotKeys.contains(e.key)) {
      (c.timeLines[e.key] ??= []).addAll(e.value);
    } else {
      (c.weatherLines[e.key] ??= []).addAll(e.value);
    }
  }
}

String exportLines(Character c) {
  final b = StringBuffer('언제\t대사\n');
  for (final (k, l) in _linesOf(c)) {
    for (final line in l) {
      b.write('${labelName(k)}\t$line\n');
    }
  }
  return b.toString();
}

const importSample =
    '언제\t대사\n'
    '항상\t오늘도 보고 싶었어\n'
    '항상\t뭐 하고 있어?\n'
    '아침\t좋은 아침! 일어났어?\n'
    '점심\t점심 맛있게 먹어\n'
    '오후\t조금만 더 힘내\n'
    '저녁\t오늘 하루 어땠어?\n'
    '밤\t잘 자, 내 꿈 꿔\n'
    '비\t우산 챙겼어?\n'
    '눈\t눈 온다! 따뜻하게 입어\n';
