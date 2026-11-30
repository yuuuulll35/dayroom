import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:home_widget/home_widget.dart';

import 'care.dart';
import 'lines.dart';
import 'media.dart';
import 'models.dart';
import 'notifier.dart';
import 'store.dart';

const widgetSlotHours = {'morning': 8, 'lunch': 12, 'afternoon': 15, 'evening': 19, 'night': 23};
const widgetLinesPerSlot = 6;

const _providers = [
  'com.gain.dayroom.RoomWidgetProvider',
  'com.gain.dayroom.StealthWidgetProvider',
  'com.gain.dayroom.CharacterWidgetProvider',
];

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Map<String, List<String>> widgetLines(AppStore s, Character c, DateTime now) {
  if (s.isAsleep(c)) {
    return {
      for (final k in widgetSlotHours.keys) k: [asleepLine],
    };
  }
  final out = <String, List<String>>{};
  final rng = Random(Object.hash(c.id, now.year, now.month, now.day));
  final ddays = talkRoomsOf(s, c);
  for (final e in widgetSlotHours.entries) {
    final at = DateTime(now.year, now.month, now.day, e.value);
    final seen = <String>{};
    for (var i = 0; i < widgetLinesPerSlot * 4 && seen.length < widgetLinesPerSlot; i++) {
      seen.add(
        generateLine(
          character: c,
          settings: c.notify,
          at: at,
          ddays: ddays,
          todos: s.todos,
          rng: rng,
          care: careAt(c, at.isBefore(now) ? now : at),
          weather: s.weatherAt(at),
        ),
      );
    }
    out[e.key] = seen.toList();
  }
  return out;
}

Map<String, String> widgetPayload(AppStore s, DateTime now) {
  final rooms = [
    for (final d in s.sortedDdays)
      {
        'id': d.id,
        'title': d.title,
        'date': _date(d.date),
        'mode': d.mode.name,
        'emoji': d.emoji,
        'showIcon': d.style.showIcon,
        'color': d.color,
        'photo': d.photoPath != null && File(d.photoPath!).existsSync() ? d.photoPath : null,
        'focusY': d.photoFocusY,
        'overlayColor': d.style.overlayColor,
        'overlayOpacity': d.style.overlayOpacity,
        'charId': d.characterId,
      },
  ];
  final chars = [
    for (final c in s.characters)
      {
        'id': c.id,
        'name': c.name,
        'emoji': c.emoji,
        'icon': c.imagePath != null && File(iconPathFor(c.imagePath!)).existsSync() ? iconPathFor(c.imagePath!) : null,
        'lines': widgetLines(s, c, now),
      },
  ];
  return {'rooms': jsonEncode(rooms), 'chars': jsonEncode(chars), 'mainId': s.mainCharacter?.id ?? ''};
}

class WidgetSync {
  WidgetSync(this.store) {
    store.addListener(_onChange);
  }

  final AppStore store;
  Timer? _debounce;

  void _onChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), push);
  }

  Future<void> push() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      for (final e in widgetPayload(store, DateTime.now()).entries) {
        await HomeWidget.saveWidgetData<String>(e.key, e.value);
      }
      for (final p in _providers) {
        await HomeWidget.updateWidget(qualifiedAndroidName: p);
      }
    } catch (_) {}
  }
}
