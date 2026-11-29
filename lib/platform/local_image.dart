import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'web_db.dart';

bool isWebPath(String path) => path.startsWith(webPrefix);

ImageProvider localImage(String path) => isWebPath(path) ? StoredImage(path) : FileImage(File(path));

Widget localImageView(
  String path, {
  double? width,
  double? height,
  BoxFit? fit,
  AlignmentGeometry alignment = Alignment.center,
  int? cacheWidth,
  int? cacheHeight,
  bool gaplessPlayback = false,
  ImageErrorWidgetBuilder? errorBuilder,
}) => Image(
  image: ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, localImage(path)),
  width: width,
  height: height,
  fit: fit,
  alignment: alignment,
  gaplessPlayback: gaplessPlayback,
  errorBuilder: errorBuilder,
);

Future<void> deleteLocal(String? path) async {
  if (path == null) return;
  try {
    if (isWebPath(path)) {
      await webDelete(path);
    } else {
      final f = File(path);
      if (await f.exists()) await f.delete();
    }
  } catch (_) {}
}

Future<Uint8List?> readLocal(String path) async {
  try {
    return isWebPath(path) ? await webGetBytes(path) : await File(path).readAsBytes();
  } catch (_) {
    return null;
  }
}

@immutable
class StoredImage extends ImageProvider<StoredImage> {
  const StoredImage(this.key);

  final String key;

  @override
  Future<StoredImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(StoredImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1, debugLabel: key.key);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final bytes = await webGetBytes(key);
    if (bytes == null || bytes.isEmpty) throw StateError('사진을 찾을 수 없어요');
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) => other is StoredImage && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
