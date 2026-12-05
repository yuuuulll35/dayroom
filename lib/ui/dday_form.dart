import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../limits.dart';
import '../media.dart';
import '../platform/local_image.dart';
import '../lines.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'dday_face.dart';

Future<void> showDdayForm(BuildContext context, {Dday? editing}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: paper,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => DdayForm(editing: editing),
  );
}

class DdayForm extends StatefulWidget {
  const DdayForm({super.key, this.editing});

  final Dday? editing;

  @override
  State<DdayForm> createState() => _DdayFormState();
}

class _DdayFormState extends State<DdayForm> {
  late final TextEditingController _title;
  late DateTime _date;
  late DdayMode _mode;
  late String _emoji;
  late int _color;
  late bool _pinned;
  late bool _hidden;
  String? _characterId;
  String? _photo;
  double _focusY = 0;
  final _imported = <String>[];
  String? _savedPhoto;
  bool _saved = false;
  bool _showStyle = false;
  bool _preparingPhoto = false;
  bool _leaving = false;
  late final String _initialSig;

  String get _sig => jsonEncode(_draft().toJson()..remove('id'));
  late DdayStyle _style;

  Dday _draft() => Dday(
    id: widget.editing?.id ?? 'draft',
    title: _title.text.trim(),
    date: _date,
    mode: _mode,
    emoji: _emoji,
    color: _color,
    pinned: _pinned,
    characterId: _characterId,
    photoPath: _photo,
    photoFocusY: _focusY,
    style: _style,
    milestoneAlert: widget.editing?.milestoneAlert ?? true,
    hidden: _hidden,
  );

  Future<void> _pickPhoto() async {
    final store = AppScope.of(context);
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
    if (x == null || !mounted) return;
    setState(() => _preparingPhoto = true);
    final r = await store.importPicked(x);
    if (!mounted) {
      if (r.path != null) deleteLocal(r.path).ignore();
      return;
    }
    setState(() => _preparingPhoto = false);
    if (r.path == null) {
      showNotice(context, problemText(r.problem!));
      return;
    }
    _imported.add(r.path!);
    setState(() {
      _photo = r.path;
      _focusY = 0;
    });
  }

