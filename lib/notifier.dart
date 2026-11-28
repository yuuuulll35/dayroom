import 'dart:io';
import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'care.dart';
import 'media.dart';
import 'dday_math.dart';
import 'lines.dart';
import 'models.dart';
import 'store.dart';

const scheduleDays = 14;
const maxScheduled = 450;
const _maxPerDay = 30;

class PlannedNotice {
  const PlannedNotice(this.id, this.at, this.character, this.body);
  final int id;
  final DateTime at;
  final Character character;
  final String body;
}

List<Dday> talkRoomsOf(AppStore s, Character c) {
  final own = s.roomsOf(c.id);
  return own.isEmpty ? s.ddays : own;
}

String lineFor(AppStore s, Character c, DateTime at, Random rng) => generateLine(
  character: c,
  settings: c.notify,
  at: at,
  ddays: talkRoomsOf(s, c),
  todos: s.todos,
  rng: rng,
  care: careAt(c, at),
  weather: s.weatherAt(at),
);

int _stableHash(String s) {
  var h = 0;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) & 0x7FFFFFFF;
  }
  return h & 0xFFFF;
}

class _Slot {
  const _Slot(this.id, this.at, this.character, this.seed);
  final int id;
  final DateTime at;
  final Character character;
  final int seed;
}

