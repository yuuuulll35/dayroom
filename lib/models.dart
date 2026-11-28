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
  };

  factory Dday.fromJson(Map<String, dynamic> j) => Dday(
    id: j['id'],
    title: j['title'],
    date: dateOnly(DateTime.parse(j['date'])),
    mode: DdayMode.values.byName(j['mode'] ?? 'since'),
    emoji: j['emoji'] ?? '❤️',
    color: j['color'] ?? 0xFFF4B6C2,
    pinned: j['pinned'] ?? false,
    characterId: j['characterId'],
    photoPath: j['photoPath'],
    photoFocusY: (j['photoFocusY'] ?? 0).toDouble(),
    style: j['style'] == null ? null : DdayStyle.fromJson(j['style']),
    milestoneAlert: j['milestoneAlert'] ?? true,
  );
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
    showIcon: j['showIcon'] ?? true,
    overlayColor: j['overlayColor'] ?? 0xFF000000,
    overlayOpacity: (j['overlayOpacity'] ?? 0.42).toDouble(),
    blur: j['blur'] ?? true,
    font: FaceFont.values.asNameMap()[j['font']] ?? FaceFont.light,
    fontColor: j['fontColor'],
    fontScale: (j['fontScale'] ?? 1.0).toDouble(),
  );
}

class DiaryEntry {
  DiaryEntry({required this.id, required this.ddayId, required this.date, required this.text, List<String>? photos})
    : photos = photos ?? [];

  final String id;
  final String ddayId;
  DateTime date;
  String text;
  List<String> photos;

  Map<String, dynamic> toJson() => {
    'id': id,
    'ddayId': ddayId,
    'date': date.toIso8601String(),
    'text': text,
    'photos': photos,
  };

  factory DiaryEntry.fromJson(Map<String, dynamic> j) => DiaryEntry(
    id: j['id'],
    ddayId: j['ddayId'],
    date: dateOnly(DateTime.parse(j['date'])),
    text: j['text'] ?? '',
    photos: List<String>.from(j['photos'] ?? const []),
  );
}

class Todo {
  Todo({required this.id, required this.text, this.done = false});

  final String id;
  String text;
  bool done;

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'done': done};

  factory Todo.fromJson(Map<String, dynamic> j) => Todo(id: j['id'], text: j['text'], done: j['done'] ?? false);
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
    'weatherLines': weatherLines,
    'timeLines': timeLines,
  };

  factory Character.fromJson(Map<String, dynamic> j) => Character(
    id: j['id'] ?? 'main',
    name: j['name'] ?? '모리',
    callMe: j['callMe'] ?? '',
    emoji: j['emoji'] ?? '🐥',
    imagePath: j['imagePath'],
    customLines: List<String>.from(j['customLines'] ?? const []),
    notify: j['notify'] == null ? null : NotifySettings.fromJson(j['notify']),
    full: (j['full'] ?? 80).toDouble(),
    fun: (j['fun'] ?? 80).toDouble(),
    careAt: j['careAt'] == null ? null : DateTime.tryParse(j['careAt']),
    persona: j['persona'] is int ? (j['persona'] as int).clamp(0, 9) : 0,
    wing: j['persona'] is int && j['wing'] is int ? validWing(j['persona'], j['wing']) : 0,
    weatherLines: _weatherLines(j['weatherLines']),
    timeLines: _keyedLines(j['timeLines'], slotKeys),
  );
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
      for (final v in (j['fixedTimes'] as List?) ?? const [480, 1380])
        if (v is int && v >= 0 && v < 1440) v,
    }.toList()..sort();
    var start = j['randomStart'] is int ? (j['randomStart'] as int).clamp(0, 1439) : 600;
    var end = j['randomEnd'] is int ? (j['randomEnd'] as int).clamp(0, 1439) : 1320;
    if (end <= start) {
      start = 600;
      end = 1320;
    }
    return NotifySettings(
      enabled: j['enabled'] ?? true,
      fixedTimes: times.take(12).toList(),
      randomPerDay: j['randomPerDay'] is int ? (j['randomPerDay'] as int).clamp(0, 10) : 2,
      randomStart: start,
      randomEnd: end,
      useGreeting: j['useGreeting'] ?? true,
      useDday: j['useDday'] ?? true,
      useTodo: j['useTodo'] ?? true,
      useCustom: j['useCustom'] ?? true,
      useCare: j['useCare'] ?? true,
      useWeather: j['useWeather'] ?? true,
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
      final lines = [
        for (final s in v)
          if (s is String && s.trim().isNotEmpty) s,
      ];
      if (lines.isNotEmpty) out[k] = lines;
    }
  }
  return out;
}
