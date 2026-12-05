import 'package:characters/characters.dart';

import 'diary_lines.dart';
import 'limits.dart';
import 'persona.dart';

enum DdayMode { since, countdown }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class Dday {
  Dday({
    required this.id,
    required this.title,
    required this.date,
    this.mode = DdayMode.since,
    this.emoji = '❤️',
    this.color = 0xFFF4B6C2,
    this.pinned = false,
    this.characterId,
    this.photoPath,
    this.photoFocusY = 0,
    DdayStyle? style,
    this.milestoneAlert = true,
    this.hidden = false,
  }) : style = style ?? DdayStyle();

  final String id;
  String title;
  DateTime date;
  DdayMode mode;
  String emoji;
  int color;
  bool pinned;
  String? characterId;
  String? photoPath;
  double photoFocusY;
  DdayStyle style;
  bool milestoneAlert;
  bool hidden;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'date': date.toIso8601String(),
    'mode': mode.name,
    'emoji': emoji,
    'color': color,
    'pinned': pinned,
    'characterId': characterId,
    'photoPath': photoPath,
    'photoFocusY': photoFocusY,
    'style': style.toJson(),
    'milestoneAlert': milestoneAlert,
    'hidden': hidden,
  };

  factory Dday.fromJson(Map<String, dynamic> j) {
    final date = _date(j['date']);
    if (date == null) throw const FormatException('bad date');
    final style = _map(j['style']);
    return Dday(
      id: _req(j['id'], 'id'),
      title: _text(j['title'], '제목 없음', titleMax),
      date: dateOnly(date),
      mode: DdayMode.values.asNameMap()[j['mode']] ?? DdayMode.since,
      emoji: j['emoji'] is String ? singleEmoji(j['emoji']) ?? '❤️' : '❤️',
      color: _int(j['color']) ?? 0xFFF4B6C2,
      pinned: _flag(j['pinned'], false),
      characterId: j['characterId'] is String ? j['characterId'] : null,
      photoPath: j['photoPath'] is String ? j['photoPath'] : null,
      photoFocusY: _num(j['photoFocusY'], 0, -1, 1),
      style: style == null ? null : DdayStyle.fromJson(style),
      milestoneAlert: _flag(j['milestoneAlert'], true),
      hidden: _flag(j['hidden'], false),
    );
  }
}

enum FaceLayout { split, bottom, center, corner }

enum FaceFont { sans, light, serif, mono }

class DdayStyle {
  DdayStyle({
    this.layout = FaceLayout.split,
    this.showIcon = true,
    this.overlayColor = 0xFF000000,
    this.overlayOpacity = 0.42,
    this.blur = true,
    this.font = FaceFont.light,
    this.fontColor,
    this.fontScale = 1.0,
  });

  FaceLayout layout;
  bool showIcon;
  int overlayColor;
  double overlayOpacity;
  bool blur;
  FaceFont font;
  int? fontColor;
  double fontScale;

  DdayStyle copy() => DdayStyle.fromJson(toJson());

  Map<String, dynamic> toJson() => {
    'layout': layout.name,
    'showIcon': showIcon,
    'overlayColor': overlayColor,
    'overlayOpacity': overlayOpacity,
    'blur': blur,
    'font': font.name,
    'fontColor': fontColor,
    'fontScale': fontScale,
  };

  factory DdayStyle.fromJson(Map<String, dynamic> j) => DdayStyle(
    layout: FaceLayout.values.asNameMap()[j['layout']] ?? FaceLayout.split,
    showIcon: _flag(j['showIcon'], true),
    overlayColor: _int(j['overlayColor']) ?? 0xFF000000,
    overlayOpacity: _num(j['overlayOpacity'], 0.42, 0, 0.85),
    blur: _flag(j['blur'], true),
    font: FaceFont.values.asNameMap()[j['font']] ?? FaceFont.light,
    fontColor: _int(j['fontColor']),
    fontScale: _num(j['fontScale'], 1.0, 0.8, 1.3),
  );
}

class DiaryReply {
  const DiaryReply({required this.characterId, required this.name, required this.emoji, required this.text});

  final String characterId;
  final String name;
  final String emoji;
  final String text;

  Map<String, dynamic> toJson() => {'characterId': characterId, 'name': name, 'emoji': emoji, 'text': text};

  static DiaryReply? fromJson(Object? v) {
    if (v is! Map) return null;
    final text = v['text'];
    final id = v['characterId'];
    if (text is! String || text.trim().isEmpty || id is! String) return null;
    return DiaryReply(
      characterId: id,
      name: _text(v['name'], '캐릭터', characterNameMax),
      emoji: v['emoji'] is String ? singleEmoji(v['emoji']) ?? '🐥' : '🐥',
      text: _text(text, '', lineMax * 2),
    );
  }
}

