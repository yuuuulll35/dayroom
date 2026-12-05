import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'care.dart';
import 'limits.dart';
import 'media.dart';
import 'models.dart';
import 'lines.dart';
import 'platform/local_image.dart';
import 'platform/web_db.dart';
import 'weather.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

class _Saved {
  const _Saved({
    required this.ddays,
    required this.diary,
    required this.todos,
    required this.characters,
    required this.mainCharacterId,
    required this.attendance,
    required this.hideNoticeSeen,
  });

  final List<Dday> ddays;
  final List<DiaryEntry> diary;
  final List<Todo> todos;
  final List<Character>? characters;
  final String? mainCharacterId;
  final Set<String> attendance;
  final bool hideNoticeSeen;
}

class AppStore extends ChangeNotifier {
  AppStore([this._dir]);

  Directory? _dir;
  List<Dday> ddays = [];
  List<DiaryEntry> diary = [];
  List<Todo> todos = [];
  List<Character> characters = [Character()];
  String? mainCharacterId;
  Set<String> attendance = {};
  bool justCheckedIn = false;
  bool hideNoticeSeen = false;
  bool loaded = false;
  Forecast? forecast;

  WeatherKind? weatherAt(DateTime at) => forecast?.kindAt(at);

  void setForecast(Forecast f) {
    forecast = f;
    notifyListeners();
  }

  int get streak => streakOf(attendance, DateTime.now());

  Future<bool> checkIn([DateTime? now]) async {
    final t = now ?? DateTime.now();
    final key = dayKey(t);
    if (attendance.contains(key)) return false;
    attendance.add(key);
    justCheckedIn = true;
    for (final c in characters) {
      applyCare(c, t, fun: 15);
    }
    await save();
    return true;
  }

  String? _lastFood;
  String? _lastToy;

  static String _pickNew(List<String> items, String? last, Random rng) {
    final pool = items.where((e) => e != last).toList();
    return pool[rng.nextInt(pool.length)];
  }

  Future<(String, String)> feed(Character c, Random rng, [DateTime? now]) async {
    final t = now ?? DateTime.now();
    final before = careAt(c, t);
    final food = _pickNew(foods, _lastFood, rng);
    _lastFood = food;
    applyCare(c, t, full: before.full >= 90 ? 0 : 35, fun: 3);
    await save();
    return (feedReaction(before, food, rng, voiceOf(c, rng)), food);
  }

  Future<(String, String)> play(Character c, Random rng, [DateTime? now]) async {
    final t = now ?? DateTime.now();
    final before = careAt(c, t);
    final toy = _pickNew(toys, _lastToy, rng);
    _lastToy = toy;
    applyCare(c, t, fun: before.fun >= 90 ? 0 : 30, full: -5);
    await save();
    return (playReaction(before, toy, rng, voiceOf(c, rng)), toy);
  }

  Future<Directory> get dir async => _dir ??= await getApplicationDocumentsDirectory();

  Future<File> get _file async => File('${(await dir).path}/dayroom.json');

  static List<T> _parseList<T>(Object? raw, T Function(Map<String, dynamic>) parse) {
    if (raw is! List) return [];
    final out = <T>[];
    for (final e in raw) {
      try {
        if (e is Map<String, dynamic>) out.add(parse(e));
      } catch (_) {}
    }
    return out;
  }

  static _Saved? _readSaved(String path) {
    try {
      final f = File(path);
      if (!f.existsSync()) return null;
      return _decodeSaved(f.readAsStringSync());
    } catch (_) {
      return null;
    }
  }

  static _Saved? _decodeSaved(String text) {
    final Object? j;
    try {
      j = jsonDecode(text);
    } catch (_) {
      return null;
    }
    if (j is! Map<String, dynamic>) return null;
    List<Character>? characters;
    if (j['characters'] != null) {
      final cs = _parseList(j['characters'], Character.fromJson);
      if (cs.isNotEmpty) characters = cs;
    } else if (j['character'] is Map<String, dynamic>) {
      try {
        final c = Character.fromJson(j['character']);
        if (j['notify'] is Map<String, dynamic>) c.notify = NotifySettings.fromJson(j['notify']);
        characters = [c];
      } catch (_) {}
    }
    final main = j['mainCharacterId'];
    final att = j['attendance'];
    return _Saved(
      ddays: _parseList(j['ddays'], Dday.fromJson),
      diary: _parseList(j['diary'], DiaryEntry.fromJson),
      todos: _parseList(j['todos'], Todo.fromJson),
      characters: characters,
      mainCharacterId: main is String ? main : null,
      attendance: att is List ? att.whereType<String>().toSet() : {},
      hideNoticeSeen: j['hideNoticeSeen'] == true,
    );
  }

  static Future<_Saved?> _readInBackground(String path) async {
    try {
      return await Isolate.run(() => _readSaved(path));
    } catch (_) {
      return _readSaved(path);
    }
  }

  static const _webKey = '${webPrefix}dayroom.json';
  String? _webLast;

