import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../lines.dart';
import '../persona.dart';
import 'common.dart';

Future<int?> showPersonaPicker(BuildContext context, int current) {
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: paper,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('성격 고르기', style: titleStyle),
            ),
            for (final p in personas)
              InkWell(
                onTap: () => Navigator.pop(ctx, p.type),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          p.type == 0 ? '–' : '${p.type}',
                          style: const TextStyle(fontSize: 18, color: muted),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name, style: const TextStyle(fontSize: 15, color: ink)),
                            const SizedBox(height: 2),
                            Text(p.desc, style: captionStyle),
                          ],
                        ),
                      ),
                      if (p.type == current) const Icon(Icons.check, size: 18, color: ink),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<(int, int)?> openPersonaQuiz(BuildContext context, String name) {
  return Navigator.of(context).push<(int, int)>(MaterialPageRoute(builder: (_) => PersonaQuizPage(name: name)));
}

class PersonaQuizPage extends StatefulWidget {
  const PersonaQuizPage({super.key, required this.name});

  final String name;

  @override
  State<PersonaQuizPage> createState() => _PersonaQuizPageState();
}

class _PersonaQuizPageState extends State<PersonaQuizPage> {
  final _picks = <int>[];
  final _rng = Random();
  late final List<List<QuizOption>> _options = [
    for (final q in personaQuiz) ([...q.options]..shuffle(_rng)),
  ];

  bool get _done => _picks.length == personaQuiz.length;

  void _answer(int type) => setState(() => _picks.add(type));

  void _back() => setState(() => _picks.removeLast());

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _picks.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: paper,
        appBar: AppBar(
          backgroundColor: paper,
          surfaceTintColor: paper,
          title: const Text('성격 테스트'),
          actions: [
            if (_picks.isNotEmpty)
              IconButton(tooltip: '그만하기', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
          ],
        ),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _done ? _result(context) : _question(context),
          ),
        ),
      ),
    );
  }

  Widget _question(BuildContext context) {
    final i = _picks.length;
    final q = personaQuiz[i];
    return ListView(
      key: ValueKey(i),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text('${i + 1} / ${personaQuiz.length}', style: eyebrowFor('1')),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: i / personaQuiz.length,
            minHeight: 3,
            backgroundColor: hairline,
            color: ink,
          ),
        ),
        const SizedBox(height: 28),
        Text('${widget.name}${hasBatchim(widget.name) ? '이라면' : '라면'}', style: captionStyle),
        const SizedBox(height: 6),
        Text(q.text, style: const TextStyle(fontSize: 24, height: 1.3, color: ink)),
        const SizedBox(height: 24),
        for (final o in _options[i])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _answer(o.type),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: hairline),
                  ),
                  child: Text(o.text, style: const TextStyle(fontSize: 15, color: ink)),
                ),
              ),
            ),
          ),
        if (i > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _back,
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('이전 문항'),
            ),
          ),
      ],
    );
  }

  Widget _result(BuildContext context) {
    final p = personaOf(quizResult(_picks));
    final wing = quizWing(_picks, p.type);
    final samples = [
      pick(p.greet['morning']!, _rng),
      fill(pick(p.fedHungry, _rng), food: '🍓'),
      fill(pick(p.playBored, _rng), toy: '🎈'),
    ];
    return ListView(
      key: const ValueKey('result'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text('${widget.name}의 성격은', style: captionStyle),
        const SizedBox(height: 6),
        Text(personaLabel(p.type, wing), style: const TextStyle(fontSize: 30, height: 1.2, color: ink)),
        const SizedBox(height: 8),
        Text(p.desc, style: const TextStyle(fontSize: 15, color: muted)),
        if (wing != 0) ...[
          const SizedBox(height: 4),
          Text(wingNote(wing), style: const TextStyle(fontSize: 15, color: muted)),
        ],
        const SizedBox(height: 28),
        const Text('이런 말투로 말해요', style: captionStyle),
        const SizedBox(height: 10),
        for (final s in samples)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: hairline),
              ),
              child: Text(s, style: const TextStyle(fontSize: 15, color: ink)),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ink,
            foregroundColor: paper,
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: () => Navigator.pop(context, (p.type, wing)),
          child: const Text('이 성격으로 정하기'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() {
            _picks.clear();
            for (final o in _options) {
              o.shuffle(_rng);
            }
          }),
          child: const Text('다시 하기'),
        ),
      ],
    );
  }
}
