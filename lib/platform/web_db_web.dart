import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const webPrefix = 'idb:';
const _storeName = 'kv';

Future<web.IDBDatabase>? _db;

Future<web.IDBDatabase> _open() => _db ??= () {
  final done = Completer<web.IDBDatabase>();
  final req = web.window.indexedDB.open('dayroom', 1);
  req.onupgradeneeded = (web.Event _) {
    final db = req.result as web.IDBDatabase;
    if (!db.objectStoreNames.contains(_storeName)) db.createObjectStore(_storeName);
  }.toJS;
  req.onsuccess = (web.Event _) {
    done.complete(req.result as web.IDBDatabase);
  }.toJS;
  req.onerror = (web.Event _) {
    _db = null;
    done.completeError(StateError('IndexedDB를 열 수 없어요'));
  }.toJS;
  return done.future;
}();

Future<JSAny?> _run(String mode, web.IDBRequest Function(web.IDBObjectStore s) op) async {
  final db = await _open();
  final tx = db.transaction(_storeName.toJS, mode);
  final req = op(tx.objectStore(_storeName));
  final done = Completer<JSAny?>();
  tx.oncomplete = (web.Event _) {
    if (!done.isCompleted) done.complete(req.result);
  }.toJS;
  tx.onerror = (web.Event _) {
    if (!done.isCompleted) done.completeError(StateError('저장소 오류'));
  }.toJS;
  tx.onabort = (web.Event _) {
    if (!done.isCompleted) done.completeError(StateError('저장 공간이 부족해요'));
  }.toJS;
  return done.future;
}

Future<String?> webGetText(String key) async {
  final v = await _run('readonly', (s) => s.get(key.toJS));
  return v.isA<JSString>() ? (v as JSString).toDart : null;
}

Future<void> webPutText(String key, String value) => _run('readwrite', (s) => s.put(value.toJS, key.toJS));

Future<Uint8List?> webGetBytes(String key) async {
  final v = await _run('readonly', (s) => s.get(key.toJS));
  return v.isA<JSUint8Array>() ? (v as JSUint8Array).toDart : null;
}

Future<void> webPutBytes(String key, Uint8List value) => _run('readwrite', (s) => s.put(value.toJS, key.toJS));

Future<void> webDelete(String key) => _run('readwrite', (s) => s.delete(key.toJS));

Future<Uint8List?> webResizeImage(Uint8List bytes, int maxSide, {required bool png}) async {
  try {
    final blob = web.Blob([bytes.toJS].toJS);
    final bitmap = await web.window.createImageBitmap(blob).toDart;
    final w = bitmap.width;
    final h = bitmap.height;
    final scale = w > h ? (w > maxSide ? maxSide / w : 1.0) : (h > maxSide ? maxSide / h : 1.0);
    final canvas = web.HTMLCanvasElement()
      ..width = (w * scale).round()
      ..height = (h * scale).round();
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
    bitmap.close();
    final done = Completer<web.Blob?>();
    canvas.toBlob(
      (web.Blob? b) {
        done.complete(b);
      }.toJS,
      png ? 'image/png' : 'image/jpeg',
      0.85.toJS,
    );
    final out = await done.future;
    if (out == null) return null;
    final buf = await out.arrayBuffer().toDart;
    return buf.toDart.asUint8List();
  } catch (_) {
    return null;
  }
}

Future<void> webPersist() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {}
}