List<PlannedNotice> planNotices(AppStore s, DateTime now, {Character? only}) {
  final milestones = only == null ? planMilestoneNotices(s, now) : <PlannedNotice>[];
  final slots = <_Slot>[];
  final chars = only == null ? s.characters : [only];
  for (final c in chars) {
    final n = c.notify;
    if (!n.enabled) continue;
    final charSeed = _stableHash(c.id);
    final slot = s.characters.indexOf(c);
    for (var day = 0; day < scheduleDays; day++) {
      final date = DateTime(now.year, now.month, now.day + day);
      final seed = date.year * 10000 + date.month * 100 + date.day;
      final dayRng = Random(seed * 31 + charSeed + n.randomPerDay + n.randomStart + n.randomEnd);
      final minutes = <int>{
        ...n.fixedTimes,
        ...randomMinutes(n.randomPerDay, n.randomStart, n.randomEnd, dayRng),
      }.toList()..sort();
      for (var i = 0; i < minutes.length && i < _maxPerDay; i++) {
        final at = DateTime(date.year, date.month, date.day, minutes[i] ~/ 60, minutes[i] % 60);
        if (!at.isAfter(now)) continue;
        final id = (slot * scheduleDays + day) * _maxPerDay + i + 1;
        slots.add(_Slot(id, at, c, seed * 1440 + minutes[i] + charSeed));
      }
    }
  }
  slots.sort((a, b) => a.at.compareTo(b.at));
  final room = max(0, maxScheduled - milestones.length);
  final kept = slots.length > room ? slots.sublist(0, room) : slots;

  final rooms = <String, List<Dday>>{};
  for (final d in s.ddays) {
    final id = d.characterId;
    if (id != null) (rooms[id] ??= []).add(d);
  }
  final out = <PlannedNotice>[
    for (final sl in kept)
      PlannedNotice(
        sl.id,
        sl.at,
        sl.character,
        generateLine(
          character: sl.character,
          settings: sl.character.notify,
          at: sl.at,
          ddays: rooms[sl.character.id] ?? s.ddays,
          todos: s.todos,
          rng: Random(sl.seed),
          care: careAt(sl.character, sl.at),
          weather: s.weatherAt(sl.at),
        ),
      ),
    ...milestones.take(maxScheduled),
  ];
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

const _milestoneIdBase = 1000000;

List<PlannedNotice> planMilestoneNotices(AppStore s, DateTime now) {
  final out = <PlannedNotice>[];
  for (var di = 0; di < s.ddays.length; di++) {
    final d = s.ddays[di];
    if (!d.milestoneAlert) continue;
    final sender = s.characterById(d.characterId) ?? s.mainCharacter ?? Character(name: 'dayroom', emoji: '📅');
    final ms = milestonesWithin(d, now, scheduleDays + 1);
    for (var mi = 0; mi < ms.length && mi < 20; mi++) {
      final m = ms[mi];
      final countdown = d.mode == DdayMode.countdown;
      final dayOf = DateTime(m.date.year, m.date.month, m.date.day, 9);
      final eve = DateTime(m.date.year, m.date.month, m.date.day - 1, 21);
      final id = _milestoneIdBase + di * 100 + mi * 2;
      if (dayOf.isAfter(now)) {
        out.add(
          PlannedNotice(
            id,
            dayOf,
            sender,
            countdown ? '오늘이 바로 ${d.title}${hasBatchim(d.title) ? '이야' : '야'}!' : '오늘 ${d.title} ${m.label}이야! 축하해 🎉',
          ),
        );
      }
      if (eve.isAfter(now)) {
        out.add(
          PlannedNotice(
            id + 1,
            eve,
            sender,
            countdown ? '내일이 ${d.title}${hasBatchim(d.title) ? '이야' : '야'}. 준비됐어?' : '내일은 ${d.title} ${m.label}이야',
          ),
        );
      }
    }
  }
  return out;
}

class Notifier {
  Notifier(this.store);

  final AppStore store;
  final _plugin = FlutterLocalNotificationsPlugin();
  Timer? _debounce;
  bool _ready = false;

  Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_dayroom')),
    );
    _ready = true;
    store.addListener(_onChange);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<bool> requestPermission() async => await _android?.requestNotificationsPermission() ?? false;

  Future<bool> exactAllowed() async => await _android?.canScheduleExactNotifications() ?? false;

  Future<void> requestExact() async {
    await _android?.requestExactAlarmsPermission();
    await reschedule();
  }

  void _onChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), reschedule);
  }

  static const _chars = MethodChannel('dayroom/chars');
  Map<String, String> _avatars = {};

  Future<void> _syncCharacters() async {
    try {
      final r = await _chars.invokeMapMethod<String, String>('sync', [
        for (final c in store.characters)
          {
            'id': c.id,
            'name': c.name,
            'emoji': c.emoji,
            'icon': c.imagePath != null && File(iconPathFor(c.imagePath!)).existsSync()
                ? iconPathFor(c.imagePath!)
                : null,
          },
      ]);
      _avatars = r ?? {};
    } catch (_) {
      _avatars = {};
    }
  }

  NotificationDetails _details(Character c, String body, DateTime at) {
    final avatar = _avatars[c.id];
    final sender = Person(
      name: c.name,
      key: c.id,
      important: true,
      icon: avatar == null ? null : BitmapFilePathAndroidIcon(avatar),
    );
    final me = c.callMe.trim();
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'character',
        '캐릭터 알림',
        channelDescription: '캐릭터가 보내는 메시지',
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_dayroom',
        category: AndroidNotificationCategory.message,
        shortcutId: avatar == null ? null : 'char_${c.id}',
        largeIcon: avatar == null ? null : FilePathAndroidBitmap(avatar),
        styleInformation: MessagingStyleInformation(
          Person(name: me.isEmpty ? '나' : me, key: 'me'),
          groupConversation: false,
          messages: [Message(body, at, sender)],
        ),
      ),
    );
  }

  String _title(Character c) => c.name;

  Future<int> reschedule() async {
    if (!_ready || !store.loaded) return 0;
    await _syncCharacters();
    await _plugin.cancelAllPendingNotifications();
    final plan = planNotices(store, DateTime.now());
    final mode = await exactAllowed()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    for (final p in plan) {
      await _plugin.zonedSchedule(
        id: p.id,
        scheduledDate: tz.TZDateTime.from(p.at, tz.local),
        notificationDetails: _details(p.character, p.body, p.at),
        androidScheduleMode: mode,
        title: _title(p.character),
        body: p.body,
      );
    }
    return plan.length;
  }

  Future<void> sendNow(Character c) async {
    final body = lineFor(store, c, DateTime.now(), Random());
    if (_avatars.isEmpty) await _syncCharacters();
    await _plugin.show(id: 0, title: _title(c), body: body, notificationDetails: _details(c, body, DateTime.now()));
  }
}