  Future<_Saved?> _loadWeb() async {
    await webPersist();
    final text = await webGetText(_webKey);
    if (text == null) return null;
    final saved = _decodeSaved(text);
    if (saved != null) {
      _webLast = text;
      return saved;
    }
    await webPutText('$_webKey.corrupt-${DateTime.now().millisecondsSinceEpoch}', text);
    final bak = await webGetText('$_webKey.bak');
    return bak == null ? null : _decodeSaved(bak);
  }

  Future<void> load() async {
    _Saved? saved;
    if (kIsWeb) {
      saved = await _loadWeb();
    } else {
      final f = await _file;
      final bak = File('${f.path}.bak');
      saved = await _readInBackground(f.path);
      if (saved == null && await f.exists()) {
        await f.rename('${f.path}.corrupt-${DateTime.now().millisecondsSinceEpoch}');
        saved = await _readInBackground(bak.path);
      }
    }
    if (saved != null) {
      ddays = saved.ddays;
      diary = saved.diary;
      todos = saved.todos;
      if (saved.characters case final cs?) characters = cs;
      mainCharacterId = saved.mainCharacterId;
      capNotifying();
      attendance = saved.attendance;
      hideNoticeSeen = saved.hideNoticeSeen;
      final ids = {for (final d in ddays) d.id};
      for (final e in diary) {
        e.ddayIds.removeWhere((id) => !ids.contains(id));
      }
    }
    loaded = true;
    notifyListeners();
  }

  Future<void>? _writing;
  bool _dirty = false;

  Future<void> save() {
    notifyListeners();
    _dirty = true;
    return _writing ??= _flush();
  }

  Future<void> _flush() async {
    try {
      while (_dirty) {
        _dirty = false;
        final body = jsonEncode({
          'ddays': [for (final d in ddays) d.toJson()],
          'diary': [for (final e in diary) e.toJson()],
          'todos': [for (final t in todos) t.toJson()],
          'characters': [for (final c in characters) c.toJson()],
          'mainCharacterId': mainCharacterId,
          'attendance': attendance.toList()..sort(),
          'hideNoticeSeen': hideNoticeSeen,
        });
        if (kIsWeb) {
          final last = _webLast;
          if (last != null) await webPutText('$_webKey.bak', last);
          await webPutText(_webKey, body);
          _webLast = body;
          continue;
        }
        final f = await _file;
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsString(body, flush: true);
        if (await f.exists()) await f.copy('${f.path}.bak');
        await tmp.rename(f.path);
      }
    } finally {
      _writing = null;
    }
  }

  Future<ImportResult> importImage(String sourcePath) async {
    final d = Directory('${(await dir).path}/images');
    await d.create(recursive: true);
    return prepareImage(sourcePath, '${d.path}/${newId()}');
  }

  Future<ImportResult> importPicked(XFile picked) async {
    if (!kIsWeb) return importImage(picked.path);
    final Uint8List bytes;
    try {
      bytes = await picked.readAsBytes();
    } catch (_) {
      return const ImportResult.fail(ImportProblem.unreadable);
    }
    return prepareImageBytes(bytes, picked.name, (ext, data) async {
      final key = '${webPrefix}images/${newId()}.$ext';
      await webPutBytes(key, data);
      return key;
    }, resize: webResizeImage);
  }

  Future<void> deleteFile(String? path) => _deleteFile(path);

  Future<void> _deleteFile(String? path) => deleteLocal(path);

  List<Dday> get visibleDdays => ddays.where((d) => !d.hidden).toList();

  List<Dday> get listedDdays => sortedDdays.where((d) => !d.hidden).toList();

  List<Dday> get hiddenDdays => sortedDdays.where((d) => d.hidden).toList();

