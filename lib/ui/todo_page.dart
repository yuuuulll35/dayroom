import 'package:material_ui/material_ui.dart';

import '../lines.dart';
import '../limits.dart';
import 'common.dart';

class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final store = AppScope.of(context);
    final t = _input.text.trim();
    if (t.isEmpty) return;
    if (!store.canAddTodo) {
      showNotice(context, '할 일은 $todosMaxCount개까지 적을 수 있어요. 끝낸 일을 지워 주세요.');
      return;
    }
    _input.clear();
    await store.addTodo(t);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final open = store.todos.where((t) => !t.done).toList();
    final done = store.todos.where((t) => t.done).toList();
    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            PageHeader(eyebrow: open.isEmpty ? 'All clear' : '${open.length} left', title: '할 일'),
            TextField(
              controller: _input,
              focusNode: _focus,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _add(),
              maxLength: todoMax,
              style: const TextStyle(fontSize: 16, color: ink),
              decoration: InputDecoration(
                hintText: '새로운 할 일',
                counterText: '',
                prefixIcon: const SizedBox(
                  width: 34,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(Icons.add, size: 20, color: muted),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 34),
                suffixIcon: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.only(left: 12),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: _add,
                  child: const Text('추가'),
                ),
                suffixIconConstraints: const BoxConstraints(minWidth: 0),
              ),
            ),
            if (store.todos.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Column(
                  children: [
                    if (store.mainCharacter != null) CharacterAvatar(character: store.mainCharacter!, size: 64),
                    const SizedBox(height: 12),
                    Text(
                      '할 일을 적어 두면 ${withSubject(store.mainCharacter?.name ?? '캐릭터')} 챙겨 줄게요',
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
            if (open.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final t in open) _TodoRow(id: t.id, text: t.text, done: false),
            ],
            if (done.isNotEmpty) ...[
              SectionLabel(
                'Done · ${done.length}',
                trailing: TextButton(onPressed: store.clearDoneTodos, child: const Text('모두 지우기')),
              ),
              for (final t in done) _TodoRow(id: t.id, text: t.text, done: true),
            ],
          ],
        ),
      ),
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({required this.id, required this.text, required this.done});

  final String id;
  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    return Dismissible(
      key: ValueKey(id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => store.deleteTodo(id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 8),
        child: const Text('삭제', style: captionStyle),
      ),
      child: InkWell(
        onTap: () => store.toggleTodo(id),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? ink : Colors.transparent,
                  border: Border.all(color: done ? ink : muted, width: 1.2),
                ),
                child: done ? const Icon(Icons.check, size: 12, color: paper) : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 15,
                    letterSpacing: -0.2,
                    color: done ? muted : ink,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
