import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../care.dart';
import '../models.dart';
import '../notifier.dart';
import 'common.dart';

class RoomCarePanel extends StatefulWidget {
  const RoomCarePanel({super.key, required this.character, required this.onReact});

  final Character character;
  final void Function(String line, String? pop) onReact;

  @override
  State<RoomCarePanel> createState() => _RoomCarePanelState();
}

class _RoomCarePanelState extends State<RoomCarePanel> {
  final _rng = Random();
  bool _busy = false;

  Future<void> _care(bool food) async {
    if (_busy) return;
    _busy = true;
    final store = AppScope.of(context);
    final c = widget.character;
    final (line, pop) = food ? await store.feed(c, _rng) : await store.play(c, _rng);
    widget.onReact(line, pop);
    _busy = false;
  }

  void _talk() {
    final store = AppScope.of(context);
    final c = widget.character;
    applyCare(c, DateTime.now(), fun: 1);
    widget.onReact(lineFor(store, c, DateTime.now(), _rng), null);
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final c = widget.character;
    final care = careAt(c, DateTime.now());
    const tone = Color(0xFFEDE5D9);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _talk,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                CharacterAvatar(character: c, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(c.name, style: titleStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(care.word, style: captionStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Text('말 걸기', style: captionStyle),
                const Icon(Icons.chevron_right, size: 16, color: muted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _CareAction(
                emoji: '🍙',
                label: '밥 주기',
                meterLabel: '배부름',
                value: care.full,
                tone: tone,
                onTap: () => _care(true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _CareAction(
                emoji: '🧶',
                label: '놀아 주기',
                meterLabel: '기분',
                value: care.fun,
                tone: tone,
                onTap: () => _care(false),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CareAction extends StatefulWidget {
  const _CareAction({
    required this.emoji,
    required this.label,
    required this.meterLabel,
    required this.value,
    required this.tone,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final String meterLabel;
  final double value;
  final Color tone;
  final VoidCallback onTap;

  @override
  State<_CareAction> createState() => _CareActionState();
}

class _CareActionState extends State<_CareAction> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final low = widget.value < lowStat;
    const warn = Color(0xFFCF8A7C);
    final hearts = careHearts(widget.value);
    return Semantics(
      button: true,
      label: '${widget.label}, ${widget.meterLabel} 하트 $hearts개',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: widget.tone,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: low ? warn.withValues(alpha: 0.5) : Colors.transparent),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: surface, shape: BoxShape.circle),
                  child: Text(widget.emoji, style: const TextStyle(fontSize: 18)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 5; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 250),
                                  transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                                  child: Icon(
                                    i < hearts ? Icons.favorite : Icons.favorite_border,
                                    key: ValueKey(i < hearts),
                                    size: 13,
                                    color: i < hearts
                                        ? (low ? warn : const Color(0xFFB98476))
                                        : ink.withValues(alpha: 0.18),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
