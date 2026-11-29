import 'dart:typed_data';

const webPrefix = 'idb:';

Future<String?> webGetText(String key) => throw UnsupportedError('web only');

Future<void> webPutText(String key, String value) => throw UnsupportedError('web only');

Future<Uint8List?> webGetBytes(String key) => throw UnsupportedError('web only');

Future<void> webPutBytes(String key, Uint8List value) => throw UnsupportedError('web only');

Future<void> webDelete(String key) => throw UnsupportedError('web only');

Future<void> webPersist() async {}

Future<Uint8List?> webResizeImage(Uint8List bytes, int maxSide, {required bool png}) =>
    throw UnsupportedError('web only');
