import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'care.dart';
import 'media.dart';
import 'dday_math.dart';
import 'limits.dart';
import 'lines.dart';
import 'models.dart';
import 'store.dart';
import 'platform/push.dart' show pushPermission;
import 'web_notices.dart';

const scheduleDays = 14;
const maxScheduled = 200;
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
  return own.isEmpty ? s.visibleDdays : own;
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
  final mainId = s.mainCharacter?.id;
  final allowed =
      (s.characters.where((c) => c.notify.enabled).toList()
            ..sort((a, b) => (a.id == mainId ? 0 : 1).compareTo(b.id == mainId ? 0 : 1)))
          .take(notifyMaxCount)
          .map((c) => c.id)
          .toSet();
  final chars = only == null ? s.characters : [only];
  for (final c in chars) {
    final n = c.notify;
    if (!n.enabled || !allowed.contains(c.id) || s.isAsleep(c)) continue;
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
  for (final d in s.visibleDdays) {
    final id = d.characterId;
    if (id != null) (rooms[id] ??= []).add(d);
  }
  final ddayCache = <Object, List<String>>{};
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
          ddays: rooms[sl.character.id] ?? s.visibleDdays,
          todos: s.todos,
          rng: Random(sl.seed),
          care: careAt(sl.character, sl.at),
          weather: s.weatherAt(sl.at),
          ddayCache: ddayCache,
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
    if (!d.milestoneAlert || d.hidden) continue;
    final sender = s.characterById(d.characterId) ?? s.mainCharacter ?? Character(name: 'dayroom', emoji: '📅');
    final ms = milestonesWithin(d, now, scheduleDays + 1);
    for (var mi = 0; mi < ms.length && mi < 20; mi++) {
      final m = ms[mi];
      final countdown = d.mode == DdayMode.countdown;
      final yo = sender.tone != 0;
      final dayOf = DateTime(m.date.year, m.date.month, m.date.day, 9);
      final eve = DateTime(m.date.year, m.date.month, m.date.day - 1, 21);
      final id = _milestoneIdBase + di * 100 + mi * 2;
      if (dayOf.isAfter(now)) {
        out.add(
          PlannedNotice(
            id,
            dayOf,
            sender,
            countdown
                ? '오늘이 바로 ${isWord(d.title, yo)}!'
                : '오늘 ${d.title} ${isWord(m.label, yo)}! ${yo ? '축하해요' : '축하해'} 🎉',
          ),
        );
      }
      if (eve.isAfter(now)) {
        out.add(
          PlannedNotice(
            id + 1,
            eve,
            sender,
            countdown
                ? '내일이 ${isWord(d.title, yo)}. ${yo ? '준비됐어요?' : '준비됐어?'}'
                : '내일은 ${d.title} ${isWord(m.label, yo)}',
          ),
        );
      }
    }
  }
  return out;
}

String webNoticeProblem(Notifier n) =>
    webNoticeText(supported: n.web?.supported ?? false, standalone: n.web?.standalone ?? false, permission: pushPermission());

class Notifier {
  Notifier(this.store);