  Future<void> _newCharacter() async {
    final store = AppScope.of(context);
    if (!store.canAddCharacter) {
      showNotice(context, '캐릭터는 $charactersMaxCount명까지 만들 수 있어요.');
      return;
    }
    final c = await showNewCharacterDialog(context);
    if (c == null) return;
    final created = await store.createCharacter(name: c.$1, emoji: c.$2);
    if (!created.notify.enabled && mounted) showNotice(context, notifyFullOnCreate);
    setState(() => _characterId = created.id);
  }

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _title = TextEditingController(text: e?.title ?? '');
    _date = e?.date ?? dateOnly(DateTime.now());
    _mode = e?.mode ?? DdayMode.since;
    _emoji = e?.emoji ?? '❤️';
    _color = e?.color ?? cardColors.first;
    _pinned = e?.pinned ?? false;
    _hidden = e?.hidden ?? false;
    _characterId = e?.characterId;
    _photo = e?.photoPath;
    _focusY = e?.photoFocusY ?? 0;
    _style = e?.style.copy() ?? DdayStyle();
    _title.addListener(() => setState(() {}));
    _initialSig = _sig;
  }

  @override
  void dispose() {
    for (final p in _imported) {
      if (!_saved || p != _savedPhoto) deleteLocal(p).ignore();
    }
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(context, _date);
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _customEmoji() async {
    final v = await askEmoji(context);
    if (v != null) setState(() => _emoji = v);
  }

  Future<bool> _confirmHide(AppStore store) async {
    final resident = store.characterById(_characterId);
    final selfId = widget.editing?.id;
    final others = resident == null
        ? const <Dday>[]
        : store.ddays.where((d) => d.characterId == resident.id && d.id != selfId).toList();
    final sleeps = resident != null && others.every((d) => d.hidden);
    final text = [
      '날짜는 계속 세지만,\n목록과 기념일 알림에서 빠져요.\n숨긴 디데이는 목록 맨 아래\n\'숨긴 디데이\'에서 다시 볼 수 있어요.',
      if (resident != null && sleeps)
        '이 방에 사는 ${resident.name}도 잠들어서\n알림과 대사를 보내지 않아요.\n배고픔·심심함도 멈춰요.'
      else if (resident != null)
        '${topic(resident.name)} 다른 방에도 살고 있어서\n계속 깨어 있어요.',
    ].join('\n\n');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        titlePadding: dialogTitlePadding,
        contentPadding: dialogContentPadding,
        title: const Text('목록에서 숨길까요?', textAlign: TextAlign.center),
        content: Text(text, textAlign: TextAlign.center),
        actions: [
          dialogButtons([
            TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            TextButton(style: dialogConfirmStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('숨기기')),
          ]),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _save() async {
    final store = AppScope.of(context);
    if (_title.text.trim().isEmpty || _preparingPhoto) return;
    if (_hidden && !(widget.editing?.hidden ?? false) && !store.hideNoticeSeen) {
      if (!await _confirmHide(store) || !mounted) return;
      store.hideNoticeSeen = true;
    }
    final draft = _draft();
    draft.title = clean(draft.title, titleMax);
    final d = widget.editing == null ? (Dday.fromJson(draft.toJson()..['id'] = newId())) : draft;
    await store.upsertDday(d);
    _saved = true;
    _savedPhoto = _photo;
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _title.text.trim().isNotEmpty && !_preparingPhoto;
    return PopScope(
      canPop: _leaving || _saved || _sig == _initialSig,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirmDiscard(context) && context.mounted) {
          _leaving = true;
          Navigator.of(context).pop();
        }
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0xFFDDD6CF), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text(widget.editing == null ? '디데이 추가' : '디데이 수정', style: eyebrowFor('디데이')),
              const SizedBox(height: 12),
              _LivePreview(
                dday: _draft(),
                resident: AppScope.of(context).characterById(_characterId),
                onDrag: _photo == null ? null : (dy) => setState(() => _focusY = (_focusY - dy).clamp(-1.0, 1.0)),
              ),
              if (_photo != null)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('미리보기를 위아래로 끌면 사진 위치가 바뀌어요', style: captionStyle),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _title,
                autofocus: widget.editing == null,
                maxLength: titleMax,
                textInputAction: TextInputAction.done,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, letterSpacing: -0.6, color: ink),
                decoration: InputDecoration(
                  hintText: '무엇을 세어 볼까요?',
                  counterText: '',
                  hintStyle: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, color: Color(0xFFC9C3BB)),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(_emoji, style: const TextStyle(fontSize: 20)),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                ),
              ),
              const SizedBox(height: 8),
              Column(
                children: [
                  InkWell(
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Row(
                        children: [
                          const Text('날짜', style: captionStyle),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              dateFmt.format(_date),
                              style: titleStyle,
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right, size: 18, color: muted),
                        ],
                      ),
                    ),
                  ),
                  const Hairline(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        runSpacing: 10,
                        children: [
                          const Text('세는 방식', style: captionStyle),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ModeToggle(
                                label: '며칠째',
                                selected: _mode == DdayMode.since,
                                onTap: () => setState(() => _mode = DdayMode.since),
                              ),
                              const SizedBox(width: 6),
                              _ModeToggle(
                                label: '남은 날',
                                selected: _mode == DdayMode.countdown,
                                onTap: () => setState(() => _mode = DdayMode.countdown),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Hairline(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('이 방에 사는 캐릭터', style: captionStyle),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 62 + MediaQuery.textScalerOf(context).scale(18),
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _Resident(
                                selected: _characterId == null,
                                label: '없음',
                                onTap: () => setState(() => _characterId = null),
                                child: const Icon(Icons.block, color: muted),
                              ),
                              for (final c in AppScope.of(context).characters)
                                _Resident(
                                  selected: _characterId == c.id,
                                  label: c.name,
                                  onTap: () => setState(() => _characterId = c.id),
                                  child: CharacterAvatar(character: c, size: 44),
                                ),
                              _Resident(
                                selected: false,
                                label: '새로 만들기',
                                onTap: _newCharacter,
                                child: const Icon(Icons.add, color: muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Hairline(),
                  if (_photo == null)
                    InkWell(
                      onTap: _pickPhoto,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Row(
                          children: [
                            Text('배경 사진', style: captionStyle),
                            Spacer(),
                            Icon(Icons.add_photo_alternate_outlined, size: 18, color: muted),
                            SizedBox(width: 6),
                            Text('추가', style: titleStyle),
                          ],
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          const Text('배경 사진', style: captionStyle),
                          const Spacer(),
                          EdgeButton(label: '바꾸기', onPressed: _pickPhoto),
                          EdgeButton(label: '빼기', color: muted, onPressed: () => setState(() => _photo = null)),
                        ],
                      ),
                    ),
                  const Hairline(),
                ],
              ),
              InkWell(
                onTap: () => setState(() => _showStyle = !_showStyle),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      const Text('꾸미기', style: captionStyle),
                      const Spacer(),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Color(_color)),
                      ),
                      const SizedBox(width: 8),
                      Icon(_showStyle ? Icons.expand_less : Icons.expand_more, size: 18, color: muted),
                    ],
                  ),
                ),
              ),
              if (_showStyle)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('레이아웃', style: captionStyle),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final l in FaceLayout.values)
                            _Pill(
                              label: faceLayoutNames[l]!,
                              selected: _style.layout == l,
                              onTap: () => setState(() => _style.layout = l),
                            ),
                        ],
                      ),
                      if (_photo != null) ...[
                        const SizedBox(height: 22),
                        const Text('사진 위에 덮는 색', style: captionStyle),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final c in overlayColors)
                              _Swatch(
                                color: c,
                                selected: _style.overlayColor == c,
                                onTap: () => setState(() => _style.overlayColor = c),
                              ),
                            _CustomSwatch(
                              value: _style.overlayColor,
                              presets: overlayColors,
                              onPicked: (c) => setState(() => _style.overlayColor = c),
                            ),
                          ],
                        ),
                        _SliderRow(
                          label: '진하기',
                          valueLabel: '${(_style.overlayOpacity * 100).round()}%',
                          value: _style.overlayOpacity,
                          min: 0,
                          max: 0.85,
                          onChanged: (v) => setState(() => _style.overlayOpacity = v),
                        ),
                        _SwitchRow(
                          label: '사진 흐리게',
                          value: _style.blur,
                          onChanged: (v) => setState(() => _style.blur = v),
                        ),
                      ],
                      const SizedBox(height: 18),
                      const Text('글꼴', style: captionStyle),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final f in FaceFont.values)
                            _Pill(
                              label: faceFontNames[f]!,
                              selected: _style.font == f,
                              onTap: () => setState(() => _style.font = f),
                              style: faceText(
                                Dday(
                                  id: '',
                                  title: '',
                                  date: _date,
                                  style: DdayStyle(font: f),
                                ),
                                14,
                                ink,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text('글자 색', style: captionStyle),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _Swatch(
                            color: null,
                            selected: _style.fontColor == null,
                            onTap: () => setState(() => _style.fontColor = null),
                          ),
                          for (final c in fontColors)
                            _Swatch(
                              color: c,
                              selected: _style.fontColor == c,
                              onTap: () => setState(() => _style.fontColor = c),
                            ),
                          _CustomSwatch(
                            value: _style.fontColor,
                            presets: fontColors,
                            onPicked: (c) => setState(() => _style.fontColor = c),
                          ),
                        ],
                      ),
                      _SliderRow(
                        label: '글자 크기',
                        valueLabel: '${(_style.fontScale * 100).round()}%',
                        value: _style.fontScale,
                        min: 0.8,
                        max: 1.3,
                        onChanged: (v) => setState(() => _style.fontScale = v),
                      ),
                      _SwitchRow(
                        label: '아이콘 표시',
                        value: _style.showIcon,
                        onChanged: (v) => setState(() => _style.showIcon = v),
                      ),
                      const SizedBox(height: 10),
                      const Text('아이콘', style: captionStyle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final e in quickEmojis)
                            _Choice(
                              selected: e == _emoji,
                              onTap: () => setState(() => _emoji = e),
                              child: Text(e, style: const TextStyle(fontSize: 22)),
                            ),
                          _Choice(
                            selected: !quickEmojis.contains(_emoji),
                            onTap: _customEmoji,
                            child: const Icon(Icons.edit, size: 18, color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(_photo == null ? '배경 색' : '사진이 없을 때 색', style: captionStyle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in cardColors)
                            GestureDetector(
                              onTap: () => setState(() => _color = c),
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Color(c),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c == _color ? ink : Colors.transparent, width: 1.5),
                                ),
                                child: c == _color ? const Icon(Icons.check, size: 14, color: ink) : null,
                              ),
                            ),
                          _CustomSwatch(
                            value: _color,
                            presets: cardColors,
                            onPicked: (c) => setState(() => _color = c),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              const Hairline(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _SwitchRow(label: '맨 위에 고정', value: _pinned, onChanged: (v) => setState(() => _pinned = v)),
              ),
              const Hairline(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _SwitchRow(label: '목록에서 숨기기', value: _hidden, onChanged: (v) => setState(() => _hidden = v)),
              ),
              const Hairline(),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: canSave ? _save : null, child: const Text('저장')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const overlayColors = <int>[0xFF000000, 0xFF1D1C1A, 0xFF3B2F2A, 0xFF1F2A3A, 0xFF2E3A2C, 0xFF4A2F3A, 0xFFFFFFFF];
const fontColors = <int>[0xFFFFFFFF, 0xFF1D1C1A, 0xFFF3E3C3, 0xFFF4C6C9, 0xFFC9DDEB, 0xFFD8E4CB];

class _LivePreview extends StatelessWidget {
  const _LivePreview({required this.dday, this.resident, this.onDrag});

  final Dday dday;
  final Character? resident;
  final ValueChanged<double>? onDrag;

  @override
  Widget build(BuildContext context) {
    final d = dday.title.isEmpty ? (Dday.fromJson(dday.toJson()..['title'] = '제목')) : dday;
    return LayoutBuilder(
      builder: (context, box) {
        final h = DdayCard.heightFor(d) * (0.9 + d.style.fontScale * 0.1);
        return GestureDetector(
          onVerticalDragUpdate: onDrag == null ? null : (e) => onDrag!(e.delta.dy / h * 1.6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: h,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: DdayFace(dday: d, today: DateTime.now(), resident: resident),
            ),
          ),
        );
      },
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap, this.style});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? ink : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? ink : hairline),
        ),
        child: Text(
          label,
          style: (style ?? const TextStyle(fontSize: 13)).copyWith(color: selected ? paper : ink, fontSize: 13),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.onTap});

  final int? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = color;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: selected ? ink : Colors.transparent, width: 1.5),
        ),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c == null ? paper : Color(c),
            border: Border.all(color: hairline),
          ),
          child: c == null ? const Text('A', style: TextStyle(fontSize: 11, color: muted)) : null,
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          Row(
            children: [
              Text(label, style: captionStyle),
              const Spacer(),
              Text(valueLabel, style: captionStyle.copyWith(color: ink)),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 1.5,
              activeTrackColor: ink,
              inactiveTrackColor: hairline,
              thumbColor: ink,
              overlayColor: ink.withValues(alpha: 0.06),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            ),
            child: Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: captionStyle.copyWith(color: ink, fontSize: 14)),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? ink : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? ink : hairline),
        ),
        child: Text(label, style: TextStyle(fontSize: 13, color: selected ? paper : ink)),
      ),
    );
  }
}

