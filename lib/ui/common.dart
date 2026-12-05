import 'dart:io';
import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../care.dart';
import '../limits.dart';
import '../media.dart';
import '../platform/local_image.dart';
import '../lines.dart';
import '../models.dart';
import '../notifier.dart';
import '../store.dart';

const notifyFullText = '알림은 캐릭터 $notifyMaxCount명까지 켤 수 있어요. 다른 캐릭터의 알림을 끄고 켜 주세요.';
const notifyFullOnCreate = '알림 켠 캐릭터가 이미 $notifyMaxCount명이라, 새 캐릭터는 알림이 꺼진 채로 만들었어요.';

void showNotice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        content: Text(message, style: const TextStyle(color: paper)),
      ),
    );
}

Future<bool> confirmDiscard(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      actionsAlignment: MainAxisAlignment.center,
      titlePadding: dialogTitlePadding,
      contentPadding: dialogContentPadding,
      title: const Text('작성 중인 내용이 있어요', textAlign: TextAlign.center),
      content: const Text('지금 나가면\n입력한 내용이 저장되지 않아요.', textAlign: TextAlign.center),
      actions: [
        dialogButtons([
          TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx, false), child: const Text('계속 쓰기')),
          TextButton(style: dialogDangerStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('나가기')),
        ]),
      ],
    ),
  );
  return ok ?? false;
}

Future<String?> askEmoji(BuildContext context) async {
  final c = TextEditingController();
  String? error;
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        titlePadding: dialogTitlePadding,
        contentPadding: dialogContentPadding,
        title: const Text('이모지 입력', textAlign: TextAlign.center),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(hintText: '예: 🧸', errorText: error),
        ),
        actions: [
          dialogButtons([
            TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
            TextButton(
              style: dialogConfirmStyle,
              onPressed: () {
                final e = singleEmoji(c.text);
                if (e == null) {
                  setLocal(() => error = '이모지 하나를 넣어 주세요');
                  return;
                }
                Navigator.pop(ctx, e);
              },
              child: const Text('확인'),
            ),
          ]),
        ],
      ),
    ),
  );
  Future.delayed(const Duration(milliseconds: 500), c.dispose);
  return v;
}

class AppScope extends InheritedNotifier<AppStore> {
  const AppScope({super.key, required AppStore store, required this.notices, required super.child})
    : super(notifier: store);

  final Notifier? notices;

  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static Notifier? notifierOf(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notices;
}

const ink = Color(0xFF1D1C1A);
const paper = Color(0xFFF5F3EF);
const surface = Color(0xFFFCFBF9);
const hairline = Color(0xFFE4E0D9);
const muted = Color(0xFF9B958D);
const accent = Color(0xFF1D1C1A);

const cardColors = <int>[
  0xFFD9B8B0,
  0xFFD8C6A5,
  0xFFB9C4AE,
  0xFFAFBFCB,
  0xFFC2B8CE,
  0xFFC9C2B8,
  0xFFDDB79B,
  0xFF9E9A94,
];

const quickEmojis = ['❤️', '⭐', '🎂', '💍', '🎤', '📚', '✈️', '🐶', '🐱', '🍀', '🎮', '💪'];
const characterEmojis = ['🐥', '🐱', '🐶', '🐰', '🐻', '🦊', '🐼', '🐹', '🐸', '🐧', '🦄', '👻'];

final dateFmt = DateFormat('yyyy. M. d. E', 'ko');
final shortDateFmt = DateFormat('M. d. E', 'ko');
final headerDateFmt = DateFormat('M월 d일 EEEE', 'ko');

String fmtMinutes(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

const _tabular = [FontFeature.tabularFigures()];

TextStyle numeral(double size, {Color color = ink}) => TextStyle(
  fontSize: size,
  fontWeight: FontWeight.w200,
  letterSpacing: -size * 0.04,
  height: 1.0,
  color: color,
  fontFeatures: _tabular,
);

const titleStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: ink, letterSpacing: -0.2);
const captionStyle = TextStyle(fontSize: 12, color: muted, letterSpacing: 0.1);
const eyebrowStyle = TextStyle(fontSize: 11, color: muted, fontWeight: FontWeight.w500, letterSpacing: 1.6);

Color tint(int color, [double alpha = 1]) => Color(color).withValues(alpha: alpha);

final _hangul = RegExp('[가-힣]');

TextStyle eyebrowFor(String text) =>
    _hangul.hasMatch(text) ? eyebrowStyle.copyWith(letterSpacing: 0.2, fontSize: 12) : eyebrowStyle;

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.eyebrow, this.trailing});

  final String title;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(eyebrow!.toUpperCase(), style: eyebrowFor(eyebrow!)),
                  const SizedBox(height: 2),
                ],
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w300,
                    color: ink,
                    letterSpacing: -1,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({super.key, required this.character, this.size = 56, this.ring = false, this.animate = false});

  final Character character;
  final double size;
  final bool ring;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final original = character.imagePath;
    final still = original == null ? null : iconPathFor(original);
    final img = original == null
        ? null
        : (!animate && !isWebPath(original) && File(still!).existsSync() ? still : original);
    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFECE8E2),
        border: ring ? Border.all(color: paper, width: 2) : null,
        image: img == null
            ? null
            : DecorationImage(
                image: ResizeImage(localImage(img), width: (size * 3).round()),
                fit: BoxFit.cover,
              ),
      ),
      alignment: Alignment.center,
      child: img == null ? Text(character.emoji, style: TextStyle(fontSize: size * 0.5)) : null,
    );
    return img == null ? avatar : RepaintBoundary(child: avatar);
  }
}