  final AppStore store;
  late final _plugin = FlutterLocalNotificationsPlugin();
  Timer? _debounce;
  bool _ready = false;
  Future<void>? _init;
  final WebNotices? web = kIsWeb ? WebNotices() : null;

  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    if (web != null) {
      await web!.init();
      _ready = true;
      store.addListener(_onChange);
      return;
    }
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
      kIsWeb ? null : _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<bool> requestPermission() async {
    final w = web;
    if (w != null) {
      final ok = await w.enable();
      await init();
      if (ok) await reschedule();
      return ok;
    }
    await init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  Future<bool> exactAllowed() async => kIsWeb || (await _android?.canScheduleExactNotifications() ?? false);

  Future<void> requestExact() async {
    if (kIsWeb) return;
    await _android?.requestExactAlarmsPermission();
    await reschedule();
  }

  void _onChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), reschedule);
  }

  static const _chars = MethodChannel('dayroom/chars');
  Map<String, String> _avatars = {};
  Set<String> _shortcuts = {};

  Future<void> _syncCharacters() async {
    final mainId = store.mainCharacter?.id;
    final ordered = [...store.characters]
      ..sort((a, b) {
        int rank(Character c) => c.id == mainId ? 0 : (c.notify.enabled ? 1 : 2);
        return rank(a).compareTo(rank(b));
      });
    try {
      final r = await _chars.invokeMapMethod<String, Object?>('sync', [
        for (final c in ordered)
          {
            'id': c.id,
            'name': c.name,
            'emoji': c.emoji,
            'icon': c.imagePath != null && File(iconPathFor(c.imagePath!)).existsSync()
                ? iconPathFor(c.imagePath!)
                : null,
          },
      ]);
      final avatars = r?['avatars'];
      final shortcuts = r?['shortcuts'];
      _avatars = avatars is Map ? {for (final e in avatars.entries) '${e.key}': '${e.value}'} : {};
      _shortcuts = shortcuts is List ? {for (final s in shortcuts) '$s'} : {};
    } catch (_) {
      _avatars = {};
      _shortcuts = {};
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
        shortcutId: _shortcuts.contains(c.id) ? 'char_${c.id}' : null,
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

  bool _running = false;
  bool _again = false;
  int _count = 0;
  Map<int, String>? _sent;

  Future<File> get _sentFile async => File('${(await store.dir).path}/scheduled.json');

  Future<int> reschedule() async {
    if (!_ready || !store.loaded) return 0;
    if (_running) {
      _again = true;
      return _count;
    }
    _running = true;
    try {
      do {
        _again = false;
        _count = await _rescheduleOnce();
      } while (_again);
    } finally {
      _running = false;
    }
    return _count;
  }

  Future<int> _rescheduleOnce() async {
    final w = web;
    if (w != null) {
      if (!w.subscribed) return 0;
      final plan = planNotices(store, DateTime.now());
      await w.upload([for (final p in plan) WebNoticeItem(p.at, _title(p.character), p.body)]);
      return plan.length;
    }
    await _syncCharacters();
    final plan = planNotices(store, DateTime.now());
    final exact = await exactAllowed();
    final mode = exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    final pending = {for (final r in await _plugin.pendingNotificationRequests()) r.id};
    var sent = _sent;
    if (sent == null) {
      sent = <int, String>{};
      try {
        final raw = jsonDecode(await (await _sentFile).readAsString());
        if (raw is Map) {
          for (final e in raw.entries) {
            final id = int.tryParse('${e.key}');
            if (id != null && e.value is String) sent[id] = e.value as String;
          }
        }
      } catch (_) {}
    }
    sent.removeWhere((id, _) => !pending.contains(id));
    final next = <int, String>{};
    for (final p in plan) {
      next[p.id] = [
        p.at.millisecondsSinceEpoch,
        p.character.id,
        p.character.name,
        p.body,
        _avatars[p.character.id] ?? '',
        _shortcuts.contains(p.character.id),
        exact,
      ].join('|');
    }
    for (final id in pending) {
      if (!next.containsKey(id)) await _plugin.cancel(id: id);
    }
    for (final p in plan) {
      if (sent[p.id] == next[p.id]) continue;
      await _plugin.zonedSchedule(
        id: p.id,
        scheduledDate: tz.TZDateTime.from(p.at, tz.local),
        notificationDetails: _details(p.character, p.body, p.at),
        androidScheduleMode: mode,
        title: _title(p.character),
        body: p.body,
      );
    }
    _sent = next;
    try {
      await (await _sentFile).writeAsString(jsonEncode({for (final e in next.entries) '${e.key}': e.value}));
    } catch (_) {}
    return plan.length;
  }

  Future<bool> sendNow(Character c) async {
    await init();
    final body = lineFor(store, c, DateTime.now(), Random());
    final w = web;
    if (w != null) return w.sendTest(_title(c), body);
    if (_avatars.isEmpty) await _syncCharacters();
    await _plugin.show(id: 0, title: _title(c), body: body, notificationDetails: _details(c, body, DateTime.now()));
    return true;
  }
}
