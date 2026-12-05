import 'dart:io';

import 'package:dayroom/media.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('media'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('GIF 판별', () async {
    final gif = File('${tmp.path}/a.gif')..writeAsBytesSync([...'GIF89a'.codeUnits, 1, 2, 3]);
    final png = File('${tmp.path}/b.gif')..writeAsBytesSync([0x89, ...'PNG'.codeUnits, 1, 2, 3]);
    final tiny = File('${tmp.path}/c')..writeAsBytesSync([1]);
    expect(await isGif(gif.path), isTrue);
    expect(await isGif(png.path), isFalse);
    expect(await isGif(tiny.path), isFalse);
    expect(await isGif('${tmp.path}/none'), isFalse);
  });

  test('캐릭터 이미지는 원본 그대로 복사되고, 바꾸면 예전 원본과 아이콘이 지워진다', () async {
    final s = AppStore(tmp);
    final c = s.characters.first;
    final src = File('${tmp.path}/src.gif')..writeAsBytesSync([...'GIF89a'.codeUnits, ...List.filled(500, 7)]);
    final icons = <String>[];
    Future<String?> fakeIcon(String p) async {
      final out = iconPathFor(p);
      File(out).writeAsStringSync('icon');
      icons.add(out);
      return out;
    }

    await s.setCharacterImage(c, src.path, makeIcon: fakeIcon);
    final first = c.imagePath!;
    expect(first.endsWith('.gif'), isTrue);
    expect(File(first).readAsBytesSync(), src.readAsBytesSync());
    expect(File(iconPathFor(first)).existsSync(), isTrue);

    await s.setCharacterImage(c, src.path, makeIcon: fakeIcon);
    expect(File(first).existsSync(), isFalse);
    expect(File(iconPathFor(first)).existsSync(), isFalse);

    await s.setCharacterImage(c, null);
    expect(c.imagePath, isNull);
    expect(icons.every((p) => !File(p).existsSync()), isTrue);
  });

  test('캐릭터를 지우면 이미지와 아이콘도 지워진다', () async {
    final s = AppStore(tmp);
    final c = await s.createCharacter(name: 'x');
    final src = File('${tmp.path}/s.gif')..writeAsBytesSync([...'GIF89a'.codeUnits, 1, 2, 3]);
    await s.setCharacterImage(
      c,
      src.path,
      makeIcon: (p) async {
        File(iconPathFor(p)).writeAsStringSync('i');
        return iconPathFor(p);
      },
    );
    final img = c.imagePath!;
    await s.deleteCharacter(c.id);
    expect(File(img).existsSync(), isFalse);
    expect(File(iconPathFor(img)).existsSync(), isFalse);
  });

  test('방을 지우면 배경 사진은 지워지고, 일기와 일기 사진은 연결만 풀린 채 남는다', () async {
    final s = AppStore(tmp);
    final bg = File('${tmp.path}/bg.jpg')..writeAsStringSync('b');
    final ph = [for (var i = 0; i < 5; i++) File('${tmp.path}/p$i.jpg')..writeAsStringSync('$i')];
    await s.upsertDday(Dday(id: 'd', title: 't', date: DateTime(2020), photoPath: bg.path));
    await s.upsertDiary(
      DiaryEntry(id: 'e', ddayIds: ['d'], date: DateTime(2020), text: '', photos: [for (final p in ph) p.path]),
    );
    await s.deleteDday('d');
    expect(bg.existsSync(), isFalse);
    expect(ph.every((p) => p.existsSync()), isTrue);
    expect(s.diary.single.ddayIds, isEmpty);
    await s.deleteDiary('e');
    expect(ph.every((p) => !p.existsSync()), isTrue);
  });
}
