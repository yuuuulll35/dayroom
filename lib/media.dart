import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

const maxPhotoBytes = 30 * 1024 * 1024;
const maxGifBytes = 8 * 1024 * 1024;
const maxImageSide = 2048;
const keepAsIsBytes = 1536 * 1024;
const maxDiaryPhotos = 20;

enum ImportProblem { tooLarge, gifTooLarge, unreadable }

String problemText(ImportProblem p) => switch (p) {
  ImportProblem.tooLarge => '사진이 너무 커요. 30MB 이하로 골라 주세요.',
  ImportProblem.gifTooLarge => 'GIF가 너무 커요. 8MB 이하로 골라 주세요.',
  ImportProblem.unreadable => '읽을 수 없는 이미지예요.',
};

class ImportResult {
  const ImportResult.ok(this.path) : problem = null;
  const ImportResult.fail(this.problem) : path = null;
  final String? path;
  final ImportProblem? problem;
}

String iconPathFor(String imagePath) => '$imagePath.icon.png';

Future<bool> isGif(String path) async {
  try {
    final raf = await File(path).open();
    final head = await raf.read(6);
    await raf.close();
    return head.length == 6 && String.fromCharCodes(head).startsWith('GIF8');
  } catch (_) {
    return false;
  }
}

class _Job {
  const _Job(this.bytes, this.destBase);
  final Uint8List bytes;
  final String destBase;
}

String? _process(_Job job) {
  final decoded = img.decodeImage(job.bytes);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  final longSide = image.width > image.height ? image.width : image.height;
  if (longSide > maxImageSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxImageSide, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: maxImageSide, interpolation: img.Interpolation.average);
  }
  final alpha = image.hasAlpha && _usesAlpha(image);
  final out = alpha ? '${job.destBase}.png' : '${job.destBase}.jpg';
  File(out).writeAsBytesSync(alpha ? img.encodePng(image, level: 6) : img.encodeJpg(image, quality: 85));
  return out;
}

bool _usesAlpha(img.Image image) {
  final stepX = image.width ~/ 64 + 1;
  final stepY = image.height ~/ 64 + 1;
  for (var y = 0; y < image.height; y += stepY) {
    for (var x = 0; x < image.width; x += stepX) {
      if (image.getPixel(x, y).a < image.maxChannelValue) return true;
    }
  }
  return false;
}

Future<(int, int)?> imageSize(Uint8List bytes) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    final size = (desc.width, desc.height);
    desc.dispose();
    buffer.dispose();
    return size;
  } catch (_) {
    return null;
  }
}

Future<ImportResult> prepareImage(
  String source,
  String destBase, {
  Future<(int, int)?> Function(Uint8List bytes)? measure,
}) async {
  final file = File(source);
  if (!await file.exists()) return const ImportResult.fail(ImportProblem.unreadable);
  final length = await file.length();
  if (await isGif(source)) {
    if (length > maxGifBytes) return const ImportResult.fail(ImportProblem.gifTooLarge);
    final out = '$destBase.gif';
    await file.copy(out);
    return ImportResult.ok(out);
  }
  if (length > maxPhotoBytes) return const ImportResult.fail(ImportProblem.tooLarge);
  final bytes = await file.readAsBytes();
  final size = await (measure ?? imageSize)(bytes);
  if (size == null) return const ImportResult.fail(ImportProblem.unreadable);
  final ext = source.contains('.') ? source.split('.').last.toLowerCase() : '';
  final simple = const {'jpg', 'jpeg', 'png', 'webp'}.contains(ext);
  if (simple && length <= keepAsIsBytes && size.$1 <= maxImageSide && size.$2 <= maxImageSide) {
    final out = '$destBase.$ext';
    await file.copy(out);
    return ImportResult.ok(out);
  }
  final out = await compute(_process, _Job(bytes, destBase));
  return out == null ? const ImportResult.fail(ImportProblem.unreadable) : ImportResult.ok(out);
}

bool isGifBytes(Uint8List b) => b.length >= 6 && String.fromCharCodes(b.sublist(0, 6)).startsWith('GIF8');

Future<ImportResult> prepareImageBytes(
  Uint8List bytes,
  String name,
  Future<String> Function(String ext, Uint8List data) save, {
  required Future<Uint8List?> Function(Uint8List bytes, int maxSide, {required bool png}) resize,
  Future<(int, int)?> Function(Uint8List bytes)? measure,
}) async {
  if (isGifBytes(bytes)) {
    if (bytes.length > maxGifBytes) return const ImportResult.fail(ImportProblem.gifTooLarge);
    return ImportResult.ok(await save('gif', bytes));
  }
  if (bytes.length > maxPhotoBytes) return const ImportResult.fail(ImportProblem.tooLarge);
  final size = await (measure ?? imageSize)(bytes);
  if (size == null) return const ImportResult.fail(ImportProblem.unreadable);
  var ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  if (ext == 'jpeg') ext = 'jpg';
  final simple = const {'jpg', 'png', 'webp'}.contains(ext);
  if (simple && bytes.length <= keepAsIsBytes && size.$1 <= maxImageSide && size.$2 <= maxImageSide) {
    return ImportResult.ok(await save(ext, bytes));
  }
  final png = ext == 'png';
  final out = await resize(bytes, maxImageSide, png: png);
  if (out == null || out.isEmpty) return const ImportResult.fail(ImportProblem.unreadable);
  return ImportResult.ok(await save(png ? 'png' : 'jpg', out));
}

Future<String?> makeIconThumb(String imagePath, {int size = 256}) async {
  try {
    final bytes = await File(imagePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: size);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (data == null) return null;
    final out = iconPathFor(imagePath);
    await File(out).writeAsBytes(data.buffer.asUint8List(), flush: true);
    return out;
  } catch (_) {
    return null;
  }
}
