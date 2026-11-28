import 'dart:math';

import 'models.dart';
import 'persona.dart';

const fullDropPerHour = 4.0;
const funDropPerHour = 3.0;
const nightFactor = 0.3;
const lowStat = 30.0;
const highStat = 80.0;

class CareState {
  const CareState(this.full, this.fun);
  final double full;
  final double fun;

  bool get hungry => full < lowStat;
  bool get bored => fun < lowStat;
  bool get happy => full >= highStat && fun >= highStat;

  String get word {
    if (hungry && bored) return '섭섭해함';
    if (hungry) return '배고파함';
    if (bored) return '심심해함';
    if (happy) return '기분 좋음';
    return '평온함';
  }
}

double _clamp(double v) => v.clamp(0, 100).toDouble();

bool _night(int hour) => hour >= 1 && hour < 8;

CareState careAt(Character c, DateTime at) {
  final from = c.careAt;
  if (from == null || !at.isAfter(from)) return CareState(c.full, c.fun);
  var full = c.full;
  var fun = c.fun;
  var t = from;
  final end = at.isAfter(from.add(const Duration(hours: 72))) ? from.add(const Duration(hours: 72)) : at;
  while (t.isBefore(end)) {
    final next = DateTime(t.year, t.month, t.day, t.hour + 1);
    final stop = next.isAfter(end) ? end : next;
    final hours = stop.difference(t).inSeconds / 3600;
    final f = _night(t.hour) ? nightFactor : 1.0;
    full -= fullDropPerHour * hours * f;
    fun -= funDropPerHour * hours * f;
    t = stop;
  }
  if (at.isAfter(end)) {
    full = 0;
    fun = 0;
  }
  return CareState(_clamp(full), _clamp(fun));
}

void applyCare(Character c, DateTime now, {double full = 0, double fun = 0}) {
  final s = careAt(c, now);
  c.full = _clamp(s.full + full);
  c.fun = _clamp(s.fun + fun);
  c.careAt = now;
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int streakOf(Set<String> days, DateTime today) {
  var n = 0;
  var d = DateTime(today.year, today.month, today.day);
  while (days.contains(dayKey(d))) {
    n++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return n;
}

const foods = ['🍙', '🍓', '🍰', '🍜', '🍪', '🥐', '🍡', '🍑'];
const toys = ['🧶', '⚽', '🎵', '🪁', '🎈', '🫧'];

String feedReaction(CareState before, String food, Random rng, [Persona? p]) {
  final v = p ?? personas[0];
  final lines = before.full >= 90 ? v.full : (before.hungry ? v.fedHungry : v.fed);
  return fill(pick(lines, rng), food: food);
}

String playReaction(CareState before, String toy, Random rng, [Persona? p]) {
  final v = p ?? personas[0];
  final lines = before.bored ? v.playBored : (before.fun >= 90 ? v.tired : v.played);
  return fill(pick(lines, rng), toy: toy);
}

String? careLine(CareState s, Random rng, [Persona? p]) {
  final v = p ?? personas[0];
  if (s.hungry && s.bored) return pick(v.lonely, rng);
  if (s.hungry) return pick(v.hungry, rng);
  if (s.bored) return pick(v.bored, rng);
  if (s.happy) return pick(v.happy, rng);
  return null;
}

String checkInLine(int streak, [Persona? p]) {
  final v = (p ?? personas[0]).checkIn;
  if (streak <= 1) return v[0];
  return fill(streak < 30 ? v[1] : v[2], n: streak);
}

int careHearts(double value) => value <= 0 ? 0 : (value / 20).ceil().clamp(0, 5);
