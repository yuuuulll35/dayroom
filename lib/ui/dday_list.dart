import 'package:material_ui/material_ui.dart';

import '../dday_math.dart';
import '../models.dart';
import '../limits.dart';
import 'common.dart';
import 'dday_detail.dart';
import 'dday_form.dart';
import 'weather_badge.dart';

class DdayListPage extends StatelessWidget {
  const DdayListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final rep = s.mainCharacter;
    final list = s.listedDdays;
    final sleeping = s.sleepingDdays;
    final today = DateTime.now();
    return Scaffold(
      backgroundColor: paper,
      floatingActionButton: AddButton(
        heroTag: 'add-dday',
        tooltip: '새 디데이',
        onPressed: () => s.canAddDday ? showDdayForm(context) : showNotice(context, '디데이는 $ddaysMaxCount개까지 만들 수 있어요.'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            PageHeader(eyebrow: headerDateFmt.format(today), title: 'dayroom', trailing: const WeatherBadge()),
            if (rep != null) ...[
              CharacterTalk(key: ValueKey('rep-${rep.id}'), character: rep, greet: true),
              const SizedBox(height: 36),
            ],
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Column(
                  children: [
                    Text(
                      '아직 세고 있는 날이 없어요',
                      style: TextStyle(fontSize: 16, color: ink, fontWeight: FontWeight.w400),
                    ),
                    SizedBox(height: 6),
                    Text('제목과 날짜만 있으면 바로 시작해요', style: captionStyle),
                  ],
                ),
              )
            else ...[
              Text('${list.length} DAYS', style: eyebrowStyle),
              const SizedBox(height: 4),
              const Hairline(),
              for (final d in list) ...[
                DdayRow(
                  dday: d,
                  today: today,
                  onTap: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => DdayDetailPage(ddayId: d.id))),
                ),
                const Hairline(),
              ],
            ],
            if (sleeping.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Center(
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: muted),
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SleepingDdaysPage())),
                    child: Text('쉬는 디데이 ${sleeping.length}개', style: captionStyle),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class DdayRow extends StatelessWidget {
  const DdayRow({super.key, required this.dday, required this.today, this.onTap});

  final Dday dday;
  final DateTime today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final next = upcomingMilestones(dday, today, count: 1);
    final hint = dday.mode == DdayMode.since && next.isNotEmpty
        ? '${next.first.label}까지 ${next.first.daysLeft}일'
        : null;
    final resident = AppScope.of(context).characterById(dday.characterId);
    final label = ddayLabel(dday, today);
    final isDays = label.endsWith('일');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 14, top: 2),
              decoration: BoxDecoration(shape: BoxShape.circle, color: tint(dday.color)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(dday.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle),
                      ),
                      if (dday.style.showIcon) ...[
                        const SizedBox(width: 6),
                        Text(dday.emoji, style: const TextStyle(fontSize: 13)),
                      ],
                      if (dday.pinned) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.push_pin, size: 12, color: muted),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (resident != null) ...[
                        CharacterAvatar(character: resident, size: 18),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          hint == null ? dateFmt.format(dday.date) : '${dateFmt.format(dday.date)}  ·  $hint',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: captionStyle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.42),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: isDays ? label.substring(0, label.length - 1) : label, style: numeral(38)),
                      if (isDays)
                        const TextSpan(
                          text: ' 일',
                          style: TextStyle(fontSize: 14, color: muted),
                        ),
                    ],
                  ),
                  maxLines: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SleepingDdaysPage extends StatelessWidget {
  const SleepingDdaysPage({super.key});

  @override
  Widget build(BuildContext context) {
    final list = AppScope.of(context).sleepingDdays;
    final today = DateTime.now();
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(title: const Text('쉬는 디데이'), backgroundColor: paper, surfaceTintColor: paper),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            const Text('날짜만 세고 있어요. 목록·알림·캐릭터 대사에는 나오지 않아요.', style: captionStyle),
            const SizedBox(height: 16),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: Text('쉬는 디데이가 없어요', style: captionStyle)),
              ),
            const Hairline(),
            for (final d in list) ...[
              DdayRow(
                dday: d,
                today: today,
                onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DdayDetailPage(ddayId: d.id))),
              ),
              const Hairline(),
            ],
          ],
        ),
      ),
    );
  }
}
