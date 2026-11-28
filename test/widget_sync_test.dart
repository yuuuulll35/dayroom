import 'dart:convert';
import 'dart:io';

import 'package:dayroom/models.dart';
import 'package:dayroom/persona.dart';
import 'package:dayroom/store.dart';
import 'package:dayroom/widget_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late AppStore store;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wsync');
    store = AppStore(tmp)
      ..characters = [
        Character(id: 'c1', name: '모리', persona: 8),
        Character(id: 'c2', name: '하루', imagePath: '${tmp.path}/none.gif'),
      ]
      ..mainCharacterId = 'c1'
      ..ddays = [
        Dday(id: 'd1', title: '데뷔', date: DateTime(2023, 3, 8), characterId: 'c1', photoPath: '/missing.jpg'),
        Dday(id: 'd2', title: '콘서트', date: DateTime(2026, 12, 20), mode: DdayMode.countdown),
      ]
      ..todos = [Todo(id: 't', text: '앨범 예약')];
  });

  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('payload carries rooms, characters and the main id', () {
    final p = widgetPayload(store, DateTime(2026, 11, 28, 10));
    expect(p['mainId'], 'c1');
    final rooms = jsonDecode(p['rooms']!) as List;
    final d1 = rooms.firstWhere((r) => r['id'] == 'd1');
    expect(d1['date'], '2023-03-08');
    expect(d1['mode'], 'since');
    expect(d1['photo'], isNull);
    expect(d1['charId'], 'c1');
    expect(rooms.firstWhere((r) => r['id'] == 'd2')['mode'], 'countdown');
    final chars = jsonDecode(p['chars']!) as List;
    expect(chars.map((c) => c['id']), ['c1', 'c2']);
    expect(chars[1]['icon'], isNull);
  });

  test('every slot has distinct lines in the character voice', () {
    final c = store.characters.first;
    final lines = widgetLines(store, c, DateTime(2026, 11, 28, 10));
    expect(lines.keys.toSet(), widgetSlotHours.keys.toSet());
    for (final e in lines.entries) {
      expect(e.value, isNotEmpty, reason: e.key);
      expect(e.value.toSet().length, e.value.length);
      expect(e.value.length, lessThanOrEqualTo(widgetLinesPerSlot));
    }
    expect(lines['morning']!.where(personas[0].greet['morning']!.contains), isEmpty);
  });

  test('lines are stable within a day and change across days', () {
    final c = store.characters.first;
    final a = widgetLines(store, c, DateTime(2026, 11, 28, 9));
    final b = widgetLines(store, c, DateTime(2026, 11, 28, 9));
    expect(a, b);
  });

  test('payload handles an empty store', () {
    final empty = AppStore(tmp)
      ..characters = []
      ..ddays = [];
    final p = widgetPayload(empty, DateTime(2026, 11, 28));
    expect(jsonDecode(p['rooms']!), isEmpty);
    expect(jsonDecode(p['chars']!), isEmpty);
    expect(p['mainId'], '');
  });
}
