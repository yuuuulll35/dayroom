import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../dday_math.dart';
import '../diary_lines.dart';
import '../models.dart';
import '../platform/local_image.dart';
import 'common.dart';
import 'dday_face.dart';
import 'dday_form.dart';
import 'diary_form.dart';
import 'room_care.dart';
import 'room_pet.dart';

class DdayDetailPage extends StatefulWidget {
  const DdayDetailPage({super.key, required this.ddayId});

  final String ddayId;

  @override
  State<DdayDetailPage> createState() => _DdayDetailPageState();
}

class _DdayDetailPageState extends State<DdayDetailPage> {
  final _pet = GlobalKey<RoomPetState>();

  String get ddayId => widget.ddayId;

  Future<void> _delete(BuildContext context) async {
    final store = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        titlePadding: dialogTitlePadding,
        contentPadding: dialogContentPadding,
        title: const Text('디데이를 삭제할까요?', textAlign: TextAlign.center),
        content: const Text('되돌릴 수 없어요.\n연결된 일기는 지워지지 않고\n일기 탭에 남아요.', textAlign: TextAlign.center),
        actions: [
          dialogButtons([
            TextButton(style: dialogCancelStyle, onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            TextButton(style: dialogDangerStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제')),
          ]),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      Navigator.pop(context);
      await store.deleteDday(ddayId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final d = store.ddayById(ddayId);
    if (d == null) return const Scaffold(backgroundColor: paper);
    final today = DateTime.now();
    final tl = timelineOf(d, today);
    final entries = store.diaryFor(d.id);
    final resident = d.hidden ? null : store.characterById(d.characterId);
    final photo = d.photoPath;
    final fg = faceForeground(d);
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight;
    final light = fg.computeLuminance() > 0.5;
    final wroteToday = entries.any((e) => daysBetween(e.date, today) == 0);
    final todayIsMilestone = tl.future.isNotEmpty && tl.future.first.daysLeft == 0;

    final headH = MediaQuery.sizeOf(context).height * (photo == null ? 0.44 : 0.58);
    final appBar = SliverAppBar(
      pinned: true,
      expandedHeight: headH - MediaQuery.paddingOf(context).top,
      backgroundColor: photo == null ? faceBackground(d, FaceSize.detail) : const Color(0xFF2B2926),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Builder(
          builder: (context) {
            final s = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
            final range = s == null ? 0.0 : s.maxExtent - s.minExtent;
            final open = s == null || range <= 0 ? 1.0 : ((s.currentExtent - s.minExtent) / range).clamp(0.0, 1.0);
            return Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: DdayFace(
                    dday: d,
                    today: today,
                    size: FaceSize.detail,
                    topInset: top,
                    bottomInset: 24,
                    showContent: open > 0.82,
                  ),
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: -1,
                  height: 25,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: paper,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                  ),
                ),
                if (resident != null)
                  Positioned.fill(
                    top: top,
                    child: Offstage(
                      offstage: open < 0.82,
                      child: RepaintBoundary(
                        child: RoomPet(key: _pet, character: resident),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      foregroundColor: fg,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      actions: [
        if (!d.hidden)
          IconButton(
            tooltip: d.milestoneAlert ? '기념일 알림 켜짐' : '기념일 알림 꺼짐',
            icon: Icon(
              d.milestoneAlert ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
              size: 20,
            ),
            onPressed: () async {
              d.milestoneAlert = !d.milestoneAlert;
              await store.save();
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: ink,
                      content: Text(d.milestoneAlert ? '기념일 아침에 알려 줄게요' : '기념일 알림을 껐어요'),
                    ),
                  );
              }
            },
          ),
        IconButton(
          icon: const Icon(Icons.tune, size: 20),
          onPressed: () => showDdayForm(context, editing: d),
        ),
        IconButton(icon: const Icon(Icons.delete_outline, size: 20), onPressed: () => _delete(context)),
      ],
    );

    return Scaffold(
      backgroundColor: paper,
      floatingActionButton: AddButton(
        heroTag: 'add-diary',
        tooltip: '일기 작성',
        onPressed: () => openDiaryForm(context, ddayIds: [d.id]),
      ),
      body: CustomScrollView(
        slivers: [
          appBar,
          SliverToBoxAdapter(
            child: Container(
              color: paper,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (d.hidden)
                    Row(
                      children: [
                        const Expanded(child: Text('숨겨 둔 디데이예요. 날짜만 세고 있어요', style: captionStyle)),
                        EdgeButton(label: '다시 보이기', onPressed: () => store.setDdayHidden(d, false)),
                      ],
                    )
                  else if (resident != null)
                    RoomCarePanel(
                      key: ValueKey('room-${resident.id}'),
                      character: resident,
                      onReact: (line, pop) => _pet.currentState?.react(line, pop),
                    )
                  else
                    Row(
                      children: [
                        const Expanded(child: Text('이 방에는 아직 캐릭터가 없어요', style: captionStyle)),
                        EdgeButton(
                          label: '데려오기',
                          onPressed: () => showDdayForm(context, editing: d),
                        ),
                      ],
                    ),
                  const SectionLabel('일정'),
                  const Hairline(),
                  for (final m in tl.past) _TimelineRow(m: m, state: _RowState.past),
                  if (!todayIsMilestone)
                    _TodayRow(
                      today: today,
                      wrote: wroteToday,
                      onWrite: () => openDiaryForm(context, ddayIds: [d.id]),
                    ),
                  for (final (i, m) in tl.future.indexed)
                    m.daysLeft == 0
                        ? _TodayRow(
                            today: today,
                            label: m.label,
                            wrote: wroteToday,
                            onWrite: () => openDiaryForm(context, ddayIds: [d.id]),
                          )
                        : _TimelineRow(
                            m: m,
                            state: i == (todayIsMilestone ? 1 : 0) ? _RowState.next : _RowState.future,
                          ),
                  SectionLabel('일기 · ${entries.length}'),
                  if (entries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('오늘 있었던 일, 좋았던 순간을 남겨 보세요.', style: captionStyle),
                    ),
                  for (final e in entries) DiaryTile(entry: e, dday: d),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _RowState { past, next, future }

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.m, required this.state});

  final Milestone m;
  final _RowState state;

  @override
  Widget build(BuildContext context) {
    final past = state == _RowState.past;
    final color = past ? const Color(0xFFBDB7AF) : ink;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Dot(filled: state == _RowState.next ? true : null),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.label,
                  style: titleStyle.copyWith(color: color, fontWeight: past ? FontWeight.w400 : null),
                ),
                const SizedBox(height: 3),
                Text(dateFmt.format(m.date), style: captionStyle.copyWith(color: past ? color : null)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              past ? '${-m.daysLeft}일 전' : 'D-${m.daysLeft}',
              style: TextStyle(
                fontSize: 14,
                color: color,
                fontWeight: state == _RowState.next ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayRow extends StatelessWidget {
  const _TodayRow({required this.today, required this.wrote, required this.onWrite, this.label});

  final DateTime today;
  final bool wrote;
  final VoidCallback onWrite;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: wrote ? null : onWrite,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Dot(filled: false),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label == null ? '오늘' : '오늘 · $label', style: titleStyle),
                  const SizedBox(height: 3),
                  Text(dateFmt.format(today), style: captionStyle),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.45),
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  wrote ? '일기 완료' : '오늘 일기 작성 →',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 13,
                    color: wrote ? muted : ink,
                    decoration: wrote ? null : TextDecoration.underline,
                    decorationColor: hairline,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DiaryTile extends StatelessWidget {
  const DiaryTile({super.key, required this.entry, this.dday});

  final DiaryEntry entry;
  final Dday? dday;

  @override
  Widget build(BuildContext context) {
    final room = dday;
    final dayNo = room != null && room.mode == DdayMode.since ? sinceCount(room, entry.date) : null;
    final store = AppScope.of(context);
    final linked = room != null
        ? const <String>[]
        : [
            for (final id in entry.ddayIds)
              if (store.ddayById(id) case final d?) d.title,
          ];
    final moods = [for (final k in entry.moods) ?moodLabel(k)];
    final reply = entry.reply;
    return InkWell(
      onTap: () => openDiaryForm(context, editing: entry),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: hairline, width: 0.8)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 52,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${entry.date.day}', style: numeral(28)),
                  const SizedBox(height: 4),
                  Text('${entry.date.month}월', style: captionStyle),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((dayNo != null && dayNo >= 1) || linked.isNotEmpty || moods.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          if (dayNo != null && dayNo >= 1) Text('$dayNo일째', style: eyebrowFor('일')),
                          if (linked.isNotEmpty)
                            Flexible(
                              child: Text(
                                linked.join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: captionStyle,
                              ),
                            ),
                          if (moods.isNotEmpty) ...[
                            if ((dayNo != null && dayNo >= 1) || linked.isNotEmpty) const SizedBox(width: 8),
                            Text(moods.join(' · '), style: captionStyle.copyWith(color: ink)),
                          ],
                        ],
                      ),
                    ),
                  if (entry.text.isNotEmpty)
                    Text(
                      entry.text,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, height: 1.6, color: ink, letterSpacing: -0.2),
                    ),
                  if (entry.photos.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: entry.photos.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: localImageView(
                            entry.photos[i],
                            width: 88,
                            height: 88,
                            fit: BoxFit.cover,
                            cacheWidth: 264,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (reply != null) ...[
                    const SizedBox(height: 12),
                    Text('${reply.emoji} ${reply.name} · ${reply.text}', style: captionStyle.copyWith(height: 1.5)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.filled});

  final bool? filled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 22,
      child: filled == null
          ? null
          : Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled! ? ink : Colors.transparent,
                  border: filled! ? null : Border.all(color: ink, width: 1.3),
                ),
              ),
            ),
    );
  }
}