final _moodKeys = {for (final m in diaryMoods) m.key};

class DiaryEntry {
  DiaryEntry({
    required this.id,
    required this.date,
    required this.text,
    List<String>? ddayIds,
    List<String>? photos,
    List<String>? moods,
    this.reply,
  }) : ddayIds = {...?ddayIds}.toList(),
       photos = photos ?? [],
       moods = {...?moods}.take(diaryMoodMax).toList();

  final String id;
  DateTime date;
  String text;
  List<String> ddayIds;
  List<String> photos;
  List<String> moods;
  DiaryReply? reply;

  Map<String, dynamic> toJson() => {
    'id': id,
    'ddayIds': ddayIds,
    'date': date.toIso8601String(),
    'text': text,
    'photos': photos,
    'moods': moods,
    if (reply != null) 'reply': reply!.toJson(),
  };

  factory DiaryEntry.fromJson(Map<String, dynamic> j) {
    final raw = j['text'] is String ? j['text'] as String : '';
    final chars = raw.characters;
    final links = <String>[
      if (j['ddayIds'] is List)
        for (final id in j['ddayIds'] as List)
          if (id is String && id.isNotEmpty) id,
      if (j['ddayIds'] is! List && j['ddayId'] is String && (j['ddayId'] as String).isNotEmpty) j['ddayId'] as String,
    ];
    return DiaryEntry(
      id: _req(j['id'], 'id'),
      ddayIds: links.toSet().toList(),
      date: dateOnly(_date(j['date']) ?? DateTime.now()),
      text: chars.length > diaryMax ? chars.take(diaryMax).toString() : raw,
      photos: j['photos'] is List
          ? [
              for (final p in j['photos'] as List)
                if (p is String && p.isNotEmpty) p,
            ]
          : <String>[],
      moods: j['moods'] is List
          ? {
              for (final m in j['moods'] as List)
                if (m is String && _moodKeys.contains(m)) m,
            }.take(diaryMoodMax).toList()
          : <String>[],
      reply: DiaryReply.fromJson(j['reply']),
    );
  }
}

class Todo {
  Todo({required this.id, required this.text, this.done = false});

  final String id;
  String text;
  bool done;

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'done': done};

  factory Todo.fromJson(Map<String, dynamic> j) {
    final text = _text(j['text'], '', todoMax);
    if (text.isEmpty) throw const FormatException('empty todo');
    return Todo(id: _req(j['id'], 'id'), text: text, done: _flag(j['done'], false));
  }
}

class Character {
  Character({
    this.id = 'main',
    this.name = '모리',
    this.callMe = '',
    this.emoji = '🐥',
    this.imagePath,
    List<String>? customLines,
    NotifySettings? notify,
    this.full = 80,
    this.fun = 80,
    this.careAt,
    this.persona = 0,
    this.wing = 0,
    this.tone = 0,
    this.tag = 0,
    Map<String, List<String>>? weatherLines,
    Map<String, List<String>>? timeLines,
  }) : customLines = customLines ?? [],
       weatherLines = weatherLines ?? {},
       timeLines = timeLines ?? {},
       notify = notify ?? NotifySettings();

  final String id;
  String name;
  String callMe;
  String emoji;
  String? imagePath;
  List<String> customLines;
  NotifySettings notify;
  double full;
  double fun;
  DateTime? careAt;
  int persona;
  int wing;
  int tone;
  int tag;
  Map<String, List<String>> weatherLines;
  Map<String, List<String>> timeLines;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'callMe': callMe,
    'emoji': emoji,
    'imagePath': imagePath,
    'customLines': customLines,
    'notify': notify.toJson(),
    'full': full,
    'fun': fun,
    'careAt': careAt?.toIso8601String(),
    'persona': persona,
    'wing': wing,
    'tone': tone,
    'tag': tag,
    'weatherLines': weatherLines,
    'timeLines': timeLines,
  };

  factory Character.fromJson(Map<String, dynamic> j) {
    final notify = _map(j['notify']);
    return Character(
      id: j['id'] is String && (j['id'] as String).isNotEmpty ? j['id'] : 'main',
      name: _text(j['name'], '캐릭터', characterNameMax),
      callMe: _text(j['callMe'], '', callMeMax),
      emoji: j['emoji'] is String ? singleEmoji(j['emoji']) ?? '🐥' : '🐥',
      imagePath: j['imagePath'] is String ? j['imagePath'] : null,
      customLines: _lines(j['customLines']),
      notify: notify == null ? null : NotifySettings.fromJson(notify),
      full: _num(j['full'], 80, 0, 100),
      fun: _num(j['fun'], 80, 0, 100),
      careAt: _date(j['careAt']),
      persona: j['persona'] is int ? (j['persona'] as int).clamp(0, 9) : 0,
      wing: j['persona'] is int && j['wing'] is int ? validWing(j['persona'], j['wing']) : 0,
      tone: validTone(j['tone']),
      tag: validTag(j['tag']),
      weatherLines: _weatherLines(j['weatherLines']),
      timeLines: _keyedLines(j['timeLines'], slotKeys),
    );
  }
}

