import 'dart:math';

import 'dday_math.dart';
import 'diary_lines.dart';
import 'lines.dart';
import 'models.dart';
import 'persona.dart';
import 'store.dart';

Character? diaryResponder(AppStore s, List<String> ddayIds) {
  for (final id in ddayIds) {
    final d = s.ddayById(id);
    if (d == null || d.hidden) continue;
    final c = s.characterById(d.characterId);
    if (c != null && !s.isAsleep(c)) return c;
  }
  final m = s.mainCharacter;
  if (m != null && !s.isAsleep(m)) return m;
  return null;
}

String _fill(String line, {String label = '', int n = 0}) {
  final withIs = line.replaceAll('{label}이에요', isWord(label, true));
  final copula = withIs.replaceAll('{label}이', hasBatchim(label) ? '$label이' : label);
  return copula.replaceAll('{label}', label).replaceAll('{n}', '$n');
}

String? _situation(AppStore s, DiaryEntry e, DateTime now, bool yo, Random rng) {
  final lines = yo ? diarySituationsYo : diarySituations;
  String say(String key, {String label = '', int n = 0}) => _fill(pick(lines[key]!, rng), label: label, n: n);
  Milestone? soonest;
  for (final id in e.ddayIds) {
    final d = s.ddayById(id);
    if (d == null || d.hidden) continue;
    final ms = upcomingMilestones(d, e.date, count: 1);
    if (ms.isEmpty) continue;
    if (soonest == null || ms.first.daysLeft < soonest.daysLeft) soonest = ms.first;
  }
  if (soonest != null && soonest.daysLeft == 0) return say('milestoneToday', label: soonest.label);
  if (soonest != null && soonest.daysLeft <= 7) return say('milestoneSoon', label: soonest.label, n: soonest.daysLeft);
  if (e.photos.isNotEmpty) return say('photo');
  if (daysBetween(e.date, now) == 0 && now.hour >= 1 && now.hour < 5) return say('late');
  final others = s.diary.where((x) => x.id != e.id && x.date.isBefore(e.date)).map((x) => x.date).toList();
  if (others.isNotEmpty) {
    final last = others.reduce((a, b) => a.isAfter(b) ? a : b);
    if (daysBetween(last, e.date) > 14) return say('comeback');
  }
  final days = {for (final x in s.diary) dateOnly(x.date)};
  var streak = 1;
  var d = dateOnly(e.date);
  while (days.contains(DateTime(d.year, d.month, d.day - 1))) {
    streak++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  if (streak >= 3) return say('streak', n: streak);
  return null;
}

DiaryReply? makeDiaryReply(AppStore s, DiaryEntry e, DateTime now, Random rng) {
  final c = diaryResponder(s, e.ddayIds);
  if (c == null) return null;
  final v = voiceOf(c, rng);
  final table = (v.polite ? diaryRepliesYo : diaryReplies)[v.type] ?? (v.polite ? diaryRepliesYo : diaryReplies)[0]!;
  String text;
  if (e.moods.isNotEmpty) {
    text = pick(table[e.moods[rng.nextInt(e.moods.length)]]!, rng);
  } else {
    text = _situation(s, e, now, v.polite, rng) ?? pick(table['none']!, rng);
  }
  return DiaryReply(characterId: c.id, name: c.name, emoji: c.emoji, text: text);
}