Future<(String, String)?> showNewCharacterDialog(BuildContext context) {
  final name = TextEditingController();
  var emoji = characterEmojis[Random().nextInt(characterEmojis.length)];
  return showDialog<(String, String)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        titlePadding: dialogTitlePadding,
        contentPadding: dialogContentPadding,
        title: const Text('새 캐릭터', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFECE8E2)),
              child: Text(emoji, style: const TextStyle(fontSize: 36)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: name,
              autofocus: true,
              textAlign: TextAlign.center,
              maxLength: characterNameMax,
              onChanged: (_) => setLocal(() {}),
              decoration: const InputDecoration(hintText: '이름', counterText: ''),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 2,
              runSpacing: 2,
              alignment: WrapAlignment.center,
              children: [
                for (final e in characterEmojis)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setLocal(() => emoji = e),
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: e == emoji ? const Color(0xFFECE8E2) : Colors.transparent,
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 20)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('직접 첨부한 이미지는\n캐릭터 탭에서 바꿀 수 있어요', textAlign: TextAlign.center, style: captionStyle),
          ],
        ),
        actions: [
          dialogButtons([
            TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
            TextButton(
              style: dialogConfirmStyle,
              onPressed: name.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, (clean(name.text, characterNameMax), emoji)),
              child: const Text('만들기'),
            ),
          ]),
        ],
      ),
    ),
  );
}

class CharacterTalk extends StatefulWidget {
  const CharacterTalk({
    super.key,
    required this.character,
    this.greet = false,
    this.showCare = false,
    this.showName = true,
    this.onReact,
  });

  final Character character;
  final bool greet;
  final bool showCare;
  final bool showName;
  final void Function(String line, String? pop)? onReact;

  @override
  State<CharacterTalk> createState() => _CharacterTalkState();
}

String talkCore(Character c, String line) {
  final me = c.callMe.trim();
  if (me.isEmpty) return line;
  final prefix = '$me, ';
  return line.startsWith(prefix) ? line.substring(prefix.length) : line;
}

String nextTalkLine(String Function() roll, Character c, String? current, List<String> recent) {
  final cur = current == null ? null : talkCore(c, current);
  String? fallback;
  for (var i = 0; i < 24; i++) {
    final cand = roll();
    final core = talkCore(c, cand);
    if (core == cur) continue;
    fallback ??= cand;
    if (!recent.contains(core)) return cand;
  }
  return fallback ?? current ?? roll();
}

class _CharacterTalkState extends State<CharacterTalk> {
  final _rng = Random();
  final _recent = <String>[];
  String? _line;
  int _turn = 0;
  bool _pressed = false;
  String? _pop;
  bool _busy = false;

