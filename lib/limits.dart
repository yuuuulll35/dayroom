import 'package:characters/characters.dart';

const titleMax = 40;
const characterNameMax = 12;
const callMeMax = 8;
const lineMax = 80;
const linesMaxCount = 500;
const diaryMax = 3000;
const todoMax = 100;
const todosMaxCount = 500;
const fixedTimesMax = 12;
const charactersMaxCount = 30;
const ddaysMaxCount = 300;

final _plainChar = RegExp(r'^[\p{L}\p{N}\p{P}\s]$', unicode: true);

String? singleEmoji(String input) {
  final t = input.trim();
  if (t.isEmpty) return null;
  final g = t.characters.first;
  if (_plainChar.hasMatch(g)) return null;
  return g;
}

String clean(String input, int max) {
  final t = input.trim().replaceAll(RegExp(r'\s+'), ' ');
  return t.characters.length > max ? t.characters.take(max).toString() : t;
}
