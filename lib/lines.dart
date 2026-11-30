import 'dart:math';

import 'care.dart';
import 'dday_math.dart';
import 'models.dart';
import 'persona.dart';
import 'weather.dart';

bool hasBatchim(String word) {
  if (word.isEmpty) return false;
  final c = word.runes.last;
  if (c < 0xAC00 || c > 0xD7A3) return false;
  return (c - 0xAC00) % 28 != 0;
}

const asleepLine = '쿨쿨…';

String topic(String name) => hasBatchim(name) ? '$name은' : '$name는';

String withCall(String me, String line) => me.isEmpty ? line : '$me, $line';

Persona voiceOf(Character c, Random rng) => voice(c.persona, c.wing, rng, tone: c.tone, tag: c.tag);

String isWord(String word, bool polite) =>
    polite ? (hasBatchim(word) ? '$word이에요' : '$word예요') : (hasBatchim(word) ? '$word이야' : '$word야');

String withSubject(String name) => hasBatchim(name) ? '$name이' : '$name가';

String timeSlot(int hour) {
  if (hour >= 5 && hour < 11) return 'morning';
  if (hour >= 11 && hour < 14) return 'lunch';
  if (hour >= 14 && hour < 18) return 'afternoon';
  if (hour >= 18 && hour < 22) return 'evening';
  return 'night';
}

const ddaySoonDays = 7;

String? _ddayAbout(Dday d, DateTime at, bool yo) {
  final left = yo ? '남았어요' : '남았어';
  final soon = upcomingMilestones(d, at, count: 1);
  if (soon.isEmpty || soon.first.daysLeft > ddaySoonDays) return null;
  final m = soon.first;
  if (m.daysLeft == 0) {
    return d.mode == DdayMode.countdown
        ? '오늘이 바로 ${isWord(d.title, yo)}!'
        : '오늘 ${d.title} ${isWord(m.label, yo)}! ${yo ? '축하해요' : '축하해'}';
  }
  if (m.daysLeft == 1) {
    return d.mode == DdayMode.countdown ? '내일이 ${isWord(d.title, yo)}!' : '내일이 ${d.title} ${isWord(m.label, yo)}!';
  }
  return d.mode == DdayMode.countdown
      ? '${d.title}까지 ${m.daysLeft}일 $left!'
      : '${d.title} ${m.label}까지 ${m.daysLeft}일 $left!';
}

String? _ddayLine(List<Dday> ddays, DateTime at, Random rng, bool yo, Map<Object, List<String>>? cache) {
  List<String> build() => [for (final d in ddays) ?_ddayAbout(d, at, yo)];
  final lines = cache == null ? build() : cache.putIfAbsent((ddays, at.year, at.month, at.day, yo), build);
  if (lines.isEmpty) return null;
  return lines[rng.nextInt(lines.length)];
}

String? _todoLine(List<Todo> todos, Random rng, Persona p) {
  final open = todos.where((t) => !t.done).toList();
  if (open.isEmpty) return null;
  if (p.type == 0 && open.length >= 3 && rng.nextBool()) {
    return p.polite ? '할 일이 ${open.length}개 남았어요. 하나만 같이 끝내 볼까요?' : '할 일이 ${open.length}개 남았어. 하나만 같이 끝내 볼까?';
  }
  final t = open[rng.nextInt(open.length)];
  return fill(pick(p.todo, rng), todo: t.text);
}

String generateLine({
  required Character character,
  required NotifySettings settings,
  required DateTime at,
  required List<Dday> ddays,
  required List<Todo> todos,
  required Random rng,
  CareState? care,
  WeatherKind? weather,
  Map<Object, List<String>>? ddayCache,
}) {
  final p = voiceOf(character, rng);
  final pool = <String>[];
  if (settings.useCare && care != null) {
    final l = careLine(care, rng, p);
    if (l != null && (care.hungry || care.bored) && rng.nextInt(100) < 65) {
      final me = character.callMe.trim();
      return rng.nextBool() ? withCall(me, l) : l;
    }
    if (l != null) pool.add(l);
  }
  if (settings.useWeather && weather != null) {
    final opts = [...weatherLinesOf(p, weather.name), ...?character.weatherLines[weather.name]];
    if (opts.isNotEmpty) {
      final l = opts[rng.nextInt(opts.length)];
      final urgent = weather == WeatherKind.rain || weather == WeatherKind.snow;
      if (urgent && rng.nextInt(100) < 35) {
        final me = character.callMe.trim();
        return rng.nextBool() ? withCall(me, l) : l;
      }
      pool.add(l);
    }
  }
  if (settings.useGreeting) {
    pool.add(pick(p.greet[timeSlot(at.hour)]!, rng));
  }
  if (settings.useDday) {
    final l = _ddayLine(ddays, at, rng, p.polite, ddayCache);
    if (l != null) pool.add(l);
  }
  if (settings.useTodo) {
    final l = _todoLine(todos, rng, p);
    if (l != null) pool.add(l);
  }
  if (settings.useCustom && character.customLines.isNotEmpty) {
    pool.add(character.customLines[rng.nextInt(character.customLines.length)]);
  }
  final timed = character.timeLines[timeSlot(at.hour)];
  if (settings.useCustom && timed != null && timed.isNotEmpty) {
    final l = timed[rng.nextInt(timed.length)];
    if (rng.nextInt(100) < 40) return l;
    pool.add(l);
  }
  if (pool.isEmpty) {
    pool.add(pick(p.greet[timeSlot(at.hour)]!, rng));
  }
  final line = pool[rng.nextInt(pool.length)];
  final me = character.callMe.trim();
  if (me.isNotEmpty && rng.nextInt(3) == 0) return withCall(me, line);
  return line;
}

List<int> randomMinutes(int count, int start, int end, Random rng) {
  if (count <= 0 || end <= start) return [];
  final span = end - start;
  final gap = span ~/ (count * 2) < 30 ? span ~/ (count * 2) : 30;
  final picked = <int>[];
  var tries = 0;
  while (picked.length < count && tries < 500) {
    tries++;
    final m = start + rng.nextInt(span);
    if (picked.every((p) => (p - m).abs() >= gap)) picked.add(m);
  }
  picked.sort();
  return picked;
}
