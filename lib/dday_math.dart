import 'dart:math';

import 'models.dart';

int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

int sinceCount(Dday d, DateTime today) => daysBetween(d.date, today) + 1;

String ddayLabel(Dday d, DateTime today) {
  if (d.mode == DdayMode.since) {
    final n = sinceCount(d, today);
    return n >= 1 ? '$n일' : 'D-${1 - n}';
  }
  final left = daysBetween(today, d.date);
  if (left > 0) return 'D-$left';
  if (left == 0) return 'D-Day';
  return 'D+${-left}';
}

class Milestone {
  const Milestone(this.label, this.date, this.daysLeft);
  final String label;
  final DateTime date;
  final int daysLeft;
}

List<Milestone> upcomingMilestones(Dday d, DateTime today, {int count = 5}) {
  final t = dateOnly(today);
  if (d.mode == DdayMode.countdown) {
    final left = daysBetween(t, d.date);
    return left >= 0 ? [Milestone(d.title, d.date, left)] : [];
  }
  final out = <Milestone>[];
  final passed = sinceCount(d, t);
  var k = passed < 1 ? 1 : (passed ~/ 100) + 1;
  if (passed >= 1 && passed % 100 == 0) k = passed ~/ 100;
  for (var i = 0; i < count; i++, k++) {
    final date = DateTime(d.date.year, d.date.month, d.date.day + 100 * k - 1);
    out.add(Milestone('${100 * k}일', date, daysBetween(t, date)));
  }
  for (var y = 1; y <= 100; y++) {
    final date = DateTime(d.date.year + y, d.date.month, d.date.day);
    final left = daysBetween(t, date);
    if (left < 0) continue;
    out.add(Milestone('$y주년', date, left));
    if (out.where((m) => m.label.endsWith('주년')).length >= 2) break;
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out.take(count).toList();
}

class Timeline {
  const Timeline(this.past, this.future);
  final List<Milestone> past;
  final List<Milestone> future;
}

Timeline timelineOf(Dday d, DateTime today, {int past = 2, int future = 6}) {
  final t = dateOnly(today);
  if (d.mode == DdayMode.countdown) {
    final m = Milestone(d.title, d.date, daysBetween(t, d.date));
    return m.daysLeft >= 0 ? Timeline(const [], [m]) : Timeline([m], const []);
  }
  final all = <Milestone>[Milestone('시작', d.date, daysBetween(t, d.date))];
  final passed = sinceCount(d, t);
  final maxK = (passed < 1 ? 0 : passed ~/ 100) + future + 1;
  for (var k = 1; k <= maxK; k++) {
    final date = DateTime(d.date.year, d.date.month, d.date.day + 100 * k - 1);
    all.add(Milestone('${100 * k}일', date, daysBetween(t, date)));
  }
  final maxY = (passed < 1 ? 0 : passed ~/ 365) + 3;
  for (var y = 1; y <= maxY; y++) {
    final date = DateTime(d.date.year + y, d.date.month, d.date.day);
    all.add(Milestone('$y주년', date, daysBetween(t, date)));
  }
  all.sort((a, b) => a.date.compareTo(b.date));
  final before = all.where((m) => m.daysLeft < 0).toList();
  final after = all.where((m) => m.daysLeft >= 0).take(future).toList();
  return Timeline(before.length > past ? before.sublist(before.length - past) : before, after);
}

List<Milestone> milestonesWithin(Dday d, DateTime today, int days) {
  final t = dateOnly(today);
  if (d.mode == DdayMode.countdown) {
    final left = daysBetween(t, d.date);
    return left >= 0 && left < days ? [Milestone(d.title, d.date, left)] : [];
  }
  final out = <Milestone>[];
  final passed = sinceCount(d, t);
  final firstK = max(1, (passed + 99) ~/ 100);
  final lastK = (passed + days - 1) ~/ 100;
  for (var k = firstK; k <= lastK; k++) {
    final date = DateTime(d.date.year, d.date.month, d.date.day + 100 * k - 1);
    out.add(Milestone('${100 * k}일', date, daysBetween(t, date)));
  }
  for (var y = max(1, t.year - d.date.year); y <= t.year - d.date.year + 1; y++) {
    final date = DateTime(d.date.year + y, d.date.month, d.date.day);
    final left = daysBetween(t, date);
    if (left >= 0 && left < days) out.add(Milestone('$y주년', date, left));
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}
