import 'package:dayroom/main.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/ui/dday_face.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  final cases = <(String, Dday)>[
    ('5자리 며칠째', Dday(id: 'a', title: '아주아주 긴 제목의 디데이입니다 정말 길어요', date: DateTime(1900, 1, 1))),
    ('6자리 D+', Dday(id: 'b', title: '오래된 일', date: DateTime(1700, 1, 1), mode: DdayMode.countdown)),
    ('5자리 D-', Dday(id: 'c', title: '먼 미래', date: DateTime(2200, 1, 1), mode: DdayMode.countdown)),
  ];

  for (final width in [320.0, 411.0]) {
    for (final layout in FaceLayout.values) {
      for (final (name, base) in cases) {
        for (final scale in [1.0, 1.3]) {
          for (final size in FaceSize.values) {
            testWidgets('$name · ${layout.name} · x$scale · ${size.name} · ${width.toInt()}px 에서 넘치지 않는다', (
              tester,
            ) async {
              final d = Dday.fromJson(base.toJson())
                ..style.layout = layout
                ..style.fontScale = scale;
              tester.view.physicalSize = Size(width * 3, 2400);
              tester.view.devicePixelRatio = 3;
              addTearDown(tester.view.reset);
              await tester.pumpWidget(
                MaterialApp(
                  theme: appTheme(),
                  home: Scaffold(
                    body: Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: size == FaceSize.card ? width - 40 : width,
                        height: size == FaceSize.card ? DdayCard.heightFor(d) * (0.9 + scale * 0.1) : 420,
                        child: DdayFace(dday: d, today: DateTime(2026, 11, 28), size: size, topInset: 80),
                      ),
                    ),
                  ),
                ),
              );
              expect(tester.takeException(), isNull);
              if (layout == FaceLayout.split || layout == FaceLayout.corner) {
                final number = tester.getRect(find.byType(FittedBox).first);
                final face = tester.getRect(find.byType(DdayFace));
                expect(face.right - number.right, lessThan(40), reason: '숫자는 오른쪽 끝에 붙어야 함');
              }
            });
          }
        }
      }
    }
  }
}
