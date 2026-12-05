import 'package:dayroom/main.dart';
import 'package:dayroom/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ko'));

  for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (411.0, 1.0), (411.0, 1.5)]) {
    testWidgets('날짜 고르기 창 · ${width.toInt()}dp · 글자 x$scale', (tester) async {
      tester.view.physicalSize = Size(width * 3, 760 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      DateTime? got;
      var done = false;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: Size(width, 760), textScaler: TextScaler.linear(scale)),
          child: MaterialApp(
            theme: appTheme(),
            locale: const Locale('ko'),
            home: Builder(
              builder: (c) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    got = await pickDate(c, DateTime(2026, 12, 5));
                    done = true;
                  },
                  child: const Text('열기'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('날짜 선택'), findsOneWidget);
      await tester.tap(find.text('18'));
      await tester.pumpAndSettle();
      expect(find.textContaining('12월 18일'), findsOneWidget);
      final cancel = tester.getRect(find.text('취소'));
      final ok = tester.getRect(find.text('확인'));
      expect(ok.left - cancel.right, greaterThanOrEqualTo(30), reason: '취소와 확인 사이가 충분히 떨어져 있다');
      await tester.ensureVisible(find.text('확인'));
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(got, DateTime(2026, 12, 18));
    });
  }

  testWidgets('취소하면 날짜가 바뀌지 않는다', (tester) async {
    DateTime? got = DateTime(2000);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () async => got = await pickDate(c, DateTime(2026, 12, 5)),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(got, isNull);
  });
}