class _Resident extends StatelessWidget {
  const _Resident({required this.selected, required this.label, required this.onTap, required this.child});

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68,
        margin: const EdgeInsets.only(right: 6),
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: paper,
                border: Border.all(color: selected ? ink : Colors.transparent, width: 2.5),
              ),
              child: child,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: selected ? ink : muted, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.onTap, required this.child});

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEDE7E0) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? ink : const Color(0xFFE7E1DA)),
        ),
        child: child,
      ),
    );
  }
}

class _CustomSwatch extends StatelessWidget {
  const _CustomSwatch({required this.value, required this.presets, required this.onPicked});

  final int? value;
  final List<int> presets;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) {
    final custom = value != null && !presets.contains(value);
    return Semantics(
      button: true,
      label: '직접 고르기',
      child: GestureDetector(
        onTap: () async {
          final c = await pickColor(context, value ?? presets.first);
          if (c != null) onPicked(c);
        },
        child: Container(
          width: 32,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: custom ? ink : Colors.transparent, width: 1.5),
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: custom ? Color(value!) : paper,
              border: Border.all(color: hairline),
            ),
            child: custom ? null : const Icon(Icons.add, size: 14, color: muted),
          ),
        ),
      ),
    );
  }
}

Future<int?> pickColor(BuildContext context, int initial) {
  var hsv = HSVColor.fromColor(Color(initial));
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final color = hsv.toColor();
        final hex = color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
        Widget bar(String label, double value, double max, List<Color> colors, ValueChanged<double> on) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: captionStyle),
                const SizedBox(height: 6),
                Container(
                  height: 28,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(colors: colors),
                    border: Border.all(color: hairline),
                  ),
                  child: SliderTheme(
                    data: SliderTheme.of(ctx).copyWith(
                      trackHeight: 0,
                      activeTrackColor: Colors.transparent,
                      inactiveTrackColor: Colors.transparent,
                      thumbColor: Colors.white,
                      overlayShape: SliderComponentShape.noOverlay,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10, elevation: 2),
                    ),
                    child: Slider(value: value, max: max, onChanged: (v) => set(() => on(v))),
                  ),
                ),
              ],
            ),
          );
        }

        return AlertDialog(
          actionsAlignment: MainAxisAlignment.center,
          titlePadding: dialogTitlePadding,
          contentPadding: dialogContentPadding,
          title: const Text('색 고르기', textAlign: TextAlign.center),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: hairline),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('#$hex', style: const TextStyle(fontSize: 14, color: ink, letterSpacing: 0.5)),
                  ],
                ),
                bar('색상', hsv.hue, 360, [
                  for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble(), 0.6, 0.9).toColor(),
                ], (v) => hsv = hsv.withHue(v)),
                bar('채도', hsv.saturation, 1, [
                  hsv.withSaturation(0).toColor(),
                  hsv.withSaturation(1).toColor(),
                ], (v) => hsv = hsv.withSaturation(v)),
                bar('밝기', hsv.value, 1, [Colors.black, hsv.withValue(1).toColor()], (v) => hsv = hsv.withValue(v)),
              ],
            ),
          ),
          actions: [
            dialogButtons([
              TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
              TextButton(
                style: dialogConfirmStyle,
                onPressed: () => Navigator.pop(ctx, color.toARGB32()),
                child: const Text('고르기'),
              ),
            ]),
          ],
        );
      },
    ),
  );
}
