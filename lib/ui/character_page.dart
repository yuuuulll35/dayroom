import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../media.dart';
import '../limits.dart';
import '../line_import.dart';
import '../models.dart';
import '../notifier.dart';
import '../persona.dart';
import '../tags.dart';
import '../store.dart';
import '../weather.dart';
import 'common.dart';
import 'line_import_page.dart';
import 'persona_page.dart';

class CharacterEditPage extends StatefulWidget {
  const CharacterEditPage({super.key, required this.characterId});

  final String characterId;

  @override
  State<CharacterEditPage> createState() => _CharacterEditPageState();
}

class _CharacterEditPageState extends State<CharacterEditPage> {
  Character _c(AppStore s) => s.characterById(widget.characterId) ?? Character();

  final _name = TextEditingController();
  final _callMe = TextEditingController();
  bool _filled = false;
  bool? _exact;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkExact());
  }

  Future<void> _checkExact() async {
    final n = AppScope.notifierOf(context);
    if (n == null) return;
    final v = await n.exactAllowed();
    if (mounted) setState(() => _exact = v);
  }

  Future<void> _askExact() async {
    final n = AppScope.notifierOf(context);
    if (n == null) return;
    await n.requestExact();
    await _checkExact();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    final c = _c(AppScope.of(context));
    _name.text = c.name;
    _callMe.text = c.callMe;
    _filled = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _callMe.dispose();
    super.dispose();
  }

  Future<void> _changeLook() async {
    final store = AppScope.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: paper,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('캐릭터 모습', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink, letterSpacing: -0.3)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in characterEmojis)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.pop(ctx, 'emoji:$e'),
                      child: Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: const Color(0xFFECE8E2), borderRadius: BorderRadius.circular(14)),
                        child: Text(e, style: const TextStyle(fontSize: 28)),
                      ),
                    ),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(ctx, 'custom'),
                    child: Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: const Color(0xFFECE8E2), borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.edit, color: muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_outlined),
                title: const Text('직접 첨부하기'),
                onTap: () => Navigator.pop(ctx, 'photo'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'photo') {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
      if (x == null) return;
      final problem = await store.setCharacterImage(
        _c(store),
        x.path,
        picked: x,
        makeIcon: kIsWeb ? null : makeIconThumb,
      );
      if (problem != null && mounted) showNotice(context, problemText(problem));
      return;
    }
    String? emoji;
    if (choice == 'custom') {
      emoji = await askEmoji(context);
      if (emoji == null) return;
    } else {
      emoji = choice.substring(6);
    }
    _c(store).emoji = emoji;
    await store.setCharacterImage(_c(store), null);
  }

  int _lineCount(Character c) => lineCountOf(c);

  Future<void> _addLine() async {
    final store = AppScope.of(context);
    final ch = _c(store);
    final c = TextEditingController();
    if (_lineCount(ch) >= linesMaxCount) {
      showNotice(context, '대사는 $linesMaxCount개까지 등록할 수 있어요.');
      return;
    }
    var mode = 'always';
    var weather = 'rain';
    var slot = 'evening';
    List<String> target() => switch (mode) {
      'weather' => ch.weatherLines[weather] ?? const [],
      'time' => ch.timeLines[slot] ?? const [],
      _ => ch.customLines,
    };
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final text = clean(c.text, lineMax);
          final dup = target().contains(text);
          return AlertDialog(
            actionsAlignment: MainAxisAlignment.center,
            titlePadding: dialogTitlePadding,
            contentPadding: dialogContentPadding,
            title: const Text('대사 추가', textAlign: TextAlign.center),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: c,
                  autofocus: true,
                  maxLines: 3,
                  minLines: 1,
                  maxLength: lineMax,
                  onChanged: (_) => setLocal(() {}),
                  decoration: InputDecoration(
                    hintText: switch (mode) {
                      'weather' => '예: 비 온다, 우산 챙겨',
                      'time' => '예: 오늘 하루도 고생했어',
                      _ => '예: 오늘도 보고 싶었어',
                    },
                    errorText: dup ? '이미 있는 대사예요' : null,
                  ),
                ),
                const SizedBox(height: 8),
                const Text('언제 할까요?', style: captionStyle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (k, label) in const [('always', '항상'), ('weather', '날씨'), ('time', '시간대')])
                      TogglePill(label: label, selected: mode == k, onChanged: (_) => setLocal(() => mode = k)),
                  ],
                ),
                const SizedBox(height: 14),
                IndexedStack(
                  index: const ['always', 'weather', 'time'].indexOf(mode),
                  alignment: AlignmentDirectional.topStart,
                  children: [
                    const Text('언제든 알림과 말에 섞여요', style: captionStyle),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('어떤 날씨에', style: captionStyle),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final k in weatherKeys)
                              TogglePill(
                                label: weatherNames[WeatherKind.values.byName(k)]!,
                                selected: weather == k,
                                onChanged: (_) => setLocal(() => weather = k),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('${_weatherDays[weather]} 알림과 말에 섞여요', style: captionStyle),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('어느 시간대에', style: captionStyle),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final k in slotKeys)
                              TogglePill(
                                label: slotNames[k]!,
                                selected: slot == k,
                                onChanged: (_) => setLocal(() => slot = k),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('${slotNames[slot]} ${slotHours[slot]}에 오는 알림과 말에 섞여요', style: captionStyle),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              dialogButtons([
                TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
                TextButton(
                  style: dialogConfirmStyle,
                  onPressed: text.isEmpty || dup ? null : () => Navigator.pop(ctx, text),
                  child: const Text('추가'),
                ),
              ]),
            ],
          );
        },
      ),
    );
    Future.delayed(const Duration(milliseconds: 500), c.dispose);
    if (v == null || v.isEmpty || target().contains(v)) return;
    switch (mode) {
      case 'weather':
        (ch.weatherLines[weather] ??= []).add(v);
      case 'time':
        (ch.timeLines[slot] ??= []).add(v);
      default:
        ch.customLines.add(v);
    }
    await store.save();
  }

  Future<void> _addFixedTime() async {
    final store = AppScope.of(context);
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 12, minute: 0));
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    if (_c(store).notify.fixedTimes.contains(m)) {
      if (mounted) showNotice(context, '이미 있는 시간이에요.');
      return;
    }
    if (_c(store).notify.fixedTimes.length >= fixedTimesMax) {
      if (mounted) showNotice(context, '정해진 시간은 $fixedTimesMax개까지 넣을 수 있어요.');
      return;
    }
    {
      _c(store).notify.fixedTimes.add(m);
      _c(store).notify.fixedTimes.sort();
      await store.save();
    }
  }

  Future<void> _pickRange(bool start) async {
    final store = AppScope.of(context);
    final cur = start ? _c(store).notify.randomStart : _c(store).notify.randomEnd;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    final n = _c(store).notify;
    if (start ? m >= n.randomEnd : m <= n.randomStart) {
      if (mounted) showNotice(context, start ? '시작은 끝나는 시간보다 빨라야 해요.' : '끝나는 시간은 시작보다 늦어야 해요.');
      return;
    }
    if (start) {
      _c(store).notify.randomStart = m;
    } else {
      _c(store).notify.randomEnd = m;
    }
    await store.save();
  }

  Future<void> _delete() async {
    final store = AppScope.of(context);
    final c = _c(store);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        titlePadding: dialogTitlePadding,
        contentPadding: dialogContentPadding,
        title: Text('${c.name} 삭제', textAlign: TextAlign.center),
        content: const Text('대사와 알림 설정이 지워지고,\n살던 방은 빈 방이 돼요.\n되돌릴 수 없어요.', textAlign: TextAlign.center),
        actions: [
          dialogButtons([
            TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            TextButton(style: dialogDangerStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제')),
          ]),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.pop(context);
    await store.deleteCharacter(c.id);
  }

  Future<void> _sendTest() async {
    final n = AppScope.notifierOf(context);
    final c = _c(AppScope.of(context));
    if (n == null) return;
    final ok = await n.requestPermission();
    if (!ok && kIsWeb) {
      if (mounted) showNotice(context, webNoticeProblem(n));
      return;
    }
    final sent = await n.sendNow(c);
    if (!sent && mounted) showNotice(context, '알림을 보내지 못했어요. 인터넷 연결을 확인해 주세요.');
  }

  Future<void> _setPersona(Character c, (int, int)? v) async {
    if (v == null || !mounted) return;
    final store = AppScope.of(context);
    c.persona = v.$1;
    c.wing = validWing(v.$1, v.$2);
    await store.save();
    if (mounted) showNotice(context, '${personaLabel(c.persona, c.wing)} 성격으로 정했어요.');
  }

  Future<void> _quiz(Character c) async => _setPersona(c, await openPersonaQuiz(context, c.name));

  Future<void> _pickPersona(Character c) async {
    final t = await showPersonaPicker(context, c.persona);
    if (t == null || t == c.persona) return;
    await _setPersona(c, (t, 0));
  }

  Future<void> _setTone(Character c, int tone) async {
    setState(() => c.tone = validTone(tone));
    await AppScope.of(context).save();
  }

  Future<void> _setTag(Character c, int tag) async {
    setState(() => c.tag = validTag(tag));
    await AppScope.of(context).save();
  }

  Future<void> _setWing(Character c, int wing) async {
    c.wing = validWing(c.persona, wing);
    await AppScope.of(context).save();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final c = _c(store);
    final n = _c(store).notify;
    final preview = planNotices(store, DateTime.now(), only: c).take(5).toList();
    final rangeBad = n.randomEnd <= n.randomStart;

    final isMain = store.mainCharacter?.id == c.id;
    final rooms = store.roomsOf(c.id);

    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        backgroundColor: paper,
        surfaceTintColor: paper,
        title: Text(c.name),
        actions: [IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete)],
      ),
      body: SafeArea(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            Center(
              child: GestureDetector(
                onTap: _changeLook,
                child: Stack(
                  children: [
                    CharacterAvatar(character: c, size: 112),
                    const Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: ink,
                        child: Icon(Icons.edit, size: 16, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: isMain
                  ? OutlinedButton.icon(
                      onPressed: null,
                      style: OutlinedButton.styleFrom(disabledForegroundColor: ink),
                      icon: const Icon(Icons.star, size: 16),
                      label: const Text('대표 캐릭터'),
                    )
                  : OutlinedButton.icon(
                      onPressed: () => store.setMain(c.id),
                      icon: const Icon(Icons.star_border, size: 16),
                      label: const Text('대표로 설정'),
                    ),
            ),
            if (rooms.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '사는 방: ${rooms.map((r) => r.title).join(', ')}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: CharacterTalk(
                key: ValueKey('edit-${c.id}-${c.persona}-${c.wing}-${c.tone}-${c.tag}'),
                character: c,
                showName: false,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Column(
                children: [
                  TextField(
                    controller: _name,
                    maxLength: characterNameMax,
                    decoration: InputDecoration(
                      labelText: '캐릭터 이름',
                      counterText: '',
                      errorText: _name.text.trim().isEmpty ? '이름을 비우면 원래 이름(${c.name})이 유지돼요' : null,
                    ),
                    onChanged: (v) {
                      setState(() {});
                      if (v.trim().isEmpty) return;
                      c.name = clean(v, characterNameMax);
                      store.save();
                    },
                    onTapOutside: (_) {
                      if (_name.text.trim().isEmpty) setState(() => _name.text = c.name);
                      FocusScope.of(context).unfocus();
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _callMe,
                    maxLength: callMeMax,
                    decoration: const InputDecoration(
                      counterText: '',
                      labelText: '나를 부르는 이름 (선택)',
                      hintText: '예: 민지야, 선배, 주인님',
                      helperText: '쓴 그대로 불러요',
                    ),
                    onChanged: (v) {
                      c.callMe = clean(v, callMeMax);
                      store.save();
                    },
                  ),
                ],
              ),
            ),
            const SectionLabel('성격'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(personaLabel(c.persona, c.wing), style: titleStyle),
                  const SizedBox(height: 4),
                  Text(
                    c.persona == 0
                        ? '성격을 정하면 인사, 밥·놀이 반응, 알림 말투가 달라져요.'
                        : [personaOf(c.persona).desc, if (c.wing != 0) wingNote(c.wing)].join('\n'),
                    style: captionStyle,
                  ),
                  if (c.persona != 0) ...[
                    const SizedBox(height: 12),
                    const Text('날개', style: captionStyle),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TogglePill(label: '없음', selected: c.wing == 0, onChanged: (_) => _setWing(c, 0)),
                        for (final w in wingsOf(c.persona))
                          TogglePill(
                            label: '${c.persona}w$w ${personas[w].name}',
                            selected: c.wing == w,
                            onChanged: (_) => _setWing(c, w),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text('말투', style: captionStyle),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < toneNames.length; i++)
                        TogglePill(label: toneNames[i], selected: c.tone == i, onChanged: (_) => _setTone(c, i)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(toneDescs[c.tone], style: captionStyle),
                  const SizedBox(height: 16),
                  const Text('성격 태그', style: captionStyle),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i <= tagVoices.length; i++)
                        TogglePill(label: tagName(i), selected: c.tag == i, onChanged: (_) => _setTag(c, i)),
                    ],
                  ),
                  if (c.tag != 0) ...[const SizedBox(height: 4), Text(tagVoices[c.tag - 1].desc, style: captionStyle)],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(onPressed: () => _quiz(c), child: const Text('테스트로 정하기')),
                      OutlinedButton(onPressed: () => _pickPersona(c), child: const Text('애니어그램 직접 고르기')),
                    ],
                  ),
                ],
              ),
            ),
            SectionLabel(
              '내가 쓴 대사 ${_lineCount(c)}',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    onPressed: () => openLineImport(context, c),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('불러오기'),
                  ),
                  TextButton.icon(onPressed: _addLine, icon: const Icon(Icons.add, size: 18), label: const Text('추가')),
                ],
              ),
            ),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: _lineCount(c) == 0
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        '캐릭터가 해 줬으면 하는 말을 적어 두면 알림에 섞여 와요. 비 오는 날 같은 날씨별 대사도 넣을 수 있어요. 많이 넣을 땐 엑셀이나 메모 파일로 불러오면 편해요.',
                        style: TextStyle(color: muted),
                      ),
                    )
                  : Column(
                      children: [
                        for (final (map, key, list) in [
                          (null, 'always', c.customLines),
                          for (final k in slotKeys) (c.timeLines, k, c.timeLines[k] ?? const <String>[]),
                          for (final k in weatherKeys) (c.weatherLines, k, c.weatherLines[k] ?? const <String>[]),
                        ])
                          if (list.isNotEmpty)
                            ExpansionTile(
                              key: PageStorageKey('lines-${c.id}-$key'),
                              tilePadding: EdgeInsets.zero,
                              childrenPadding: EdgeInsets.zero,
                              shape: const Border(),
                              collapsedShape: const Border(),
                              initiallyExpanded: _lineCount(c) <= 10,
                              title: Text(
                                '${labelName(key)} · ${list.length}',
                                style: const TextStyle(fontSize: 15, color: ink),
                              ),
                              children: [
                                for (final line in list)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: Text(line, style: const TextStyle(fontSize: 14, color: ink)),
                                    trailing: IconButton(
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
                                      alignment: Alignment.centerRight,
                                      icon: const Icon(Icons.close, size: 18, color: muted),
                                      onPressed: () {
                                        if (map == null) {
                                          c.customLines.remove(line);
                                        } else {
                                          map[key]?.remove(line);
                                          if (map[key]?.isEmpty ?? false) map.remove(key);
                                        }
                                        store.save();
                                      },
                                    ),
                                  ),
                              ],
                            ),
                      ],
                    ),
            ),
            const SectionLabel('알림'),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('캐릭터 알림 받기', style: TextStyle(fontWeight: FontWeight.w400, fontSize: 15)),
                    value: n.enabled,
                    onChanged: (v) async {
                      if (v && !store.canEnableNotify) {
                        showNotice(context, notifyFullText);
                        return;
                      }
                      n.enabled = v;
                      if (v) await AppScope.notifierOf(context)?.requestPermission();
                      await store.save();
                    },
                  ),
                  if (n.enabled) ...[
                    if (_exact == false) ...[
                      const Hairline(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.schedule, color: Colors.deepOrange),
                        title: const Text('정해진 시간에 딱 맞춰 받기'),
                        subtitle: const Text('권한이 없으면 알림이 최대 1시간 늦게 올 수 있어요.'),
                        trailing: EdgeButton(label: '허용', onPressed: _askExact),
                      ),
                    ],
                    const Hairline(),
                    const Padding(
                      padding: EdgeInsets.only(top: 14, bottom: 8),
                      child: Text('정해진 시간', style: TextStyle(fontWeight: FontWeight.w400, fontSize: 15)),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final m in n.fixedTimes)
                          InputChip(
                            label: Text(fmtMinutes(m), style: const TextStyle(color: ink, fontSize: 13)),
                            onDeleted: () {
                              n.fixedTimes.remove(m);
                              store.save();
                            },
                          ),
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 16, color: ink),
                          label: const Text('시간 추가', style: TextStyle(color: ink, fontSize: 13)),
                          onPressed: _addFixedTime,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('랜덤 알림 (하루)', style: TextStyle(fontWeight: FontWeight.w400, fontSize: 15)),
                        ),
                        IconButton(
                          onPressed: n.randomPerDay > 0
                              ? () {
                                  n.randomPerDay--;
                                  store.save();
                                }
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('${n.randomPerDay}번', style: numeral(26)),
                        IconButton(
                          onPressed: n.randomPerDay < 10
                              ? () {
                                  n.randomPerDay++;
                                  store.save();
                                }
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                    if (n.randomPerDay > 0)
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('언제 사이에', style: TextStyle(color: muted)),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(onPressed: () => _pickRange(true), child: Text(fmtMinutes(n.randomStart))),
                                const Text('~'),
                                EdgeButton(label: fmtMinutes(n.randomEnd), onPressed: () => _pickRange(false)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    if (rangeBad && n.randomPerDay > 0)
                      const Text('끝나는 시간이 시작보다 늦어야 해요.', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                    const Divider(height: 24),
                    const Text('알림에 섞을 말', style: TextStyle(fontWeight: FontWeight.w400, fontSize: 15)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        TogglePill(
                          label: '시간대 인사',
                          selected: n.useGreeting,
                          onChanged: (v) {
                            n.useGreeting = v;
                            store.save();
                          },
                        ),
                        TogglePill(
                          label: '디데이',
                          selected: n.useDday,
                          onChanged: (v) {
                            n.useDday = v;
                            store.save();
                          },
                        ),
                        TogglePill(
                          label: '할 일',
                          selected: n.useTodo,
                          onChanged: (v) {
                            n.useTodo = v;
                            store.save();
                          },
                        ),
                        TogglePill(
                          label: '내가 쓴 대사',
                          selected: n.useCustom,
                          onChanged: (v) {
                            n.useCustom = v;
                            store.save();
                          },
                        ),
                        TogglePill(
                          label: '배고픔·기분',
                          selected: n.useCare,
                          onChanged: (v) {
                            n.useCare = v;
                            store.save();
                          },
                        ),
                        TogglePill(
                          label: '날씨',
                          selected: n.useWeather,
                          onChanged: (v) {
                            n.useWeather = v;
                            store.save();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
            if (n.enabled) ...[
              const SectionLabel('다음 알림 미리보기'),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    if (preview.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('예정된 알림이 없어요. 시간을 추가해 보세요.', style: TextStyle(color: muted)),
                      ),
                    for (final p in preview)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(
                                '${shortDateFmt.format(p.at).split(' ').take(2).join(' ')}\n${fmtMinutes(p.at.hour * 60 + p.at.minute)}',
                                style: const TextStyle(fontSize: 12, color: muted),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(p.body, style: const TextStyle(fontSize: 14))),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _sendTest,
                icon: const Icon(Icons.notifications_active_outlined, size: 16),
                label: const Text('지금 알림 하나 받아 보기'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

const _weatherDays = {
  'clear': '맑은 날',
  'cloudy': '흐린 날',
  'rain': '비 오는 날',
  'snow': '눈 오는 날',
  'hot': '더운 날',
  'cold': '추운 날',
};
