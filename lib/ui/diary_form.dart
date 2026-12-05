import 'dart:math';
import 'dart:ui' show PointerDeviceKind;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../diary_lines.dart';
import '../diary_reply.dart';
import '../limits.dart';
import '../media.dart';
import '../platform/local_image.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

Future<void> openDiaryForm(BuildContext context, {List<String> ddayIds = const [], DiaryEntry? editing}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => DiaryForm(ddayIds: ddayIds, editing: editing),
    ),
  );
}

class DiaryForm extends StatefulWidget {
  const DiaryForm({super.key, this.ddayIds = const [], this.editing});

  final List<String> ddayIds;
  final DiaryEntry? editing;

  @override
  State<DiaryForm> createState() => _DiaryFormState();
}

class _DiaryFormState extends State<DiaryForm> {
  late final TextEditingController _text;
  final _textScroll = ScrollController();
  late DateTime _date;
  late List<String> _photos;
  late List<String> _moods;
  late List<String> _links;
  late final List<String> _initialMoods;
  late final List<String> _initialLinks;
  late final String _initialText;
  late final DateTime _initialDate;
  late final List<String> _initialPhotos;
  final _removed = <String>[];
  final _added = <String>[];
  bool _saving = false;
  bool _saved = false;
  bool _leaving = false;
  int _preparing = 0;
  int _prepared = 0;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _text = TextEditingController(text: e?.text ?? '');
    _date = e?.date ?? dateOnly(DateTime.now());
    _photos = [...?e?.photos];
    _moods = [...?e?.moods];
    _links = [...(e?.ddayIds ?? widget.ddayIds)];
    _initialMoods = [..._moods];
    _initialLinks = [..._links];
    _initialText = _text.text;
    _initialDate = _date;
    _initialPhotos = [..._photos];
  }

  @override
  void dispose() {
    if (!_saved) {
      for (final p in _added) {
        deleteLocal(p).ignore();
      }
    }
    _text.dispose();
    _textScroll.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _text.text != _initialText ||
      _date != _initialDate ||
      _photos.length != _initialPhotos.length ||
      _photos.any((p) => !_initialPhotos.contains(p)) ||
      !_sameSet(_moods, _initialMoods) ||
      !_sameSet(_links, _initialLinks);

  static bool _sameSet(List<String> a, List<String> b) => a.length == b.length && a.toSet().containsAll(b);

  void _toggleMood(String key) {
    setState(() {
      if (_moods.contains(key)) {
        _moods.remove(key);
      } else if (_moods.length >= diaryMoodMax) {
        showNotice(context, '감정은 $diaryMoodMax개까지 고를 수 있어요.');
      } else {
        _moods.add(key);
      }
    });
  }

  void _toggleLink(String id) => setState(() => _links.contains(id) ? _links.remove(id) : _links.add(id));

  Future<void> _addPhotos() async {
    if (_preparing > 0) return;
    final left = maxDiaryPhotos - _photos.length;
    if (left <= 0) {
      showNotice(context, '사진은 기록 하나에 $maxDiaryPhotos장까지 넣을 수 있어요.');
      return;
    }
    final store = AppScope.of(context);
    final picked = await ImagePicker().pickMultiImage(requestFullMetadata: false, limit: left > 1 ? left : null);
    if (picked.isEmpty || !mounted) return;
    final take = picked.take(left).toList();
    setState(() {
      _preparing = take.length;
      _prepared = 0;
    });
    final problems = <ImportProblem>{};
    for (final x in take) {
      final r = await store.importPicked(x);
      if (!mounted) {
        if (r.path != null) deleteLocal(r.path).ignore();
        return;
      }
      setState(() {
        _prepared++;
        if (r.path != null) {
          _added.add(r.path!);
          _photos.add(r.path!);
        } else {
          problems.add(r.problem!);
        }
      });
    }
    setState(() => _preparing = 0);
    if (picked.length > left) {
      showNotice(context, '$maxDiaryPhotos장까지만 넣었어요.');
    } else if (problems.isNotEmpty) {
      showNotice(context, problems.map(problemText).join('\n'));
    }
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(context, _date);
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _save() async {
    if (_saving || _preparing > 0) return;
    setState(() => _saving = true);
    final store = AppScope.of(context);
    try {
      final old = widget.editing;
      final entry = DiaryEntry(
        id: old?.id ?? newId(),
        ddayIds: [
          for (final id in _links)
            if (store.ddayById(id) != null) id,
        ],
        date: _date,
        text: _text.text.trim(),
        photos: _photos,
        moods: [..._moods],
        reply: old?.reply,
      );
      final fresh = old == null || !_sameSet(_moods, _initialMoods);
      if (fresh) entry.reply = makeDiaryReply(store, entry, DateTime.now(), Random());
      await store.upsertDiary(entry, removedPhotos: _removed);
      _saved = true;
      if (!mounted) return;
      final r = entry.reply;
      if (fresh && r != null) showNotice(context, '${r.emoji} ${r.name} · ${r.text}');
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showNotice(context, '저장하지 못했어요. 다시 시도해 주세요.');
      }
    }
  }

  Future<void> _delete() async {
    final store = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        titlePadding: dialogTitlePadding,
        contentPadding: dialogContentPadding,
        title: const Text('일기를 삭제할까요?', textAlign: TextAlign.center),
        content: const Text('사진도 함께 삭제되고\n되돌릴 수 없어요.', textAlign: TextAlign.center),
        actions: [
          dialogButtons([
            TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            TextButton(style: dialogDangerStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제')),
          ]),
        ],
      ),
    );
    if (ok == true) {
      await store.deleteDiary(widget.editing!.id);
      _leaving = true;
      if (mounted) Navigator.pop(context);
    }
  }

  static String _short(String t) {
    final c = t.characters;
    return c.length > 14 ? '${c.take(13)}…' : t;
  }

  List<Dday> _linkable(AppStore store) => [
    for (final d in store.sortedDdays)
      if (!d.hidden || _links.contains(d.id)) d,
  ];

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final canSave =
        !_saving && _preparing == 0 && (_text.text.trim().isNotEmpty || _photos.isNotEmpty || _moods.isNotEmpty);
    return PopScope(
      canPop: !_dirty || _saved || _leaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirmDiscard(context) && context.mounted) {
          _leaving = true;
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: paper,
        appBar: AppBar(
          backgroundColor: paper,
          surfaceTintColor: paper,
          title: Text(widget.editing == null ? '일기 작성' : '일기 수정'),
          actions: [
            if (widget.editing != null) IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
            TextButton(onPressed: canSave ? _save : null, child: const Text('저장')),
          ],
        ),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 16, color: ink),
                label: Text(dateFmt.format(_date), style: const TextStyle(color: ink, fontSize: 13)),
                onPressed: _pickDate,
              ),
            ),
            const SizedBox(height: 16),
            const Text('감정', style: captionStyle),
            const SizedBox(height: 8),
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (final (i, m) in diaryMoods.indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      TogglePill(
                        label: m.label,
                        selected: _moods.contains(m.key),
                        onChanged: (_) => _toggleMood(m.key),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Panel(
              child: ScrollConfiguration(
                behavior: const _NoDefaultScrollbar(),
                child: RawScrollbar(
                  controller: _textScroll,
                  thumbVisibility: true,
                  thickness: 3,
                  radius: const Radius.circular(3),
                  thumbColor: muted.withValues(alpha: 0.45),
                  crossAxisMargin: 0,
                  mainAxisMargin: 4,
                  child: TextField(
                    controller: _text,
                    scrollController: _textScroll,
                    onChanged: (_) => setState(() {}),
                    autofocus: widget.editing == null,
                    minLines: 8,
                    maxLines: 8,
                    maxLength: diaryMax,
                    buildCounter: (context, {required currentLength, required isFocused, maxLength}) =>
                        currentLength > diaryMax - 300
                        ? Text('$currentLength / $maxLength', style: captionStyle)
                        : null,
                    style: const TextStyle(fontSize: 14, height: 1.7),
                    decoration: const InputDecoration(
                      hintText: '기억하고 싶은 오늘',
                      hintStyle: TextStyle(fontSize: 13, height: 1.7, color: muted),
                      contentPadding: EdgeInsets.only(right: 12),
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('사진 ${_photos.length} / $maxDiaryPhotos', style: captionStyle),
                if (_preparing > 0) ...[
                  const SizedBox(width: 10),
                  const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
                  const SizedBox(width: 6),
                  Text('사진 정리 중 $_prepared/$_preparing', style: captionStyle),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _photos)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: localImageView(
                          p,
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                          cacheWidth: 300,
                          errorBuilder: (_, _, _) => Container(
                            width: 100,
                            height: 100,
                            color: const Color(0xFFECE8E2),
                            child: const Icon(Icons.broken_image_outlined, color: muted),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 2,
                        top: 2,
                        child: Semantics(
                          button: true,
                          label: '사진 빼기',
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _photos.remove(p);
                              _removed.add(p);
                            }),
                            child: const CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.black54,
                              child: Icon(Icons.close, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                if (_photos.length < maxDiaryPhotos)
                  Semantics(
                    button: true,
                    label: '사진 추가',
                    child: GestureDetector(
                      onTap: _addPhotos,
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: hairline),
                        ),
                        child: _preparing > 0
                            ? const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            : const Icon(Icons.add_photo_alternate_outlined, color: muted),
                      ),
                    ),
                  ),
              ],
            ),
            if (_linkable(store).isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text('연결할 디데이', style: captionStyle),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in _linkable(store))
                    TogglePill(
                      label: '${d.emoji} ${_short(d.title)}',
                      selected: _links.contains(d.id),
                      onChanged: (_) => _toggleLink(d.id),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoDefaultScrollbar extends MaterialScrollBehavior {
  const _NoDefaultScrollbar();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) => child;
}