class NotifySettings {
  NotifySettings({
    this.enabled = true,
    List<int>? fixedTimes,
    this.randomPerDay = 2,
    this.randomStart = 10 * 60,
    this.randomEnd = 22 * 60,
    this.useGreeting = true,
    this.useDday = true,
    this.useTodo = true,
    this.useCustom = true,
    this.useCare = true,
    this.useWeather = true,
  }) : fixedTimes = fixedTimes ?? [8 * 60, 23 * 60];

  bool enabled;
  List<int> fixedTimes;
  int randomPerDay;
  int randomStart;
  int randomEnd;
  bool useGreeting;
  bool useDday;
  bool useTodo;
  bool useCustom;
  bool useCare;
  bool useWeather;

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'fixedTimes': fixedTimes,
    'randomPerDay': randomPerDay,
    'randomStart': randomStart,
    'randomEnd': randomEnd,
    'useGreeting': useGreeting,
    'useDday': useDday,
    'useTodo': useTodo,
    'useCustom': useCustom,
    'useCare': useCare,
    'useWeather': useWeather,
  };

  factory NotifySettings.fromJson(Map<String, dynamic> j) {
    final times = <int>{
      for (final v in (j['fixedTimes'] is List ? j['fixedTimes'] as List : const [480, 1380]))
        if (v is int && v >= 0 && v < 1440) v,
    }.toList()..sort();
    var start = j['randomStart'] is int ? (j['randomStart'] as int).clamp(0, 1439) : 600;
    var end = j['randomEnd'] is int ? (j['randomEnd'] as int).clamp(0, 1439) : 1320;
    if (end <= start) {
      start = 600;
      end = 1320;
    }
    return NotifySettings(
      enabled: _flag(j['enabled'], true),
      fixedTimes: times.take(12).toList(),
      randomPerDay: j['randomPerDay'] is int ? (j['randomPerDay'] as int).clamp(0, 10) : 2,
      randomStart: start,
      randomEnd: end,
      useGreeting: _flag(j['useGreeting'], true),
      useDday: _flag(j['useDday'], true),
      useTodo: _flag(j['useTodo'], true),
      useCustom: _flag(j['useCustom'], true),
      useCare: _flag(j['useCare'], true),
      useWeather: _flag(j['useWeather'], true),
    );
  }
}

const weatherKeys = ['clear', 'cloudy', 'rain', 'snow', 'hot', 'cold'];
const slotKeys = ['morning', 'lunch', 'afternoon', 'evening', 'night'];
const slotNames = {'morning': '아침', 'lunch': '점심', 'afternoon': '오후', 'evening': '저녁', 'night': '밤'};
const slotHours = {'morning': '5~11시', 'lunch': '11~14시', 'afternoon': '14~18시', 'evening': '18~22시', 'night': '22~5시'};

Map<String, List<String>> _weatherLines(Object? raw) => _keyedLines(raw, weatherKeys);

Map<String, List<String>> _keyedLines(Object? raw, List<String> keys) {
  final out = <String, List<String>>{};
  if (raw is! Map) return out;
  for (final k in keys) {
    final v = raw[k];
    if (v is List) {
      final lines = _lines(v);
      if (lines.isNotEmpty) out[k] = lines;
    }
  }
  return out;
}

String _req(Object? v, String field) {
  if (v is String && v.isNotEmpty) return v;
  throw FormatException('missing $field');
}

String _text(Object? v, String fallback, int max) {
  if (v is! String) return fallback;
  final t = clean(v, max);
  return t.isEmpty ? fallback : t;
}

double _num(Object? v, double fallback, double lo, double hi) => v is num ? v.toDouble().clamp(lo, hi) : fallback;

bool _flag(Object? v, bool fallback) => v is bool ? v : fallback;

int? _int(Object? v) => v is int ? v : null;

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

List<String> _lines(Object? v, {int max = lineMax, int count = linesMaxCount}) => v is List
    ? [
        for (final s in v)
          if (s is String && s.trim().isNotEmpty) clean(s, max),
      ].take(count).toList()
    : <String>[];

Map<String, dynamic>? _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;
