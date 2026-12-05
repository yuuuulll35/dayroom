import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../limits.dart';
import '../line_import.dart';
import '../models.dart';
import 'common.dart';

Future<void> openLineImport(BuildContext context, Character c) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LineImportPage(characterId: c.id)));

class LineImportPage extends StatefulWidget {
  const LineImportPage({super.key, required this.characterId});

  final String characterId;

  @override
  State<LineImportPage> createState() => _LineImportPageState();
}

class _LineImportPageState extends State<LineImportPage> {
  final _paste = TextEditingController();
  List<List<String>>? _rows;
  String? _source;
  String? _error;
  bool _replace = false;
  bool _busy = false;

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  Character? _char() => AppScope.of(context).characterById(widget.characterId);

  Future<void> _pickFile() async {
    setState(() => _busy = true);
    try {
      final f = await FilePicker.pickFile();
      if (f == null) return;
      final size = await f.length();
      if (size != null && size > 5 * 1024 * 1024) throw const ImportError('파일이 너무 커요. 5MB 이하로 넣어 주세요.');
      final rows = readLineFile(f.name, await f.readAsBytes());
      setState(() {
        _rows = rows;
        _source = f.name;
        _error = null;
        _paste.clear();
      });
    } on ImportError catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = '파일을 읽다가 문제가 생겼어요. 형식을 확인해 주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onPaste(String v) {
    setState(() {
      _error = null;
      _source = v.trim().isEmpty ? null : '붙여넣은 글';
      _rows = v.trim().isEmpty ? null : parseText(v);
    });
  }

  Future<void> _copySample() async {
    await Clipboard.setData(const ClipboardData(text: importSample));
    if (mounted) showNotice(context, '양식을 복사했어요. 엑셀이나 구글 시트 A1 칸에 붙여넣어 보세요.');
  }

  Future<void> _copyMine(Character c) async {
    await Clipboard.setData(ClipboardData(text: exportLines(c)));
    if (mounted) showNotice(context, '지금 대사 ${lineCountOf(c)}개를 복사했어요. 시트에 붙여넣으면 표가 돼요.');
  }

  Future<void> _apply(Character c, LineImport imp) async {
    if (_replace && lineCountOf(c) > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          actionsAlignment: MainAxisAlignment.center,
          titlePadding: dialogTitlePadding,
          contentPadding: dialogContentPadding,
          title: const Text('기존 대사를 지울까요?', textAlign: TextAlign.center),
          content: Text('지금 있는 대사 ${lineCountOf(c)}개를 지우고\n${imp.total}개로 바꿔요.', textAlign: TextAlign.center),
          actions: [
            dialogButtons([
              TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
              TextButton(style: dialogDangerStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('바꾸기')),
            ]),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    applyImport(c, imp, replace: _replace);
    AppScope.of(context).save();
    showNotice(context, '대사 ${imp.total}개를 넣었어요.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = _char();
    if (c == null) return const Scaffold(body: SizedBox.shrink());
    final rows = _rows;
    final imp = rows == null ? null : importRows(rows, existing: c, replace: _replace);
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(title: const Text('대사 한꺼번에 넣기'), backgroundColor: paper),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const SectionLabel('양식'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('A열에 언제, B열에 대사를 적어 주세요.', style: TextStyle(fontSize: 15, color: ink)),
                  const SizedBox(height: 10),
                  _sampleTable(),
                  const SizedBox(height: 10),
                  const Text(
                    '언제 칸에 쓸 수 있는 말\n'
                    '· 항상 (비워 둬도 돼요)\n'
                    '· 아침 · 점심 · 오후 · 저녁 · 밤\n'
                    '· 맑음 · 흐림 · 비 · 눈 · 더위 · 추위\n\n'
                    '대사만 한 줄씩 적은 메모도 돼요. [아침] 처럼 제목 줄을 넣으면 아래 대사가 그 시간대로 들어가요.',
                    style: captionStyle,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(onPressed: _copySample, child: const Text('양식 복사')),
                      if (lineCountOf(c) > 0)
                        OutlinedButton(onPressed: () => _copyMine(c), child: const Text('지금 대사 복사')),
                    ],
                  ),
                ],
              ),
            ),
            const SectionLabel('넣을 대사'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _pickFile,
                    icon: const Icon(Icons.upload_file, size: 16),
                    label: const Text('파일 고르기 (엑셀 · CSV · TXT)'),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _paste,
                    minLines: 4,
                    maxLines: 10,
                    onChanged: _onPaste,
                    decoration: const InputDecoration(
                      labelText: '또는 여기에 붙여넣기',
                      hintText: '시트에서 칸을 복사해 붙여넣거나\n대사를 한 줄에 하나씩 적어 주세요',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: const TextStyle(color: Colors.deepOrange, fontSize: 13)),
                  ],
                ],
              ),
            ),
            if (imp != null) ...[
              SectionLabel(_source == null ? '미리보기' : '미리보기 · $_source'),
              Panel(child: _preview(c, imp)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sampleTable() {
    const rows = [('언제', '대사'), ('항상', '오늘도 보고 싶었어'), ('아침', '좋은 아침! 일어났어?'), ('비', '우산 챙겼어?')];
    return Table(
      border: TableBorder.all(color: hairline, width: 0.8),
      columnWidths: const {0: IntrinsicColumnWidth()},
      children: [
        for (final (i, (a, b)) in rows.indexed)
          TableRow(
            children: [
              for (final t in [a, b])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  child: Text(t, style: TextStyle(fontSize: 13, color: i == 0 ? muted : ink)),
                ),
            ],
          ),
      ],
    );
  }

  Widget _preview(Character c, LineImport imp) {
    final notes = [
      if (imp.duplicates > 0) '이미 있거나 겹친 대사 ${imp.duplicates}개는 뺐어요.',
      if (imp.cut > 0) '$lineMax자가 넘는 대사 ${imp.cut}개는 뒷부분을 잘랐어요.',
      if (imp.overflow > 0) '한 캐릭터에 $linesMaxCount개까지라서 ${imp.overflow}개는 못 넣어요.',
      if (imp.unknown.isNotEmpty)
        '모르는 분류라서 건너뛴 줄: ${imp.unknown.take(5).join(', ')}${imp.unknown.length > 5 ? ' 외' : ''}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(imp.isEmpty ? '넣을 대사가 없어요' : '대사 ${imp.total}개', style: titleStyle),
        const SizedBox(height: 8),
        for (final k in importLabelOrder)
          if (imp.lines[k] case final l?)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${labelName(k)} ${l.length}', style: captionStyle),
                  const SizedBox(height: 2),
                  for (final line in l.take(3)) Text(line, style: const TextStyle(fontSize: 14, color: ink)),
                  if (l.length > 3) Text('… 외 ${l.length - 3}개', style: captionStyle),
                ],
              ),
            ),
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(n, style: captionStyle),
          ),
        if (lineCountOf(c) > 0) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TogglePill(label: '기존 대사에 더하기', selected: !_replace, onChanged: (_) => setState(() => _replace = false)),
              TogglePill(label: '기존 대사 지우고 바꾸기', selected: _replace, onChanged: (_) => setState(() => _replace = true)),
            ],
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: imp.isEmpty ? null : () => _apply(c, imp),
            child: Text(imp.isEmpty ? '넣을 대사가 없어요' : '${imp.total}개 넣기'),
          ),
        ),
      ],
    );
  }
}
