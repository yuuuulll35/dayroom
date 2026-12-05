import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'dday_detail.dart';
import 'diary_form.dart';

class DiaryPage extends StatelessWidget {
  const DiaryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final entries = store.sortedDiary;
    final children = <Widget>[];
    String? month;
    for (final e in entries) {
      final m = '${e.date.year}년 ${e.date.month}월';
      if (m != month) {
        month = m;
        children.add(SectionLabel(m));
      }
      children.add(DiaryTile(entry: e));
    }
    return Scaffold(
      backgroundColor: paper,
      floatingActionButton: AddButton(
        heroTag: 'add-diary-tab',
        tooltip: '일기 작성',
        onPressed: () => openDiaryForm(context),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            PageHeader(eyebrow: '기록 ${entries.length}', title: '일기'),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Column(
                  children: [
                    Text(
                      '아직 쓴 일기가 없어요',
                      style: TextStyle(fontSize: 16, color: ink, fontWeight: FontWeight.w400),
                    ),
                    SizedBox(height: 6),
                    Text('오늘 있었던 일을 적으면 캐릭터가 한마디 해 줘요', style: captionStyle),
                  ],
                ),
              )
            else
              ...children,
          ],
        ),
      ),
    );
  }
}
