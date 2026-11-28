import 'package:dayroom/main.dart';
import 'package:dayroom/ui/common.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('켜진 알림 칩은 검은 바탕에 밝은 글씨, 꺼진 칩은 진한 글씨', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: Row(
            children: [
              TogglePill(label: '켜짐', selected: true, onChanged: (_) {}),
              TogglePill(label: '꺼짐', selected: false, onChanged: (_) {}),
            ],
          ),
        ),
      ),
    );
    Color? colorOf(String s) => tester.renderObject<RenderParagraph>(find.text(s)).text.style?.color;

    expect(colorOf('켜짐'), paper);
    expect(colorOf('꺼짐'), ink);
  });
}
