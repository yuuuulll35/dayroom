
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../limits.dart';
import '../media.dart';
import '../platform/local_image.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

Future<void> openDiaryForm(BuildContext context, {required String ddayId, DiaryEntry? editing}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => DiaryForm(ddayId: ddayId, editing: editing),
    ),
  );
}

class DiaryForm extends StatefulWidget {
  const DiaryForm({super.key, required this.ddayId, this.editing});

  final String ddayId;
  final DiaryEntry? editing;

  @override
  State<DiaryForm> createState() => _DiaryFormState();
}

class _DiaryFormState extends State<DiaryForm> {
  late final TextEditingController _text;
  late DateTime _date;
  late List<String> _photos;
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
    super.dispose();
  }

  bool get _dirty =>
      _text.text != _initialText ||
      _date != _initialDate ||
      _photos.length != _initialPhotos.length ||
      _photos.any((p) => !_initialPhotos.contains(p));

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
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _save() async {
    if (_saving || _preparing > 0) return;
    setState(() => _saving = true);
    final store = AppScope.of(context);
    try {
      await store.upsertDiary(
        DiaryEntry(
          id: widget.editing?.id ?? newId(),
          ddayId: widget.ddayId,
          date: _date,
          text: _text.text.trim(),
          photos: _photos,
        ),
        removedPhotos: _removed,
      );
      _saved = true;
      if (mounted) Navigator.pop(context);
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
        title: const Text('일기를 삭제할까요?'),
        content: const Text('사진도 함께 삭제되고 되돌릴 수 없어요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제')),
        ],
      ),
    );
    if (ok == true) {
      await store.deleteDiary(widget.editing!.id);
      _leaving = true;
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = !_saving && _preparing == 0 && (_text.text.trim().isNotEmpty || _photos.isNotEmpty);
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
          title: Text(widget.editing == null ? '일기 쓰기' : '일기 수정'),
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
            const SizedBox(height: 12),
            Panel(
              child: TextField(
                controller: _text,
                onChanged: (_) => setState(() {}),
                autofocus: widget.editing == null,
                minLines: 8,
                maxLines: null,
                maxLength: diaryMax,
                buildCounter: (context, {required currentLength, required isFocused, maxLength}) =>
                    currentLength > diaryMax - 300 ? Text('$currentLength / $maxLength', style: captionStyle) : null,
                style: const TextStyle(height: 1.5),
                decoration: const InputDecoration(
                  hintText: '오늘은 어떤 하루였나요?',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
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
                          color: surface,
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
          ],
        ),
      ),
    );
  }
}