  List<Dday> get sortedDdays {
    final list = [...ddays];
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return a.date.compareTo(b.date);
    });
    return list;
  }

  Dday? ddayById(String id) {
    for (final d in ddays) {
      if (d.id == id) return d;
    }
    return null;
  }

  List<DiaryEntry> _newestFirst(Iterable<DiaryEntry> entries) {
    final order = {for (final (i, e) in diary.indexed) e.id: i};
    final list = entries.toList();
    list.sort((a, b) {
      final d = b.date.compareTo(a.date);
      return d != 0 ? d : (order[b.id] ?? 0).compareTo(order[a.id] ?? 0);
    });
    return list;
  }

  List<DiaryEntry> diaryFor(String ddayId) => _newestFirst(diary.where((e) => e.ddayIds.contains(ddayId)));

  List<DiaryEntry> get sortedDiary => _newestFirst(diary);

  bool isAsleep(Character c) {
    final rooms = ddays.where((d) => d.characterId == c.id);
    return rooms.isNotEmpty && rooms.every((d) => d.hidden);
  }

  Set<String> _asleepIds() => {
    for (final c in characters)
      if (isAsleep(c)) c.id,
  };

  void _settleSleep(Set<String> before, DateTime now) {
    final after = _asleepIds();
    for (final c in characters) {
      if (after.contains(c.id) && !before.contains(c.id)) {
        applyCare(c, now);
        c.careAt = null;
      } else if (before.contains(c.id) && !after.contains(c.id)) {
        c.careAt = now;
      }
    }
  }

  Future<void> setDdayHidden(Dday d, bool hidden) async {
    final before = _asleepIds();
    d.hidden = hidden;
    _settleSleep(before, DateTime.now());
    await save();
  }

  Future<void> upsertDday(Dday d) async {
    final before = _asleepIds();
    final i = ddays.indexWhere((x) => x.id == d.id);
    if (i >= 0) {
      final old = ddays[i].photoPath;
      if (old != null && old != d.photoPath) await _deleteFile(old);
      ddays[i] = d;
    } else {
      ddays.add(d);
    }
    _settleSleep(before, DateTime.now());
    await save();
  }

  Future<void> deleteDday(String id) async {
    for (final e in diary) {
      e.ddayIds.remove(id);
    }
    await _deleteFile(ddayById(id)?.photoPath);
    final before = _asleepIds();
    ddays.removeWhere((d) => d.id == id);
    _settleSleep(before, DateTime.now());
    await save();
  }

  Future<void> upsertDiary(DiaryEntry e, {List<String> removedPhotos = const []}) async {
    for (final p in removedPhotos) {
      await _deleteFile(p);
    }
    final i = diary.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      diary[i] = e;
    } else {
      diary.add(e);
    }
    await save();
  }

  Future<void> deleteDiary(String id) async {
    final e = diary.firstWhere((x) => x.id == id);
    for (final p in e.photos) {
      await _deleteFile(p);
    }
    diary.removeWhere((x) => x.id == id);
    await save();
  }

  bool get canAddTodo => todos.length < todosMaxCount;
  bool get canAddCharacter => characters.length < charactersMaxCount;

  int get notifyingCount => characters.where((c) => c.notify.enabled).length;

  bool get canEnableNotify => notifyingCount < notifyMaxCount;

  void capNotifying() {
    final mainId = mainCharacter?.id;
    final on = characters.where((c) => c.notify.enabled).toList()
      ..sort((a, b) => (a.id == mainId ? 0 : 1).compareTo(b.id == mainId ? 0 : 1));
    for (final c in on.skip(notifyMaxCount)) {
      c.notify.enabled = false;
    }
  }

  bool get canAddDday => ddays.length < ddaysMaxCount;

  Future<bool> addTodo(String text) async {
    final t = clean(text, todoMax);
    if (t.isEmpty || !canAddTodo) return false;
    todos.add(Todo(id: newId(), text: t));
    await save();
    return true;
  }

  Future<void> toggleTodo(String id) async {
    final t = todos.firstWhere((x) => x.id == id);
    t.done = !t.done;
    await save();
  }

  Future<void> deleteTodo(String id) async {
    todos.removeWhere((x) => x.id == id);
    await save();
  }

  Future<void> clearDoneTodos() async {
    todos.removeWhere((x) => x.done);
    await save();
  }

  Character? characterById(String? id) {
    if (id == null) return null;
    for (final c in characters) {
      if (c.id == id) return c;
    }
    return null;
  }

  Character? get mainCharacter => characterById(mainCharacterId) ?? (characters.isEmpty ? null : characters.first);

  List<Dday> roomsOf(String characterId) => ddays.where((d) => d.characterId == characterId && !d.hidden).toList();

  Future<Character> createCharacter({required String name, String emoji = '🐥'}) async {
    final c = Character(id: newId(), name: name, emoji: emoji);
    if (!canEnableNotify) c.notify.enabled = false;
    characters.add(c);
    await save();
    return c;
  }

  Future<void> setMain(String id) async {
    mainCharacterId = id;
    await save();
  }

  Future<void> deleteCharacter(String id) async {
    final c = characterById(id);
    if (c == null) return;
    await _deleteFile(c.imagePath);
    if (c.imagePath != null) await _deleteFile(iconPathFor(c.imagePath!));
    characters.removeWhere((x) => x.id == id);
    for (final d in ddays) {
      if (d.characterId == id) d.characterId = null;
    }
    if (mainCharacterId == id) mainCharacterId = null;
    await save();
  }

  Future<ImportProblem?> setCharacterImage(
    Character c,
    String? sourcePath, {
    Future<String?> Function(String path)? makeIcon,
    XFile? picked,
  }) async {
    final old = c.imagePath;
    if (picked != null || sourcePath != null) {
      final r = picked != null ? await importPicked(picked) : await importImage(sourcePath!);
      if (r.path == null) return r.problem;
      c.imagePath = r.path;
    } else {
      c.imagePath = null;
    }
    if (c.imagePath != null && makeIcon != null) await makeIcon(c.imagePath!);
    await _deleteFile(old);
    if (old != null) await _deleteFile(iconPathFor(old));
    await save();
    return null;
  }
}