  void _say(String line, {String? pop, bool care = false}) {
    _recent.add(talkCore(widget.character, line));
    if (_recent.length > 3) _recent.removeAt(0);
    widget.onReact?.call(line, care ? pop : null);
    setState(() {
      _line = line;
      _pop = pop;
      _turn++;
    });
  }

  void _talk(AppStore store) {
    final c = widget.character;
    if (store.isAsleep(c)) return;
    applyCare(c, DateTime.now(), fun: 1);
    _say(nextTalkLine(() => lineFor(store, c, DateTime.now(), _rng), c, _line, _recent), pop: '💬');
  }

  Future<void> _care(AppStore store, bool food) async {
    if (_busy) return;
    _busy = true;
    final c = widget.character;
    final (line, pop) = food ? await store.feed(c, _rng) : await store.play(c, _rng);
    if (mounted) _say(line, pop: pop, care: true);
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final c = widget.character;
    final care = careAt(c, DateTime.now());
    final asleep = store.isAsleep(c);
    if (asleep) {
      _line = asleepLine;
    } else if (_line == null || _line == asleepLine) {
      if (widget.greet && store.justCheckedIn) {
        store.justCheckedIn = false;
        _line = checkInLine(store.streak, voiceOf(c, _rng));
      } else {
        _line = lineFor(store, c, DateTime.now(), _rng);
      }
    }
    final caption = [
      if (widget.showName) '— ${c.name}',
      if (asleep) '자는 중' else if (widget.showCare && care.word != '평온함') care.word,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          onTap: () => _talk(store),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedScale(
                      scale: _pressed ? 0.9 : 1,
                      duration: const Duration(milliseconds: 120),
                      curve: Curves.easeOut,
                      child: CharacterAvatar(character: c, size: 40),
                    ),
                    if (_pop != null)
                      Positioned(
                        right: -10,
                        top: -6,
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey('pop$_turn'),
                          tween: Tween(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOut,
                          builder: (context, t, child) => t >= 1
                              ? const SizedBox.shrink()
                              : Transform.translate(
                                  offset: Offset(0, -18 * t),
                                  child: Transform.scale(
                                    scale: t < 0.75 ? 0.6 + 0.5 * min(1, t * 3) : 1.1 * (1 - (t - 0.75) / 0.25),
                                    child: child,
                                  ),
                                ),
                          child: Text(_pop!, style: const TextStyle(fontSize: 16)),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topLeft,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        layoutBuilder: (current, previous) =>
                            Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(anim),
                            child: child,
                          ),
                        ),
                        child: SizedBox(
                          key: ValueKey(_turn),
                          width: double.infinity,
                          child: Text(
                            _line!,
                            style: const TextStyle(
                              fontSize: 17,
                              height: 1.45,
                              color: ink,
                              fontWeight: FontWeight.w400,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (caption.isNotEmpty) ...[const SizedBox(height: 3), Text(caption, style: captionStyle)],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (widget.showCare) ...[
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 54),
            child: Row(
              children: [
                CareMeter(label: '배', value: care.full),
                const SizedBox(width: 14),
                CareMeter(label: '기분', value: care.fun),
                const Spacer(),
                _CareButton(label: '밥 주기', onTap: () => _care(store, true)),
                const SizedBox(width: 6),
                _CareButton(label: '놀아 주기', onTap: () => _care(store, false)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class CareMeter extends StatelessWidget {
  const CareMeter({super.key, required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final low = value < lowStat;
    return Semantics(
      label: '$label ${value.round()}',
      child: Row(
        children: [
          Text(label, style: captionStyle.copyWith(fontSize: 11)),
          const SizedBox(width: 6),
          Container(
            width: 44,
            height: 3,
            decoration: BoxDecoration(color: hairline, borderRadius: BorderRadius.circular(2)),
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              widthFactor: (value / 100).clamp(0.02, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: low ? const Color(0xFFC98A7E) : ink,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CareButton extends StatelessWidget {
  const _CareButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: hairline),
          ),
          child: Text(label, style: const TextStyle(fontSize: 12, color: ink)),
        ),
      ),
    );
  }
}

class TogglePill extends StatelessWidget {
  const TogglePill({super.key, required this.label, required this.selected, required this.onChanged});

  final String label;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () => onChanged(!selected),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? ink : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? ink : hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[const Icon(Icons.check, size: 14, color: paper), const SizedBox(width: 6)],
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: max(60, MediaQuery.sizeOf(context).width - 110)),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: selected ? paper : ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 32, 4, 10),
      child: Row(
        children: [
          Expanded(child: Text(text.toUpperCase(), style: eyebrowFor(text))),
          if (trailing != null)
            TextButtonTheme(
              data: TextButtonThemeData(
                style: TextButton.styleFrom(
                  foregroundColor: ink,
                  padding: const EdgeInsets.only(left: 12),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              child: trailing!,
            ),
        ],
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(4, padding.top, 4, padding.bottom),
      decoration: const BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: hairline, width: 0.8)),
      ),
      child: child,
    );
  }
}

class Hairline extends StatelessWidget {
  const Hairline({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) => Divider(height: 1, thickness: 0.8, color: hairline, indent: indent);
}

class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onPressed, required this.tooltip, this.heroTag});

  final VoidCallback onPressed;
  final String tooltip;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: heroTag,
      tooltip: tooltip,
      elevation: 0,
      highlightElevation: 0,
      backgroundColor: ink,
      foregroundColor: paper,
      shape: const CircleBorder(),
      onPressed: onPressed,
      child: const Icon(Icons.add, size: 26),
    );
  }
}

class EdgeButton extends StatelessWidget {
  const EdgeButton({super.key, required this.label, required this.onPressed, this.color});

  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: color ?? ink,
        padding: const EdgeInsets.only(left: 12),
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

final _pickedFmt = DateFormat('yyyy년 M월 d일 (E)', 'ko');

const danger = Color(0xFFB8513D);

ButtonStyle _dialogButton(Color bg, Color fg, {FontWeight weight = FontWeight.w600}) => TextButton.styleFrom(
  foregroundColor: fg,
  backgroundColor: bg,
  disabledForegroundColor: paper,
  disabledBackgroundColor: bg.withValues(alpha: 0.28),
  padding: const EdgeInsets.symmetric(horizontal: 12),
  minimumSize: const Size(96, 48),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  textStyle: TextStyle(fontSize: 15, fontWeight: weight, letterSpacing: -0.2),
);

final dialogCancelStyle = _dialogButton(const Color(0xFFEAE6E0), ink, weight: FontWeight.w500);
final dialogConfirmStyle = _dialogButton(ink, paper);
final dialogDangerStyle = _dialogButton(danger, paper);

const dialogTitlePadding = EdgeInsets.fromLTRB(24, 28, 24, 0);
const dialogContentPadding = EdgeInsets.fromLTRB(24, 10, 24, 24);

Widget dialogButtons(List<Widget> buttons) => Row(
  children: [
    for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: b)],
  ],
);

Future<DateTime?> pickDate(BuildContext context, DateTime initial) {
  final first = DateTime(1900), last = DateTime(2200);
  var picked = initial.isBefore(first) ? first : (initial.isAfter(last) ? last : initial);
  return showDialog<DateTime>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => Dialog(
        backgroundColor: paper,
        surfaceTintColor: paper,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('날짜 선택', style: captionStyle),
                const SizedBox(height: 6),
                Text(_pickedFmt.format(picked), style: const TextStyle(fontSize: 18, color: ink, letterSpacing: -0.3)),
                const SizedBox(height: 12),
                const Hairline(),
                const SizedBox(height: 8),
                CalendarDatePicker(
                  initialDate: picked,
                  firstDate: first,
                  lastDate: last,
                  onDateChanged: (d) => setLocal(() => picked = d),
                ),
                const SizedBox(height: 8),
                dialogButtons([
                  TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
                  TextButton(
                    style: dialogConfirmStyle,
                    onPressed: () => Navigator.pop(ctx, dateOnly(picked)),
                    child: const Text('확인'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
